.text
.globl start
start:
    xorl %eax, %eax
    movl $10, %ecx
sum:
    addl %ecx, %eax
    decl %ecx
    cmpl $0, %ecx
    jne sum
    ret
