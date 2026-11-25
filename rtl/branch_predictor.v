`include "defines.v"

module branch_predictor(
    input wire clk_i,
    input wire rst_i,

    // from IF
    input wire[`ADDR_WIDTH-1:0] if_pc_i,
    input wire[`DATA_WIDTH-1:0] if_inst_i,

    // from EX
    input wire[`ADDR_WIDTH-1:0] exe_pc_i,
    input wire[`DATA_WIDTH-1:0] exe_inst_i,
    input wire[`ADDR_WIDTH-1:0] exe_predicted_next_pc_i,
    input wire exe_taken_i,
    input wire[`ADDR_WIDTH-1:0] exe_target_i,

    // to IF
    output wire[`ADDR_WIDTH-1:0] predicted_next_pc_o,

    // EX result and recovery
    output wire[`ADDR_WIDTH-1:0] actual_next_pc_o,
    output wire mispredict_o,
    output wire redirect_o,
    output wire[`ADDR_WIDTH-1:0] redirect_pc_o
);

    reg [1:0] bht [0:15];
    integer i;

    wire predict_taken;
    wire exe_is_branch;
    wire[`ADDR_WIDTH-1:0] branch_imm;

    // BHT query: use the current IF PC
    assign predict_taken = bht[if_pc_i[5:2]][1];

    // Only conditional branches update the BHT
    assign exe_is_branch =
        (exe_inst_i[6:0] == `INST_TYPE_B);

    // BHT update: use the resolved EX branch
    always @(posedge clk_i) begin
        if (rst_i) begin
            for (i = 0; i < 16; i = i + 1) begin
                bht[i] <= 2'b01;
            end
        end else if (exe_is_branch) begin
            if (exe_taken_i) begin
                if (bht[exe_pc_i[5:2]] != 2'b11)
                    bht[exe_pc_i[5:2]]
                        <= bht[exe_pc_i[5:2]] + 2'b01;
            end else begin
                if (bht[exe_pc_i[5:2]] != 2'b00)
                    bht[exe_pc_i[5:2]]
                        <= bht[exe_pc_i[5:2]] - 2'b01;
            end
        end
    end

    // IF: extract and sign-extend the branch offset
    assign branch_imm =
        {{20{if_inst_i[31]}}, if_inst_i[7],
         if_inst_i[30:25], if_inst_i[11:8], 1'b0};

    // IF: select the predicted next PC
    assign predicted_next_pc_o =
        ((if_inst_i[6:0] == `INST_TYPE_B) && predict_taken)
        ? (if_pc_i + branch_imm)
        : (if_pc_i + 32'd4);

    // EX: determine the actual next PC
    assign actual_next_pc_o =
        exe_taken_i
        ? exe_target_i
        : (exe_pc_i + 32'd4);

    // EX: check this instruction's original prediction
    assign mispredict_o =
        !rst_i &&
        exe_is_branch &&
        (exe_predicted_next_pc_i != actual_next_pc_o);

    // Branch: redirect only on misprediction.
    // JAL/JALR: retain the existing redirect behavior.
    assign redirect_o =
        mispredict_o ||
        (!exe_is_branch && exe_taken_i);

    assign redirect_pc_o =
        exe_is_branch
        ? actual_next_pc_o
        : exe_target_i;

endmodule