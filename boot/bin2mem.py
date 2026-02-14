#!/usr/bin/env python3
import sys
import argparse
from pathlib import Path

def bin_to_mem(infile, outfile, pad=0x00):
    with open(infile, "rb") as f:
        data = f.read()

    # Pad to multiple of 4 bytes
    if len(data) % 4 != 0:
        pad_len = 4 - (len(data) % 4)
        data += bytes([pad]) * pad_len

    with open(outfile, "w") as f:
        for i in range(0, len(data), 4):
            word_bytes = data[i:i+4]
            # little endian: byte0 is LSB
            word = int.from_bytes(word_bytes, byteorder="little")
            f.write(f"{word:08x}\n")

def main():
    parser = argparse.ArgumentParser(description="Convert binary to Verilog .mem (32-bit little-endian words)")
    parser.add_argument("input", help="Input binary file")
    parser.add_argument("output", help="Output .mem file")
    parser.add_argument("--pad", type=lambda x: int(x, 0), default=0x00,
                        help="Padding byte value (default: 0x00)")
    args = parser.parse_args()

    bin_to_mem(args.input, args.output, args.pad)

if __name__ == "__main__":
    main()
