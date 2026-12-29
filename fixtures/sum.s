.text
.globl start
start:
    xorl %eax, %eax
    movl $120000, %ecx
sum:
    addl %ecx, %eax
    decl %ecx
    cmpl $0, %ecx
    jne sum
    ret
