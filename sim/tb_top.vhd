library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_top is
end entity;

architecture sim of tb_top is
    constant CLK_PERIOD : time := 10 ns;
    constant BIT_PERIOD : time := 8_680 ns; -- 100 MHz / 115200 baud ~= 868 clocks

    signal clk100mhz : std_logic := '0';
    signal reset_btn : std_logic := '1';
    signal uart_rx   : std_logic := '1';
    signal uart_tx   : std_logic;
    signal led       : std_logic_vector(1 downto 0);
    signal test_done : boolean := false;
begin
    clk100mhz <= not clk100mhz after CLK_PERIOD / 2;

    dut : entity work.top
        port map (
            clk100mhz => clk100mhz,
            reset_btn => reset_btn,
            uart_rx   => uart_rx,
            uart_tx   => uart_tx,
            led       => led
        );

    stimulus : process
        procedure send_uart_byte(
            signal serial_line : out std_logic;
            constant value    : in  std_logic_vector(7 downto 0)
        ) is
        begin
            serial_line <= '0'; -- start bit
            wait for BIT_PERIOD;
            for i in 0 to 7 loop
                serial_line <= value(i); -- LSB first
                wait for BIT_PERIOD;
            end loop;
            serial_line <= '1'; -- stop bit
            wait for BIT_PERIOD;
        end procedure;

        procedure receive_uart_byte(
            signal serial_line : in  std_logic;
            variable value     : out std_logic_vector(7 downto 0)
        ) is
        begin
            wait until serial_line = '0';
            wait for BIT_PERIOD / 2;
            assert serial_line = '0'
                report "UART response start bit was not valid"
                severity failure;

            for i in 0 to 7 loop
                wait for BIT_PERIOD;
                value(i) := serial_line;
            end loop;

            wait for BIT_PERIOD;
            assert serial_line = '1'
                report "UART response stop bit was not high"
                severity failure;
        end procedure;

        variable received : std_logic_vector(7 downto 0);
    begin
        reset_btn <= '1';
        wait for 200 ns;
        reset_btn <= '0';
        wait for 2 us;

        -- WRITE command: AA 01 address=00 length=03 data=41 42 43 ("ABC")
        send_uart_byte(uart_rx, x"AA");
        send_uart_byte(uart_rx, x"01");
        send_uart_byte(uart_rx, x"00");
        send_uart_byte(uart_rx, x"03");
        send_uart_byte(uart_rx, x"41");
        send_uart_byte(uart_rx, x"42");
        send_uart_byte(uart_rx, x"43");

        receive_uart_byte(uart_tx, received);
        assert received = x"CC"
            report "WRITE ACK mismatch"
            severity failure;

        -- READ command: AA 02 address=00 length=03
        send_uart_byte(uart_rx, x"AA");
        send_uart_byte(uart_rx, x"02");
        send_uart_byte(uart_rx, x"00");
        send_uart_byte(uart_rx, x"03");

        receive_uart_byte(uart_tx, received);
        assert received = x"CC"
            report "READ ACK mismatch"
            severity failure;

        receive_uart_byte(uart_tx, received);
        assert received = x"41" report "BRAM byte 0 mismatch" severity failure;
        receive_uart_byte(uart_tx, received);
        assert received = x"42" report "BRAM byte 1 mismatch" severity failure;
        receive_uart_byte(uart_tx, received);
        assert received = x"43" report "BRAM byte 2 mismatch" severity failure;

        report "PASS 1: WRITE/READ ABC at address 0." severity note;
        wait for BIT_PERIOD;

        -- Last valid address: FF, one byte. Use AA as payload to show that
        -- the frame marker is treated as data inside WRITE_DATA.
        send_uart_byte(uart_rx, x"AA");
        send_uart_byte(uart_rx, x"01");
        send_uart_byte(uart_rx, x"FF");
        send_uart_byte(uart_rx, x"01");
        send_uart_byte(uart_rx, x"AA");
        receive_uart_byte(uart_tx, received);
        assert received = x"CC" report "Boundary WRITE ACK mismatch" severity failure;
        wait for BIT_PERIOD;
        send_uart_byte(uart_rx, x"AA");
        send_uart_byte(uart_rx, x"02");
        send_uart_byte(uart_rx, x"FF");
        send_uart_byte(uart_rx, x"01");
        receive_uart_byte(uart_tx, received);
        assert received = x"CC" report "Boundary READ ACK mismatch" severity failure;
        receive_uart_byte(uart_tx, received);
        assert received = x"AA" report "Boundary data mismatch" severity failure;
        report "PASS 2: WRITE/READ at address 255." severity note;
        wait for BIT_PERIOD;

        -- Invalid read: 255 + 2 exceeds capacity.
        send_uart_byte(uart_rx, x"AA");
        send_uart_byte(uart_rx, x"02");
        send_uart_byte(uart_rx, x"FF");
        send_uart_byte(uart_rx, x"02");
        receive_uart_byte(uart_tx, received);
        assert received = x"EE" report "Out-of-range READ not rejected" severity failure;
        wait for BIT_PERIOD;
        assert led(1) = '1' report "Error LED not set" severity failure;
        report "PASS 3: invalid address range rejected." severity note;

        -- Invalid zero-length read.
        send_uart_byte(uart_rx, x"AA");
        send_uart_byte(uart_rx, x"02");
        send_uart_byte(uart_rx, x"00");
        send_uart_byte(uart_rx, x"00");
        receive_uart_byte(uart_tx, received);
        assert received = x"EE" report "Zero-length READ not rejected" severity failure;
        wait for BIT_PERIOD;
        report "PASS 4: zero length rejected." severity note;
        test_done <= true;
        report "PASS: UART WRITE/READ BRAM test completed." severity note;
        wait;
    end process;
    watchdog : process
    begin
        wait for 10 ms;
        assert test_done report "TIMEOUT: testbench did not complete" severity failure;
        wait;
    end process;
end architecture;
