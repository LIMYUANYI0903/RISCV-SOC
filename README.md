# 直接跑

請在 WSL 中切換到專案根目錄，將下面整段指令貼到終端機執行。

```bash
make clean &&
mkdir -p log &&
make -C test_src &&
make sim &&
./obj_dir/Vtest_top test_src/test.bin
```

# RISCV-SOC

A RISC-V Soc design Project for learning computer architecture and digital system design.
note: 2026/09/17 . follow the step from SoC Course

Verilator 4.028：不支援我們 Makefile 使用的 --build 選項。
Verilator 5.x：支援 --build。
你之前使用 Verilator 5.032，已經成功編譯並通過 ISA Tests。

### Requirements
- Ubuntu / WSL
- Verilator 5.x
- RISC-V GNU Toolchain
- Make
- GCC / G++

### How to Run

1. Build the CPU simulation:

   make sim

2. Compile the test program:

   make

3. Run the simulation:

./obj_dir/Vtest_top test_src/test.bin

### ISA Tests

To run all 38 RV32I ISA tests:

python3 test_all_isa.py

**Result: 38/38 PASS**