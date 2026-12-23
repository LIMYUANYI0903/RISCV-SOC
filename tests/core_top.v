`include "defines.v"

module core_top(
    input wire rst_i,
    input wire clk_i,
    output reg halt_o ,  //for isa test

    output wire [`ADDR_WIDTH-1:0]  rom_addr_o,
    output wire                    rom_ce_o,
    input  wire [`DATA_WIDTH-1:0]  rom_data_i,
    input wire rom_valid_i,
    
    output wire                   ram_ce_o,
    output wire [`ADDR_WIDTH-1:0] ram_addr_o,
    output wire                   ram_we_o,
    output wire [`DATA_WIDTH-1:0] ram_wdata_o,
    input  wire [`DATA_WIDTH-1:0] ram_rdata_i,

    output wire [3:0]             ram_wmask_o,
    input wire ram_done_i
);

//-----rom--------------------
assign rom_addr_o = pc_wire;
assign rom_ce_o = ce_wire;
assign if_inst_o = rom_data_i;


wire[`ADDR_WIDTH-1:0] pc_wire;
wire ce_wire;

//if to if_id lines
wire[`ADDR_WIDTH-1:0] if_inst_addr_o;
wire[`DATA_WIDTH-1:0] if_inst_o;

// 連接 if_id 與 id 的線
wire[`ADDR_WIDTH-1:0] if_id_inst_addr_o;
wire[`DATA_WIDTH-1:0] if_id_inst_o;

// 連接 id 與 id_exe線
wire[`DATA_WIDTH-1:0] id_inst_o;
wire[`RDATA_WIDTH-1:0] id_op1_o;
wire[`RDATA_WIDTH-1:0] id_op2_o;
wire id_reg_we_o;
wire[`RADDR_WIDTH-1:0] id_reg_waddr_o;

//id to regfile
wire[`RADDR_WIDTH-1:0] id_reg1_addr_o;
wire[`RADDR_WIDTH-1:0] id_reg2_addr_o;
wire id_reg1_re_o;
wire id_reg2_re_o;

//regfile 對外接線
wire[`RDATA_WIDTH-1:0] reg1_data_o;
wire[`RDATA_WIDTH-1:0] reg2_data_o;

//id_exe to exe
wire[`RDATA_WIDTH-1:0] id_exe_op1_o;
wire[`RDATA_WIDTH-1:0] id_exe_op2_o;
wire id_exe_reg_we_o;
wire[`RADDR_WIDTH-1:0] id_exe_reg_waddr_o;
wire[`DATA_WIDTH-1:0] id_exe_inst_o;

//exe
wire[`RADDR_WIDTH-1:0] exe_reg_waddr_o;
wire exe_reg_we_o;
wire[`RDATA_WIDTH-1:0] exe_reg_wdata_o;

//exe_mem
wire[`RADDR_WIDTH-1:0] exe_mem_reg_waddr_o;
wire exe_mem_reg_we_o;
wire[`RDATA_WIDTH-1:0] exe_mem_reg_wdata_o;

//mem
wire[`RADDR_WIDTH-1:0] mem_reg_waddr_o;
wire mem_reg_we_o;
wire[`RDATA_WIDTH-1:0] mem_reg_wdata_o;

wire mem_halt_o;
assign halt_o = mem_halt_o;

//mem_wb
wire[`RADDR_WIDTH-1:0] mem_wb_reg_waddr_o;
wire mem_wb_reg_we_o;
wire[`RDATA_WIDTH-1:0] mem_wb_reg_wdata_o;

//EXE -> EXE/MEM_NOP
// EXE -> EXE/MEM
wire        exe_mem_we_o;
wire [31:0] exe_mem_addr_o;
wire [31:0] exe_mem_data_o;
wire [3:0]  exe_mem_op_o;

// EXE/MEM -> MEM
wire        exe_mem_mem_we_o;
wire [31:0] exe_mem_mem_addr_o;
wire [31:0] exe_mem_mem_data_o;
wire [3:0]  exe_mem_mem_op_o;

//EXE -> ctrl
wire exe_jump_enable_o;
wire[`ADDR_WIDTH-1:0] exe_jump_addr_o;

