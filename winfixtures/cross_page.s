.text
.globl start
start:
    subq $40, %rsp
    leaq slot(%rip), %r10
    movabsq $0x3f2e1d0cccccaabb, %r11
    movq %r11, (%r10)
    movq slot(%rip), %r8
    cmpq %r11, %r8
    jne failed
    movl 4(%r10), %r9d
    cmpl $0x3f2e1d0c, %r9d
    jne failed
    movl $75, %ecx
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)

.data
    .space 4092
slot:
    .quad 0
