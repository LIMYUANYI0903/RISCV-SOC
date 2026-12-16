`include "defines.v"

module csr_file (
    input  wire                       clk_i,
    input  wire                       rst_i,

    input  wire [`CSR_ADDR_WIDTH-1:0] raddr_i,
    output reg  [`DATA_WIDTH-1:0]     rdata_o,

    input  wire                       we_i,
    input  wire [`CSR_ADDR_WIDTH-1:0] waddr_i,
    input  wire [`DATA_WIDTH-1:0]     wdata_i,
    input wire                   instret_incr_i
);

    reg [`DATA_WIDTH-1:0] mscratch;

    localparam [31:0] CSR_MVENDORID_VALUE = 32'd0;  //mvendorid
    localparam [31:0] CSR_MARCHID_VALUE   = 32'd22; //Architecture ID
    localparam [31:0] CSR_MIMPID_VALUE    = 32'd0;  //mimpid
    localparam [31:0] CSR_MHARTID_VALUE   = 32'd0;  //hardid

    wire [`DATA_WIDTH-1:0] mstatus = `ZERO; // CPU 的狀態。 例如現在整體允不允許機器模式中斷，以及進入 Trap 前的部分狀態。
    wire [`DATA_WIDTH-1:0] mie     = `ZERO; // 哪些中斷有開。 例如有沒有允許計時器中斷、外部中斷。
    wire [`DATA_WIDTH-1:0] mtvec   = `ZERO; // 出事要跳到哪裡處理。 保存 Trap 處理程式的基底地址和跳轉模式。
    wire [`DATA_WIDTH-1:0] mepc    = `ZERO; // 原本執行到哪裡。 保存觸發例外或被中斷的指令地址，供處理程式決定返回位置。
    wire [`DATA_WIDTH-1:0] mcause  = `ZERO; // 為什麼跳過來。 記錄這次是中斷還是例外，以及原因編號。
    wire [`DATA_WIDTH-1:0] mip     = `ZERO; // 哪些中斷正在等處理。 例如計時器時間到了，對應的 pending bit 就會亮。
    wire [`DATA_WIDTH-1:0] mtval   = `ZERO; // 額外線索。 例如記憶體存取出錯時，可能會放出錯的地址。

    // RV32，啟用 I。老師還有 M，你目前的 core 先只回報 I。
    localparam [31:0] CSR_MISA_VALUE      = 32'h4000_0100;

    reg [`DATA_WIDTH2-1:0] mcycle;
    reg [`DATA_WIDTH2-1:0] minstret;

    always @(posedge clk_i) begin
        if (rst_i == `RESET_ENABLE) begin
            mcycle   <= 64'd0;
            minstret <= 64'd0;
        end else begin
            mcycle <= mcycle + 64'd1;
            if (instret_incr_i)
                minstret <= minstret + 64'd1;
        end
    end


    // 寫入在時脈上升沿發生
    always @(posedge clk_i) begin
        if (rst_i == `RESET_ENABLE) begin
            mscratch <= `ZERO;
        end else if (we_i && waddr_i == `CSR_MSCRATCH_ADDR) begin
            mscratch <= wdata_i;
        end
    end

    // 給讀地址，就回傳目前存的值
    always @(*) begin
        if ((rst_i != `RESET_ENABLE) && (we_i == `WRITE_ENABLE) &&
            (waddr_i == `CSR_MSCRATCH_ADDR) && (waddr_i == raddr_i)) begin
                rdata_o = wdata_i; 
        end else begin
            case (raddr_i)
                `CSR_MSCRATCH_ADDR: rdata_o = mscratch;
                `CSR_MVENDORID_ADDR: rdata_o = CSR_MVENDORID_VALUE;
                `CSR_MARCHID_ADDR:   rdata_o = CSR_MARCHID_VALUE;
                `CSR_MIMPID_ADDR:    rdata_o = CSR_MIMPID_VALUE;
                `CSR_MHARTID_ADDR:   rdata_o = CSR_MHARTID_VALUE;
                `CSR_MISA_ADDR:      rdata_o = CSR_MISA_VALUE;

                `CSR_MCYCLE_ADDR,  `CSR_CYCLE_ADDR:  rdata_o = mcycle[31:0];
                `CSR_MCYCLEH_ADDR, `CSR_CYCLEH_ADDR: rdata_o = mcycle[63:32];
                `CSR_MINSTRET_ADDR:                  rdata_o = minstret[31:0];
                `CSR_MINSTRETH_ADDR:                 rdata_o = minstret[63:32];

                `CSR_MSTATUS_ADDR: rdata_o = mstatus;
                `CSR_MIE_ADDR:     rdata_o = mie;
                `CSR_MTVEC_ADDR:   rdata_o = mtvec;
                `CSR_MEPC_ADDR:    rdata_o = mepc;
                `CSR_MCAUSE_ADDR:  rdata_o = mcause;
                `CSR_MIP_ADDR:     rdata_o = mip;
                `CSR_MTVAL_ADDR:   rdata_o = mtval;
                default:            rdata_o = `ZERO;
            endcase
        end
    end

endmodule

/***
CSRRW 的功能是什麼？
1. 讀出 CSR 的old value，放進 rd。
2. 把 `rs1` 裡的 new value寫進同一個 CSR。

為什麼要改 Five Stage？
讓 CPU 讀懂 `CSRRW`，把舊值和新值送到各自要寫回的地方。

會遇到什麼問題？
兩條 `CSRRW` 緊鄰又操作同一個 CSR 時，第一條還沒寫回，第二條就要讀了。所以要把MEM 的新值接回 EXE，讓第二條提早拿到它。這就是forwarding***/