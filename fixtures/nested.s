.text
.globl start
start:
    movl $5, %eax
    movl $7, %ecx
    call outer
    addl %ecx, %eax
    ret
outer:
    pushq %rcx
    movl $10, %ecx
    call inner
    popq %rcx
    ret
inner:
    pushq %rax
    imull %ecx, %eax
    popq %rdx
    addl %edx, %eax
    ret
