.text
.globl start
start:
    subq $56, %rsp
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    # Preserve the handle across calls, outside shadow space and arg five.
    movq %rax, 48(%rsp)
    movq %rax, %rcx
    leaq message(%rip), %rdx
    movl $3, %r8d
    leaq 40(%rsp), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    testl %eax, %eax
    je failed
    movl 40(%rsp), %eax
    cmpl $3, %eax
    jne failed
    movq 48(%rsp), %rcx
    leaq message+3(%rip), %rdx
    movl $4, %r8d
    leaq 40(%rsp), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    testl %eax, %eax
    je failed
    movl 40(%rsp), %ecx
    cmpl $4, %ecx
    jne failed
    movl $7, %ecx
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)
.section .rdata,"dr"
message:
    .ascii "ArmArc\n"
