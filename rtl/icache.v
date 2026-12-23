module icache (
    input wire clk_i,
    input wire rst_i,

    //from IF
    input wire        if_req_i,
    input wire [31:0] if_addr_i,

    //to IF
    output wire        if_valid_o,
    output wire [31:0] if_inst_o,

    //to bus
    output wire        bus_req_o,
    output wire [31:0] bus_addr_o,

    //from bus
    input wire        bus_gnt_i,
    input wire [31:0] bus_rdata_i
);

    //cache arrays
    reg [127:0] data_array [0:63];
    reg [21:0]  tag_array  [0:63];
    reg [63:0]  valid_array;

    //cache state
    localparam LOOKUP = 1'b0;
    localparam REFILL = 1'b1;

    reg        state;
    reg [31:0] refill_base;
    reg [1:0]  refill_word;
    reg [95:0] refill_data;

    //address split
    wire [21:0] tag;
    wire [5:0]  index;
    wire [1:0]  word_offset;
    wire        hit;
    wire        refill_start /* verilator public */;

    assign refill_start = !rst_i && (state == LOOKUP) && if_req_i && !hit;

    assign tag         = if_addr_i[31:10];
    assign index       = if_addr_i[9:4];
    assign word_offset = if_addr_i[3:2];

    //check hit
    assign hit = valid_array[index] && (tag_array[index] == tag);

    //send instruction to IF
    assign if_valid_o = !rst_i && if_req_i && (state == LOOKUP) && hit;
    assign if_inst_o  = if_valid_o
                      ? data_array[index][{word_offset, 5'b0} +: 32]
                      : 32'b0;

        //bus read
    assign bus_req_o  = !rst_i && (state == REFILL);
    assign bus_addr_o = refill_base + {28'b0, refill_word, 2'b00};

    //cache control
    always @(posedge clk_i) begin
        if (rst_i) begin
            state        <= LOOKUP;
            valid_array  <= 64'b0;
            refill_base  <= 32'b0;
            refill_word  <= 2'b0;
            refill_data  <= 96'b0;
        end else begin
            case (state)
                LOOKUP: begin
                    if (refill_start) begin
                        refill_base <= {if_addr_i[31:4], 4'b0};
                        refill_word <= 2'b0;
                        state       <= REFILL;
                    end
                end

                REFILL: begin
                    if (bus_gnt_i) begin
                        if (refill_word == 2'd3) begin
                            //save full line
                            data_array[refill_base[9:4]]  <= {bus_rdata_i, refill_data};
                            tag_array[refill_base[9:4]]   <= refill_base[31:10];
                            valid_array[refill_base[9:4]] <= 1'b1;
                            state <= LOOKUP;
                        end else begin
                            //save one word
                            refill_data[{refill_word, 5'b0} +: 32] <= bus_rdata_i;
                            refill_word <= refill_word + 2'd1;
                        end
                    end
                end
            endcase
        end
    end

endmodule