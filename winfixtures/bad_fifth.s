.text
.globl start
start:
    subq $56, %rsp
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    movq %rax, %rcx
    leaq message(%rip), %rdx
    movl $1, %r8d
    leaq 40(%rsp), %r9
    # Only synchronous WriteFile is in scope. Reject the non-null fifth arg.
    movl $1, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
.section .rdata,"dr"
message:
    .ascii "!"
