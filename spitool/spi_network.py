import zmq
import struct

class SpiNetwork:

    def __init__(self, url="tcp://localhost:5555"):
        ctx = zmq.Context()
        self.sock = ctx.socket(zmq.REQ)
        self.sock.connect(url)

    def tx(self, data: bytes):
        if len(data) == 0:
            return

        self.sock.send_multipart([
            data,
            struct.pack("<I", 0)
        ])

        self.sock.recv()

    def rx(self, size: int) -> bytes:
        if size <= 0:
            return b""

        self.sock.send_multipart([
            b"",
            struct.pack("<I", size)
        ])

        return self.sock.recv()

    def txrx(self, data: bytes, rx_size: int) -> bytes:
        if len(data) == 0 and rx_size <= 0:
            return b""

        self.sock.send_multipart([
            data,
            struct.pack("<I", rx_size)
        ])

        return self.sock.recv()