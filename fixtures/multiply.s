.text
.globl start
start:
    movl $9, %eax
    movl $8, %ecx
    call product
    incl %eax
    ret
product:
    imull %ecx, %eax
    ret
