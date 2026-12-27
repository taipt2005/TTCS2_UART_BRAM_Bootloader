library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_tx is
    generic (
        CLK_FREQ_HZ : positive := 100_000_000;
        BAUD_RATE   : positive := 115_200
    );
    port (
        clk      : in  std_logic;
        rst      : in  std_logic; -- synchronous, active high
        data_in  : in  std_logic_vector(7 downto 0);
        tx_start : in  std_logic; -- one-clock pulse
        tx       : out std_logic;
        tx_busy  : out std_logic
    );
end entity;

architecture rtl of uart_tx is
    constant CLKS_PER_BIT : positive := CLK_FREQ_HZ / BAUD_RATE;

    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
    signal state     : state_t := IDLE;
    signal clk_count : integer range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_index : integer range 0 to 7 := 0;
    signal shift_reg : std_logic_vector(7 downto 0) := (others => '0');
    signal tx_reg    : std_logic := '1';
    signal busy_reg  : std_logic := '0';
begin
    assert CLKS_PER_BIT >= 8
        report "UART_TX: CLK_FREQ_HZ / BAUD_RATE must be at least 8"
        severity failure;

    tx      <= tx_reg;
    tx_busy <= busy_reg;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state     <= IDLE;
                clk_count <= 0;
                bit_index <= 0;
                shift_reg <= (others => '0');
                tx_reg    <= '1';
                busy_reg  <= '0';
            else
                case state is
                    when IDLE =>
                        tx_reg   <= '1';
                        busy_reg <= '0';
                        if tx_start = '1' then
                            shift_reg <= data_in;
                            tx_reg    <= '0'; -- start bit
                            busy_reg  <= '1';
                            clk_count <= CLKS_PER_BIT - 1;
                            state     <= START_BIT;
                        end if;

                    when START_BIT =>
                        if clk_count = 0 then
                            tx_reg    <= shift_reg(0);
                            bit_index <= 0;
                            clk_count <= CLKS_PER_BIT - 1;
                            state     <= DATA_BITS;
                        else
                            clk_count <= clk_count - 1;
                        end if;

                    when DATA_BITS =>
                        if clk_count = 0 then
                            clk_count <= CLKS_PER_BIT - 1;
                            if bit_index = 7 then
                                tx_reg <= '1'; -- stop bit
                                state  <= STOP_BIT;
                            else
                                bit_index <= bit_index + 1;
                                tx_reg <= shift_reg(bit_index + 1);
                            end if;
                        else
                            clk_count <= clk_count - 1;
                        end if;

                    when STOP_BIT =>
                        if clk_count = 0 then
                            tx_reg   <= '1';
                            busy_reg <= '0';
                            state    <= IDLE;
                        else
                            clk_count <= clk_count - 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;
