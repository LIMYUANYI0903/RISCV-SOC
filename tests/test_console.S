    .text
    .global _start
_start:
    li t0, 0x00200000
    li t1, 0x41
    sw t1, 4(t0)       # 印 A

    li a0, 0           # testbench 會把 0 印成 PASS
    li t1, 1
    sw t1, 8(t0)       # 由 Console 停機
1:
    j 1b