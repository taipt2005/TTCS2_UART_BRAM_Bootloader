# Protocol quick reference

UART: 115200, 8N1.

| Operation | PC -> FPGA | FPGA -> PC |
|---|---|---|
| WRITE | AA 01 ADDR LEN DATA... | CC |
| READ | AA 02 ADDR LEN | CC DATA... |
| Invalid | malformed command or invalid range | EE |

ADDR is one byte (0..255). LEN is one byte (1..255). The transfer must satisfy ADDR + LEN <= 256.
The host utility splits a 256-byte file into two legal WRITE/READ operations (255 bytes + 1 byte).
