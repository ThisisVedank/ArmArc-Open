.text
.globl start
start:
    movl $0xffffffff, %eax
    incl %eax
    subl $-17, %eax
    ret
