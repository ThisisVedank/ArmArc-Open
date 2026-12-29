# WriteFile is instruction 1,000,000 or 1,000,001 depending on the extra NOP.
.text
.globl start
start:
    movl $333329, %r10d
count_down:
    subl $1, %r10d
    cmpl $0, %r10d
    jne count_down
    nop
    nop
    .if extra
    nop
    .endif
    subq $56, %rsp
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    movq %rax, %rcx
    leaq marker(%rip), %rdx
    movl $1, %r8d
    leaq 40(%rsp), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    xorl %ecx, %ecx
    call *__imp_ExitProcess(%rip)
.section .rdata,"dr"
marker:
    .ascii "!"
