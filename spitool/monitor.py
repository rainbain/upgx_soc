import spi_util
import time

def monitor(spi):
    print("Monitoring SPI. Hit Ctrl-C to exit.")
    try:
        while True:
            # Get a packet
            packet_size = spi_util.ice40_rx(spi, 1)

            time.sleep(0.01)

            # 0xFF == NACK
            if packet_size == 0xFF:
                continue

            packet = spi_util.ice40_rx(spi, packet_size[0])
            
            # Read back packet
            line = packet.decode('ascii', errors='ignore')
            print(line, end="")
    except KeyboardInterrupt:
        pass