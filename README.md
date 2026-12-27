# UART Bootloader nạp dữ liệu vào BRAM — Arty A7-35T — VHDL

## 1. Cấu hình

- Board: Digilent Arty A7-35T (XC7A35TICSG324-1L)
- Clock: 100 MHz, chân E3
- Tool: Vivado 2024.2 (script cũng hướng tới 2022.2)
- HDL: VHDL
- USB-UART FTDI tích hợp, LVCMOS33
- Baud: 115200, 8 data bits, no parity, 1 stop bit (8N1)
- BRAM: 256 x 8 bit (256 byte)

## 2. Kết nối USB-UART tích hợp

Chỉ cắm cáp Micro-USB có truyền dữ liệu vào cổng USB/JTAG (J10) của Arty A7-35T. Cùng cáp này dùng để nạp bitstream bằng JTAG và truyền UART qua cổng COM. Không cần CP2102 hay dây Pmod.

| Tín hiệu (theo FPGA) | Chân FPGA | Hướng |
|---|---|---|
| uart_rx | A9 | PC -> FPGA |
| uart_tx | D10 | FPGA -> PC |
| clk100mhz | E3 | Clock 100 MHz |
| reset_btn | D9 | BTN0, active high |
| led[0] | H5 | Thành công |
| led[1] | J5 | Lỗi |

Tham khảo XDC chính thức: https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-35-Master.xdc

## 3. Tạo project Vivado (2024.2 hoặc 2022.2)

1. Giải nén ZIP vào một thư mục không có dấu tiếng Việt, ví dụ `D:\FPGA\UART_BRAM_Bootloader`.
2. Mở Vivado 2024.2 hoặc 2022.2 (cần cài hỗ trợ Artix-7).
3. Chọn **Tools -> Run Tcl Script...**
4. Chọn file `create_project.tcl` trong thư mục vừa giải nén.
5. Script tạo project tại `vivado_project\uart_bram_bootloader.xpr`.
6. Nếu project chưa tự mở, chọn **File -> Project -> Open** và mở file `.xpr` vừa tạo.
7. Trong Sources, kiểm tra top module là `top`.
8. Chọn **Run Synthesis**. Sau đó có thể chạy **Run Implementation** và **Generate Bitstream**.

Nếu project đã tồn tại, mở file `.xpr` thay vì chạy lại Tcl. Muốn tạo lại từ đầu, đổi tên thư mục `vivado_project` trước. ZIP chứa mã nguồn và Tcl, không chứa sẵn .xpr hoặc .bit.

## 4. Mô phỏng

1. Mở project đã tạo.
2. Ở Flow Navigator chọn **Simulation -> Run Simulation -> Run Behavioral Simulation**.
3. Simulation top là `tb_top`.
4. Testbench thực hiện:
   - Gửi lệnh WRITE `AA 01 00 03 41 42 43`.
   - Nhận ACK `CC`.
   - Gửi lệnh READ `AA 02 00 03`.
   - Nhận ACK `CC`, sau đó nhận `41 42 43`.
5. Testbench còn kiểm tra ghi/đọc tại địa chỉ 255, lỗi vượt vùng nhớ và LEN=0. Runtime 20 ms; nếu cần nhập `run 20 ms` trong Tcl Console sau khi restart mô phỏng. Không cần board hay cổng COM để mô phỏng.
6. Transcript dự kiến có dòng `PASS: UART WRITE/READ BRAM test completed.`

## 5. Nạp xuống board

1. Cắm Arty A7 qua USB/JTAG.
2. Không nối CP2102; dùng FTDI tích hợp qua cáp USB/JTAG.
3. Nhấn BTN0 khi cần reset thiết kế.
4. Trong Vivado chọn **Open Hardware Manager -> Open Target -> Auto Connect**.
5. Chọn **Program Device**, chọn file `.bit` được tạo trong thư mục `vivado_project/uart_bram_bootloader.runs/impl_1/`.
6. Kiểm tra Windows Device Manager để tìm COM port USB Serial Port của FTDI.

## 6. Cài Python host

Mở Command Prompt tại thư mục project:

```bash
py -m pip install -r requirements.txt
```

Kiểm tra COM port trong Device Manager. Ví dụ nếu FTDI là COM5:

```bash
py host/bootloader_host.py --port COM5 --test
```

Kết quả mong đợi:

```text
[1/3] Ghi 64 byte vào BRAM tại địa chỉ 0...
[2/3] Đọc lại dữ liệu...
[3/3] So sánh dữ liệu...
PASS: dữ liệu đọc lại trùng khớp hoàn toàn.
```

## 7. Giao thức UART

UART: 115200 baud, 8N1.

### WRITE

PC gửi:

`AA 01 ADDR LEN DATA[LEN]`

- `AA`: byte bắt đầu khung
- `01`: lệnh WRITE
- `ADDR`: địa chỉ bắt đầu, 0..255
- `LEN`: số byte, 1..255
- `DATA`: các byte cần ghi

FPGA trả `CC` khi hoàn tất.

### READ

PC gửi:

`AA 02 ADDR LEN`

FPGA trả:

`CC DATA[LEN]`

Nếu lệnh hoặc vùng địa chỉ không hợp lệ, FPGA trả `EE`.

Giới hạn: `ADDR + LEN <= 256`. Một lệnh không được có LEN=0. Không thể ghi vượt ra ngoài 256 byte BRAM.

Phiên bản này chưa có checksum/CRC trong gói lệnh; script PC xác minh dữ liệu bằng cách đọc lại và so sánh từng byte.

## 8. LED trạng thái

- LED0 (H5): sáng sau khi một lệnh WRITE hoặc READ hoàn tất thành công.
- LED1 (J5): sáng nếu lệnh không hợp lệ hoặc vùng địa chỉ vượt giới hạn.
- Reset BTN0 (D9): reset đồng bộ active-high.

## 9. Lưu ý kỹ thuật

- BRAM là bộ nhớ khả biến: dữ liệu bị mất khi FPGA mất nguồn hoặc được cấu hình lại.
- UART RX/TX dùng bộ chia thời gian nội bộ từ clock 100 MHz; số chu kỳ mỗi bit là `100000000 / 115200 = 868` (xấp xỉ).
- BRAM dùng đọc đồng bộ; controller có các trạng thái chờ độ trễ đọc trước khi truyền dữ liệu.
- Thiết kế này là bootloader nạp dữ liệu vào BRAM, không phải bootloader nạp bitstream/firmware cho FPGA.
- Trước khi nạp bitstream, xác nhận board đúng là Arty A7-35T và đúng revision/pinout. Không dùng XDC này cho Basys 3, Cmod A7 hoặc board khác.

## 10. Nội dung ZIP

- `src/`: các module VHDL.
- `constraints/`: file XDC cho Arty A7-35T.
- `sim/`: testbench UART WRITE/READ.
- `host/`: chương trình Python giao tiếp FTDI tích hợp.
- `create_project.tcl`: tạo project Vivado 2024.2 hoặc 2022.2.

## 11. Thay đổi so với ZIP gốc

- Chuyển RX/TX G13/B11 sang A9/D10, giữ nguyên logic RTL.
- Sửa Tcl bỏ lệnh save_project không cần thiết, tránh ghi đè project cũ.
- Bổ sung testbench kiểm tra biên và watchdog 10 ms.
- Python kiểm tra toàn bộ vùng truyền trước khi ghi, cho phép đọc 256 byte bằng hai khung.
- Không có MicroBlaze/Vitis. Chưa chạy Vivado/XSim hoặc board thật trong môi trường chỉnh sửa; các dòng PASS trên là kết quả mong đợi.
