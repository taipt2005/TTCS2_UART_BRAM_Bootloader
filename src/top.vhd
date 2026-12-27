library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top is
    port (
        clk100mhz : in  std_logic;
        reset_btn : in  std_logic; -- Arty BTN0, active high
        uart_rx   : in  std_logic; -- FTDI TX -> FPGA A9
        uart_tx   : out std_logic; -- FPGA D10 -> FTDI RX
        led       : out std_logic_vector(1 downto 0)
    );
end entity;

architecture rtl of top is
    signal rx_data       : std_logic_vector(7 downto 0);
    signal rx_valid      : std_logic;
    signal rx_framing    : std_logic;

    signal tx_data       : std_logic_vector(7 downto 0);
    signal tx_start      : std_logic;
    signal tx_busy       : std_logic;

    signal ram_addr      : unsigned(7 downto 0);
    signal ram_we        : std_logic;
    signal ram_din       : std_logic_vector(7 downto 0);
    signal ram_dout      : std_logic_vector(7 downto 0);

    signal success_led   : std_logic;
    signal error_led     : std_logic;
begin
    led(0) <= success_led;
    led(1) <= error_led;

    u_uart_rx : entity work.uart_rx
        generic map (
            CLK_FREQ_HZ => 100_000_000,
            BAUD_RATE   => 115_200
        )
        port map (
            clk           => clk100mhz,
            rst           => reset_btn,
            rx            => uart_rx,
            data_out      => rx_data,
            data_valid    => rx_valid,
            framing_error => rx_framing
        );

    u_uart_tx : entity work.uart_tx
        generic map (
            CLK_FREQ_HZ => 100_000_000,
            BAUD_RATE   => 115_200
        )
        port map (
            clk      => clk100mhz,
            rst      => reset_btn,
            data_in  => tx_data,
            tx_start => tx_start,
            tx       => uart_tx,
            tx_busy  => tx_busy
        );

    u_bram : entity work.bram_256x8
        port map (
            clk  => clk100mhz,
            we   => ram_we,
            addr => ram_addr,
            din  => ram_din,
            dout => ram_dout
        );

    u_bootloader : entity work.bootloader_ctrl
        generic map (
            CLK_FREQ_HZ => 100_000_000,
            BAUD_RATE   => 115_200
        )
        port map (
            clk         => clk100mhz,
            rst         => reset_btn,
            rx_data     => rx_data,
            rx_valid    => rx_valid,
            tx_data     => tx_data,
            tx_start    => tx_start,
            tx_busy     => tx_busy,
            ram_addr    => ram_addr,
            ram_we      => ram_we,
            ram_din     => ram_din,
            ram_dout    => ram_dout,
            success_led => success_led,
            error_led   => error_led
        );
end architecture;
