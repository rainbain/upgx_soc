from spi_network import SpiNetwork
from spi_ftdi import SpiFtdi
import prog
import monitor
import sys


def create_spi(args):
    if "--net" in args:
        idx = args.index("--net")
        host = args[idx + 1]
        port = int(args[idx + 2])
        return SpiNetwork(host, port)
    else:
        return SpiFtdi()


def main():
    args = sys.argv[1:]

    if not args:
        print("Usage:")
        print("  spitool.py load file.bin [address] [--net host port]")
        print("  spitool.py jump [address] [--net host port]")
        print("  spitool.py read address size [--net host port]")
        print("  spitool.py monitor [--net host port]")
        return

    spi = create_spi(args)

    if args[0] == "load":
        filename = args[1]
        address = int(args[2], 0) if len(args) > 2 and not args[2].startswith("--") else 0
        prog.load_file(spi, filename, address)
        prog.jump(spi, address)

    elif args[0] == "jump":
        address = int(args[1], 0) if len(args) > 1 and not args[1].startswith("--") else 0
        print(f"Jumping to 0x{address:08X}")
        prog.jump(spi, address)

    elif args[0] == "read":
        address = int(args[1], 0)
        size = int(args[2], 0)
        data = prog.read(spi, address, size)
        print(data.hex())
    
    elif args[0] == "monitor":
        monitor.monitor(spi)

    else:
        print("Unknown command")


if __name__ == "__main__":
    main()
