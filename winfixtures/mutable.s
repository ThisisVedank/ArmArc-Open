.text
.globl start
start:
    subq $40, %rsp
    # Change the message before WriteFile. The output count has its own slot.
    movl $0x444f4f4c, %r11d
    movl %r11d, message+1(%rip)
    movl $-11, %ecx
    call *__imp_GetStdHandle(%rip)
    movq %rax, %rcx
    leaq message(%rip), %rdx
    movl $6, %r8d
    leaq written(%rip), %r9
    xorl %eax, %eax
    movq %rax, 32(%rsp)
    call *__imp_WriteFile(%rip)
    testl %eax, %eax
    je failed
    movl written(%rip), %ecx
    cmpl $6, %ecx
    jne failed
    addl $40, %ecx
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)

.data
message:
    .ascii "B....\n"
.p2align 2
written:
    .long 0
