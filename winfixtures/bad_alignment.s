.text
.globl start
start:
    # At entry RSP is 8 mod 16. Subtracting 32 leaves the call misaligned.
    subq $32, %rsp
    movl $98, %ecx
    call *__imp_ExitProcess(%rip)
