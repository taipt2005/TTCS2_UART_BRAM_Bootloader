## Digilent Arty A7-35T (Rev D/E compatible pin map)
## 100 MHz system clock
set_property -dict {PACKAGE_PIN E3 IOSTANDARD LVCMOS33} [get_ports clk100mhz]
create_clock -period 10.000 -name sys_clk_pin -waveform {0.000 5.000} -add [get_ports clk100mhz]

## User pushbutton BTN0: synchronous active-high reset
set_property -dict {PACKAGE_PIN D9 IOSTANDARD LVCMOS33} [get_ports reset_btn]

## On-board FTDI USB-UART, connector J10 (USB/JTAG).
## PC -> FTDI TX -> FPGA uart_rx (A9, uart_txd_in in Digilent master XDC)
## FPGA uart_tx (D10, uart_rxd_out) -> FTDI RX -> PC
set_property -dict {PACKAGE_PIN A9 IOSTANDARD LVCMOS33} [get_ports uart_rx]
set_property -dict {PACKAGE_PIN D10 IOSTANDARD LVCMOS33} [get_ports uart_tx]

## User LEDs: LED0 = success, LED1 = error
set_property -dict {PACKAGE_PIN H5 IOSTANDARD LVCMOS33} [get_ports {led[0]}]
set_property -dict {PACKAGE_PIN J5 IOSTANDARD LVCMOS33} [get_ports {led[1]}]

create_debug_core u_ila_uart ila
set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_uart]
set_property ALL_PROBE_SAME_MU_CNT 1 [get_debug_cores u_ila_uart]
set_property C_ADV_TRIGGER false [get_debug_cores u_ila_uart]
set_property C_DATA_DEPTH 4096 [get_debug_cores u_ila_uart]
set_property C_EN_STRG_QUAL false [get_debug_cores u_ila_uart]
set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_uart]
set_property C_TRIGIN_EN false [get_debug_cores u_ila_uart]
set_property C_TRIGOUT_EN false [get_debug_cores u_ila_uart]
set_property port_width 1 [get_debug_ports u_ila_uart/clk]
connect_debug_port u_ila_uart/clk [get_nets [list clk100mhz_IBUF_BUFG]]
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe0]
set_property port_width 1 [get_debug_ports u_ila_uart/probe0]
connect_debug_port u_ila_uart/probe0 [get_nets [list ram_we]]
create_debug_port u_ila_uart probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe1]
set_property port_width 8 [get_debug_ports u_ila_uart/probe1]
connect_debug_port u_ila_uart/probe1 [get_nets [list {ram_addr[0]} {ram_addr[1]} {ram_addr[2]} {ram_addr[3]} {ram_addr[4]} {ram_addr[5]} {ram_addr[6]} {ram_addr[7]}]]
create_debug_port u_ila_uart probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe2]
set_property port_width 8 [get_debug_ports u_ila_uart/probe2]
connect_debug_port u_ila_uart/probe2 [get_nets [list {ram_din[0]} {ram_din[1]} {ram_din[2]} {ram_din[3]} {ram_din[4]} {ram_din[5]} {ram_din[6]} {ram_din[7]}]]
create_debug_port u_ila_uart probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe3]
set_property port_width 1 [get_debug_ports u_ila_uart/probe3]
connect_debug_port u_ila_uart/probe3 [get_nets [list rx_valid]]
create_debug_port u_ila_uart probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe4]
set_property port_width 8 [get_debug_ports u_ila_uart/probe4]
connect_debug_port u_ila_uart/probe4 [get_nets [list {rx_data[0]} {rx_data[1]} {rx_data[2]} {rx_data[3]} {rx_data[4]} {rx_data[5]} {rx_data[6]} {rx_data[7]}]]
create_debug_port u_ila_uart probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe5]
set_property port_width 1 [get_debug_ports u_ila_uart/probe5]
connect_debug_port u_ila_uart/probe5 [get_nets [list tx_start]]
create_debug_port u_ila_uart probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_uart/probe6]
set_property port_width 1 [get_debug_ports u_ila_uart/probe6]
connect_debug_port u_ila_uart/probe6 [get_nets [list tx_busy]]
set_property C_CLK_INPUT_FREQ_HZ 300000000 [get_debug_cores dbg_hub]
set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets clk100mhz_IBUF_BUFG]
