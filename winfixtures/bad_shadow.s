.text
.globl start
start:
    # Leave only 16 bytes before the end of the 64 KiB guest stack.
    addq $24, %rsp
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
