.text
.globl start
start:
    subq $40, %rsp
    movl $9, %r9d
    movl %r9d, slot(%rip)
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
.section .rdata,"dr"
slot:
    .long 4