//stall
wire id_exe_inst_is_load_o;
wire[`RDATA_WIDTH-1:0] id_exe_rd_o;
wire id_stallreq_o;
wire [5:0]ctrl_stall_o /* verilator public */;

//jump&flush 
wire                    ctrl_flush_jump_o /* verilator public */;
wire[`ADDR_WIDTH-1:0]   ctrl_new_pc_o;

// Branch predictor outputs
wire[`ADDR_WIDTH-1:0] bp_predicted_next_pc;
wire[`ADDR_WIDTH-1:0] bp_actual_next_pc;
wire bp_mispredict;
wire bp_redirect;
wire[`ADDR_WIDTH-1:0] bp_redirect_pc;

//csr
wire                       mem_csr_we_o;
wire [`CSR_ADDR_WIDTH-1:0]  mem_csr_waddr_o;
wire [`DATA_WIDTH-1:0]      mem_csr_wdata_o;

wire                       mem_wb_csr_we_o;
wire [`CSR_ADDR_WIDTH-1:0]  mem_wb_csr_waddr_o;
wire [`DATA_WIDTH-1:0]      mem_wb_csr_wdata_o;

csr_file csr_file0 (
    .clk_i          (clk_i),
    .rst_i          (rst_i),
    .raddr_i        (exe_csr_raddr_o),
    .rdata_o        (csr_file_rdata_o),
    .we_i    (mem_wb_csr_we_o),
    .waddr_i (mem_wb_csr_waddr_o),
    .wdata_i (mem_wb_csr_wdata_o),
    .instret_incr_i (1'b0)
);

wire mem_wait;
assign mem_wait = !rst_i && ram_ce_o && !ram_done_i;

branch_predictor branch_predictor0(
    .clk_i(clk_i),
    .rst_i(rst_i),

    // from IF
    .if_pc_i(pc_wire),
    .if_inst_i(if_inst_o),

    // from EX
    .exe_pc_i(id_exe_inst_addr_o),
    .exe_predicted_next_pc_i(id_exe_predicted_next_pc_o),
    .exe_inst_i  (mem_wait ? `NOP : id_exe_inst_o),
    .exe_taken_i (mem_wait ? 1'b0 : exe_jump_enable_o),
    .exe_target_i(exe_jump_addr_o),

    // to IF
    .predicted_next_pc_o(bp_predicted_next_pc),

    // EX result and recovery
    .actual_next_pc_o(bp_actual_next_pc),
    .mispredict_o(bp_mispredict),
    .redirect_o(bp_redirect),
    .redirect_pc_o(bp_redirect_pc)
);

pipe_ctrl ctrl0(
    .rst_i(rst_i),
    .stallreq_from_if_i(rom_ce_o && !rom_valid_i),
    .stallreq_from_id_i(id_stallreq_o), 
    .stallreq_from_mem_i (mem_wait),
    .stall_o(ctrl_stall_o),
    .jump_enable_i(bp_redirect),
    .jump_addr_i(bp_redirect_pc),
    .flush_jump_o(ctrl_flush_jump_o),
    .new_pc_o(ctrl_new_pc_o)
);

pc_reg pc_reg0(
    .rst_i(rst_i),
    .clk_i(clk_i),
    //to if_id
    .pc_o(pc_wire),
    // to rom
    .ce_o(ce_wire),
    // from ctrl
    .stall_i(ctrl_stall_o),
    .flush_jump_i(ctrl_flush_jump_o),
    .new_pc_i(ctrl_new_pc_o),

    //branch_predict
    .predicted_next_pc_i(bp_predicted_next_pc)
);


assign if_inst_addr_o = pc_wire;

//branch_predict 
wire[`ADDR_WIDTH-1:0] if_id_predicted_next_pc_o;

//IF/ID
if_id if_id0(
    .clk_i(clk_i), .rst_i(rst_i),
    //from if
    .inst_addr_i(if_inst_addr_o),
    .inst_i(if_inst_o),
    //to id
    .inst_addr_o(if_id_inst_addr_o),
    .inst_o(if_id_inst_o),
    // from ctrl
    .stall_i(ctrl_stall_o),
    .flush_jump_i(ctrl_flush_jump_o),

    //branch_predict
    .predicted_next_pc_i(bp_predicted_next_pc),
    .predicted_next_pc_o(if_id_predicted_next_pc_o)
);

wire                      id_csr_we_o;
wire [`CSR_ADDR_WIDTH-1:0] id_csr_addr_o;

