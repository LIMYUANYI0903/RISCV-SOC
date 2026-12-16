`include "defines.v"

module id_exe(
    input wire rst_i,
    input wire clk_i,

    // from id
    input wire[`RDATA_WIDTH-1:0] op1_i,
    input wire[`RDATA_WIDTH-1:0] op2_i,
    input wire reg_we_i,
    input wire[`RADDR_WIDTH-1:0] reg_waddr_i,
    input wire[`DATA_WIDTH-1:0] inst_i,
    input wire[`ADDR_WIDTH-1:0]  inst_addr_i, //for j_b

    input wire                       csr_we_i,
    input wire [`CSR_ADDR_WIDTH-1:0]  csr_addr_i,

    //from pipe_ctrl
    input wire flush_jump_i,  
    input wire[`ADDR_WIDTH-1:0] new_pc_i,

    //branch_predict
    input wire[`ADDR_WIDTH-1:0] predicted_next_pc_i,
    output reg[`ADDR_WIDTH-1:0] predicted_next_pc_o,

    //to id (stall)
    input wire[5:0] stall_i,
    output reg inst_is_load_o,
    output reg[`RADDR_WIDTH-1:0] rd_o,
    
    //to exe
    output reg[`RDATA_WIDTH-1:0] op1_o,
    output reg[`RDATA_WIDTH-1:0] op2_o,
    output reg reg_we_o,
    output reg[`RADDR_WIDTH-1:0] reg_waddr_o,
    output reg[`DATA_WIDTH-1:0] inst_o,
    output reg[`ADDR_WIDTH-1:0] inst_addr_o,

    output reg                       csr_we_o,
    output reg [`CSR_ADDR_WIDTH-1:0]  csr_addr_o
    
);

    always @(posedge clk_i) begin
        if(rst_i ==1)begin
            inst_is_load_o <= 1'b0;
            rd_o <= `ZERO_REG;
            inst_o   <=  `NOP;
            op1_o     <= `ZERO;
            op2_o     <= `ZERO;
            reg_we_o  <= `WRITE_DISABLE;
            reg_waddr_o <= `ZERO_REG;
            inst_addr_o <= `ZERO;
            predicted_next_pc_o <= 32'b0;
            csr_we_o <= `WRITE_DISABLE;
            csr_addr_o <= 12'b0;
        end else if(flush_jump_i == 1'b1) begin
            inst_o   <=  `NOP;
            op1_o     <= `ZERO;
            op2_o     <= `ZERO;
            reg_we_o  <= `WRITE_DISABLE;
            reg_waddr_o <= `ZERO_REG;
            inst_is_load_o <= 1'b0;
            rd_o <= `ZERO_REG;
            inst_addr_o <= `ZERO;
            predicted_next_pc_o <= 32'b0;
            csr_we_o <= `WRITE_DISABLE;
            csr_addr_o <= 12'b0;
        end else if(stall_i[2] == `STOP && stall_i[3] == `STOP) begin
            inst_o <= inst_o;
            op1_o <= op1_o;
            op2_o <= op2_o;
            reg_we_o <= reg_we_o;
            reg_waddr_o <= reg_waddr_o;
            inst_is_load_o <= inst_is_load_o;
            rd_o <= rd_o;
            inst_addr_o <= inst_addr_o;
            predicted_next_pc_o <= predicted_next_pc_o;
            csr_we_o <= csr_we_o;
            csr_addr_o <= csr_addr_o;
        end else if(stall_i[2] == `STOP && stall_i[3] == `NOSTOP) begin
            inst_o   <=  `NOP;
            op1_o     <= `ZERO;
            op2_o     <= `ZERO;
            reg_we_o  <= `WRITE_DISABLE;
            reg_waddr_o <= `ZERO_REG;
            inst_is_load_o <= 1'b0;
            rd_o <= `ZERO_REG;
            inst_addr_o <= `ZERO;
            predicted_next_pc_o <= 32'b0;
            csr_we_o <= `WRITE_DISABLE;
            csr_addr_o <= 12'b0;
        end else begin
            inst_is_load_o <= (inst_i[6:0] == `INST_TYPE_L); //inst_i[6:0]=opcode 
            rd_o <= inst_i[11:7];
            inst_o <= inst_i;
            op1_o <= op1_i;
            op2_o <= op2_i;
            reg_we_o <= reg_we_i;
            reg_waddr_o <= reg_waddr_i;
            inst_addr_o <= inst_addr_i;
            predicted_next_pc_o <= predicted_next_pc_i;
            csr_we_o <= csr_we_i;
            csr_addr_o <= csr_addr_i;
        end 
    end

endmodule
