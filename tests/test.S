    .text
    .global _start

_start:
    addi x10, x0, 0      # a0：預設 PASS
    addi x11, x0, 0     # 累計內圈執行次數
    addi x8,  x0, 0     # 外圈計數
    addi x9,  x0, 5     # 外圈跑 5 次

    # Test 1：重複進入相同迴圈
outer:
    addi x5, x0, 0
    addi x6, x0, 5

inner:
    addi x11, x11, 1
    addi x5,  x5, 1
    blt  x5, x6, inner
    # 內圈每次結果：T T T T N

    addi x8, x8, 1
    blt  x8, x9, outer

    # 5 次外圈 × 5 次內圈 = 25
    addi x7, x0, 25
    bne  x11, x7, fail

    # Test 2：連續 Not Taken
    addi x12, x0, 0
    addi x13, x0, 5

nt_loop:
    bne  x0, x0, fail    # 永遠不跳
    addi x12, x12, 1
    blt  x12, x13, nt_loop

    bne  x12, x13, fail

    # Test 3：Taken 後的錯誤路徑不能生效
    addi x14, x0, 0
    addi x15, x0, 1
    beq  x15, x15, taken_target

    addi x14, x14, 1     # 不應執行
    sw   x15, 8(x0)     # 不應寫入 memory

taken_target:
    bne  x14, x0, fail
    jal  x0, halt

fail:
    addi x10, x0, 1     # a0 非零：FAIL

halt:
    lui  x7, 0x00200
    sw   x0, 8(x7)

done:
    jal x0, done

    .end