# Bootloader nạp dữ liệu vào BRAM qua UART

**Báo cáo Thực tập cơ sở 2:** [Xem báo cáo PDF](https://cdn.jsdelivr.net/gh/taipt2005/TTCS2_UART_BRAM_Bootloader@main/Bao_cao_Bootloader_BRAM_UART_DT070139.pdf)

Đề tài thiết kế bộ điều khiển Bootloader bằng VHDL trên kit Digilent Arty A7-35T. Hệ thống nhận lệnh từ máy tính qua UART, ghi dữ liệu vào BRAM và đọc lại dữ liệu để kiểm tra. Thiết kế được mô phỏng và triển khai trên Vivado 2024.2.

## Sơ đồ liên kết các khối

```mermaid
flowchart LR
    PC["Máy tính / Python Host"] <--> FTDI["USB-UART FTDI"]
    subgraph FPGA["FPGA Arty A7-35T"]
        RX["UART RX"] --> CTRL["Bootloader FSM"]
        CTRL <--> RAM["BRAM 256 x 8 bit"]
        CTRL --> TX["UART TX"]
        RX -.-> ILA["ILA Debug"]
        CTRL -.-> ILA
        TX -.-> ILA
    end
    FTDI --> RX
    TX --> FTDI
```

## Chức năng các khối

| Tệp | Chức năng |
|---|---|
| `uart_rx.vhd` | Nhận dữ liệu UART, chuyển thành byte 8 bit. |
| `uart_tx.vhd` | Phát dữ liệu và phản hồi về máy tính. |
| `bootloader_ctrl.vhd` | Giải mã lệnh WRITE, READ và điều khiển BRAM bằng FSM. |
| `bram_256x8.vhd` | Bộ nhớ đồng bộ 256 byte. |
| `top.vhd` | Kết nối các khối và LED trạng thái. |
| `tb_top.vhd` | Mô phỏng, kiểm tra ghi và đọc BRAM. |
| `bootloader_host.py` | Gửi lệnh, đọc và so sánh dữ liệu trên PC. |

## Thông số hệ thống

| Thông số | Giá trị |
|---|---|
| Kit FPGA | Digilent Arty A7-35T |
| FPGA | XC7A35TICSG324-1L |
| Công cụ | Vivado 2024.2 |
| Ngôn ngữ | VHDL |
| Clock | 100 MHz |
| UART | 115200 baud, 8N1 |
| BRAM | 256 x 8 bit |
| ILA | 4096 mẫu |

## Kết nối USB-UART tích hợp

Cắm cáp Micro-USB có truyền dữ liệu vào cổng USB/JTAG (J10) của kit Arty A7-35T. Cùng một cáp được sử dụng để nạp bitstream qua JTAG và truyền dữ liệu UART qua cổng COM. Không cần module CP2102 hoặc dây nối Pmod.

| Tín hiệu (theo FPGA) | Chân FPGA | Hướng / chức năng |
|---|---|---|
| `uart_rx` | A9 | PC → FPGA |
| `uart_tx` | D10 | FPGA → PC |
| `clk100mhz` | E3 | Clock 100 MHz |
| `reset_btn` | D9 | BTN0, reset mức cao (active high) |
| `led[0]` | H5 | Báo thành công |
| `led[1]` | J5 | Báo lỗi |

Các chân sử dụng chuẩn LVCMOS33. Giao tiếp UART được cấu hình ở tốc độ 115200 baud, 8N1.

Tham khảo: [XDC chính thức của Digilent](https://github.com/Digilent/digilent-xdc/blob/master/Arty-A7-35-Master.xdc) và [file XDC của đề tài](constraints/arty_a7_35_uart_bram.xdc).

## Giao thức UART

| Chức năng | Khung lệnh (hex) |
|---|---|
| WRITE | `AA 01 ADDR LEN DATA` |
| READ | `AA 02 ADDR LEN` |
| ACK | `CC` |
| ERROR | `EE` |

Chi tiết: [Giao thức truyền dữ liệu](docs/PROTOCOL.md).

## Kết quả thực nghiệm

Sau khi nạp bitstream xuống kit Arty A7-35T, chương trình Python giao tiếp với FPGA qua cổng COM10 để ghi 64 byte vào BRAM từ địa chỉ 0, đọc lại và so sánh dữ liệu. Kết quả 64/64 byte trùng khớp, chương trình thông báo **PASS**.

<p align="center">
  <img src="anh_minh_chung/uart_com10_pass.png" alt="Kết quả ghi và đọc 64 byte qua UART trên kit Arty A7-35T" width="850">
  <br><em>Kết quả kiểm tra ghi, đọc và so sánh dữ liệu BRAM qua COM10.</em>
</p>

Các kết quả phân tích tài nguyên, timing và ILA được trình bày trong [báo cáo PDF](https://cdn.jsdelivr.net/gh/taipt2005/TTCS2_UART_BRAM_Bootloader@main/Bao_cao_Bootloader_BRAM_UART_DT070139.pdf) và thư mục [báo cáo kỹ thuật](reports_UART_BRAM_ILA/).

## Cấu trúc thư mục

```text
TTCS2_UART_BRAM_Bootloader/
├── src/                    # Mã nguồn RTL
├── constraints/            # Ràng buộc XDC
├── sim/                    # Testbench
├── host/                   # Chương trình Python
├── docs/                   # Giao thức UART
├── anh_minh_chung/         # Ảnh mô phỏng và thực nghiệm
├── reports_UART_BRAM_ILA/  # Báo cáo kỹ thuật
├── vivado_project/         # Project Vivado, bitstream và ILA
├── create_project.tcl
├── requirements.txt
├── README.md
└── Bao_cao_Bootloader_BRAM_UART_DT070139.pdf
```

## Cách chạy nhanh

1. Tải project về máy tính và giải nén.
2. Mở `vivado_project/uart_bram_bootloader.xpr` bằng Vivado 2024.2. Nếu cần tạo lại project, dùng `create_project.tcl` trong một thư mục làm việc riêng.
3. Chọn **Run Simulation → Run Behavioral Simulation** để kiểm tra RTL.
4. Kết nối Arty A7-35T với máy tính bằng cáp Micro-USB có truyền dữ liệu.
5. Trong Hardware Manager, chọn **Open Target → Auto Connect → Program Device**. Sử dụng `top.bit` và `debug_nets.ltx` từ cùng lần Implementation trong `vivado_project/uart_bram_bootloader.runs/impl_1/`.
6. Mở terminal tại thư mục gốc project, cài thư viện và chạy phép thử:

```bash
py -m pip install -r requirements.txt
py host/bootloader_host.py --port COM10 --test
```

Thay `COM10` bằng cổng COM của kit trên máy tính đang sử dụng.

