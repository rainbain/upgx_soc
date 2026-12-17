from spi_network import SpiNetwork
from spi_ftdi import SpiFtdi
import prog
import monitor
import view_image
import sys


def create_spi(args):
    if "--net" in args:
        idx = args.index("--net")
        address = args[idx + 1]
        return SpiNetwork(address)
    else:
        return SpiFtdi()


def main():
    args = sys.argv[1:]

    if not args:
        print("Usage:")
        print("  spitool.py load file.bin [address] [--net address]")
        print("  spitool.py jump [address] [--net host address]")
        print("  spitool.py read address size [--net host address]")
        print("  spitool.py monitor [--net host address]")
        print("  spitool.py write_image file.png address width height [--net host address]")
        return

    spi = create_spi(args)

    #prog.write(spi, 0x80000208, bytearray([0x88]))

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
        print(data)
    
    elif args[0] == "monitor":
        monitor.monitor(spi)

    elif args[0] == "write_image":
        filename = args[1]
        address  = int(args[2], 0)
        width    = int(args[3], 0)
        height   = int(args[4], 0)
        view_image.write_image(spi, filename, address, width, height)

    elif args[0] == "view_image":
        address = int(args[1], 0)
        width   = int(args[2], 0)
        height  = int(args[3], 0)
        view_image.view_image(spi, address, width, height)

    else:
        print("Unknown command")


if __name__ == "__main__":
    main()