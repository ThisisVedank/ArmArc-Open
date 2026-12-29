.text
.globl start
start:
    movl $0x11223344, %eax
    bswap %eax
    ret
