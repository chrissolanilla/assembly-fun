.globl _start
.text

_start:
    mov $1, %rax
    mov $1, %rdi
    lea msg(%rip), %rsi
    ; mov $len, %rdx
    syscall
    lea msg2(%rip), %rsi
    syscall

    lea msg(%rip), %rsi
    ; mov $len, %rdx
    syscall
    lea msg2(%rip), %rsi
    syscall


    mov $60, %rax
    xor %rdi, %rdi
    syscall

.data
msg:
    .ascii "teto\n "
msg2:
    .ascii "says"

; len = . -msg
