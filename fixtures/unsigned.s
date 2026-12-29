.text
.globl start
start:
    movl $0x80000000, %edx
    movl $1, %ecx
    cmpl %ecx, %edx
    ja greater
    movl $1, %eax
    ret
greater:
    movl $71, %eax
    ret
