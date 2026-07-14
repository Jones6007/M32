/*
Copyright 2018 Embedded Microprocessor Benchmark Consortium (EEMBC)

Licensed under the Apache License, Version 2.0 (the "License");
you may not use this file except in compliance with the License.
You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

Unless required by applicable law or agreed to in writing, software
distributed under the License is distributed on an "AS IS" BASIS,
WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
See the License for the specific language governing permissions and
limitations under the License.

Original Author: Shay Gal-on
*/
#include "coremark.h"
#include "core_portme.h"
#include "uart16550.h"

#if VALIDATION_RUN
volatile ee_s32 seed1_volatile = 0x3415;
volatile ee_s32 seed2_volatile = 0x3415;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PERFORMANCE_RUN
volatile ee_s32 seed1_volatile = 0x0;
volatile ee_s32 seed2_volatile = 0x0;
volatile ee_s32 seed3_volatile = 0x66;
#endif
#if PROFILE_RUN
volatile ee_s32 seed1_volatile = 0x8;
volatile ee_s32 seed2_volatile = 0x8;
volatile ee_s32 seed3_volatile = 0x8;
#endif
volatile ee_s32 seed4_volatile = ITERATIONS;
volatile ee_s32 seed5_volatile = 0;

static CORETIMETYPE start_time_val;
static CORETIMETYPE stop_time_val;
static CORETIMETYPE start_instret_val;
static CORETIMETYPE stop_instret_val;

static ee_u64
u64_div_u64(ee_u64 numerator, ee_u64 denominator, ee_u64 *remainder)
{
    ee_u64 quotient = 0;
    ee_u64 rem = 0;
    int bit;

    for (bit = 63; bit >= 0; bit--)
    {
        rem = (rem << 1) | ((numerator >> bit) & 1u);
        if (rem >= denominator)
        {
            rem -= denominator;
            quotient |= ((ee_u64)1u << bit);
        }
    }

    if (remainder != NULL)
    {
        *remainder = rem;
    }
    return quotient;
}

CORETIMETYPE
barebones_clock(void)
{
    ee_u32 hi0;
    ee_u32 lo;
    ee_u32 hi1;

    do
    {
        __asm__ volatile("csrr %0, mcycleh" : "=r"(hi0));
        __asm__ volatile("csrr %0, mcycle" : "=r"(lo));
        __asm__ volatile("csrr %0, mcycleh" : "=r"(hi1));
    } while (hi0 != hi1);

    return (((CORETIMETYPE)hi0) << 32) | (CORETIMETYPE)lo;
}

static CORETIMETYPE
barebones_instret(void)
{
    ee_u32 hi0;
    ee_u32 lo;
    ee_u32 hi1;

    do
    {
        __asm__ volatile("csrr %0, minstreth" : "=r"(hi0));
        __asm__ volatile("csrr %0, minstret" : "=r"(lo));
        __asm__ volatile("csrr %0, minstreth" : "=r"(hi1));
    } while (hi0 != hi1);

    return (((CORETIMETYPE)hi0) << 32) | (CORETIMETYPE)lo;
}

void
start_time(void)
{
    start_time_val = barebones_clock();
    start_instret_val = barebones_instret();
}

void
stop_time(void)
{
    stop_instret_val = barebones_instret();
    stop_time_val = barebones_clock();
}

CORE_TICKS
get_time(void)
{
    return (CORE_TICKS)(stop_time_val - start_time_val);
}

secs_ret
time_in_secs(CORE_TICKS ticks)
{
    secs_ret secs = (secs_ret)u64_div_u64(ticks, CLOCKS_PER_SEC, NULL);

#ifdef COREMARK_SIM_SMOKE
    if (secs < (secs_ret)10)
    {
        secs = (secs_ret)10;
    }
#endif

    return secs;
}

ee_u32 default_num_contexts = 1;

static void
print_fixed3(ee_u64 milli)
{
    ee_u64 frac;
    ee_u64 whole = u64_div_u64(milli, 1000u, &frac);

    ee_printf("%lu.%03lu",
              (long unsigned)whole,
              (long unsigned)frac);
}

void
portable_init(core_portable *p, int *argc, char *argv[])
{
    uart_init();
    ee_printf("\nM32 CoreMark v1.0 bare-metal\n");
    ee_printf("Target: PYNQ-Z2 rv32im_zce, RVC enabled, 48 MHz\n");

    (void)argc;
    (void)argv;

    if (sizeof(ee_ptr_int) != sizeof(ee_u8 *))
    {
        ee_printf("ERROR! Please define ee_ptr_int to a type that holds a pointer!\n");
    }
    if (sizeof(ee_u32) != 4)
    {
        ee_printf("ERROR! Please define ee_u32 to a 32b unsigned type!\n");
    }
    p->portable_id = 1;
}

void
portable_fini(core_portable *p)
{
    CORE_TICKS ticks = get_time();
    ee_u64 iterations = (ee_u64)default_num_contexts * (ee_u64)seed4_volatile;

    if (ticks != 0u)
    {
        ee_u64 score_milli = u64_div_u64(iterations * (ee_u64)CLOCKS_PER_SEC * 1000u,
                                         ticks,
                                         NULL);
        ee_u64 mhz_milli = u64_div_u64(score_milli, 48u, NULL);

        ee_printf("CoreMark: ");
        print_fixed3(score_milli);
        ee_printf(" iters/sec  score=");
        print_fixed3(score_milli);
        ee_printf("  CoreMark/MHz=");
        print_fixed3(mhz_milli);
        ee_printf("\n");

        {
            ee_u64 instret = stop_instret_val - start_instret_val;
            if (instret != 0u)
            {
                ee_u64 cpi_milli = u64_div_u64((ee_u64)ticks * 1000u, instret, NULL);
                ee_printf("Perf: cycles=0x%08lx%08lx instret=0x%08lx%08lx CPI=",
                          (long unsigned)(ee_u32)(ticks >> 32),
                          (long unsigned)(ee_u32)ticks,
                          (long unsigned)(ee_u32)(instret >> 32),
                          (long unsigned)(ee_u32)instret);
                print_fixed3(cpi_milli);
                ee_printf("\n");
            }
        }
    }
    else
    {
        ee_printf("CoreMark: timer produced zero ticks\n");
    }

    p->portable_id = 0;
}
