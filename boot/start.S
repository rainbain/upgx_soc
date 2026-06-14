.section .text.start
.global _start

// ============================================================================
// SoC Peripheral Address Map
// Base: 0x80000000
// The 16-bit perf_address is split as [15:8] = block, [7:0] = register offset
// ============================================================================

// ----------------------------------------------------------------------------
// System ROM  —  0x80000000 - 0x800001FC  (block 0x00)
// ----------------------------------------------------------------------------
#define ROM_BASE  (0x80000000)

// ----------------------------------------------------------------------------
// CPU MMIO  —  0x80000200 - 0x800003FE  (block 0x01)
//
// perf_address[7:0] selects the register (word addressed, lower 2 bits dropped)
// ----------------------------------------------------------------------------
#define MMIO_BASE (0x80000200)

// ICache Maintenance
#define MMIO_ICACHE_INV   (0x00)  // Write: [14:5] = index. Invalidate line.
#define MMIO_ICACHE_FLUSH (0x02)  // Write: [14:5] = index. Flush line.

// DCache Maintenance
#define MMIO_DCACHE_INV   (0x04)  // Write: [14:5] = index. Invalidate line.
#define MMIO_DCACHE_FLUSH (0x06)  // Write: [14:5] = index. Flush line.

// HyperRAM Config  —  read/write
#define MMIO_MEM_HYPER    (0x08)
#define MMIO_MEM_LATENCY(x)  ((x) & 0x7F)     // [6:0]: DDR clock edges until data.
                                               //        SDR cycles = value / 2.
#define MMIO_MEM_AS          (1 << 7)          // [7]: HyperRAM address space select.

// ----------------------------------------------------------------------------
// GPIO  —  0x80000400 - 0x800005FE  (block 0x02)
//
// perf_address[7:0] selects the register (word addressed, lower 2 bits dropped)
// ----------------------------------------------------------------------------
#define GPIO_BASE (0x80000400)

#define GPIO_DIR  (0x00)  // Read/write: [3:0] = gpio_oe. 0 = input, 1 = output.
#define GPIO_IN   (0x02)  // Read only:  [3:0] = gpio_in. Sampled pin state.
#define GPIO_OUT  (0x04)  // Read/write: [3:0] = gpio_out. Driven pin state.

// ----------------------------------------------------------------------------
// SPI  —  0x80000600 - 0x800007FE  (block 0x03)
//
// Register addresses are the iCE40 SPI hard-block register indices shifted
// left by 1 to form a byte offset (word addressed).
// ----------------------------------------------------------------------------
#define SPI_BASE  (0x80000600)

#define SPI_CR0   (0b1000 << 1)   // Control Register 0         — read/write
#define SPI_CR1   (0b1001 << 1)   // Control Register 1         — read/write
#define SPI_CR2   (0b1010 << 1)   // Control Register 2         — read/write
#define SPI_BR    (0b1011 << 1)   // Baud Rate                  — read/write
#define SPI_SR    (0b1100 << 1)   // Status Register            — read only
#define SPI_TXDR  (0b1101 << 1)   // Transmit Data Register     — write only
#define SPI_RXDR  (0b1110 << 1)   // Receive Data Register      — read only
#define SPI_CSR   (0b1111 << 1)   // Chip Select Register       — read/write
#define SPI_IRQ   (0b0110 << 1)   // Interrupt Flags            — read/write
#define SPI_IRQEN (0b0111 << 1)   // Interrupt Enable           — read/write

// SPI_CR0 — Chip Select Delay Counts
#define SPI_CR0_TIDLE_XCNT(x)  (((x) & 0b11)  << 6)  // [7:6]: Inter-transfer idle delay
#define SPI_CR0_TTRAIL_XCNT(x) (((x) & 0b111) << 3)  // [5:3]: CS trailing (de-assert) delay
#define SPI_CR0_TLEAD_XCNT(x)  (((x) & 0b111) << 0)  // [2:0]: CS leading (assert) delay

// SPI_CR1 — Core Control
#define SPI_CR1_SPE        (1 << 7)  // Enable SPI peripheral
#define SPI_CR1_WKUPEN_USR (1 << 6)  // Wake-up enable via user
#define SPI_CR1_WKUPEN_CFG (1 << 5)  // Wake-up enable via configuration
#define SPI_CR1_TXEDGE     (1 << 4)  // TX data edge select

// SPI_CR2 — Mode Control
#define SPI_CR2_MSTRSPI    (1 << 7)  // 1 = master, 0 = slave
#define SPI_CR2_MCSHSPI    (1 << 6)  // Master CS hold between transfers
#define SPI_CR2_SDBRE      (1 << 5)  // Slave dummy byte response enable
#define SPI_CR2_CPOLSPI    (1 << 2)  // Clock polarity (CPOL)
#define SPI_CR2_CPHSPI     (1 << 1)  // Clock phase (CPHA)
#define SPI_CR2_LSB        (1 << 0)  // 1 = LSB first, 0 = MSB first

// SPI_BR — Baud Rate
#define SPI_BR_DIVIDER(x)  ((x) & 0b111111)  // [5:0]: Clock prescaler divider

// SPI_CSR — Chip Select
#define SPI_CSR_CSN(x)     ((x) & 0b1111)    // [3:0]: Active-low chip select lines

// SPI_SR — Status Register (read only)
#define SPI_SR_TIP   (1 << 7)  // Transfer in progress
#define SPI_SR_BUSY  (1 << 6)  // Peripheral busy
#define SPI_SR_TRDY  (1 << 4)  // Transmit ready (TXDR accepts new data)
#define SPI_SR_RRDY  (1 << 3)  // Receive ready  (RXDR has valid data)
#define SPI_SR_ROE   (1 << 1)  // Receive overrun error
#define SPI_SR_MDF   (1 << 0)  // Mode fault


