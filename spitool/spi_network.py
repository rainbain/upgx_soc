import socket
import struct
import time

class SpiNetwork:
    HEADER_FMT = "!HH"
    HEADER_SIZE = struct.calcsize(HEADER_FMT)

    def _connect(self, retry_count = 10):
        print(f"Connecting to {self.host} {self.port}")
        for i in range(1, retry_count+1):
            try:
                self.sock = socket.create_connection((self.host, self.port), timeout=2)
                self.sock.settimeout(None) # Blocking
                print("Connected.")
                return
            except:
                print(f"Connection Failed. Retrying [{i}/{retry_count}]")
                time.sleep(1)
        
        raise RuntimeError(f"Failed to connect to {self.host} {self.port}")
    
    def _send_all(self, data: bytes):
        view = memoryview(data)
        total_sent = 0
        while total_sent < len(data):
            sent = self.sock.send(view[total_sent:])
            if sent == 0:
                raise RuntimeError("Socket connection broken during send")
            
            total_sent += sent
    
    def _recv_all(self, size: int) -> bytes:
        buf = bytearray(size)
        view = memoryview(buf)
        total_recv = 0
        while total_recv < size:
            n = self.sock.recv_into(view[total_recv:], size - total_recv)
            if n == 0:
                raise RuntimeError("Socket connection broken during recv")
            total_recv += n
        
        return bytes(buf)
    
    def _send_header(self, tx_size: int, rx_size: int):
        header = struct.pack(self.HEADER_FMT, tx_size, rx_size)
        self._send_all(header)

    def __init__(self, host, port):
        self.host = host
        self.port = port

        self._connect()
    
    def tx(self, data: bytes):
        if len(data) == 0:
            return

        self._send_header(len(data), 0)
        self._send_all(data)
    
    def rx(self, size: int) -> bytes:
        if size <= 0:
            return b""
        
        self._send_header(0, size)
        return self._recv_all(size)

    def txrx(self, data: bytes, rx_size: int):
        rx_size = max(0, rx_size)

        if len(data) == 0 and rx_size == 0:
            return b""
        
        self._send_header(len(data), rx_size)
        self._send_all(data)

        return self._recv_all(rx_size)
    
        