#!/usr/bin/env python3

import argparse


def bin_to_mem(input_path, output_path, bytes_per_line=4, pad_byte=0x00):
    with open(input_path, "rb") as f:
        data = bytearray(f.read())

    # Pad to full word size
    remainder = len(data) % bytes_per_line
    if remainder != 0:
        padding_needed = bytes_per_line - remainder
        data.extend([pad_byte] * padding_needed)

    with open(output_path, "w") as f:
        for i in range(0, len(data), bytes_per_line):
            chunk = data[i : i + bytes_per_line]

            # Convert to little-endian word string
            # Lowest-address byte becomes least-significant byte
            line = "".join(f"{b:02x}" for b in reversed(chunk))

            f.write(line + "\n")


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