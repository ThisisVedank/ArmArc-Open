.text
.globl start
start:
    subq $40, %rsp
    movabsq $0x00000001ffffffff, %r10
    movl $1, %r11d
    addq %r11, %r10
    movabsq $0x0000000200000000, %r8
    cmpq %r8, %r10
    jne failed
    subq %r11, %r10
    movl $3, %r10d
    movl $3, %r9d
    cmpq %r10, %r9
    jne failed
    movl $93, %ecx
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)
