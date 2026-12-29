// CRT-free Win64 controls. The null and named variants have the same imports.
.text
.globl start
start:
    subq $40, %rsp
    xorl %ecx, %ecx
    call *__imp_GetModuleHandleW(%rip)
    testq %rax, %rax
    je failed
#ifdef CASE_named
    leaq module(%rip), %rcx
    call *__imp_GetModuleHandleW(%rip)
    testq %rax, %rax
    je failed
#endif
#ifdef CASE_exit124
    movl $124, %ecx
#else
    xorl %ecx, %ecx
#endif
    call *__imp_ExitProcess(%rip)
failed:
    movl $99, %ecx
    call *__imp_ExitProcess(%rip)

.section .rdata,"dr"
module:
    .short 'k','e','r','n','e','l','3','2','.','d','l','l',0
