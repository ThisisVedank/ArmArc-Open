.text
.globl start
start:
    call fill
    ret
fill:
    movl $127, %ecx
    xorl %eax, %eax
save:
    pushq %rcx
    decl %ecx
    cmpl $0, %ecx
    jne save
restore:
    popq %rdx
    incl %ecx
    cmpl %edx, %ecx
    jne mismatch
    addl %edx, %eax
    cmpl $127, %ecx
    jne restore
    andl $255, %eax
    ret
mismatch:
    xorl %eax, %eax
    ret
