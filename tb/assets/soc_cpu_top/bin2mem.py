#!/usr/bin/env python3
import argparse

def bin_to_mem(infile, outfile, bytes_per_line=4, pad=0x00):
    with open(infile, "rb") as f:
        data = f.read()

    # Pad to multiple of bytes_per_line
    if len(data) % bytes_per_line != 0:
        pad_len = bytes_per_line - (len(data) % bytes_per_line)
        data += bytes([pad]) * pad_len

    hex_width = bytes_per_line * 2

    with open(outfile, "w") as f:
        for i in range(0, len(data), 4):
            word_bytes = data[i:i+4]

            # interpret as little-endian 32-bit word
            word = int.from_bytes(word_bytes, byteorder="little")

            hi = (word >> 16) & 0xffff
            lo = word & 0xffff

            # write in order expected by 16-bit memory
            f.write(f"{hi:04x}\n")
            f.write(f"{lo:04x}\n")


def main():
    parser = argparse.ArgumentParser(
        description="Convert binary to Verilog .mem (little-endian words)"
    )
    parser.add_argument("input", help="Input binary file")
    parser.add_argument("output", help="Output .mem file")
    parser.add_argument(
        "--bytes",
        type=int,
        default=4,
        help="Number of bytes per output line (default: 4)",
    )
    parser.add_argument(
        "--pad",
        type=lambda x: int(x, 0),
        default=0x00,
        help="Padding byte value (default: 0x00)",
    )

    args = parser.parse_args()

    bin_to_mem(args.input, args.output, args.bytes, args.pad)


if __name__ == "__main__":
    main()