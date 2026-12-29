/* Original Win64 import fixture. Reserve the home area and local structures.
 * Status 41 means disconnected, 42 means a neutral keyboard pad, 0 means
 * the replay produced the expected button and axis state, 91 means failure.
 */
.text
.globl start
start:
    subq $120, %rsp
    movl $0x12345678, 36(%rsp)
    movl $0x12345678, 40(%rsp)
    movl $0x12345678, 56(%rsp)
    xorl %ecx, %ecx
    leaq 40(%rsp), %rdx
    call *__imp_XInputGetState(%rip)
    cmpl $1167, %eax
    je disconnected
    testl %eax, %eax
    jne failed
    cmpl $0x12345678, 36(%rsp)
    jne failed
    cmpl $0x12345678, 56(%rsp)
    jne failed
    cmpl $1, 40(%rsp)
    jne failed
    movl $42, 100(%rsp)
    cmpl $0, 44(%rsp)
    jne replay
    cmpl $0, 48(%rsp)
    jne failed
    cmpl $0, 52(%rsp)
    jne failed
    jmp caps
replay:
    movl $0, 100(%rsp)
    cmpl $0x00ff1119, 44(%rsp)
    jne failed
    cmpl $0x7fff8000, 48(%rsp)
    jne failed
    cmpl $0x80007fff, 52(%rsp)
    jne failed
#if XI_ENABLE
    xorl %ecx, %ecx
    call *__imp_XInputEnable(%rip)
    xorl %ecx, %ecx
    leaq 40(%rsp), %rdx
    call *__imp_XInputGetState(%rip)
    testl %eax, %eax
    jne failed
    cmpl $2, 40(%rsp)
    jne failed
    cmpl $0, 44(%rsp)
    jne failed
    cmpl $0, 48(%rsp)
    jne failed
    cmpl $0, 52(%rsp)
    jne failed
    movl $1, %ecx
    call *__imp_XInputEnable(%rip)
    xorl %ecx, %ecx
    leaq 40(%rsp), %rdx
    call *__imp_XInputGetState(%rip)
    testl %eax, %eax
    jne failed
    cmpl $3, 40(%rsp)
    jne failed
    cmpl $0x00ff1119, 44(%rsp)
    jne failed
#endif
caps:
    movl $0x12345678, 60(%rsp)
    movl $0x12345678, 84(%rsp)
    xorl %ecx, %ecx
    movl $1, %edx
    leaq 64(%rsp), %r8
    call *__imp_XInputGetCapabilities(%rip)
    testl %eax, %eax
    jne failed
    cmpl $0x12345678, 60(%rsp)
    jne failed
    cmpl $0x12345678, 84(%rsp)
    jne failed
    cmpl $0x101, 64(%rsp)
    jne failed
    cmpl $0xfffff3ff, 68(%rsp)
    jne failed
    cmpl $0, 80(%rsp)
    jne failed
    movl $0, 88(%rsp)
    xorl %ecx, %ecx
    leaq 88(%rsp), %rdx
    call *__imp_XInputSetState(%rip)
    testl %eax, %eax
    jne failed
    movl $4, %ecx
    leaq 40(%rsp), %rdx
    call *__imp_XInputGetState(%rip)
    cmpl $160, %eax
    jne failed
    movl $1, %ecx
    leaq 40(%rsp), %rdx
    call *__imp_XInputGetState(%rip)
    cmpl $1167, %eax
    jne failed
    movl 100(%rsp), %eax
    jmp done
disconnected:
    cmpl $0x12345678, 40(%rsp)
    jne failed
    movl $41, %eax
    jmp done
failed:
    movl $91, %eax
done:
    addq $120, %rsp
    ret
