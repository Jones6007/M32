#include <stdint.h>
#include "m32_crc32.h"
#include "uart16550.h"

#define SPI_CTRL    0x10002000u
#define BOOT_CLK_DIV 4u
#define XIP_BASE    0x20000000u
#define PASS_MAGIC  0x80040ff0u

#define IMAGE_MAGIC 0x4459324du
#define IMAGE_VERSION 3u
#define IMAGE_HEADER_SIZE 32u
#define IMAGE_SEGMENT_SIZE 16u
#define IMAGE_CRC_OFFSET 0x14u
#define IMAGE_MAX_BYTES (16u * 1024u * 1024u)
#define MAX_SEGMENTS 8u
#define SEGMENT_FLAG_ZERO 1u

struct image_header {
    uint32_t magic;
    uint32_t version;
    uint32_t entry;
    uint32_t stack_top;
    uint32_t segment_count;
    uint32_t crc32;
    uint32_t payload_len;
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

static void uart_puts(const char *text)
{
    while (*text != '\0') {
        putc_uart(*text);
        text++;
    }
}

static uint32_t load32_xip(uint32_t flash_off)
{
    return *(volatile const uint32_t *)(XIP_BASE + flash_off);
}

static void set_xip_mode(uint32_t width)
{
    *(volatile uint32_t *)SPI_CTRL = BOOT_CLK_DIV | (width << 16);
}

static uint32_t select_xip_mode(void)
{
    uint32_t width;

    for (width = 2u; width != 0xffffffffu; width--) {
        set_xip_mode(width);
        if (load32_xip(0u) == IMAGE_MAGIC) {
            return width;
        }
    }

    set_xip_mode(0u);
    return 0u;
}

static void print_xip_mode(uint32_t width)
{
    static const char digits[3] = { '1', '2', '4' };

    uart_puts("BOOT: XIP x");
    putc_uart(digits[width]);
    uart_puts("\r\n");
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

static uint32_t image_crc32(uint32_t payload_len)
{
    uint32_t crc = M32_CRC32_INIT;
    uint32_t off;

    for (off = 0u; off < payload_len; off += 4u) {
        uint32_t word = load32_xip(off);
        if (off == IMAGE_CRC_OFFSET) {
            word = 0u;
        }
        crc = m32_crc32_update_word_le(crc, word);
    }

    return crc ^ M32_CRC32_FINAL_XOR;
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
    uint32_t min_payload_len;
    uint32_t crc32;

    uart_init();

    mark(0xb001u);
    print_xip_mode(select_xip_mode());
    mark(0xb002u);
    for (idx = 0u; idx < sizeof(header) / sizeof(uint32_t); idx++) {
        header_words[idx] = load32_xip(idx * 4u);
    }

    if (header.magic != IMAGE_MAGIC) {
        uart_puts("BOOT: BAD MAGIC\r\n");
        fail(0xdead0001u);
    }
    if (header.version != IMAGE_VERSION) {
        uart_puts("BOOT: BAD VERSION\r\n");
        fail(0xdead0002u);
    }
    if ((header.segment_count == 0u) || (header.segment_count > MAX_SEGMENTS)) {
        fail(0xdead0003u);
    }
    min_payload_len = IMAGE_HEADER_SIZE + (header.segment_count * IMAGE_SEGMENT_SIZE);
    if ((header.payload_len < min_payload_len) ||
        (header.payload_len > IMAGE_MAX_BYTES) ||
        ((header.payload_len & 3u) != 0u)) {
        fail(0xdead0005u);
    }

    crc32 = image_crc32(header.payload_len);
    if (crc32 != header.crc32) {
        uart_puts("BOOT: CRC FAIL\r\n");
        fail(0xdead0004u);
    }
    uart_puts("BOOT: CRC OK\r\n");
    mark(0xb003u);

    for (idx = 0u; idx < header.segment_count; idx++) {
        uint32_t segment_off = sizeof(header) + (idx * sizeof(segment));
        for (word_idx = 0u; word_idx < sizeof(segment) / sizeof(uint32_t); word_idx++) {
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
