CROSS_COMPILE = riscv64-unknown-elf-
CC = $(CROSS_COMPILE)gcc
OBJCOPY = $(CROSS_COMPILE)objcopy

CFLAGS = -march=rv32i -mabi=ilp32 -ffreestanding -nostdlib -fno-builtin -g -Wall
SOURCES = util/boot.S util/util.c util/kprintf.c helloworld/helloworld.c
HEADERS = util/util.h util/soc_reg.h util/kprintf.h

.PHONY: all
all: test.bin

test.elf: $(SOURCES) $(HEADERS) link.ld
	$(CC) $(CFLAGS) -Iutil -T link.ld -o $@ $(SOURCES) -lgcc

test.bin: test.elf
	$(OBJCOPY) -O binary $< $@