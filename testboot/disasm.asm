riscv32-unknown-elf-objdump -d build/testboot.elf

build/testboot.elf:     file format elf32-littleriscv


Disassembly of section .text:

00000000 <_start>:
   0:	00002117          	auipc	sp,0x2
   4:	00010113          	mv	sp,sp
   8:	00001197          	auipc	gp,0x1
   c:	b2818193          	addi	gp,gp,-1240 # b30 <__global_pointer$>
  10:	23000293          	li	t0,560
  14:	33000313          	li	t1,816

00000018 <bss_clear>:
  18:	0062f863          	bgeu	t0,t1,28 <bss_done>
  1c:	0002a023          	sw	zero,0(t0)
  20:	00428293          	addi	t0,t0,4
  24:	ff5ff06f          	j	18 <bss_clear>

00000028 <bss_done>:
  28:	168000ef          	jal	190 <main>

0000002c <hang>:
  2c:	0000006f          	j	2c <hang>

00000030 <spi_transfer>:
  30:	800005b7          	lui	a1,0x80000
  34:	60058593          	addi	a1,a1,1536 # 80000600 <__stack_top+0x7fffe600>
  38:	0185c283          	lbu	t0,24(a1)
  3c:	0102f293          	andi	t0,t0,16
  40:	fe028ce3          	beqz	t0,38 <spi_transfer+0x8>
  44:	00a58d23          	sb	a0,26(a1)
  48:	0185c283          	lbu	t0,24(a1)
  4c:	0082f293          	andi	t0,t0,8
  50:	fe028ce3          	beqz	t0,48 <spi_transfer+0x18>
  54:	01c5c503          	lbu	a0,28(a1)
  58:	0185c283          	lbu	t0,24(a1)
  5c:	0802f293          	andi	t0,t0,128
  60:	fe029ce3          	bnez	t0,58 <spi_transfer+0x28>
  64:	00008067          	ret

00000068 <spi_transfer_buf>:
  68:	06060063          	beqz	a2,c8 <spi_transfer_buf+0x60>
  6c:	800006b7          	lui	a3,0x80000
  70:	60068693          	addi	a3,a3,1536 # 80000600 <__stack_top+0x7fffe600>
  74:	00050863          	beqz	a0,84 <spi_transfer_buf+0x1c>
  78:	00054703          	lbu	a4,0(a0)
  7c:	00150513          	addi	a0,a0,1
  80:	0080006f          	j	88 <spi_transfer_buf+0x20>
  84:	00000713          	li	a4,0
  88:	0186c283          	lbu	t0,24(a3)
  8c:	0102f293          	andi	t0,t0,16
  90:	fe028ce3          	beqz	t0,88 <spi_transfer_buf+0x20>
  94:	00e68d23          	sb	a4,26(a3)
  98:	0186c283          	lbu	t0,24(a3)
  9c:	0082f293          	andi	t0,t0,8
  a0:	fe028ce3          	beqz	t0,98 <spi_transfer_buf+0x30>
  a4:	01c6c703          	lbu	a4,28(a3)
  a8:	00058663          	beqz	a1,b4 <spi_transfer_buf+0x4c>
  ac:	00e58023          	sb	a4,0(a1)
  b0:	00158593          	addi	a1,a1,1
  b4:	0186c283          	lbu	t0,24(a3)
  b8:	0802f293          	andi	t0,t0,128
  bc:	fe029ce3          	bnez	t0,b4 <spi_transfer_buf+0x4c>
  c0:	fff60613          	addi	a2,a2,-1
  c4:	fa0618e3          	bnez	a2,74 <spi_transfer_buf+0xc>
  c8:	00008067          	ret

000000cc <spi_init>:
  cc:	80000537          	lui	a0,0x80000
  d0:	60050513          	addi	a0,a0,1536 # 80000600 <__stack_top+0x7fffe600>
  d4:	00000593          	li	a1,0
  d8:	00b50823          	sb	a1,16(a0)
  dc:	08000593          	li	a1,128
  e0:	00b50923          	sb	a1,18(a0)
  e4:	00000593          	li	a1,0
  e8:	00b50a23          	sb	a1,20(a0)
  ec:	00000593          	li	a1,0
  f0:	00b50b23          	sb	a1,22(a0)
  f4:	00000593          	li	a1,0
  f8:	00b50f23          	sb	a1,30(a0)
  fc:	00008067          	ret

