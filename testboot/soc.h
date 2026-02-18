#pragma once

#include <stdint.h>

/* ============================================================
 * Base Addresses
 * ============================================================ */

#define SPI_BASE        (0x11000000UL)
#define GPIO_BASE       (0x12000000UL)

/* ============================================================
 * SPI Peripheral
 * ============================================================ */

typedef struct
{
    volatile uint32_t RESERVED0[6]; /* 0x00–0x17 */
    volatile uint32_t IRQ;          /* 0x18 */
    volatile uint32_t IRQEN;        /* 0x1C */
    volatile uint32_t CR0;          /* 0x20 */
    volatile uint32_t CR1;          /* 0x24 */
    volatile uint32_t CR2;          /* 0x28 */
    volatile uint32_t BR;           /* 0x2C */
    volatile uint32_t SR;           /* 0x30 */
    volatile uint32_t TXDR;         /* 0x34 */
    volatile uint32_t RXDR;         /* 0x38 */
    volatile uint32_t CSR;          /* 0x3C */
} SPI_TypeDef;


/* SPI instance */
#define SPI    ((SPI_TypeDef *) SPI_BASE)


/* ============================================================
 * SPI Register Bit Definitions
 * ============================================================ */

/* ---------- CR0 ---------- */
#define SPI_CR0_TLEAD_Pos        0U
#define SPI_CR0_TLEAD_Msk        (0x7UL << SPI_CR0_TLEAD_Pos)
#define SPI_CR0_TLEAD(x)         (((x) & 0x7UL) << SPI_CR0_TLEAD_Pos)

#define SPI_CR0_TTRAIL_Pos       3U
#define SPI_CR0_TTRAIL_Msk       (0x7UL << SPI_CR0_TTRAIL_Pos)
#define SPI_CR0_TTRAIL(x)        (((x) & 0x7UL) << SPI_CR0_TTRAIL_Pos)

#define SPI_CR0_TIDLE_Pos        6U
#define SPI_CR0_TIDLE_Msk        (0x3UL << SPI_CR0_TIDLE_Pos)
#define SPI_CR0_TIDLE(x)         (((x) & 0x3UL) << SPI_CR0_TIDLE_Pos)


/* ---------- CR1 ---------- */
#define SPI_CR1_SPE              (1UL << 7)
#define SPI_CR1_WKUPEN_USR       (1UL << 6)
#define SPI_CR1_WKUPEN_CFG       (1UL << 5)
#define SPI_CR1_TXEDGE           (1UL << 4)


/* ---------- CR2 ---------- */
#define SPI_CR2_MSTRSPI          (1UL << 7)
#define SPI_CR2_MCSHSPI          (1UL << 6)
#define SPI_CR2_SDBRE            (1UL << 5)
#define SPI_CR2_CPOLSPI          (1UL << 2)
#define SPI_CR2_CPHSPI           (1UL << 1)
#define SPI_CR2_LSB              (1UL << 0)


/* ---------- BR ---------- */
#define SPI_BR_DIV_Pos           0U
#define SPI_BR_DIV_Msk           (0x3FUL << SPI_BR_DIV_Pos)
#define SPI_BR_DIV(x)            (((x) & 0x3FUL) << SPI_BR_DIV_Pos)


/* ---------- CSR ---------- */
#define SPI_CSR_CSN_Pos          0U
#define SPI_CSR_CSN_Msk          (0xFUL << SPI_CSR_CSN_Pos)
#define SPI_CSR_CSN(x)           (((x) & 0xFUL) << SPI_CSR_CSN_Pos)


/* ---------- SR ---------- */
#define SPI_SR_TIP               (1UL << 7)
#define SPI_SR_BUSY              (1UL << 6)
#define SPI_SR_TRDY              (1UL << 4)
#define SPI_SR_RRDY              (1UL << 3)
#define SPI_SR_ROE               (1UL << 1)
#define SPI_SR_MDF               (1UL << 0)


/* ============================================================
 * GPIO Peripheral
 * ============================================================ */

typedef struct
{
    volatile uint32_t DIR;      /* 0x00 */
    volatile uint32_t OUT;      /* 0x04 */
    volatile uint32_t IN;       /* 0x08 */
} GPIO_TypeDef;


/* GPIO instance */
#define GPIO   ((GPIO_TypeDef *) GPIO_BASE)