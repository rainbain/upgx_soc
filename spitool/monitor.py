import spi_util
import time

def monitor(spi):
    print("Monitoring SPI. Hit Ctrl-C to exit.")
    try:
        while True:
            # Get a packet
            packet_size = spi_util.ice40_rxtx(spi, bytearray([0x01, 0x00]), 1)[0]

            # 0xFF == NACK
            if packet_size == 0xFF:
                #time.sleep(0.01)
                continue
            
            packet = spi.rx(packet_size)
            
            # Read back packet
            line = packet.decode('ascii', errors='ignore')
            print(line, end="")
    except KeyboardInterrupt:
        pass