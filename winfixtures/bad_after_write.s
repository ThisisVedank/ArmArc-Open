.text
.globl start
start:
    subq $56, %rsp
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    movq %rax, %rcx
    leaq message(%rip), %rdx
    movl $3, %r8d
    leaq 40(%rsp), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    # Completed output stays visible when the next operation faults.
    movl $0, %r10d
    movq (%r10), %rax
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
.section .rdata,"dr"
message:
    .ascii "OK\n"
