`include "defines.v"

module test_top(

    input  wire          clk_i,
    input  wire          rst_i,

    output reg           halt_o

);

   localparam int NrDevices = 2;
   localparam int NrHosts = 2;
   localparam int MemSize = 32'h200000;
   localparam int MemAddrWidth = 21;

   `define     HOST_CORE_PORT 0
   `define     DEV_RAM        0
   `define     DEV_CONSOLE    1
   `define     HOST_ICACHE    1
   

    // host and device signals
    wire                        host_req[NrHosts];
    wire                        host_gnt[NrHosts];
    wire [`ADDR_WIDTH-1:0]      host_addr[NrHosts];
    wire                        host_we[NrHosts];
    wire [`DATA_WIDTH-1:0]      host_wdata[NrHosts];
    wire [`DATA_WIDTH-1:0]      host_rdata[NrHosts];
    wire [3:0] host_wmask   [NrHosts];

    // devices (slaves)
    wire                        device_req[NrDevices];
    wire [`ADDR_WIDTH-1:0]      device_addr[NrDevices];
    wire                        device_we[NrDevices];
    wire [`DATA_WIDTH-1:0]      device_wdata[NrDevices];
    wire [`DATA_WIDTH-1:0]      device_rdata[NrDevices];
    wire [3:0] device_wmask [NrDevices];

    // Device address mapping
    wire [`ADDR_WIDTH-1:0] cfg_device_addr_base [NrDevices];
    wire [`ADDR_WIDTH-1:0] cfg_device_addr_mask [NrDevices];

    assign cfg_device_addr_base[`DEV_RAM] = 32'h000000;
    assign cfg_device_addr_mask[`DEV_RAM] = ~32'h1FFFFF; // 2 MB
    assign cfg_device_addr_base[`DEV_CONSOLE] = 32'h200000;
    assign cfg_device_addr_mask[`DEV_CONSOLE] = ~32'hFFFFF; // 1 MB
   
    bus #(
        .NrDevices    ( NrDevices ),
        .NrHosts      ( NrHosts   ),
        .DataWidth    ( `DATA_WIDTH ),
        .AddressWidth ( `ADDR_WIDTH )
    ) u_bus (
        .clk_i               (clk_i),
        .rst_i               (rst_i),

        .host_req_i          (host_req     ),
        .host_gnt_o          (host_gnt     ),
        .host_addr_i         (host_addr    ),
        .host_we_i           (host_we      ),
        .host_wdata_i        (host_wdata   ),
        .host_rdata_o        (host_rdata   ),

        .device_req_o        (device_req   ),
        .device_addr_o       (device_addr  ),
        .device_we_o         (device_we    ),
        .device_wdata_o      (device_wdata ),
        .device_rdata_i      (device_rdata ),

        .host_wmask_i   (host_wmask),
        .device_wmask_o (device_wmask),

        .cfg_device_addr_base,
        .cfg_device_addr_mask
    );


	
    dpram dpram0 (
        .clk_i     (clk_i),
        .rst_i     (rst_i),

        .inst_ce_i (1'b0),
        .pc_i      (32'b0),
        .inst_o    (),

        .ce_i   (device_req[`DEV_RAM]),
        .addr_i (device_addr[`DEV_RAM]),
        .we_i   (device_we[`DEV_RAM]),
        .data_i (device_wdata[`DEV_RAM]),
        .data_o (device_rdata[`DEV_RAM]),

        .wmask_i (device_wmask[`DEV_RAM])
    );


    wire inst_ce_o;
    wire[`ADDR_WIDTH-1:0] pc_o /* verilator public */;
    wire[`DATA_WIDTH-1:0] inst_o;
    
    wire icache_valid /* verilator public */;
    wire icache_bus_read /* verilator public */;
    assign icache_bus_read = host_req[`HOST_ICACHE] && host_gnt[`HOST_ICACHE];

    assign host_we[`HOST_ICACHE]    = 1'b0;
    assign host_wdata[`HOST_ICACHE] = 32'b0;
    assign host_we[`HOST_ICACHE]    = 1'b0;     // existing
    assign host_wdata[`HOST_ICACHE] = 32'b0;    // existing
    assign host_wmask[`HOST_ICACHE] = 4'b0000;  // add this

    icache icache0 (
        .clk_i       (clk_i),
        .rst_i       (rst_i),

        .if_req_i    (inst_ce_o),
        .if_addr_i   (pc_o),
        .if_valid_o  (icache_valid),
        .if_inst_o   (inst_o),

        .bus_req_o   (host_req[`HOST_ICACHE]),
        .bus_addr_o  (host_addr[`HOST_ICACHE]),
        .bus_gnt_i   (host_gnt[`HOST_ICACHE]),
        .bus_rdata_i (host_rdata[`HOST_ICACHE])
    );

    //from MEM
    wire        dcache_req;
    wire        dcache_we /* verilator public */;
    wire [31:0] dcache_addr /* verilator public */;
    wire [31:0] dcache_wdata /* verilator public */;
    wire [3:0]  dcache_wmask /* verilator public */;

    //to MEM
    wire        dcache_done /* verilator public */;
    wire [31:0] dcache_rdata /* verilator public */;

    wire dcache_bus_beat /* verilator public */;
    assign dcache_bus_beat = host_req[`HOST_CORE_PORT] && host_gnt[`HOST_CORE_PORT];

    dcache dcache0 (
        .clk_i       (clk_i),
        .rst_i       (rst_i),

        //MEM side
        .mem_req_i   (dcache_req),
        .mem_addr_i  (dcache_addr),
        .mem_we_i    (dcache_we),
        .mem_wdata_i (dcache_wdata),
        .mem_wmask_i (dcache_wmask),
        .mem_done_o  (dcache_done),
        .mem_rdata_o (dcache_rdata),

        //bus side
        .bus_req_o   (host_req[`HOST_CORE_PORT]),
        .bus_addr_o  (host_addr[`HOST_CORE_PORT]),
        .bus_we_o    (host_we[`HOST_CORE_PORT]),
        .bus_wdata_o (host_wdata[`HOST_CORE_PORT]),
        .bus_wmask_o (host_wmask[`HOST_CORE_PORT]),
        .bus_gnt_i   (host_gnt[`HOST_CORE_PORT]),
        .bus_rdata_i (host_rdata[`HOST_CORE_PORT])
    );

    core_top core_top0(
		.clk_i(clk_i),
		.rst_i(rst_i),        
        
        .rom_addr_o (pc_o),
        .rom_ce_o   (inst_ce_o),
        .rom_data_i (inst_o),
        .rom_valid_i(icache_valid),

        .ram_ce_o    (dcache_req),
        .ram_addr_o  (dcache_addr),
        .ram_we_o    (dcache_we),
        .ram_wdata_o (dcache_wdata),
        .ram_wmask_o (dcache_wmask),
        .ram_rdata_i (dcache_rdata),
        .ram_done_i  (dcache_done)
	);

    assign device_rdata[`DEV_CONSOLE] = 32'b0;

    console #(
        .LogName("./log/console.log")
    ) console0 (
        .clk_i   (clk_i),
        .rst_i   (rst_i),
        .req_i   (device_req[`DEV_CONSOLE]),
        .we_i    (device_we[`DEV_CONSOLE]),
        .addr_i  (device_addr[`DEV_CONSOLE]),
        .wdata_i (device_wdata[`DEV_CONSOLE]),
        .halt_o  (halt_o)
    );
endmodule