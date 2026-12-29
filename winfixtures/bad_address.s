.text
.globl start
start:
    subq $40, %rsp
    movabsq $0xfffffffffffffffc, %r10
    movq (%r10), %rax
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
