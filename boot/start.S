.section .text.start
.global _start

#define SPI_BASE  (0x11000000)
#define SPI_CR0   (0b1000 << 2)
#define SPI_CR1   (0b1001 << 2)
#define SPI_CR2   (0b1010 << 2)
#define SPI_BR    (0b1011 << 2)
#define SPI_TXDR  (0b1101 << 2)
#define SPI_RXDR  (0b1110 << 2)
#define SPI_CSR   (0b1111 << 2)
#define SPI_SR    (0b1100 << 2)
#define SPI_IRQ   (0b0110 << 2)
#define SPI_IRQEN (0b0111 << 2)

#define SPI_CR0_TIDLE_XCNT(x)  ((x & 0b11) << 6)  // Idle Delay Count
#define SPI_CR0_TTRAIL_XCNT(x) ((x & 0b111) << 3) // Trail Delay Count
#define SPI_CR0_TLEAD_XCNT(x)  ((x & 0b111) << 0) // Lead Delay Count

#define SPI_CR1_SPE            (1<<7)             // Enable SPI
#define SPI_CR1_WKUPEN_USR     (1<<6)             // Wake-up Enable via User
#define SPI_CR1_WKUPEN_CFG     (1<<5)             // Wake-up Enable Configuration
#define SPI_CR1_TXEDGE         (1<<4)             // Data Transmitting Selection Bit

#define SPI_CR2_MSTRSPI        (1<<7)             // Master/Slave Mode
#define SPI_CR2_MCSHSPI        (1<<6)             // Master CSSPIN Hold
#define SPI_CR2_SDBRE          (1<<5)             // Slave Dummy Byte Response
#define SPI_CR2_CPOLSPI        (1<<2)             // Clock Polarity
#define SPI_CR2_CPHSPI         (1<<1)             // Clock Phase
#define SPI_CR2_LSB            (1<<0)             // FLSB First

#define SPI_BR_DIVIDER(x)      (x & 0b111111)     // SPI Clock Prescaler

#define SPI_CSR_CSN(x)         (x & 0b1111)       // SPI Chip Select

#define SPI_SR_TIP             (1<<7)             // Transmitting In Progress
#define SPI_SR_BUSY            (1<<6)             // Busy Flag
#define SPI_SR_TRDY            (1<<4)             // Transmit Ready
#define SPI_SR_RRDY            (1<<3)             // Recive Ready
#define SPI_SR_ROE             (1<<1)             // Recive Overrun Error
#define SPI_SR_MDF             (1<<0)             // Mode Fault


#define GPIO_BASE

/* Config */
#define CONFIG_SPI_CR0 (0)
#define CONFIG_SPI_CR1 (SPI_CR1_SPE)
#define CONFIG_SPI_CR2 (SPI_CR2_MSTRSPI)
#define CONFIG_SPI_BR  (SPI_BR_DIVIDER(2))        // 12 MHz sysclk / 3 = 4 MHz
#define CONFIG_SPI_CSR (SPI_CSR_CSN(0b1111))
#define CONFIG_SPI_CS_DEBUGGER (1<<0)

_start:
    /* Load SPI Config */
    li x3, SPI_BASE

    li x2, CONFIG_SPI_CR0
    sw x2, SPI_CR0(x3)

    li x2, CONFIG_SPI_CR1
    sw x2, SPI_CR1(x3)

    li x2, CONFIG_SPI_CR2
    sw x2, SPI_CR2(x3)

    li x2, CONFIG_SPI_BR
    sw x2, SPI_BR(x3)

    li x2, CONFIG_SPI_CSR
    sw x2, SPI_CSR(x3)

    /* Write Message */
    li x2, ~CONFIG_SPI_CS_DEBUGGER
    sw x2, SPI_CSR(x3)

    li x2, 0xA7
    sw x2, SPI_TXDR(x3)

    call spi_wait

    li x2, 0x67
    sw x2, SPI_TXDR(x3)

    call spi_wait

    li x2, 0xAB
    sw x2, SPI_TXDR(x3)

    call spi_wait

    li x2, ~0
    sw x2, SPI_CSR(x3)

trap:
    j trap

spi_wait:
    lw x2, SPI_SR(x3)
    andi x2, x2, SPI_SR_BUSY
    bne x2, x0, spi_wait
    ret