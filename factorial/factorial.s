/* factorial.s - x86-64 Linux, GAS/AT&T, no libc
 *
 * BigInt base = 1e9 (each limb is 0..999,999,999).
 * Computes N! into limbs[], then prints the full decimal factorial to stdout.
 * (So you can do: ./factorial > output.txt)
 *
 * Build:
 *   as -o factorial.o factorial.s
 *   ld -o factorial factorial.o
 * Run:
 *   ./factorial
 *   ./factorial > output.txt
 */

        .section .data
base:   .quad 1000000000          /* 1e9 */
N:      .quad 100000              /* set N here */
nl:     .ascii "\n"

        .section .bss
        .align 16
/* capacity in 32-bit limbs; for N=100000, ~50731 limbs fits in 60000 */
limbs:  .skip 700000*4
outbuf: .skip 64                  /* used for decimal conversion / 9-digit chunks */
out4k:  .skip 4096


        .section .text
        .globl _start
_start:
        /* bigint = 1 */
        leaq limbs(%rip), %r12
        movl $1, 0(%r12)
        movq $1, %r13             /* len */

        /* i = 2 .. N */
        movq $2, %r14
        movq N(%rip), %r15

fact_loop:
        cmpq %r15, %r14
        ja  done_fact

        xorl %ebx, %ebx           /* idx = 0 */
        xorq %r10, %r10           /* carry = 0 */
        movq base(%rip), %r9      /* base */

mul_loop:
        cmpq %r13, %rbx
        jae mul_done

        /* prod = limbs[idx] * i + carry */
        movl 0(%r12,%rbx,4), %eax
        movl %r14d, %ecx
        mull %ecx                 /* edx:eax = eax * ecx (32x32->64) */

        shlq $32, %rdx
        orq  %rdx, %rax           /* rax = 64-bit product */
        addq %r10, %rax           /* + carry */

        /* limb = prod % base, carry = prod / base */
        xorq %rdx, %rdx
        divq %r9                  /* rax=quot, rdx=rem */

        movl %edx, 0(%r12,%rbx,4)
        movq %rax, %r10

        incq %rbx
        jmp  mul_loop

mul_done:
append_carry:
        testq %r10, %r10
        jz    mul_finish

        movq %r10, %rax
        xorq %rdx, %rdx
        divq %r9                  /* rax=quot, rdx=rem */

        movl %edx, 0(%r12,%r13,4)
        incq %r13
        movq %rax, %r10
        jmp  append_carry

mul_finish:
        incq %r14
        jmp  fact_loop

done_fact:
        /* init 4k output buffer */
        leaq out4k(%rip), %r11     /* buf_ptr */
        xorq %r14, %r14            /* buf_used */

        /* ---- highest limb (no padding) ---- */
        movq %r13, %rax
        decq %rax                         /* idx = len-1 */
        movl 0(%r12,%rax,4), %edi
        leaq outbuf(%rip), %rsi
        call u64_to_dec                   /* rdx=startptr, r8=len */

        /* copy highest-limb digits into out4k */
        movq %r8, %rcx
        movq %rdx, %rsi
1:
        movb (%rsi), %al
        movb %al, (%r11)
        incq %r11
        incq %rsi
        incq %r14
        decq %rcx
        jnz 1b

        /* ---- remaining limbs: exactly 9 digits each ---- */
        movq %r13, %rbx
        decq %rbx                         /* rbx = len-1 */

pad_loop:
        testq %rbx, %rbx
        jz    finish_print
        decq  %rbx

        movl 0(%r12,%rbx,4), %edi
        leaq outbuf(%rip), %rsi
        call u32_to_9dec                  /* writes 9 bytes at outbuf */

        /* if buffer doesn't have room for 9 bytes, flush */
        cmpq $4096-9, %r14
        jle  2f
        call flush_out
2:
        /* copy 9 bytes into out4k */
        leaq outbuf(%rip), %rsi
        movq $9, %rcx
3:
        movb (%rsi), %al
        movb %al, (%r11)
        incq %r11
        incq %rsi
        incq %r14
        decq %rcx
        jnz 3b

        jmp pad_loop

finish_print:
        /* flush remaining buffered digits */
        call flush_out

        /* write newline */
        movq $1, %rax
        movq $1, %rdi
        leaq nl(%rip), %rsi
        movq $1, %rdx
        syscall

        /* exit(0) */
        movq $60, %rax
        xorq %rdi, %rdi
        syscall


/* u32_to_9dec
 * input:  edi = value (0..999,999,999)
 *         rsi = buffer pointer (needs >=9 bytes)
 * output: writes exactly 9 ASCII digits to [rsi..rsi+8]
 */
u32_to_9dec:
        movq $9, %rcx
        leaq 8(%rsi), %r8
        movl %edi, %eax

1:
        xorl %edx, %edx
        movl $10, %r9d
        divl %r9d

        addb $'0', %dl
        movb %dl, (%r8)
        decq %r8
        decq %rcx
        jnz 1b
        ret


/* u64_to_dec
 * input:  rdi = value (uint64)
 *         rsi = buffer base (>=64 bytes)
 * output: rdx = pointer to first digit
 *         r8  = number of digits
 */
u64_to_dec:
        pushq %rbx

        leaq 63(%rsi), %rbx
        movq $0, %r8

        movq %rdi, %rax
        testq %rax, %rax
        jne   2f

        decq %rbx
        movb $'0', (%rbx)
        movq %rbx, %rdx
        movq $1, %r8
        popq %rbx
        ret

2:
        xorq %rdx, %rdx
        movq $10, %rcx
        divq %rcx                  /* rax=quot, rdx=rem */

        decq %rbx
        addb $'0', %dl
        movb %dl, (%rbx)
        incq %r8

        testq %rax, %rax
        jne 2b

        movq %rbx, %rdx
        popq %rbx
        ret


/* flush_out
 * r14 = used bytes (0..4096)
 * writes out4k[0..r14) to stdout, then r14=0 and r11 reset
 */
flush_out:
        testq %r14, %r14
        jz    1f

        movq $1, %rax              /* sys_write */
        movq $1, %rdi              /* fd=1 */
        leaq out4k(%rip), %rsi
        movq %r14, %rdx
        syscall

        leaq out4k(%rip), %r11
        xorq %r14, %r14
1:
        ret

