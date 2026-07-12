#include <stddef.h>

void *memset(void *dest, int value, size_t n)
{
    unsigned char *d = (unsigned char *)dest;

    while (n != 0u) {
        *d = (unsigned char)value;
        d++;
        n--;
    }

    return dest;
}

int memcmp(const void *lhs, const void *rhs, size_t n)
{
    const unsigned char *a = (const unsigned char *)lhs;
    const unsigned char *b = (const unsigned char *)rhs;

    while (n != 0u) {
        if (*a != *b) {
            return (int)*a - (int)*b;
        }
        a++;
        b++;
        n--;
    }

    return 0;
}

void *memcpy(void *dest, const void *src, size_t n)
{
    unsigned char *d = (unsigned char *)dest;
    const unsigned char *s = (const unsigned char *)src;

    while (n != 0u) {
        *d = *s;
        d++;
        s++;
        n--;
    }

    return dest;
}
