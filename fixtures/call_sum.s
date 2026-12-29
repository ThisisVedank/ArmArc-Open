.text
.globl start
start:
    xorl %eax, %eax
    movl $120000, %ecx
sum:
    call accumulate
    decl %ecx
    cmpl $0, %ecx
    jne sum
    ret
accumulate:
    addl %ecx, %eax
    ret
