def ice40_rxtx(spi, data: bytearray, rx_size: int):
    # ICE40 inserts a dummy byte at start of read
    return spi.txrx(data, rx_size + 1)[1:]

def ice40_rx(spi, rx_size: int):
    # ICE40 inserts a dummy byte at start of read
    return spi.rx(rx_size + 1)[1:]