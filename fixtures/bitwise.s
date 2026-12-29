.text
.globl start
start:
    movl $0xabcd1234, %edx
    andl $0xff, %edx
    orl $0x40, %edx
    xorl $0x0f, %edx
    testl %edx, %edx
    je zero
    movl %edx, %eax
    ret
zero:
    movl $0, %eax
    ret
