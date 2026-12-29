.text
.globl start
start:
    xorl %eax, %eax
    movl $1, %edx
    movl $47, %ecx
again:
    pushq %rdx
    addl %eax, %edx
    popq %rax
    decl %ecx
    testl %ecx, %ecx
    jne again
    ret
