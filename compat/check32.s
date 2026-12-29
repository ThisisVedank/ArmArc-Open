# Original freestanding Windows x86 fixture. WOW64 must return 42 to the host.
    .def @feat.00
    .scl 3
    .type 0
    .endef
    .set @feat.00, 1
    .text
    .globl _start
_start:
    movl $17, %eax
    addl $25, %eax
    ret
