from pyftdi.spi import SpiController
import time

class SpiFtdi:
    def __init__(self, url="ftdi://ftdi:232h/1", freq=1000000):
        self.freq = freq
        self.spi = SpiController()
        self.spi.configure(url)

        self.slave = self.spi.get_port(cs=0, freq=freq, mode=0)
    
    def tx(self, data: bytes):
        if len(data) == 0:
            return
        
        self.slave.write(data)
    
    def rx(self, size: int) -> bytes:
        if size <= 0:
            return b""
        
        dummy = bytes([0x00] * size)
        return self.slave.exchange(dummy, duplex=True)

    def txrx(self, data: bytes, rx_size: int) -> bytes:
        if len(data) == 0 and rx_size <= 0:
            return b""
        
        resp = self.slave.exchange(data, readlen=len(data)+rx_size,duplex=True)
        return resp[len(data):]