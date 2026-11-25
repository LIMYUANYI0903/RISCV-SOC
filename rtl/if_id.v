`include "defines.v"

module if_id(
    input wire clk_i,
    input wire rst_i,

    input wire[`ADDR_WIDTH-1:0] inst_addr_i,
    input wire[`DATA_WIDTH-1:0] inst_i,

    //stall
    input wire[5:0] stall_i,

    //from pipe_ctrl
    input wire flush_jump_i,  
    input wire[`ADDR_WIDTH-1:0] new_pc_i,

    //from branch_predict
    input wire[`ADDR_WIDTH-1:0] predicted_next_pc_i,

    output reg[`ADDR_WIDTH-1:0] predicted_next_pc_o,
    
    output reg[`ADDR_WIDTH-1:0] inst_addr_o,
    output reg[`DATA_WIDTH-1:0] inst_o
);

    //stall
    always @(posedge clk_i) begin
        if (rst_i == 1) begin
            inst_addr_o <= 0;
            inst_o <= `NOP;
            predicted_next_pc_o <= 32'b0;
        end else if(flush_jump_i == 1'b1) begin
            inst_addr_o <= 0;
            inst_o <= `NOP;
            predicted_next_pc_o <= 32'b0;
        end else if (stall_i[1]==`STOP && stall_i[2]==`STOP) begin
            inst_addr_o <= inst_addr_o;
            inst_o <= inst_o;
            predicted_next_pc_o <= predicted_next_pc_o;
        end else if (stall_i[1]==`STOP && stall_i[2]==`NOSTOP) begin
            inst_addr_o <= 0;
            inst_o <= `NOP;
            predicted_next_pc_o <= 32'b0;
        end else begin
            inst_addr_o <= inst_addr_i;
            inst_o <= inst_i;
            predicted_next_pc_o <= predicted_next_pc_i;
        end//if
    end//always

endmodule