#include <stdio.h>
#include <string>
#include <vector>
#include <assert.h>
#include "Vtest_top.h"
#include "Vtest_top__Syms.h"
#include "verilated_vcd_c.h"

#define MAX_SIM_CYCLE 200
vluint64_t main_time = 0; 

using namespace std;
void sim_mem_load_bin(Vtest_top_dpram* rom, string filename);
uint32_t sim_regs_read(Vtest_top_regfile* regs,uint32_t addr);


double sc_time_stamp()
 {
     return (main_time);
 }

struct ICacheTrace {
    struct Row {
        uint32_t pc;
        bool miss;
        unsigned bus_reads;
    };

    static constexpr unsigned row_limit = 16;
    vector<Row> rows;
    unsigned hits = 0;
    unsigned misses = 0;
    unsigned bus_reads = 0;
    int refill_row = -1;
    bool retry = false;
    uint32_t retry_pc = 0;

    void sample(Vtest_top* top)
    {
        auto* soc = top->test_top;
        auto* core = soc->core_top0;
        const uint32_t pc = soc->pc_o;
        const bool flush = core->ctrl_flush_jump_o;
        if (soc->icache0->refill_start) {
            ++misses;
            refill_row = -1;
            if (rows.size() < row_limit) {
                refill_row = static_cast<int>(rows.size());
                rows.push_back({pc, true, 0});
            }
            retry = true;
            retry_pc = pc;
        }
        if (soc->icache_bus_read) {
            ++bus_reads;
            if (refill_row >= 0)
                ++rows[refill_row].bus_reads;
        }
        if (flush) {
            retry = false;
        } else if (soc->icache_valid && !(core->ctrl_stall_o & 0x2)) {
            if (!retry || pc != retry_pc) {
                ++hits;
                if (rows.size() < row_limit)
                    rows.push_back({pc, false, 0});
            }
            retry = false;
        }
    }

    void print() const
    {
        printf("\nI-CACHE TRACE (first %u lookups)\n", row_limit);
        printf("PC        INDEX  TAG     WORD  RESULT  BUS READS\n");
        for (const auto& row : rows) {
            printf("%08x  %5u  %06x  %4u  %-6s  %9u\n",
                   row.pc, (row.pc >> 4) & 63, row.pc >> 10,
                   (row.pc >> 2) & 3, row.miss ? "MISS" : "HIT", row.bus_reads);
        }
        printf("I-CACHE TOTAL: %u hits, %u misses, %u bus reads\n",
               hits, misses, bus_reads);
    }
};

struct DCacheTrace {
    struct Row {
        const char* op;
        uint32_t addr;
        const char* result;
        uint32_t data;
        unsigned mask;
        unsigned reads;
        unsigned writes;
    };

    vector<Row> rows;
    static constexpr unsigned row_limit = 16;
    unsigned hits = 0;
    unsigned misses = 0;
    unsigned bypasses = 0;
    unsigned bus_reads = 0;
    unsigned bus_writes = 0;
    unsigned request_reads = 0;

    void sample(Vtest_top* top)
    {
        auto* soc = top->test_top;
        const bool write = soc->dcache_we;
        if (soc->dcache_bus_beat) {
            if (write) {
                ++bus_writes;
            } else {
                ++bus_reads;
                ++request_reads;
            }
        }
        if (!soc->dcache_done)
            return;

        const bool bypass = !soc->dcache0->is_ram;
        const bool miss = !bypass && (write ? !soc->dcache0->hit : request_reads != 0);
        const unsigned mask = soc->dcache_wmask;
        const char* op = write ? (mask == 15 ? "SW" : (mask == 3 || mask == 12 ? "SH" : "SB"))
                               : "READ";
        const char* result = bypass ? "BYPASS" : (miss ? "MISS" : "HIT");

        if (rows.size() < row_limit) {
            rows.push_back({op, soc->dcache_addr, result,
                            write ? soc->dcache_wdata : soc->dcache_rdata,
                            write ? mask : 0, request_reads, unsigned(write)});
        }
        if (bypass)
            ++bypasses;
        else if (miss)
            ++misses;
        else
            ++hits;
        request_reads = 0;
    }

    void print() const
    {
        printf("\nD-CACHE TRACE (first %u accesses)\n", row_limit);
        printf("OP    ADDR      INDEX  TAG     RESULT  DATA      MASK  BUS_RD  BUS_WR\n");
        for (const auto& row : rows) {
            printf("%-4s  %08x  %5u  %06x  %-6s  %08x  %4x  %6u  %6u\n",
                   row.op, row.addr, (row.addr >> 4) & 63, row.addr >> 10,
                   row.result, row.data, row.mask, row.reads, row.writes);
        }
        printf("D-CACHE TOTAL: %u hits, %u misses, %u bypasses, %u bus reads, %u bus writes\n",
               hits, misses, bypasses, bus_reads, bus_writes);
    }
};

void one_cycle(Vtest_top *top, VerilatedVcdC* tfp, ICacheTrace* cache_trace = nullptr,
               DCacheTrace* data_trace = nullptr)
 {
        top->clk_i = 0;
        top->eval ();
        main_time += 5;
        tfp->dump(main_time);
        if (cache_trace)
            cache_trace->sample(top);
        if (data_trace)
            data_trace->sample(top);
        top->clk_i = 1;
        top->eval ();
        main_time += 5;
        tfp->dump(main_time);
 }

int main(int argc,char **argv)
{
    Verilated::commandArgs(argc,argv);
    Verilated::traceEverOn(true); 

    if (argc < 2) {
        printf("Please provide riscv test elf file\n");
        return -1;
    }

    VerilatedVcdC* tfp = new VerilatedVcdC(); 

    //Vinst_fetch *top = new Vinst_fetch("top");
    Vtest_top *top = new Vtest_top("top");
    top->trace(tfp, 0);
    tfp->open("wave.vcd"); 

    sim_mem_load_bin(top->test_top->dpram0, string(argv[1]));


    top->rst_i = 1;
    for (int i = 0 ; i < 5 ; i ++){
        one_cycle(top, tfp);
    }
    top->rst_i = 0;    

    ICacheTrace cache_trace;
    DCacheTrace data_trace;
    while(!Verilated::gotFinish()) {
        one_cycle(top, tfp, &cache_trace, &data_trace);
        int x = top->halt_o;
        if (x==1)
            break;
        //printf("halt=%d\n", x);
    }
    
    for( int i=0; i<MAX_SIM_CYCLE;i++) {
        one_cycle(top, tfp);
    }
    cache_trace.print();
    data_trace.print();

    int a0 = sim_regs_read(top->test_top->core_top0->regfile0, 10);
    printf("\n");
    if (a0) { 
        printf("FAIL %d\n",a0);
    } else
        printf("PASS\n");

    for (int i=0; i<32;i++) {
        int x = sim_regs_read(top->test_top->core_top0->regfile0, i);        
        printf("x%02d = %08x ", i, x);
        if (i%4==3) printf("\n");
    }
    
     top->final();
     tfp->close();
     delete top;
     return 0;
}

