#ifndef _RVMODEL_MACROS_H
#define _RVMODEL_MACROS_H

#define RVMODEL_DATA_SECTION \
        .pushsection .tohost,"aw",@progbits;                \
        .balign 8; .global tohost; tohost: .dword 0;         \
        .balign 8; .global fromhost; fromhost: .dword 0;     \
        .popsection;

#define STANDARD_SM_SUPPORTED

#define W32_IO_BASE   0x00100000
#define W32_LED_ADDR  (W32_IO_BASE + 0x04)
#define W32_UART_THR  (W32_IO_BASE + 0x08)

// 0x100004 <= 1 pass <= 3 fail
#define RVMODEL_HALT_PASS \
  li t0, W32_LED_ADDR ;\
  li t1, 1            ;\
  sw t1, 0(t0)        ;\
  self_loop_pass:     ;\
    j self_loop_pass  ;

#define RVMODEL_HALT_FAIL \
  li t0, W32_LED_ADDR ;\
  li t1, 3            ;\
  sw t1, 0(t0)        ;\
  self_loop_fail:     ;\
    j self_loop_fail  ;

// string read by tb
#define RVMODEL_IO_WRITE_STR(_R1, _R2, _R3, _STR_PTR) \
1:                           ;\
  lbu  _R1, 0(_STR_PTR)      ;\
  beqz _R1, 3f               ;\
  li   _R2, W32_UART_THR     ;\
  sb   _R1, 0(_R2)           ;\
  addi _STR_PTR, _STR_PTR, 1 ;\
  j 1b                       ;\
3:

#define RVMODEL_INTERRUPT_LATENCY 100
#define RVMODEL_TIMER_INT_SOON_DELAY 100

#endif // _RVMODEL_MACROS_H