#define MEM_CONFIG \
    (1<<15)       /* Deep sleep disabled */ | \
    (0b000 << 12) /* Drive Strength = 34 ohm */ | \
    (0b1111 << 8) /* Reserved (1) */ | \
    (0b1110 << 4) /* Initial Latency = 3 clock cycles */ | \
    (0b1    << 3) /* Fixed 2x latency */ | \
    (0b1    << 2) /* Normal Burst Mode */ | \
    (0b11   << 0) /* 32 byte burst */

/* SPI Config */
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
#define CMD_FLUSH 4

#define RESP_OK       0x01
#define RESP_BAD_CODE 0xAA

_start:
    //
    // HyperRAM Configuration

    // Zero latency command mode
    li t1, MMIO_BASE
    li ra, MMIO_MEM_LATENCY(7) | MMIO_MEM_AS // 6 C/A + 2 bytes. AS=True
    sh ra, MMIO_MEM_HYPER(t1)

    // Fill cache line with config
    li t2, (1<<11)
    li ra, MEM_CONFIG
    sw ra, 0(t2)
    sw ra, 4(t2)
    sw ra, 8(t2)
    sw ra, 12(t2)
    sw ra, 16(t2)
    sw ra, 20(t2)
    sw ra, 24(t2)
    sw ra, 28(t2)

    // Flush it, write command
    li ra, (1 << 11)
    sh ra, MMIO_DCACHE_FLUSH(t1)

    // Give it time to settle
    li ra, 32
settle_loop:
    addi ra, ra, -1
    bne ra, zero, settle_loop

    // Use new cache settings
    li ra, MMIO_MEM_LATENCY(4 + (3 * 2 * 2)) // 6 CA Bytes + 3 2x latency
    sh ra, MMIO_MEM_HYPER(t1)


    /* LED ON */
    li t1, GPIO_BASE
    li ra, 0b0010
    sw ra, GPIO_OUT(t1)
    sw ra, GPIO_DIR(t1)

    /*
     * Load SPI Config
    */
    li t1, SPI_BASE

    li t0, CONFIG_SPI_CR0
    sb t0, SPI_CR0(t1)

    li t0, CONFIG_SPI_CR1
    sb t0, SPI_CR1(t1)

    li t0, CONFIG_SPI_CR2
    sb t0, SPI_CR2(t1)

    li t0, CONFIG_SPI_BR
    sb t0, SPI_BR(t1)

    li t0, CONFIG_SPI_CSR
    sb t0, SPI_CSR(t1)


main_loop:
    # Command into t3
    call spi_read
    mv  t3, a0

    # Sync command
    beq a0, zero, main_loop

    # Size 16 bit into t4, big endian
    call spi_read
    slli t4, a0, 8
    call spi_read
    or t4, t4, a0

    # Address 32 bit into t5, big engian
    call spi_read
    slli t5, a0, 24
    call spi_read
    slli a0, a0, 16
    or t5, t5, a0
    call spi_read
    slli a0, a0, 8
    or t5, t5, a0
    call spi_read
    or t5, t5, a0

    li a0, CMD_WRITE
    beq t3, a0, command_write

    li a0, CMD_READ
    beq t3, a0, command_read

    li a0, CMD_JMP
    beq t3, a0, command_jump

    li a0, CMD_FLUSH
    beq t3, a0, command_cache_flush
    
    li a0, RESP_BAD_CODE
    j send_response

command_write:
    add t6, t4, t5 # End address
command_write_loop:
    call spi_read
    sb a0, 0(t5)
    addi t5, t5, 1
    bne t5, t6, command_write_loop
    
    # Response
    j send_response_ok

command_cache_flush:
    li s1, MMIO_BASE
    li s2, 0
    li s3, 0x8000 # 32 KB cache
cache_flush_loop:
    sh s2, MMIO_DCACHE_FLUSH(s1)
    sh s2, MMIO_ICACHE_INV(s1)
    addi s2, s2, 32
    bne s2, s3, cache_flush_loop
    j send_response_ok

command_jump:
    jr t5

command_read:
    add t6, t4, t5 # End address
command_read_loop:
    lbu a0, 0(t5)
    call spi_send
    addi t5, t5, 1
    bne t5, t6, command_read_loop

send_response_ok:
    li a0, RESP_OK
send_response:
    call spi_send
    j main_loop

// Control flow from the Advanced iCE40 I2C and SPI Hardened IP User Guide.
// spi_read()  -> uint8_t a0  : no arguments, returns received byte in a0. Clobbers t0, t1.
// spi_send(uint8_t a0)       : byte to send in a0, returns received byte in a0. Clobbers t0, t1.
spi_read:
    mv a0, zero
spi_send:
    li t1, SPI_BASE
    # Wait for TRDY
    lbu t0, SPI_SR(t1)
    andi t0, t0, SPI_SR_TRDY
    beq t0, zero, spi_send
    # Write TX
    sb a0, SPI_TXDR(t1)
    # Wait for RRDY
spi_transfer_wait_rx:
    lbu t0, SPI_SR(t1)
    andi t0, t0, SPI_SR_RRDY
    beq t0, zero, spi_transfer_wait_rx

    # Read RXDR
    lbu a0, SPI_RXDR(t1)

    # Wait for not TIP
spi_transfer_wait_tip:
    lbu t0, SPI_SR(t1)
    andi t0, t0, SPI_SR_TIP
    bne t0, zero, spi_transfer_wait_tip
    ret