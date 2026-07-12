#include <stdint.h>
#include "uart16550.h"

#define XIP_BASE    0x20000000u
#define PASS_MAGIC  0x80040ff0u

#define IMAGE_MAGIC 0x4459324du
#define IMAGE_VERSION 2u
#define MAX_SEGMENTS 8u
#define SEGMENT_FLAG_ZERO 1u

struct image_header {
    uint32_t magic;
    uint32_t version;
    uint32_t entry;
    uint32_t stack_top;
    uint32_t segment_count;
    uint32_t reserved0;
    uint32_t reserved1;
    uint32_t reserved2;
};

struct image_segment {
    uint32_t dst;
    uint32_t size;
    uint32_t flash_off;
    uint32_t flags;
};

static void mark(uint32_t value)
{
    *(volatile uint32_t *)PASS_MAGIC = value;
}

static void uart_pace(void)
{
    volatile uint32_t count;
    for (count = 0; count < 6000u; count++) {
        __asm__ volatile ("");
    }
}

static void putc_uart(char ch)
{
    uint32_t timeout = 200000u;

    while (((uart_read(UART_LSR) & UART_LSR_THRE) == 0u) && (timeout != 0u)) {
        timeout--;
    }
    uart_write(UART_THR, (uint32_t)(uint8_t)ch);
    uart_pace();
}

static uint32_t load32_xip(uint32_t flash_off)
{
    return *(volatile const uint32_t *)(XIP_BASE + flash_off);
}

static void copy_from_xip(uint32_t dst, uint32_t flash_off, uint32_t size)
{
    uint8_t *out = (uint8_t *)dst;
    uint32_t pos;

    for (pos = 0; pos < size; pos += 4u) {
        uint32_t word = load32_xip(flash_off + pos);
        uint32_t left = size - pos;
        out[pos + 0u] = (uint8_t)word;
        if (left > 1u) out[pos + 1u] = (uint8_t)(word >> 8);
        if (left > 2u) out[pos + 2u] = (uint8_t)(word >> 16);
        if (left > 3u) out[pos + 3u] = (uint8_t)(word >> 24);
    }
}

static void zero_mem(uint32_t dst, uint32_t size)
{
    uint8_t *out = (uint8_t *)dst;
    uint32_t pos;
    for (pos = 0; pos < size; pos++) {
        out[pos] = 0u;
    }
}

static void fail(uint32_t code)
{
    mark(code);
    for (;;) {
    }
}

static void jump_to_main(uint32_t entry, uint32_t stack_top)
{
    __asm__ volatile (
        "mv sp, %0\n"
        "jalr ra, 0(%1)\n"
        "li t0, 0x80040ff0\n"
        "li t1, 1\n"
        "beqz a0, 1f\n"
        "li t1, 0xdead\n"
        "1:\n"
        "sw t1, 0(t0)\n"
        "2:\n"
        "j 2b\n"
        :
        : "r"(stack_top), "r"(entry)
        : "ra", "t0", "t1", "memory"
    );
}

void boot_main(void)
{
    struct image_header header;
    struct image_segment segment;
    uint32_t *header_words = (uint32_t *)&header;
    uint32_t *segment_words = (uint32_t *)&segment;
    uint32_t idx;
    uint32_t word_idx;

    uart_init();

    mark(0xb001u);
    mark(0xb002u);
    for (idx = 0; idx < sizeof(header) / sizeof(uint32_t); idx++) {
        header_words[idx] = load32_xip(idx * 4u);
    }

    if (header.magic != IMAGE_MAGIC) {
        fail(0xdead0001u);
    }
    if (header.version != IMAGE_VERSION) {
        fail(0xdead0002u);
    }
    if ((header.segment_count == 0u) || (header.segment_count > MAX_SEGMENTS)) {
        fail(0xdead0003u);
    }
    mark(0xb003u);

    for (idx = 0; idx < header.segment_count; idx++) {
        uint32_t segment_off = sizeof(header) + (idx * sizeof(segment));
        for (word_idx = 0; word_idx < sizeof(segment) / sizeof(uint32_t); word_idx++) {
            segment_words[word_idx] = load32_xip(segment_off + (word_idx * 4u));
        }
        if ((segment.flags & SEGMENT_FLAG_ZERO) != 0u) {
            zero_mem(segment.dst, segment.size);
        } else {
            copy_from_xip(segment.dst, segment.flash_off, segment.size);
        }
        mark(0xb004u + idx);
    }

    jump_to_main(header.entry, header.stack_top);
}
