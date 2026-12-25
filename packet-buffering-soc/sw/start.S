.section .init
.globl _start
_start:
    /*
     * VeeR EL2 MRAC CSR (0x7C0) – Memory Region Attribute Control.
     *
     * csr_idx for an address = {addr[31:28], 1'b1}.
     * Odd bit = side_effect; even bit = cacheable.
     *
     * All peripherals live in the 0x0xxx_xxxx range (addr[31:28] = 0),
     * so csr_idx = 1.  Set mrac[1] = 1 to mark this region as
     * side-effect (MMIO).  Without this, VeeR aligns LSU addresses to
     * 8-byte boundaries ({addr[31:3], 3'b0}) and UART register reads
     * hit the wrong offset (e.g., 0x00020014 -> 0x00020010).
     */
    li   t0, 0x00000002       /* bit 1 = side_effect for region 0 */
    csrw 0x7C0, t0            /* write MRAC */

    la   sp, _stack_top
    call main
1:
    j 1b
