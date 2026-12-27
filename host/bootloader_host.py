#!/usr/bin/env python3
"""
PC host utility for the VHDL UART-to-BRAM bootloader.
Protocol:
  WRITE request: AA 01 ADDR LEN DATA[LEN]
  READ request : AA 02 ADDR LEN
  Response     : CC for success; EE for error
  READ response: CC followed by LEN data bytes
LEN is 1..255. Address range must remain within 0..255.
"""
import argparse
from pathlib import Path
import sys
import serial


START = 0xAA
CMD_WRITE = 0x01
CMD_READ = 0x02
ACK = 0xCC
ERROR = 0xEE
MEMORY_SIZE = 256


def read_exact(ser: serial.Serial, count: int) -> bytes:
    data = ser.read(count)
    if len(data) != count:
        raise TimeoutError(
            f"Timeout: expected {count} byte(s), received {len(data)}. "
            "Check FTDI COM port, USB cable, bitstream, reset and baud rate."
        )
    return data


def check_range(address: int, length: int) -> None:
    if not (0 <= address <= 255):
        raise ValueError("Address must be in range 0..255.")
    if not (1 <= length <= 255):
        raise ValueError("Length must be in range 1..255.")
    if address + length > MEMORY_SIZE:
        raise ValueError("Address + length exceeds the 256-byte BRAM.")


def write_block(ser: serial.Serial, address: int, payload: bytes) -> None:
    check_range(address, len(payload))
    ser.reset_input_buffer()
    frame = bytes([START, CMD_WRITE, address, len(payload)]) + payload
    ser.write(frame)
    ser.flush()
    response = read_exact(ser, 1)[0]
    if response != ACK:
        raise RuntimeError(f"WRITE failed: FPGA response 0x{response:02X} (expected 0xCC).")


def read_block(ser: serial.Serial, address: int, length: int) -> bytes:
    check_range(address, length)
    ser.reset_input_buffer()
    ser.write(bytes([START, CMD_READ, address, length]))
    ser.flush()
    response = read_exact(ser, 1)[0]
    if response != ACK:
        raise RuntimeError(f"READ failed: FPGA response 0x{response:02X} (expected 0xCC).")
    return read_exact(ser, length)


def check_transfer_range(address: int, length: int) -> None:
    if not (0 <= address < MEMORY_SIZE and 1 <= length <= MEMORY_SIZE
            and address + length <= MEMORY_SIZE):
        raise ValueError("Transfer must fit within the 256-byte BRAM.")


def write_all(ser: serial.Serial, address: int, payload: bytes) -> None:
    check_transfer_range(address, len(payload))
    offset = 0
    while offset < len(payload):
        chunk = payload[offset:offset + 255]
        write_block(ser, address + offset, chunk)
        offset += len(chunk)


def read_all(ser: serial.Serial, address: int, length: int) -> bytes:
    check_transfer_range(address, length)
    result = bytearray()
    offset = 0
    while offset < length:
        chunk_len = min(255, length - offset)
        result.extend(read_block(ser, address + offset, chunk_len))
        offset += chunk_len
    return bytes(result)


def run_test(ser: serial.Serial) -> None:
    payload = bytes((i * 7 + 3) & 0xFF for i in range(64))
    print(f"[1/3] Ghi {len(payload)} byte vào BRAM tại địa chỉ 0...")
    write_all(ser, 0, payload)
    print("[2/3] Đọc lại dữ liệu...")
    returned = read_all(ser, 0, len(payload))
    print("[3/3] So sánh dữ liệu...")
    if returned == payload:
        print("PASS: dữ liệu đọc lại trùng khớp hoàn toàn.")
    else:
        for i, (a, b) in enumerate(zip(payload, returned)):
            if a != b:
                print(f"FAIL tại địa chỉ {i}: gửi=0x{a:02X}, nhận=0x{b:02X}")
                break
        raise SystemExit(2)


def main() -> int:
    parser = argparse.ArgumentParser(description="UART BRAM Bootloader host utility")
    parser.add_argument("--port", required=True, help="Windows COM port, e.g. COM5")
    parser.add_argument("--baud", type=int, default=115200)
    parser.add_argument("--timeout", type=float, default=3.0)
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--test", action="store_true", help="Write/read/compare a 64-byte test pattern")
    group.add_argument("--write", type=Path, help="Upload a binary file (maximum 256 bytes)")
    group.add_argument("--read", action="store_true", help="Read BRAM and save to --out")
    parser.add_argument("--addr", type=int, default=0)
    parser.add_argument("--length", type=int, default=64, help="Length for --read")
    parser.add_argument("--out", type=Path, default=Path("bram_readback.bin"))
    args = parser.parse_args()

    try:
        with serial.Serial(args.port, args.baud, timeout=args.timeout, write_timeout=args.timeout) as ser:
            # Give the USB-UART driver/FPGA link a short settling time.
            ser.reset_input_buffer()
            ser.reset_output_buffer()

            if args.test:
                run_test(ser)
            elif args.write is not None:
                payload = args.write.read_bytes()
                if len(payload) == 0 or len(payload) > MEMORY_SIZE:
                    raise ValueError("Input file must contain 1..256 bytes.")
                write_all(ser, args.addr, payload)
                check = read_all(ser, args.addr, len(payload))
                if check != payload:
                    raise RuntimeError("Upload completed but read-back comparison FAILED.")
                print(f"PASS: uploaded and verified {len(payload)} byte(s).")
            elif args.read:
                check_transfer_range(args.addr, args.length)
                payload = read_all(ser, args.addr, args.length)
                args.out.write_bytes(payload)
                print(f"Saved {len(payload)} byte(s) to {args.out.resolve()}")

        return 0
    except (serial.SerialException, TimeoutError, RuntimeError, ValueError, OSError) as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
