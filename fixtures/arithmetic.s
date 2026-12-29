.text
.globl start
start:
    movl $7, %eax
    movl $6, %ecx
    imull %ecx, %eax
    ret
