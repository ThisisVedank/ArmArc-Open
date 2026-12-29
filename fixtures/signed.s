.text
.globl start
start:
    movl $0x80000000, %edx
    movl $1, %ecx
    cmpl %ecx, %edx
    jl less
    movl $1, %eax
    ret
less:
    movl $37, %eax
    ret
