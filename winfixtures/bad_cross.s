.text
.globl start
start:
    subq $40, %rsp
    # The first four bytes are valid, the second four leave this section.
    movq last(%rip), %rax
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
.data
    .space 4092
last:
    .long 42
