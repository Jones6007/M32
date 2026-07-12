#include "dhrystone.h"
#include "uart16550.h"

#define BENCH_CYCLES 0x80040fc0u
#define BENCH_RETIRED 0x80040fc4u
#define BENCH_CPI_X1000 0x80040fc8u
#define BENCH_START 0x80040fe0u
#define BENCH_STOP  0x80040fe4u

#ifndef REG
#define REG
#else
#undef REG
#define REG register
#endif

Rec_Pointer Ptr_Glob;
Rec_Pointer Next_Ptr_Glob;
int Int_Glob;
Boolean Bool_Glob;
char Ch_1_Glob;
char Ch_2_Glob;
int Arr_1_Glob[50];
int Arr_2_Glob[50][50];

static Rec_Type Ptr_Glob_Storage;
static Rec_Type Next_Ptr_Glob_Storage;
#ifndef DHRY_RUNS
#define DHRY_RUNS 500
#endif

static int Number_Of_Runs = DHRY_RUNS;

#ifdef DHRYSTONE_TIMER_ISR
extern volatile unsigned int tick_count;
#endif

/* Post-TX throttle between characters. Needed on real hardware; skipped in
 * simulation (DHRYSTONE_UART_PACE=0) where the ~6000-iteration busy loop per
 * character makes report printing take tens of millions of cycles when code
 * and stack live in AXI BRAM. Only affects report printing (after BENCH_STOP),
 * so the timed Dhrystone CPI window is unchanged. */
#ifndef DHRYSTONE_UART_PACE
#define DHRYSTONE_UART_PACE 1
#endif

static void uart_pace(void)
{
#if DHRYSTONE_UART_PACE
    volatile unsigned int count;
    for (count = 0; count < 6000u; count++) {
        __asm__ volatile ("");
    }
#endif
}

static void putc_uart_raw(char ch)
{
    unsigned int timeout = 200000u;

    while (((uart_read(UART_LSR) & UART_LSR_THRE) == 0u) && (timeout != 0u)) {
        timeout--;
    }
    uart_write(UART_THR, (unsigned int)(unsigned char)ch);
    uart_pace();
}

static void putc_uart(char ch)
{
    putc_uart_raw(ch);
    if (ch == '\n') {
        putc_uart_raw('\r');
    }
}

static void puts_uart(const char *str)
{
    while (*str != 0) {
        putc_uart(*str++);
    }
}

static void putu_uart(unsigned int value)
{
    char buf[10];
    int pos = 0;

    if (value == 0) {
        putc_uart('0');
        return;
    }

    while (value != 0) {
        buf[pos++] = (char)('0' + (value % 10u));
        value /= 10u;
    }
    while (pos != 0) {
        putc_uart(buf[--pos]);
    }
}

static void bench_mark(unsigned int addr)
{
    *(volatile unsigned int *)addr = 1u;
}

static void bench_store(unsigned int addr, unsigned int value)
{
    *(volatile unsigned int *)addr = value;
}

static unsigned int read_mcycle(void)
{
    unsigned int value;

    __asm__ volatile ("csrr %0, mcycle" : "=r"(value));
    return value;
}

static unsigned int read_minstret(void)
{
    unsigned int value;

    __asm__ volatile ("csrr %0, minstret" : "=r"(value));
    return value;
}

static void print_result(unsigned int cycles, unsigned int retired,
                         unsigned int cpi_x1000)
{
    puts_uart("Dhrystone result runs=");
    putu_uart((unsigned int)Number_Of_Runs);
    puts_uart(" cycles=");
    putu_uart(cycles);
    puts_uart(" retired=");
    putu_uart(retired);
    puts_uart(" cpi_x1000=");
    putu_uart(cpi_x1000);
    putc_uart('\n');
}

#ifdef DHRYSTONE_TIMER_ISR
static void print_timer_ticks(void)
{
    puts_uart("Timer ticks=");
    putu_uart(tick_count);
    putc_uart('\n');
}
#endif

static void print_dhrystone_summary(One_Fifty int_1_loc,
                                    One_Fifty int_2_loc,
                                    One_Fifty int_3_loc,
                                    Enumeration enum_loc)
{
    puts_uart("Dhrystone Benchmark, Version 2.1\n");
    puts_uart("Program compiled without 'register' attribute\n");
    puts_uart("Execution starts, ");
    putu_uart((unsigned int)Number_Of_Runs);
    puts_uart(" runs through Dhrystone\n");
    puts_uart("Execution ends\n");
    puts_uart("Final values of the variables used in the benchmark:\n");
    puts_uart("Int_Glob: ");
    putu_uart((unsigned int)Int_Glob);
    puts_uart(" should be: 5\n");
    puts_uart("Bool_Glob: ");
    putu_uart((unsigned int)Bool_Glob);
    puts_uart(" should be: 1\n");
    puts_uart("Ch_1_Glob: ");
    putc_uart(Ch_1_Glob);
    puts_uart(" should be: A\n");
    puts_uart("Ch_2_Glob: ");
    putc_uart(Ch_2_Glob);
    puts_uart(" should be: B\n");
    puts_uart("Arr_1_Glob[8]: ");
    putu_uart((unsigned int)Arr_1_Glob[8]);
    puts_uart(" should be: 7\n");
    puts_uart("Arr_2_Glob[8][7]: ");
    putu_uart((unsigned int)Arr_2_Glob[8][7]);
    puts_uart(" should be: Number_Of_Runs + 10\n");
    puts_uart("Ptr_Glob->variant.var_1.Int_Comp: ");
    putu_uart((unsigned int)Ptr_Glob->variant.var_1.Int_Comp);
    puts_uart(" should be: 17\n");
    puts_uart("Next_Ptr_Glob->variant.var_1.Int_Comp: ");
    putu_uart((unsigned int)Next_Ptr_Glob->variant.var_1.Int_Comp);
    puts_uart(" should be: 18\n");
    puts_uart("Int_1_Loc: ");
    putu_uart((unsigned int)int_1_loc);
    puts_uart(" should be: 5\n");
    puts_uart("Int_2_Loc: ");
    putu_uart((unsigned int)int_2_loc);
    puts_uart(" should be: 13\n");
    puts_uart("Int_3_Loc: ");
    putu_uart((unsigned int)int_3_loc);
    puts_uart(" should be: 7\n");
    puts_uart("Enum_Loc: ");
    putu_uart((unsigned int)enum_loc);
    puts_uart(" should be: 1\n");
}

