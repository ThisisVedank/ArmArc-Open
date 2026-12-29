.text
.globl start
start:
    movl $3, %eax
    testl %eax, %eax
    ja above
    movl $1, %eax
    ret
above:
    movl $88, %eax
    ret
