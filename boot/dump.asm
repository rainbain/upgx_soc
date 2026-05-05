
bootrom.elf:     file format elf32-littleriscv


Disassembly of section .text:

80000000 <_start>:
80000000:	800401b7          	lui	gp,0x80040
80000004:	00100093          	li	ra,1
80000008:	0011a023          	sw	ra,0(gp) # 80040000 <spi_transfer_wait_tip+0x3ff00>
8000000c:	0011a423          	sw	ra,8(gp)
80000010:	800801b7          	lui	gp,0x80080
80000014:	00000113          	li	sp,0
80000018:	0221a023          	sw	sp,32(gp) # 80080020 <spi_transfer_wait_tip+0x7ff20>
8000001c:	08000113          	li	sp,128
80000020:	0221a223          	sw	sp,36(gp)
80000024:	00000113          	li	sp,0
80000028:	0221a423          	sw	sp,40(gp)
8000002c:	00000113          	li	sp,0
80000030:	0221a623          	sw	sp,44(gp)
80000034:	00000113          	li	sp,0
80000038:	0221ae23          	sw	sp,60(gp)

8000003c <main_loop>:
8000003c:	0a0000ef          	jal	800000dc <spi_read>
80000040:	00010293          	mv	t0,sp
80000044:	fe010ce3          	beqz	sp,8000003c <main_loop>
80000048:	094000ef          	jal	800000dc <spi_read>
8000004c:	00811313          	slli	t1,sp,0x8
80000050:	08c000ef          	jal	800000dc <spi_read>
80000054:	00236333          	or	t1,t1,sp
80000058:	084000ef          	jal	800000dc <spi_read>
8000005c:	01811393          	slli	t2,sp,0x18
80000060:	07c000ef          	jal	800000dc <spi_read>
80000064:	01011113          	slli	sp,sp,0x10
80000068:	0023e3b3          	or	t2,t2,sp
8000006c:	070000ef          	jal	800000dc <spi_read>
80000070:	00811113          	slli	sp,sp,0x8
80000074:	0023e3b3          	or	t2,t2,sp
80000078:	064000ef          	jal	800000dc <spi_read>
8000007c:	0023e3b3          	or	t2,t2,sp
80000080:	00200113          	li	sp,2
80000084:	00228e63          	beq	t0,sp,800000a0 <command_write>
80000088:	00100113          	li	sp,1
8000008c:	02228863          	beq	t0,sp,800000bc <command_read>
80000090:	00300113          	li	sp,3
80000094:	02228263          	beq	t0,sp,800000b8 <command_jump>
80000098:	0aa00113          	li	sp,170
8000009c:	0380006f          	j	800000d4 <send_response>

800000a0 <command_write>:
800000a0:	00730433          	add	s0,t1,t2

800000a4 <command_write_loop>:
800000a4:	038000ef          	jal	800000dc <spi_read>
800000a8:	00238023          	sb	sp,0(t2)
800000ac:	00138393          	addi	t2,t2,1
800000b0:	fe839ae3          	bne	t2,s0,800000a4 <command_write_loop>
800000b4:	01c0006f          	j	800000d0 <send_response_ok>

800000b8 <command_jump>:
800000b8:	00038067          	jr	t2

800000bc <command_read>:
800000bc:	00730433          	add	s0,t1,t2

800000c0 <command_read_loop>:
800000c0:	0003c103          	lbu	sp,0(t2)
800000c4:	01c000ef          	jal	800000e0 <spi_send>
800000c8:	00138393          	addi	t2,t2,1
800000cc:	fe839ae3          	bne	t2,s0,800000c0 <command_read_loop>

800000d0 <send_response_ok>:
800000d0:	00100113          	li	sp,1

800000d4 <send_response>:
800000d4:	00c000ef          	jal	800000e0 <spi_send>
800000d8:	f65ff06f          	j	8000003c <main_loop>

800000dc <spi_read>:
800000dc:	00000113          	li	sp,0

800000e0 <spi_send>:
800000e0:	0301a203          	lw	tp,48(gp)
800000e4:	01027213          	andi	tp,tp,16
800000e8:	fe020ce3          	beqz	tp,800000e0 <spi_send>
800000ec:	0221aa23          	sw	sp,52(gp)

800000f0 <spi_transfer_wait_rx>:
800000f0:	0301a203          	lw	tp,48(gp)
800000f4:	00827213          	andi	tp,tp,8
800000f8:	fe020ce3          	beqz	tp,800000f0 <spi_transfer_wait_rx>
800000fc:	0381a103          	lw	sp,56(gp)

80000100 <spi_transfer_wait_tip>:
80000100:	0301a203          	lw	tp,48(gp)
80000104:	08027213          	andi	tp,tp,128
80000108:	fe021ce3          	bnez	tp,80000100 <spi_transfer_wait_tip>
8000010c:	00008067          	ret

Disassembly of section .riscv.attributes:

00000000 <.riscv.attributes>:
   0:	1941                	.insn	2, 0x1941
   2:	0000                	.insn	2, 0x0000
   4:	7200                	.insn	2, 0x7200
   6:	7369                	.insn	2, 0x7369
   8:	01007663          	bgeu	zero,a6,14 <__stack_top-0x3ec>
   c:	0000000f          	fence	unknown,unknown
  10:	7205                	.insn	2, 0x7205
  12:	3376                	.insn	2, 0x3376
  14:	6932                	.insn	2, 0x6932
  16:	7032                	.insn	2, 0x7032
  18:	0031                	.insn	2, 0x0031
