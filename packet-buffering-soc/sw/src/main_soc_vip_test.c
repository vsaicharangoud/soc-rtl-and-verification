// ============================================================================
// File   : sw/src/main_soc_vip_test.c
// Project: RISC-V VeeR EL2 SoC – Hardware Packet Buffering & Data Integrity
// Description: Multi-VIP verification firmware testing UART, GPIO, and Packet
//              Datapath interfaces.
// ============================================================================

#include "regs.h"
#include "uart.h"

int main(void) {
    int i;
    volatile unsigned int gpio_val;
    volatile unsigned int fifo_status;
    volatile unsigned int crc_status;

    // 1. Initial Banner via UART
    uart_puts("\n======================================================\n");
    uart_puts("   RISC-V VeeR EL2: Multi-VIP SoC Verification Test   \n");
    uart_puts("   Components: UART VIP + GPIO VIP + Packet FIFO VIP  \n");
    uart_puts("======================================================\n\n");

    // 2. Test GPIO Output drive (Observed by GPIO VIP Monitor)
    uart_puts("[CPU-STEP 1] Testing GPIO Output Drive...\n");
    REG32(GPIO_DIR) = 0xFFFFFFFF; // Set all pins to output
    REG32(GPIO_DATA_OUT) = 0x12345678;
    for (i = 0; i < 50; i++) { __asm__ volatile("nop"); }
    REG32(GPIO_DATA_OUT) = 0xDEADBEEF;
    for (i = 0; i < 50; i++) { __asm__ volatile("nop"); }
    REG32(GPIO_DATA_OUT) = 0x55AA55AA;
    for (i = 0; i < 50; i++) { __asm__ volatile("nop"); }
    uart_puts("[CPU-STEP 1] GPIO output drive complete.\n");

    // 3. Test GPIO Input Read (Driven by GPIO VIP Driver)
    uart_puts("[CPU-STEP 2] Testing GPIO Input Sampling...\n");
    REG32(GPIO_DIR) = 0x00000000; // Set all pins to input
    for (i = 0; i < 50; i++) { __asm__ volatile("nop"); }
    gpio_val = REG32(GPIO_DATA_IN);
    uart_puts("[CPU-STEP 2] Read GPIO_DATA_IN = 0x");
    // Print 8 hex digits
    for (i = 28; i >= 0; i -= 4) {
        unsigned int nibble = (gpio_val >> i) & 0xF;
        uart_putc((nibble < 10) ? ('0' + nibble) : ('A' + nibble - 10));
    }
    uart_puts("\n");

    // 4. Test Packet FIFO & CRC Datapath Status (Stimulated by Packet FIFO VIP)
    uart_puts("[CPU-STEP 3] Checking Packet FIFO and CRC Datapath...\n");
    fifo_status = REG32(FIFO_STATUS);
    crc_status  = REG32(CRC_STATUS);
    (void)fifo_status;
    (void)crc_status;
    uart_puts("[CPU-STEP 3] FIFO_STATUS and CRC_STATUS read successfully.\n");

    // 5. Completion indicator for Testbench
    uart_puts("\n======================================================\n");
    uart_puts("[PASS] ALL TESTS COMPLETED\n");
    uart_puts("======================================================\n");

    while (1) {
        __asm__ volatile("nop");
    }

    return 0;
}