//ID
id id0(
    .rst_i(rst_i),

    //from if_id
    .inst_addr_i(if_id_inst_addr_o),
    .inst_i(if_id_inst_o),

    //from regfile
    .reg1_rdata_i(reg1_data_o),
    .reg2_rdata_i(reg2_data_o),
    
    //from id_exe    
    .pre_inst_is_load_i(id_exe_inst_is_load_o),
    .exe_rd_i(id_exe_rd_o),
    
    //to ctrl
    .stallreq_o(id_stallreq_o),

    //from exe
    .exe_reg_waddr_i(exe_reg_waddr_o),
    .exe_reg_wdata_i(exe_reg_wdata_o),
    .exe_reg_we_i(exe_reg_we_o),

    //from mem
    .mem_reg_waddr_i(mem_reg_waddr_o),
    .mem_reg_wdata_i(mem_reg_wdata_o),
    .mem_reg_we_i(mem_reg_we_o),

    //to regfile
    .reg1_raddr_o(id_reg1_addr_o),
    .reg2_raddr_o(id_reg2_addr_o),
    .reg1_re_o(id_reg1_re_o),
    .reg2_re_o(id_reg2_re_o),

    //to id_exe
    .inst_o(id_inst_o),
    .op1_o(id_op1_o),
    .op2_o(id_op2_o),
    .reg_we_o(id_reg_we_o),
    .reg_waddr_o (id_reg_waddr_o),
    .csr_we_o    (id_csr_we_o),
    .csr_addr_o  (id_csr_addr_o)
);
    
//regfile
regfile regfile0(
    .rst_i(rst_i), .clk_i(clk_i),

    //from wb
    .waddr_i(mem_wb_reg_waddr_o),
    .we_i(mem_wb_reg_we_o),
    .wdata_i(mem_wb_reg_wdata_o),

    //from id
    .re1_i(id_reg1_re_o),
    .raddr1_i(id_reg1_addr_o),
    .re2_i(id_reg2_re_o),
    .raddr2_i(id_reg2_addr_o),

    //to id
    .rdata1_o(reg1_data_o),
    .rdata2_o(reg2_data_o)
);

wire[`ADDR_WIDTH-1:0] id_exe_inst_addr_o;

//branch_predict
wire[`ADDR_WIDTH-1:0] id_exe_predicted_next_pc_o;

