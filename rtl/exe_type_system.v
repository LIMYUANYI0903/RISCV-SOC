`include "defines.v"

module exe_type_system (
    input  wire [2:0]              funct3_i,
    input  wire [`DATA_WIDTH-1:0] op1_i,
    input  wire [`DATA_WIDTH-1:0] csr_rdata_i,
    output reg  [`DATA_WIDTH-1:0] reg_wdata_o,
    output reg  [`DATA_WIDTH-1:0] csr_wdata_o
);

    always @(*) begin
        reg_wdata_o = `ZERO;
        csr_wdata_o = `ZERO;

        case (funct3_i)
            `INST_CSRRW: begin
                reg_wdata_o = csr_rdata_i;
                csr_wdata_o = op1_i;
            end
            default: begin
            end
        endcase
    end

endmodule
