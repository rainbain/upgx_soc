import spi_util
import struct
import time

CHUNK_SIZE = 512
RESP_OK = 0x01

def check_response(code):
    if code != RESP_OK:
        raise RuntimeError(f"Unexpected response code: 0x{code:02X}")
    
def write(spi, address, data):
    command = 2
    size = len(data)

    payload = bytearray()
    payload.append(command)
    payload += struct.pack(">H", size)
    payload += struct.pack(">I", address)
    payload += data

    response = spi_util.ice40_rxtx(spi, payload, 1)
    check_response(response[0])

def cache_flush(spi):
    payload = bytearray()
    payload.append(4)
    payload += struct.pack(">H", 0)
    payload += struct.pack(">I", 0)

    spi.tx(payload)
    time.sleep(0.1)
    response = spi_util.ice40_rx(spi, 1)
    check_response(response[0])

def read(spi, address, size):
    command = 1

    payload = bytearray()
    payload.append(command)
    payload += struct.pack(">H", size)
    payload += struct.pack(">I", address)

    response = spi_util.ice40_rxtx(spi, payload, 1 + size)
    check_response(response[-1])
    return response[:-1]

def jump(spi, address):
    command = 3

    payload = bytearray()
    payload.append(command)
    payload += struct.pack(">H", 0)
    payload += struct.pack(">I", address)

    spi.tx(payload)

def load_file(spi, filename, base_address):
    with open(filename, "rb") as f:
        data = f.read()

    total = len(data)

    print(f"Loading {filename} ({total} bytes) to 0x{base_address:08X}")

    #
    # Pass 1: write everything
    #
    offset = 0

    while offset < total:
        chunk = data[offset:offset + CHUNK_SIZE]
        addr = base_address + offset

        print(f"Write 0x{addr:08X} ({len(chunk)} bytes)")

        write(spi, addr, chunk)

        offset += len(chunk)

    #
    # Pass 2: verify everything
    #
    print("Starting verification pass...")
    cache_flush(spi)

    offset = 0

    while offset < total:
        chunk = data[offset:offset + CHUNK_SIZE]
        addr = base_address + offset

        print(f"Verify 0x{addr:08X} ({len(chunk)} bytes)")

        read_back = read(spi, addr, len(chunk))

        if read_back != chunk:
            print("Verification FAILED")
            print(f"Address:  0x{addr:08X}")
            print(f"Expected: {chunk.hex()}")
            print(f"Got:      {read_back.hex()}")
            raise RuntimeError("Memory verify failed")

        offset += len(chunk)

    print("Load complete and verified.")

