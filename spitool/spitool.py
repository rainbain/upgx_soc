from spi_network import SpiNetwork
from spi_ftdi import SpiFtdi
import os
import struct


def check_response(code):
    print(f"Response code: 0x{code:02X}")
    if code != 0x01:
        raise RuntimeError(f"Unexpected response code: 0x{code:02X}")

def ice40_rxtx(spi, data: bytearray, rx_size: int):
    # The ICE40's have a weird SPI interface
    # On a SPI read, there is a gurnanteed dummy byte on the first read byte in a transaction
    return spi.txrx(data, rx_size + 1)[1:]


def write(spi, address, data):
    command = 2
    size = len(data)

    payload = bytearray()
    payload.append(command)
    payload += struct.pack(">H", size)
    payload += struct.pack(">I", address)
    payload += data

    response = ice40_rxtx(spi, payload, 1)
    check_response(response[0])


def read(spi, address, size):
    command = 1

    payload = bytearray()
    payload.append(command)
    payload += struct.pack(">H", size)
    payload += struct.pack(">I", address)

    response = ice40_rxtx(spi, payload, 1 + size)
    check_response(response[-1])
    return response[:-1]


def jump(spi, address, size=0):
    command = 3

    payload = bytearray()
    payload.append(command)
    payload += struct.pack(">H", size)
    payload += struct.pack(">I", address)

    response = ice40_rxtx(spi, payload, 1)
    check_response(response[0])


def main():
    #spi = SpiNetwork("127.0.0.1", 9000)
    spi = SpiFtdi()

    address = 0
    data = os.urandom(4)

    print(f"Writing data: {data.hex()}")
    write(spi, address, data)

    #print(f"Writing data: {data.hex()}")
    #write(spi, address, data)

    read_back = read(spi, address, len(data))
    print(f"Read back: {read_back.hex()}")


if __name__ == "__main__":
    main()
