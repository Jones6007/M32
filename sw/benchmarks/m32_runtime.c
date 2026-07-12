typedef unsigned int size_t;

char *strcpy(char *dst, const char *src)
{
    char *ret = dst;
    while ((*dst++ = *src++) != 0) {
    }
    return ret;
}

int strcmp(const char *lhs, const char *rhs)
{
    while ((*lhs != 0) && (*lhs == *rhs)) {
        lhs++;
        rhs++;
    }
    return (unsigned char)*lhs - (unsigned char)*rhs;
}

void *memcpy(void *dst, const void *src, size_t n)
{
    unsigned char *d = (unsigned char *)dst;
    const unsigned char *s = (const unsigned char *)src;

    while (n != 0) {
        *d++ = *s++;
        n--;
    }
    return dst;
}

void *memset(void *dst, int value, size_t n)
{
    unsigned char *d = (unsigned char *)dst;

    while (n != 0) {
        *d++ = (unsigned char)value;
        n--;
    }
    return dst;
}
