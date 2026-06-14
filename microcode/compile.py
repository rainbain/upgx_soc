import frontend

def bin_to_mem(data, output_path, bytes_per_line=2, pad_byte=0x00):
    # Pad to full word size
    remainder = len(data) % bytes_per_line
    if remainder != 0:
        padding_needed = bytes_per_line - remainder
        data.extend([pad_byte] * padding_needed)

    with open(output_path, "w") as f:
        for i in range(0, len(data), bytes_per_line):
            chunk = data[i : i + bytes_per_line]

            # Keep bytes in original order
            line = "".join(f"{b:02x}" for b in chunk)

            f.write(line + "\n")

def main():
    bin_to_mem(frontend.build_microcode(), "build/frontend.mem")
    bin_to_mem(frontend.build_memory(),    "build/frontend_memory.mem", 4)

if __name__ == "__main__":
    main()