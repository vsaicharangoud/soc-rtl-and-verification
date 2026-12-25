#ifndef TEST_UTILS_H
#define TEST_UTILS_H

#include "regs.h"
#include "uart.h"

static inline void test_pass(const char *msg) {
    uart_puts("PASS: ");
    uart_puts(msg);
    uart_puts("\n");
}

static inline void test_fail(const char *msg) {
    uart_puts("FAIL: ");
    uart_puts(msg);
    uart_puts("\n");
}


static inline int strcmp(const char *a, const char *b) {
    while (*a && (*a == *b)) { a++; b++; }
    return (unsigned char)*a - (unsigned char)*b;
}

#endif /* TEST_UTILS_H */
