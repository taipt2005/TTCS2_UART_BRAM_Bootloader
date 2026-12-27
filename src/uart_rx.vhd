library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity uart_rx is
    generic (
        CLK_FREQ_HZ : positive := 100_000_000;
        BAUD_RATE   : positive := 115_200
    );
    port (
        clk           : in  std_logic;
        rst           : in  std_logic; -- synchronous, active high
        rx            : in  std_logic;
        data_out      : out std_logic_vector(7 downto 0);
        data_valid    : out std_logic;
        framing_error : out std_logic
    );
end entity;

architecture rtl of uart_rx is
    constant CLKS_PER_BIT : positive := CLK_FREQ_HZ / BAUD_RATE;
    constant HALF_BIT     : positive := CLKS_PER_BIT / 2;

    type state_t is (IDLE, START_BIT, DATA_BITS, STOP_BIT);
    signal state      : state_t := IDLE;
    signal rx_meta    : std_logic := '1';
    signal rx_sync    : std_logic := '1';
    signal clk_count  : integer range 0 to CLKS_PER_BIT - 1 := 0;
    signal bit_index  : integer range 0 to 7 := 0;
    signal shift_reg  : std_logic_vector(7 downto 0) := (others => '0');
    signal data_reg   : std_logic_vector(7 downto 0) := (others => '0');
begin
    assert CLKS_PER_BIT >= 8
        report "UART_RX: CLK_FREQ_HZ / BAUD_RATE must be at least 8"
        severity failure;

    data_out <= data_reg;

    -- Two-flop synchronizer for the asynchronous UART input.
    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                rx_meta <= '1';
                rx_sync <= '1';
            else
                rx_meta <= rx;
                rx_sync <= rx_meta;
            end if;
        end if;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            if rst = '1' then
                state         <= IDLE;
                clk_count     <= 0;
                bit_index     <= 0;
                shift_reg     <= (others => '0');
                data_reg      <= (others => '0');
                data_valid    <= '0';
                framing_error <= '0';
            else
                data_valid    <= '0';
                framing_error <= '0';

                case state is
                    when IDLE =>
                        if rx_sync = '0' then
                            clk_count <= HALF_BIT - 1;
                            state <= START_BIT;
                        end if;

                    when START_BIT =>
                        if clk_count = 0 then
                            if rx_sync = '0' then
                                clk_count <= CLKS_PER_BIT - 1;
                                bit_index <= 0;
                                state <= DATA_BITS;
                            else
                                state <= IDLE;
                            end if;
                        else
                            clk_count <= clk_count - 1;
                        end if;

                    when DATA_BITS =>
                        if clk_count = 0 then
                            shift_reg(bit_index) <= rx_sync;
                            clk_count <= CLKS_PER_BIT - 1;

                            if bit_index = 7 then
                                state <= STOP_BIT;
                            else
                                bit_index <= bit_index + 1;
                            end if;
                        else
                            clk_count <= clk_count - 1;
                        end if;

                    when STOP_BIT =>
                        if clk_count = 0 then
                            if rx_sync = '1' then
                                data_reg   <= shift_reg;
                                data_valid <= '1';
                            else
                                framing_error <= '1';
                            end if;
                            state <= IDLE;
                        else
                            clk_count <= clk_count - 1;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;
