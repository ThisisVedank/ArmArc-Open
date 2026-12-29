.text
.globl start
start:
    xorl %eax, %eax
    cmpl $0, %eax
    je far_target
    .rept 130
    nop
    .endr
far_target:
    movl $49, %eax
    ret
