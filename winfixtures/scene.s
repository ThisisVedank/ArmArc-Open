# Transmit a complete trace via stdout. The program uses only KERNEL32.
.text
.globl start
start:
    subq $56, %rsp
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    movq %rax, %rcx
    leaq trace(%rip), %rdx
    movl $trace_size, %r8d
    leaq 40(%rsp), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    testl %eax, %eax
    je failed
    movl 40(%rsp), %ecx
    cmpl $trace_size, %ecx
    jne failed
    xorl %ecx, %ecx
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)

.section .rdata,"dr"
trace:
    .incbin "../renderer/bands.trace"
.set trace_size, . - trace