int main(void)
{
    One_Fifty Int_1_Loc;
    REG One_Fifty Int_2_Loc;
    One_Fifty Int_3_Loc;
    REG char Ch_Index;
    Enumeration Enum_Loc;
    Str_30 Str_1_Loc;
    Str_30 Str_2_Loc;
    REG int Run_Index;
    unsigned int cycle_start;
    unsigned int cycle_stop;
    unsigned int instret_start;
    unsigned int instret_stop;
    unsigned int cycles;
    unsigned int retired;
    unsigned int cpi_x1000;

    uart_init();

    Next_Ptr_Glob = &Next_Ptr_Glob_Storage;
    Ptr_Glob = &Ptr_Glob_Storage;

    Ptr_Glob->Ptr_Comp = Next_Ptr_Glob;
    Ptr_Glob->Discr = Ident_1;
    Ptr_Glob->variant.var_1.Enum_Comp = Ident_3;
    Ptr_Glob->variant.var_1.Int_Comp = 40;
    strcpy(Ptr_Glob->variant.var_1.Str_Comp,
           "DHRYSTONE PROGRAM, SOME STRING");
    strcpy(Str_1_Loc, "DHRYSTONE PROGRAM, 1'ST STRING");

    Arr_2_Glob[8][7] = 10;

    cycle_start = read_mcycle();
    instret_start = read_minstret();
    bench_mark(BENCH_START);

    for (Run_Index = 1; Run_Index <= Number_Of_Runs; ++Run_Index) {
        Proc_5();
        Proc_4();
        Int_1_Loc = 2;
        Int_2_Loc = 3;
        strcpy(Str_2_Loc, "DHRYSTONE PROGRAM, 2'ND STRING");
        Enum_Loc = Ident_2;
        Bool_Glob = !Func_2(Str_1_Loc, Str_2_Loc);

        while (Int_1_Loc < Int_2_Loc) {
            Int_3_Loc = 5 * Int_1_Loc - Int_2_Loc;
            Proc_7(Int_1_Loc, Int_2_Loc, &Int_3_Loc);
            Int_1_Loc += 1;
        }

        Proc_8(Arr_1_Glob, Arr_2_Glob, Int_1_Loc, Int_3_Loc);
        Proc_1(Ptr_Glob);

        for (Ch_Index = 'A'; Ch_Index <= Ch_2_Glob; ++Ch_Index) {
            if (Enum_Loc == Func_1(Ch_Index, 'C')) {
                Proc_6(Ident_1, &Enum_Loc);
                strcpy(Str_2_Loc, "DHRYSTONE PROGRAM, 3'RD STRING");
                Int_2_Loc = Run_Index;
                Int_Glob = Run_Index;
            }
        }

        Int_2_Loc = Int_2_Loc * Int_1_Loc;
        Int_1_Loc = Int_2_Loc / Int_3_Loc;
        Int_2_Loc = 7 * (Int_2_Loc - Int_3_Loc) - Int_1_Loc;
        Proc_2(&Int_1_Loc);
    }

    bench_mark(BENCH_STOP);
    cycle_stop = read_mcycle();
    instret_stop = read_minstret();

    cycles = cycle_stop - cycle_start;
    retired = instret_stop - instret_start;
    cpi_x1000 = (retired == 0u) ? 0u : ((cycles * 1000u) / retired);
    bench_store(BENCH_CYCLES, cycles);
    bench_store(BENCH_RETIRED, retired);
    bench_store(BENCH_CPI_X1000, cpi_x1000);

    if ((Int_Glob != 5) || (Bool_Glob != 1) ||
        (Ch_1_Glob != 'A') || (Ch_2_Glob != 'B') ||
        (Arr_1_Glob[8] != 7) ||
        (Arr_2_Glob[8][7] != Number_Of_Runs + 10) ||
        (Ptr_Glob->variant.var_1.Enum_Comp != Ident_3) ||
        (Ptr_Glob->variant.var_1.Int_Comp != 17) ||
        (Next_Ptr_Glob->variant.var_1.Enum_Comp != Ident_2) ||
        (Next_Ptr_Glob->variant.var_1.Int_Comp != 18) ||
        (Int_1_Loc != 5) || (Int_2_Loc != 13) ||
        (Int_3_Loc != 7) || (Enum_Loc != Ident_2) ||
        (strcmp(Str_1_Loc, "DHRYSTONE PROGRAM, 1'ST STRING") != 0) ||
        (strcmp(Str_2_Loc, "DHRYSTONE PROGRAM, 2'ND STRING") != 0)) {
        puts_uart("Dhrystone check failed\n");
        return 1;
    }

    print_dhrystone_summary(Int_1_Loc, Int_2_Loc, Int_3_Loc, Enum_Loc);
    puts_uart("Dhrystone check passed\n");
    print_result(cycles, retired, cpi_x1000);
#ifdef DHRYSTONE_TIMER_ISR
    print_timer_ticks();
#endif
    return 0;
}
