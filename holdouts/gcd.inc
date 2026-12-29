.text
.globl start
start:
    movl $FIRST, %eax
    movl $462, %ecx
again:
    cmpl %ecx, %eax
    je finished
    cmpl %ecx, %eax
    jb smaller
    subl %ecx, %eax
    jmp again
smaller:
    subl %eax, %ecx
    jmp again
finished:
    ret
