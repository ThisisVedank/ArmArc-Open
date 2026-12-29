.text
.globl start
start:
    call subroutine
    ret
subroutine:
    popq %rcx
    ret
