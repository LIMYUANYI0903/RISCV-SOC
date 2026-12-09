CROSS_COMPILE = riscv64-unknown-elf-
CFLAGS = -nostdlib -fno-builtin -march=rv32ima -mabi=ilp32 -g -Wall
CC = ${CROSS_COMPILE}gcc
OBJCOPY = ${CROSS_COMPILE}objcopy
OBJDUMP = ${CROSS_COMPILE}objdump
GTKWAVE = gtkwave


.DEFAULT_GOAL := all
all:
	@${CC} ${CFLAGS} tests/test.S -Ttext=0x00000000 -o test.elf
	@${OBJCOPY} -O binary test.elf test.bin

.PHONY : code
code: all
	@${OBJDUMP} -S test.elf | less

.PHONY : hex
hex: all
	@hexdump -C test.bin

.PHONY : clean
clean:
	rm -rf *.o *.bin *.elf obj_dir wave.vcd


VERILATOR = verilator
VERILATOR_FLAGS = -Wall -Wno-fatal --cc --exe --build --trace

.PHONY: sim
sim:
	${VERILATOR} ${VERILATOR_FLAGS} --top-module test_top sim/testbench.cpp sim/sim_mem.cpp tests/test_top.v tests/core_top.v device/bus.v device/console.v -Irtl 

.PHONY : wave
wave: run
	${GTKWAVE} wave.vcd