.section .text.start
.global _start

#define SPI_BASE  (0x800C0000)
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


#define GPIO_BASE (0x80080000)
#define GPIO_OUT  (0)
#define GPIO_IN   (4)
#define GPIO_DIR  (8)

#define MEM_BASE   (0x80040000)
#define MEM_CACHE  (0)
#define MEM_HYPER  (4)

/* Config */
#define CONFIG_SPI_CR0 (0)
#define CONFIG_SPI_CR1 (SPI_CR1_SPE)
#define CONFIG_SPI_CR2 (0)
#define CONFIG_SPI_BR  (0)
#define CONFIG_SPI_CSR (0)

#define CONFIG_GPIO_USR (1<<0)
#define CONFIG_GPIO_LED (1<<1)


#define CMD_READ  1
#define CMD_WRITE 2
#define CMD_JMP   3

#define RESP_OK       0x01
#define RESP_BAD_CODE 0xAA

#define MEM_CONFIG \
    (1<<15)       /* Deep sleep disabled */ | \
    (0b000 << 12) /* Drive Strength = 34 ohm */ | \
    (0b1111 << 8) /* Reserved (1) */ | \
    (0b1110 << 4) /* Initial Latency = 3 clock cycles */ | \
    (0b1    << 3) /* Fixed 2x latency */ | \
    (0b1    << 2) /* Normal Burst Mode */ | \
    (0b11   << 0) /* 32 byte burst */

_start:
    /*
     * Configure HyperRAM
    */

    // Zero latency command mode
    li x3, MEM_BASE
    li x1, 7 | (1<<7) // 6 C/A + 2 bytes. AS=True
    sw x1, MEM_HYPER(x3)

    // Fill cache line with config
    li x4, (1<<11);
    li x1, MEM_CONFIG
    
    sw x1, 0(x4)
    sw x1, 4(x4)
    sw x1, 8(x4)
    sw x1, 12(x4)
    sw x1, 16(x4)
    sw x1, 20(x4)
    sw x1, 24(x4)
    sw x1, 28(x4)

    // Flush it, write command
    li x1, (1 << 31) | (1 << 11)
    sw x1, MEM_CACHE(x3)

    // Use new cache settings
    li x1, 4 + (3 * 2 * 2) // 6 CA Bytes + 3 2x latency
    sw x1, MEM_HYPER(x3)

    /* LED ON */
    li x3, GPIO_BASE
    li x1, 0b0001
    sw x1, GPIO_OUT(x3)
    sw x1, GPIO_DIR(x3)

    /*
     * Load SPI Config
    */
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

main_loop:
    # Command into x5
    call spi_read
    mv  x5, x2

    # Sync command
    beq x2, x0, main_loop

    # Size 16 bit into x6, big endian
    call spi_read
    slli x6, x2, 8
    call spi_read
    or x6, x6, x2

    # Address 32 bit into x7, big engian
    call spi_read
    slli x7, x2, 24
    call spi_read
    slli x2, x2, 16
    or x7, x7, x2
    call spi_read
    slli x2, x2, 8
    or x7, x7, x2
    call spi_read
    or x7, x7, x2

    li x2, CMD_WRITE
    beq x5, x2, command_write

    li x2, CMD_READ
    beq x5, x2, command_read

    li x2, CMD_JMP
    beq x5, x2, command_jump
    
    li x2, RESP_BAD_CODE
    j send_response

command_write:
    add x8, x6, x7 # End address
command_write_loop:
    call spi_read
    sb x2, 0(x7)
    addi x7, x7, 1
    bne x7, x8, command_write_loop
    
    # Response
    j send_response_ok

command_jump:
    jr x7

command_read:
    add x8, x6, x7 # End address
command_read_loop:
    lbu x2, 0(x7)
    call spi_send
    addi x7, x7, 1
    bne x7, x8, command_read_loop

send_response_ok:
    li x2, RESP_OK
send_response:
    call spi_send
    j main_loop

    # Control flow from the Advanced iCE40 I2C and SPI Hardened IP User Guide.
spi_read:
    mv x2, x0
spi_send:
    # Wait for TRDY
    lw x4, SPI_SR(x3)
    andi x4, x4, SPI_SR_TRDY
    beq x4, x0, spi_send
    # Write TX
    sw x2, SPI_TXDR(x3)
    # Wait for RRDY
spi_transfer_wait_rx:
    lw x4, SPI_SR(x3)
    andi x4, x4, SPI_SR_RRDY
    beq x4, x0, spi_transfer_wait_rx

    # Read RXDR
    lw x2, SPI_RXDR(x3)

    # Wait for not TIP
spi_transfer_wait_tip:
    lw x4, SPI_SR(x3)
    andi x4, x4, SPI_SR_TIP
    bne x4, x0, spi_transfer_wait_tip
    ret