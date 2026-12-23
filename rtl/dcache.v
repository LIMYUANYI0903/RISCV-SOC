module dcache (
    input wire clk_i,
    input wire rst_i,

    //from MEM
    input wire        mem_req_i,
    input wire [31:0] mem_addr_i,
    input wire        mem_we_i,
    input wire [31:0] mem_wdata_i,
    input wire [3:0] mem_wmask_i,

    //to MEM
    output wire        mem_done_o,
    output wire [31:0] mem_rdata_o,

    //to bus
    output wire        bus_req_o,
    output wire [31:0] bus_addr_o,
    output wire        bus_we_o,
    output wire [31:0] bus_wdata_o,
    output wire [3:0] bus_wmask_o,

    //from bus
    input wire         bus_gnt_i,
    input wire  [31:0] bus_rdata_i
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
    wire        hit /* verilator public */;

    assign tag         = mem_addr_i[31:10];
    assign index       = mem_addr_i[9:4];
    assign word_offset = mem_addr_i[3:2];

    //check hit
    assign hit = valid_array[index] && (tag_array[index] == tag);

    //send data to MEM
    //store request
    wire store_req;
    wire store_done;

    assign store_req  = !rst_i && (state == LOOKUP) && mem_req_i && mem_we_i;
    assign store_done = store_req && bus_gnt_i;
    
    //address range
    wire is_ram /* verilator public */;
    wire bypass_read;
    wire read_hit;

    assign is_ram = (mem_addr_i[31:21] == 11'b0);

    assign bypass_read = !rst_i && (state == LOOKUP) &&
                         mem_req_i && !mem_we_i && !is_ram;

    assign read_hit = !rst_i && (state == LOOKUP) &&
                      mem_req_i && !mem_we_i && is_ram && hit;

       //to MEM
    assign mem_done_o = store_done ||
                        (bypass_read && bus_gnt_i) ||
                        read_hit;

    assign mem_rdata_o = read_hit
                       ? data_array[index][{word_offset, 5'b0} +: 32]
                       : ((bypass_read && bus_gnt_i) ? bus_rdata_i : 32'b0);

    //to bus
    assign bus_req_o   = store_req || bypass_read ||
                         (!rst_i && (state == REFILL));
    assign bus_we_o    = store_req;
    assign bus_addr_o  = (store_req || bypass_read)
                         ? mem_addr_i
                         : refill_base + {28'b0, refill_word, 2'b00};
    assign bus_wdata_o = store_req ? mem_wdata_i : 32'b0;
    assign bus_wmask_o = store_req ? mem_wmask_i : 4'b0000;

    //merge store bytes
    wire [31:0] store_mask;
    wire [31:0] old_word;
    wire [31:0] merged_word;

    assign store_mask = {
        {8{mem_wmask_i[3]}},
        {8{mem_wmask_i[2]}},
        {8{mem_wmask_i[1]}},
        {8{mem_wmask_i[0]}}
    };

    assign old_word = data_array[index][{word_offset, 5'b0} +: 32];
    assign merged_word = (old_word & ~store_mask) |
                         (mem_wdata_i & store_mask);

    //cache control
    always @(posedge clk_i) begin
        if (rst_i) begin
            state       <= LOOKUP;
            valid_array <= 64'b0;
            refill_base <= 32'b0;
            refill_word <= 2'b0;
            refill_data <= 96'b0;
        end else begin
            case (state)
                LOOKUP: begin
                    if (store_done && is_ram && hit) begin
                        //update cached word
                        data_array[index][{word_offset, 5'b0} +: 32] <= merged_word;
                    end else if (mem_req_i && !mem_we_i && is_ram && !hit) begin
                        //start read refill
                        refill_base <= {mem_addr_i[31:4], 4'b0};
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
