.text
.globl start
start:
    # 32-byte home area, 8-byte fifth argument, local DWORD, alignment.
    subq $56, %rsp
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    movq %rax, %rcx
    leaq message(%rip), %rdx
    movl $14, %r8d
    leaq 40(%rsp), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    movl %eax, 40(%rsp)
    call *__imp_WriteFile(%rip)
    testl %eax, %eax
    je failed
    movl 40(%rsp), %ecx
    cmpl $14, %ecx
    jne failed
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)

.section .rdata,"dr"
message:
    .ascii "Hello, ArmArc\n"
