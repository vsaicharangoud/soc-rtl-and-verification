// ============================================================================
// File   : sw/src/main_uart_vip_test.c
// Project: RISC-V VeeR EL2 SoC – Hardware Packet Buffering & Data Integrity
// Description: C test to transmit data via UART TX to verify the UVM UART VIP
//              interface and monitor.
// ============================================================================

#include "regs.h"
#include "uart.h"

int main(void) {
    int i;
    const char *test_msg = "Hello UVM UART VIP! RISC-V VeeR EL2 is transmitting data.\n";

    // 1. Send banner header
    uart_puts("\n======================================================\n");
    uart_puts("   RISC-V VeeR EL2: UART TX -> UVM VIP MONITOR TEST   \n");
    uart_puts("======================================================\n");

    // 2. Transmit string payload
    uart_puts(test_msg);

    // 3. Transmit specific test pattern bytes
    uart_puts("[RISC-V] Transmitting pattern bytes: 0x55, 0xAA, 0x12, 0x34, 0x78\n");
    uart_putc(0x55);
    uart_putc(0xAA);
    uart_putc(0x12);
    uart_putc(0x34);
    uart_putc(0x78);
    uart_putc('\n');

    // 4. Send alphabet sequence
    uart_puts("[RISC-V] Transmitting Alphabet: ");
    for (i = 0; i < 26; i++) {
        uart_putc('A' + i);
    }
    uart_putc('\n');

    // 5. Completion indicator
    uart_puts("\n[RISC-V] UART transmission finished successfully.\n");
    uart_puts("[PASS] ALL TESTS COMPLETED\n");

    while (1) {
        // Halt / wait loop
    }

    return 0;
}
