.global _start
.intel_syntax noprefix

_start:
    //move into both rdi and rsi the value 8
    mov rax, 1
    mov rdi, 1
    //load effective address
    lea rsi, [hello_world]
    mov rdx, 14
    syscall

    //move 60 so it exits program. we can return 0 or 69 or whatever we want
    mov rax, 60
    mov rdi, 69
    syscall

hello_world:
    .asciz "Hello, World!\n"