wire                      id_exe_csr_we_o;
wire [`CSR_ADDR_WIDTH-1:0] id_exe_csr_addr_o;
wire [`CSR_ADDR_WIDTH-1:0] exe_csr_raddr_o;
wire [`DATA_WIDTH-1:0]     csr_file_rdata_o;

//ID_EXE
id_exe id_exe0(
    .rst_i(rst_i), 
    .clk_i(clk_i),

    //from ctrl
    .stall_i(ctrl_stall_o),
    .flush_jump_i(ctrl_flush_jump_o),

    //to id
    .inst_is_load_o(id_exe_inst_is_load_o),
    .rd_o(id_exe_rd_o),

    //from id
    .inst_i(id_inst_o),
    .op1_i(id_op1_o),
    .op2_i(id_op2_o),
    .reg_we_i(id_reg_we_o),
    .reg_waddr_i(id_reg_waddr_o),
    .csr_we_i   (id_csr_we_o),
    .csr_addr_i (id_csr_addr_o),

    .inst_addr_i(if_id_inst_addr_o),
    //to exe
    .op1_o(id_exe_op1_o),
    .op2_o(id_exe_op2_o),
    .reg_we_o(id_exe_reg_we_o),
    .reg_waddr_o(id_exe_reg_waddr_o),
    .inst_o(id_exe_inst_o),
    .inst_addr_o(id_exe_inst_addr_o),

    //branch_predict
    .predicted_next_pc_i(if_id_predicted_next_pc_o),
    .predicted_next_pc_o(id_exe_predicted_next_pc_o),

    .csr_we_o   (id_exe_csr_we_o),
    .csr_addr_o (id_exe_csr_addr_o)
);

wire                      exe_csr_we_o;
wire [`CSR_ADDR_WIDTH-1:0] exe_csr_waddr_o;
wire [`DATA_WIDTH-1:0]     exe_csr_wdata_o;

//EXE
exe exe0(
    .rst_i(rst_i),

    //from id_exe
    .op1_i(id_exe_op1_o),
    .op2_i(id_exe_op2_o),
    .reg_we_i(id_exe_reg_we_o),
    .reg_waddr_i(id_exe_reg_waddr_o),
    .inst_i(id_exe_inst_o),
    .inst_addr_i(id_exe_inst_addr_o),
    .csr_we_i   (id_exe_csr_we_o),
    .csr_addr_i (id_exe_csr_addr_o),
    .csr_raddr_o (exe_csr_raddr_o),
    .csr_rdata_i (csr_file_rdata_o),
    
    .csr_we_o    (exe_csr_we_o),
    .csr_waddr_o (exe_csr_waddr_o),
    .csr_wdata_o (exe_csr_wdata_o),
    
    .mem_csr_we_i    (mem_csr_we_o),
    .mem_csr_waddr_i (mem_csr_waddr_o),
    .mem_csr_wdata_i (mem_csr_wdata_o),

    //to exe_mem
    .reg_waddr_o(exe_reg_waddr_o),
    .reg_we_o(exe_reg_we_o),
    .reg_wdata_o(exe_reg_wdata_o),

    .mem_we_o(exe_mem_we_o),
    .mem_addr_o(exe_mem_addr_o),
    .mem_data_o(exe_mem_data_o),
    .mem_op_o(exe_mem_op_o),

    // EXE 的跳躍結果送到 pipe_ctrl
    .jump_enable_o(exe_jump_enable_o),
    .jump_addr_o(exe_jump_addr_o)
);

wire                       exe_mem_csr_we_o;
wire [`CSR_ADDR_WIDTH-1:0]  exe_mem_csr_waddr_o;
wire [`DATA_WIDTH-1:0]      exe_mem_csr_wdata_o;


//exe_mem
exe_mem exe_mem0(
    .rst_i(rst_i), .clk_i(clk_i),
    //in exe_mem0
    .hold_i   (mem_wait),

    //from ctrl
    //.stall_i(ctrl_stall_o),

    //from exe
    .reg_waddr_i(exe_reg_waddr_o),
    .reg_we_i(exe_reg_we_o),
    .reg_wdata_i(exe_reg_wdata_o),

    .mem_we_i(exe_mem_we_o),
    .mem_addr_i(exe_mem_addr_o),
    .mem_data_i(exe_mem_data_o),
    .mem_op_i(exe_mem_op_o),

    .csr_we_i    (exe_csr_we_o),
    .csr_waddr_i (exe_csr_waddr_o),
    .csr_wdata_i (exe_csr_wdata_o),

    //to mem
    .reg_waddr_o(exe_mem_reg_waddr_o),
    .reg_we_o(exe_mem_reg_we_o),
    .reg_wdata_o(exe_mem_reg_wdata_o),

    .mem_we_o(exe_mem_mem_we_o),
    .mem_addr_o(exe_mem_mem_addr_o),
    .mem_data_o(exe_mem_mem_data_o),
    .mem_op_o(exe_mem_mem_op_o),

    .csr_we_o    (exe_mem_csr_we_o),
    .csr_waddr_o (exe_mem_csr_waddr_o),
    .csr_wdata_o (exe_mem_csr_wdata_o)
);

//mem
mem mem0(
    .rst_i(rst_i),
    .clk_i(clk_i),

    //from exe_mem
    .reg_waddr_i(exe_mem_reg_waddr_o),
    .reg_we_i(exe_mem_reg_we_o),
    .reg_wdata_i(exe_mem_reg_wdata_o),

    .mem_we_i(exe_mem_mem_we_o),
    .mem_addr_i(exe_mem_mem_addr_o),
    .mem_data_i(exe_mem_mem_data_o),
    .mem_op_i(exe_mem_mem_op_o),
    .csr_we_i    (exe_mem_csr_we_o),
    .csr_waddr_i (exe_mem_csr_waddr_o),
    .csr_wdata_i (exe_mem_csr_wdata_o),
    .csr_we_o    (mem_csr_we_o),
    .csr_waddr_o (mem_csr_waddr_o),
    .csr_wdata_o (mem_csr_wdata_o),

    //to mem_wb
    .reg_waddr_o(mem_reg_waddr_o),
    .reg_we_o(mem_reg_we_o),
    .reg_wdata_o(mem_reg_wdata_o),

    //to ram,
    .ram_ce_o       (ram_ce_o),
    .ram_addr_o     (ram_addr_o),
    .ram_data_o     (ram_wdata_o),
    .ram_wmask_o (ram_wmask_o),
    .ram_w_request_o(ram_we_o),
    .ram_data_i     (ram_rdata_i),

    //for test halt signal
    .halt_o(mem_halt_o)
);

//mem_wb
mem_wb mem_wb0(
    .rst_i(rst_i), 
    .clk_i(clk_i),
    //in mem_wb0
    .bubble_i (mem_wait),
    
    //from ctrl
    //.stall_i(ctrl_stall_o),

    // from mem
    .reg_waddr_i(mem_reg_waddr_o),
    .reg_we_i(mem_reg_we_o),
    .reg_wdata_i(mem_reg_wdata_o),

    //to regfile
    .reg_waddr_o(mem_wb_reg_waddr_o),
    .reg_we_o(mem_wb_reg_we_o),
    .reg_wdata_o(mem_wb_reg_wdata_o),

    .csr_we_i    (mem_csr_we_o),
    .csr_waddr_i (mem_csr_waddr_o),
    .csr_wdata_i (mem_csr_wdata_o),

    .csr_we_o    (mem_wb_csr_we_o),
    .csr_waddr_o (mem_wb_csr_waddr_o),
    .csr_wdata_o (mem_wb_csr_wdata_o)
);




integer bp_branch_count;
integer bp_miss_count;
reg bp_reported;

/***
always @(posedge clk_i) begin
    if (rst_i) begin
        bp_branch_count <= 0;
        bp_miss_count <= 0;
        bp_reported <= 1'b0;
    end else if (!bp_reported) begin
        if (halt_o) begin
            bp_reported <= 1'b1;

            $display("");
            $display("========== 2-bit Branch Predictor ==========");
            $display("Resolved branches  : %0d", bp_branch_count);
            $display("Correct predictions: %0d",
                     bp_branch_count - bp_miss_count);
            $display("Mispredictions     : %0d", bp_miss_count);

            if (bp_branch_count > 0) begin
                $display("Accuracy           : %0.2f%%",
                    100.0 * $itor(bp_branch_count - bp_miss_count)
                    / $itor(bp_branch_count));
            end else begin
                $display("Accuracy           : N/A (no branches)");
            end

            $display("===========================================");
        end else if (id_exe_inst_o[6:0] == `INST_TYPE_B) begin
            bp_branch_count <= bp_branch_count + 1;

            if (bp_mispredict)
                bp_miss_count <= bp_miss_count + 1;

        $display("[分支] 位址=%08h | 預測=%s | 實際=%s | 預測位址=%08h | 實際位址=%08h | %s | %s",
                id_exe_inst_addr_o,
                (id_exe_predicted_next_pc_o !=
                (id_exe_inst_addr_o + 32'd4)) ? "跳" : "不跳",
                exe_jump_enable_o ? "跳" : "不跳",
                id_exe_predicted_next_pc_o,
                bp_actual_next_pc,
                bp_mispredict ? "猜錯" : "猜對",
                exe_jump_enable_o
                    ? "往跳的方向升一級，最高11"
                    : "往不跳的方向降一級，最低00");
        end
    end
end
***/

endmodule
    
    
