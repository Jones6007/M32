#ifndef M32_CRC32_H
#define M32_CRC32_H

#include <stdint.h>

#define M32_CRC32_INIT 0xffffffffu
#define M32_CRC32_FINAL_XOR 0xffffffffu

/*
 * Table-less reflected CRC-32 compatible with Python zlib.crc32().
 * Bytes are consumed LSB-first with polynomial 0xedb88320.
 *
 * m32_crc32_update() takes and returns the running, unfinalized CRC value.
 * Start with M32_CRC32_INIT and XOR the final result with
 * M32_CRC32_FINAL_XOR, or use m32_crc32() for a one-shot calculation.
 *
 * m32_crc32_update_word_le() feeds a 32-bit little-endian word as the byte
 * sequence w[7:0], w[15:8], w[23:16], w[31:24].
 */
static inline uint32_t m32_crc32_update(uint32_t crc, const void *buf, uint32_t len)
{
    const uint8_t *bytes = (const uint8_t *)buf;
    uint32_t pos;

    for (pos = 0u; pos < len; pos++) {
        uint32_t bit;
        crc ^= (uint32_t)bytes[pos];
        for (bit = 0u; bit < 8u; bit++) {
            uint32_t mask = 0u - (crc & 1u);
            crc = (crc >> 1) ^ (0xedb88320u & mask);
        }
    }

    return crc;
}

static inline uint32_t m32_crc32_update_word_le(uint32_t crc, uint32_t word)
{
    uint32_t idx;

    for (idx = 0u; idx < 4u; idx++) {
        uint32_t bit;
        crc ^= (word >> (idx * 8u)) & 0xffu;
        for (bit = 0u; bit < 8u; bit++) {
            uint32_t mask = 0u - (crc & 1u);
            crc = (crc >> 1) ^ (0xedb88320u & mask);
        }
    }

    return crc;
}

static inline uint32_t m32_crc32(const void *buf, uint32_t len)
{
    return m32_crc32_update(M32_CRC32_INIT, buf, len) ^ M32_CRC32_FINAL_XOR;
}

#endif
