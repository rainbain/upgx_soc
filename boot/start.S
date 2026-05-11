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

_start:
    //
    // HyperRAM Configuration

    // Zero latency command mode
    li x3, MMIO_BASE
    li x1, MMIO_MEM_LATENCY(7) | MMIO_MEM_AS // 6 C/A + 2 bytes. AS=True
    sh x1, MMIO_MEM_HYPER(x3)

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
    li x1, (1 << 11)
    sh x1, MMIO_DCACHE_FLUSH(x3)

    // Give it time to settle
    li x1, 5
settle_loop:
    addi x1, x1, -1
    bne x1, x0, settle_loop

    // Use new cache settings
    li x1, MMIO_MEM_LATENCY(4 + (3 * 2 * 2)) // 6 CA Bytes + 3 2x latency
    sh x1, MMIO_MEM_HYPER(x3)


    /* LED ON */
    li x3, GPIO_BASE
    li x1, 0b0001
    sw x1, GPIO_OUT(x3)
    sw x1, GPIO_DIR(x3)

    /* SPI Hello World */
    li x3, SPI_BASE

    // Get Command
    li x2, 0x01
    call spi_read

    // Send length = 13 (len of "Hello, World!")
    li x2, 13
    call spi_send

    // Send "Hello, World!" one byte at a time
    li x2, 'H' ; call spi_send
    li x2, 'e' ; call spi_send
    li x2, 'l' ; call spi_send
    li x2, 'l' ; call spi_send
    li x2, 'o' ; call spi_send
    li x2, ',' ; call spi_send
    li x2, ' ' ; call spi_send
    li x2, 'W' ; call spi_send
    li x2, 'o' ; call spi_send
    li x2, 'r' ; call spi_send
    li x2, 'l' ; call spi_send
    li x2, 'd' ; call spi_send
    li x2, '!' ; call spi_send

loop:
    j loop

 # Control flow from the Advanced iCE40 I2C and SPI Hardened IP User Guide.
spi_read:
    mv x2, x0
spi_send:
    # Wait for TRDY
    lb x4, SPI_SR(x3)
    andi x4, x4, SPI_SR_TRDY
    beq x4, x0, spi_send
    # Write TX
    sb x2, SPI_TXDR(x3)
    # Wait for RRDY
spi_transfer_wait_rx:
    lb x4, SPI_SR(x3)
    andi x4, x4, SPI_SR_RRDY
    beq x4, x0, spi_transfer_wait_rx

    # Read RXDR
    lb x2, SPI_RXDR(x3)

    # Wait for not TIP
spi_transfer_wait_tip:
    lb x4, SPI_SR(x3)
    andi x4, x4, SPI_SR_TIP
    bne x4, x0, spi_transfer_wait_tip
    ret