00000100 <libc_get>:
 100:	00000513          	li	a0,0
 104:	00008067          	ret

00000108 <libc_put>:
 108:	33002583          	lw	a1,816(zero) # 330 <buffer_pos>
 10c:	0fe00793          	li	a5,254
 110:	02b7fa63          	bgeu	a5,a1,144 <libc_put+0x3c>
 114:	23000793          	li	a5,560
 118:	ff010113          	addi	sp,sp,-16 # 1ff0 <__global_pointer$+0x14c0>
 11c:	00112623          	sw	ra,12(sp)
 120:	00b786b3          	add	a3,a5,a1
 124:	00078513          	mv	a0,a5
 128:	00068023          	sb	zero,0(a3)
 12c:	0b4000ef          	jal	1e0 <spi_send_debug>
 130:	00c12083          	lw	ra,12(sp)
 134:	32002823          	sw	zero,816(zero) # 330 <buffer_pos>
 138:	00100513          	li	a0,1
 13c:	01010113          	addi	sp,sp,16
 140:	00008067          	ret
 144:	23000793          	li	a5,560
 148:	00b786b3          	add	a3,a5,a1
 14c:	00158593          	addi	a1,a1,1
 150:	00a68023          	sb	a0,0(a3)
 154:	32b02823          	sw	a1,816(zero) # 330 <buffer_pos>
 158:	00a00693          	li	a3,10
 15c:	fad50ee3          	beq	a0,a3,118 <libc_put+0x10>
 160:	0ff00693          	li	a3,255
 164:	fad58ae3          	beq	a1,a3,118 <libc_put+0x10>
 168:	00100513          	li	a0,1
 16c:	00008067          	ret

00000170 <libc_flush>:
 170:	00000513          	li	a0,0
 174:	00008067          	ret

00000178 <delay>:
 178:	000f47b7          	lui	a5,0xf4
 17c:	24078793          	addi	a5,a5,576 # f4240 <__stack_top+0xf2240>
 180:	00000013          	nop
 184:	fff78793          	addi	a5,a5,-1
 188:	fe079ce3          	bnez	a5,180 <delay+0x8>
 18c:	00008067          	ret

00000190 <main>:
 190:	ff010113          	addi	sp,sp,-16
 194:	00112623          	sw	ra,12(sp)
 198:	f35ff0ef          	jal	cc <spi_init>
 19c:	80000737          	lui	a4,0x80000
 1a0:	40070713          	addi	a4,a4,1024 # 80000400 <__stack_top+0x7fffe400>
 1a4:	00200693          	li	a3,2
 1a8:	00d71023          	sh	a3,0(a4)
 1ac:	000f47b7          	lui	a5,0xf4
 1b0:	00d71223          	sh	a3,4(a4)
 1b4:	24078793          	addi	a5,a5,576 # f4240 <__stack_top+0xf2240>
 1b8:	00000013          	nop
 1bc:	fff78793          	addi	a5,a5,-1
 1c0:	fe079ce3          	bnez	a5,1b8 <main+0x28>
 1c4:	000f47b7          	lui	a5,0xf4
 1c8:	00071223          	sh	zero,4(a4)
 1cc:	24078793          	addi	a5,a5,576 # f4240 <__stack_top+0xf2240>
 1d0:	00000013          	nop
 1d4:	fff78793          	addi	a5,a5,-1
 1d8:	fe079ce3          	bnez	a5,1d0 <main+0x40>
 1dc:	fd1ff06f          	j	1ac <main+0x1c>

000001e0 <spi_send_debug>:
 1e0:	fe010113          	addi	sp,sp,-32
 1e4:	00812c23          	sw	s0,24(sp)
 1e8:	00050413          	mv	s0,a0
 1ec:	0ff5f513          	zext.b	a0,a1
 1f0:	00112e23          	sw	ra,28(sp)
 1f4:	00b12623          	sw	a1,12(sp)
 1f8:	e39ff0ef          	jal	30 <spi_transfer>
 1fc:	00040513          	mv	a0,s0
 200:	01812403          	lw	s0,24(sp)
 204:	00c12603          	lw	a2,12(sp)
 208:	01c12083          	lw	ra,28(sp)
 20c:	00000593          	li	a1,0
 210:	02010113          	addi	sp,sp,32
 214:	e55ff06f          	j	68 <spi_transfer_buf>
