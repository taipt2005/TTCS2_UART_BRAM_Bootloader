library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity bootloader_ctrl is
    generic (
        CLK_FREQ_HZ : positive := 100_000_000;
        BAUD_RATE   : positive := 115_200
    );
    port (
        clk          : in  std_logic;
        rst          : in  std_logic;

        rx_data      : in  std_logic_vector(7 downto 0);
        rx_valid     : in  std_logic;

        tx_data      : out std_logic_vector(7 downto 0);
        tx_start     : out std_logic;
        tx_busy      : in  std_logic;

        ram_addr     : out unsigned(7 downto 0);
        ram_we       : out std_logic;
        ram_din      : out std_logic_vector(7 downto 0);
        ram_dout     : in  std_logic_vector(7 downto 0);

        success_led  : out std_logic;
        error_led    : out std_logic
    );
end entity;

architecture rtl of bootloader_ctrl is
    constant CLKS_PER_BIT : positive := CLK_FREQ_HZ / BAUD_RATE;

    type state_t is (
        IDLE, GET_CMD, GET_ADDR, GET_LEN, WRITE_DATA,
        DELAY_RESPONSE, SEND_RESPONSE, WAIT_TX_START, WAIT_TX_DONE,
        READ_PREP, READ_WAIT1, READ_WAIT2, READ_SEND,
        READ_WAIT_START, READ_WAIT_DONE
    );

    signal state          : state_t := IDLE;
    signal read_mode      : std_logic := '0';
    signal base_addr      : unsigned(7 downto 0) := (others => '0');
    signal offset         : unsigned(7 downto 0) := (others => '0');
    signal remaining      : integer range 0 to 255 := 0;
    signal delay_count    : integer range 0 to CLKS_PER_BIT - 1 := 0;
    signal response_byte  : std_logic_vector(7 downto 0) := x"CC";

    signal tx_data_reg    : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_start_reg   : std_logic := '0';
    signal ram_addr_reg   : unsigned(7 downto 0) := (others => '0');
    signal ram_we_reg     : std_logic := '0';
    signal ram_din_reg    : std_logic_vector(7 downto 0) := (others => '0');
    signal success_reg    : std_logic := '0';
    signal error_reg      : std_logic := '0';
begin
    assert CLKS_PER_BIT >= 8
        report "BOOTLOADER: CLK_FREQ_HZ / BAUD_RATE must be at least 8"
        severity failure;

    tx_data     <= tx_data_reg;
    tx_start    <= tx_start_reg;
    ram_addr    <= ram_addr_reg;
    ram_we      <= ram_we_reg;
    ram_din     <= ram_din_reg;
    success_led <= success_reg;
    error_led   <= error_reg;

    process (clk)
        variable len_value : integer;
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state         <= IDLE;
                read_mode     <= '0';
                base_addr     <= (others => '0');
                offset        <= (others => '0');
                remaining     <= 0;
                delay_count   <= 0;
                response_byte <= x"CC";
                tx_data_reg   <= (others => '0');
                tx_start_reg  <= '0';
                ram_addr_reg  <= (others => '0');
                ram_we_reg    <= '0';
                ram_din_reg   <= (others => '0');
                success_reg   <= '0';
                error_reg     <= '0';
            else
                tx_start_reg <= '0';
                ram_we_reg   <= '0';

                case state is
                    when IDLE =>
                        if rx_valid = '1' and rx_data = x"AA" then
                            success_reg <= '0';
                            error_reg   <= '0';
                            state <= GET_CMD;
                        end if;

                    when GET_CMD =>
                        if rx_valid = '1' then
                            if rx_data = x"01" then
                                read_mode <= '0';
                                state <= GET_ADDR;
                            elsif rx_data = x"02" then
                                read_mode <= '1';
                                state <= GET_ADDR;
                            else
                                response_byte <= x"EE";
                                delay_count <= CLKS_PER_BIT - 1;
                                state <= DELAY_RESPONSE;
                            end if;
                        end if;

                    when GET_ADDR =>
                        if rx_valid = '1' then
                            base_addr <= unsigned(rx_data);
                            state <= GET_LEN;
                        end if;

                    when GET_LEN =>
                        if rx_valid = '1' then
                            len_value := to_integer(unsigned(rx_data));
                            if (len_value = 0) or
                               ((to_integer(base_addr) + len_value) > 256) then
                                response_byte <= x"EE";
                                delay_count <= CLKS_PER_BIT - 1;
                                state <= DELAY_RESPONSE;
                            else
                                remaining <= len_value;
                                offset <= (others => '0');
                                response_byte <= x"CC";
                                if read_mode = '1' then
                                    delay_count <= CLKS_PER_BIT - 1;
                                    state <= DELAY_RESPONSE;
                                else
                                    state <= WRITE_DATA;
                                end if;
                            end if;
                        end if;

                    when WRITE_DATA =>
                        if rx_valid = '1' then
                            ram_we_reg   <= '1';
                            ram_addr_reg <= base_addr + offset;
                            ram_din_reg  <= rx_data;

                            if remaining = 1 then
                                delay_count <= CLKS_PER_BIT - 1;
                                state <= DELAY_RESPONSE;
                            else
                                remaining <= remaining - 1;
                                offset <= offset + 1;
                            end if;
                        end if;

                    when DELAY_RESPONSE =>
                        if delay_count = 0 then
                            state <= SEND_RESPONSE;
                        else
                            delay_count <= delay_count - 1;
                        end if;

                    when SEND_RESPONSE =>
                        if tx_busy = '0' then
                            tx_data_reg  <= response_byte;
                            tx_start_reg <= '1';
                            state <= WAIT_TX_START;
                        end if;

                    when WAIT_TX_START =>
                        if tx_busy = '1' then
                            state <= WAIT_TX_DONE;
                        end if;

                    when WAIT_TX_DONE =>
                        if tx_busy = '0' then
                            if response_byte = x"CC" then
                                if read_mode = '1' then
                                    state <= READ_PREP;
                                else
                                    success_reg <= '1';
                                    state <= IDLE;
                                end if;
                            else
                                error_reg <= '1';
                                state <= IDLE;
                            end if;
                        end if;

                    when READ_PREP =>
                        ram_addr_reg <= base_addr + offset;
                        state <= READ_WAIT1;

                    when READ_WAIT1 =>
                        state <= READ_WAIT2;

                    when READ_WAIT2 =>
                        state <= READ_SEND;

                    when READ_SEND =>
                        if tx_busy = '0' then
                            tx_data_reg  <= ram_dout;
                            tx_start_reg <= '1';
                            state <= READ_WAIT_START;
                        end if;

                    when READ_WAIT_START =>
                        if tx_busy = '1' then
                            state <= READ_WAIT_DONE;
                        end if;

                    when READ_WAIT_DONE =>
                        if tx_busy = '0' then
                            if remaining = 1 then
                                success_reg <= '1';
                                state <= IDLE;
                            else
                                remaining <= remaining - 1;
                                offset <= offset + 1;
                                state <= READ_PREP;
                            end if;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;
