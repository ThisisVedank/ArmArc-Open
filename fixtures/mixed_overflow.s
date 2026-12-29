.text
.globl start
start:
    call fill
    ret
fill:
    movl $128, %ecx
save:
    pushq %rcx
    decl %ecx
    cmpl $0, %ecx
    jne save
restore:
    popq %rdx
    incl %ecx
    cmpl $128, %ecx
    jne restore
    movl $1, %eax
    ret
