/* the watching side: stubs in asm, every answer worked out here */
#include <stdarg.h>
#include <setjmp.h>
#include <stdio.h>
typedef unsigned long ul;
struct s24 { long a, b, c; };
extern long m_live(long, long, long, long, long, long, double, double, double), m_back(long), m_tail(long, long), m_stack(long),
  m_vsum(int, ...), m_vcopy(int, ...), m_big(long), m_vtake(int, va_list);
extern double m_dvsum(int, ...);
extern int m_al(int);
extern long m_narrow(signed char, unsigned char, short, unsigned short, _Bool);
static int nbad;
static void want(const char *nm, long g, long w) { if (g != w) nbad++, printf("seam %s got %ld want %ld\n", nm, g, w); }

#ifdef __x86_64__
/* wreck: ruin each caller-saved register. its answer is rdi plus the double */
__asm__(".text\n.globl p_wreck\np_wreck:\n cvttsd2si %xmm0,%rax\n add %rdi,%rax\n mov $-1,%rcx\n mov %rcx,%rdx\n mov %rcx,%rsi\n mov %rcx,%rdi\n"
        " mov %rcx,%r8\n mov %rcx,%r9\n mov %rcx,%r10\n mov %rcx,%r11\n"
        " pcmpeqd %xmm0,%xmm0\n movaps %xmm0,%xmm1\n movaps %xmm0,%xmm2\n movaps %xmm0,%xmm3\n movaps %xmm0,%xmm4\n movaps %xmm0,%xmm5\n movaps %xmm0,%xmm6\n movaps %xmm0,%xmm7\n"
        " movaps %xmm0,%xmm8\n movaps %xmm0,%xmm9\n movaps %xmm0,%xmm10\n movaps %xmm0,%xmm11\n movaps %xmm0,%xmm12\n movaps %xmm0,%xmm13\n movaps %xmm0,%xmm14\n movaps %xmm0,%xmm15\n ret\n"
/* aligned: 1 when rsp is 16 aligned before the call, and the stack argument is right */
        ".globl p_aligned\np_aligned:\n lea 8(%rsp),%rax\n and $15,%eax\n neg %rax\n add 8(%rsp),%rax\n ret\n"
/* al: the upper bound of vector registers used, at least what was passed and at most 8 */
        ".globl p_al\np_al:\n movzbl %al,%eax\n cmp %edi,%eax\n jl 1f\n cmp $8,%eax\n jg 1f\n mov $1,%eax\n ret\n1: xor %eax,%eax\n ret\n"
/* saved: marks in rbx rbp r12-r15, mxcsr, x87 cw and df; calls rdi with rsi rdx; rax a bit per loss */
        ".globl saved\nsaved:\n push %rbx\n push %rbp\n push %r12\n push %r13\n push %r14\n push %r15\n sub $24,%rsp\n"
        " stmxcsr (%rsp)\n fnstcw 4(%rsp)\n mov %rsp,marks(%rip)\n"
        " mov $0x1111111111,%rbx\n mov $0x2222222222,%rbp\n mov $0x3333333333,%r12\n mov $0x4444444444,%r13\n mov $0x5555555555,%r14\n mov $0x6666666666,%r15\n"
        " mov %rdi,%rax\n mov %rsi,%rdi\n mov %rdx,%rsi\n call *%rax\n mov %rax,saved_ans(%rip)\n xor %eax,%eax\n"
        " mov $0x1111111111,%rcx\n cmp %rcx,%rbx\n je 1f\n or $1,%eax\n1: mov $0x2222222222,%rcx\n cmp %rcx,%rbp\n je 1f\n or $2,%eax\n"
        "1: mov $0x3333333333,%rcx\n cmp %rcx,%r12\n je 1f\n or $4,%eax\n1: mov $0x4444444444,%rcx\n cmp %rcx,%r13\n je 1f\n or $8,%eax\n"
        "1: mov $0x5555555555,%rcx\n cmp %rcx,%r14\n je 1f\n or $16,%eax\n1: mov $0x6666666666,%rcx\n cmp %rcx,%r15\n je 1f\n or $32,%eax\n"
        "1: cmp %rsp,marks(%rip)\n je 1f\n or $64,%eax\n mov marks(%rip),%rsp\n1: stmxcsr 8(%rsp)\n mov 8(%rsp),%ecx\n xor (%rsp),%ecx\n test $0xffc0,%ecx\n je 1f\n or $128,%eax\n"
        "1: fnstcw 12(%rsp)\n mov 12(%rsp),%cx\n cmp 4(%rsp),%cx\n je 1f\n or $256,%eax\n1: pushf\n pop %rcx\n test $0x400,%ecx\n je 1f\n or $512,%eax\n cld\n"
        "1: add $24,%rsp\n pop %r15\n pop %r14\n pop %r13\n pop %r12\n pop %rbp\n pop %rbx\n ret\n"
        ".bss\nmarks: .quad 0\n.globl saved_ans\nsaved_ans: .quad 0\n.text\n");
#elif defined(__aarch64__)
/* the same on a64: x0-x17 and the vector registers but v8-v15's low halves are the caller's; x18 is left alone */
__asm__(".text\n.globl p_wreck\np_wreck:\n fcvtzs x9, d0\n add x0, x0, x9\n mov x1, #-1\n"
        " mov x2, x1\n mov x3, x1\n mov x4, x1\n mov x5, x1\n mov x6, x1\n mov x7, x1\n"
        " mov x8, x1\n mov x9, x1\n mov x10, x1\n mov x11, x1\n mov x12, x1\n mov x13, x1\n"
        " mov x14, x1\n mov x15, x1\n mov x16, x1\n mov x17, x1\n movi v0.2d, #0xffffffffffffffff\n mov v1.16b, v0.16b\n"
        " mov v2.16b, v0.16b\n mov v3.16b, v0.16b\n mov v4.16b, v0.16b\n mov v5.16b, v0.16b\n mov v6.16b, v0.16b\n mov v7.16b, v0.16b\n"
        " mov v16.16b, v0.16b\n mov v17.16b, v0.16b\n mov v18.16b, v0.16b\n mov v19.16b, v0.16b\n mov v20.16b, v0.16b\n mov v21.16b, v0.16b\n"
        " mov v22.16b, v0.16b\n mov v23.16b, v0.16b\n mov v24.16b, v0.16b\n mov v25.16b, v0.16b\n mov v26.16b, v0.16b\n mov v27.16b, v0.16b\n"
        " mov v28.16b, v0.16b\n mov v29.16b, v0.16b\n mov v30.16b, v0.16b\n mov v31.16b, v0.16b\n ret\n"
/* aligned: 1 when sp is 16 aligned, and the seventh argument is right */
        ".globl p_aligned\np_aligned:\n mov x9, sp\n and x9, x9, #15\n sub x0, x6, x9\n ret\n"
/* saved: marks in x19-x29, d8-d15 and fpcr; calls x0 with x1 x2; x0 a bit per loss, sp 2048 */
        ".globl saved\nsaved:\n stp x29, x30, [sp, #-176]!\n stp x19, x20, [sp, #16]\n stp x21, x22, [sp, #32]\n stp x23, x24, [sp, #48]\n"
        " stp x25, x26, [sp, #64]\n stp x27, x28, [sp, #80]\n stp d8, d9, [sp, #96]\n stp d10, d11, [sp, #112]\n stp d12, d13, [sp, #128]\n stp d14, d15, [sp, #144]\n"
        " mrs x9, fpcr\n str x9, [sp, #160]\n mov x9, sp\n adrp x10, marks\n str x9, [x10, :lo12:marks]\n mov x19, #1901\n"
        " mov x20, #2001\n mov x21, #2101\n mov x22, #2201\n mov x23, #2301\n mov x24, #2401\n mov x25, #2501\n"
        " mov x26, #2601\n mov x27, #2701\n mov x28, #2801\n mov x29, #2901\n fmov d8, x19\n fmov d9, x20\n"
        " fmov d10, x21\n fmov d11, x22\n fmov d12, x23\n fmov d13, x24\n fmov d14, x25\n fmov d15, x26\n"
        " mov x9, x0\n mov x0, x1\n mov x1, x2\n blr x9\n adrp x10, saved_ans\n str x0, [x10, :lo12:saved_ans]\n"
        " mov x0, #0\n mov x9, #1901\n cmp x19, x9\n b.eq 1f\n orr x0, x0, #1\n1:\n"
        " mov x9, #2001\n cmp x20, x9\n b.eq 1f\n orr x0, x0, #2\n1:\n mov x9, #2101\n"
        " cmp x21, x9\n b.eq 1f\n orr x0, x0, #4\n1:\n mov x9, #2201\n cmp x22, x9\n"
        " b.eq 1f\n orr x0, x0, #8\n1:\n mov x9, #2301\n cmp x23, x9\n b.eq 1f\n"
        " orr x0, x0, #16\n1:\n mov x9, #2401\n cmp x24, x9\n b.eq 1f\n orr x0, x0, #32\n"
        "1:\n mov x9, #2501\n cmp x25, x9\n b.eq 1f\n orr x0, x0, #64\n1:\n"
        " mov x9, #2601\n cmp x26, x9\n b.eq 1f\n orr x0, x0, #128\n1:\n mov x9, #2701\n"
        " cmp x27, x9\n b.eq 1f\n orr x0, x0, #256\n1:\n mov x9, #2801\n cmp x28, x9\n"
        " b.eq 1f\n orr x0, x0, #512\n1:\n mov x9, #2901\n cmp x29, x9\n b.eq 1f\n"
        " orr x0, x0, #1024\n1:\n adrp x10, marks\n ldr x9, [x10, :lo12:marks]\n mov x11, sp\n cmp x11, x9\n"
        " b.eq 1f\n orr x0, x0, #2048\n mov sp, x9\n1:\n fmov x9, d8\n mov x11, #1901\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #4096\n1:\n fmov x9, d9\n mov x11, #2001\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #8192\n1:\n fmov x9, d10\n mov x11, #2101\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #16384\n1:\n fmov x9, d11\n mov x11, #2201\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #32768\n1:\n fmov x9, d12\n mov x11, #2301\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #65536\n1:\n fmov x9, d13\n mov x11, #2401\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #131072\n1:\n fmov x9, d14\n mov x11, #2501\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #262144\n1:\n fmov x9, d15\n mov x11, #2601\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #524288\n1:\n mrs x9, fpcr\n ldr x11, [sp, #160]\n"
        " cmp x9, x11\n b.eq 1f\n orr x0, x0, #1048576\n1:\n ldp x19, x20, [sp, #16]\n ldp x21, x22, [sp, #32]\n"
        " ldp x23, x24, [sp, #48]\n ldp x25, x26, [sp, #64]\n ldp x27, x28, [sp, #80]\n ldp d8, d9, [sp, #96]\n ldp d10, d11, [sp, #112]\n ldp d12, d13, [sp, #128]\n"
        " ldp d14, d15, [sp, #144]\n ldp x29, x30, [sp], #176\n ret\n"
        ".bss\n.p2align 3\nmarks: .quad 0\n.globl saved_ans\nsaved_ans: .quad 0\n.text\n");
#elif defined(__riscv) && __riscv_xlen == 64
/* the same on rv64: a0-a7, t0-t6 and every float register but fs0-fs11 are the caller's; gp and tp are left alone */
__asm__(".text\n.globl p_wreck\np_wreck:\n fcvt.l.d t0, fa0, rtz\n add a0, a0, t0\n li a1, -1\n mv a2, a1\n mv a3, a1\n"
        " mv a4, a1\n mv a5, a1\n mv a6, a1\n mv a7, a1\n mv t0, a1\n mv t1, a1\n mv t2, a1\n mv t3, a1\n mv t4, a1\n"
        " mv t5, a1\n mv t6, a1\n fmv.d.x fa0, a1\n fmv.d.x fa1, a1\n fmv.d.x fa2, a1\n fmv.d.x fa3, a1\n"
        " fmv.d.x fa4, a1\n fmv.d.x fa5, a1\n fmv.d.x fa6, a1\n fmv.d.x fa7, a1\n fmv.d.x ft0, a1\n fmv.d.x ft1, a1\n"
        " fmv.d.x ft2, a1\n fmv.d.x ft3, a1\n fmv.d.x ft4, a1\n fmv.d.x ft5, a1\n fmv.d.x ft6, a1\n fmv.d.x ft7, a1\n"
        " fmv.d.x ft8, a1\n fmv.d.x ft9, a1\n fmv.d.x ft10, a1\n fmv.d.x ft11, a1\n ret\n"
/* aligned: 1 when sp is 16 aligned, and the seventh argument is right */
        ".globl p_aligned\np_aligned:\n andi t0, sp, 15\n sub a0, a6, t0\n ret\n"
/* saved: marks in s0-s11, fs0-fs11 and frm; calls a0 with a1 a2; a0 a bit per loss, sp 4096 */
        ".globl saved\nsaved:\n addi sp, sp, -224\n sd ra, 0(sp)\n sd s0, 8(sp)\n sd s1, 16(sp)\n sd s2, 24(sp)\n"
        " sd s3, 32(sp)\n sd s4, 40(sp)\n sd s5, 48(sp)\n sd s6, 56(sp)\n sd s7, 64(sp)\n sd s8, 72(sp)\n"
        " sd s9, 80(sp)\n sd s10, 88(sp)\n sd s11, 96(sp)\n fsd fs0, 104(sp)\n fsd fs1, 112(sp)\n fsd fs2, 120(sp)\n"
        " fsd fs3, 128(sp)\n fsd fs4, 136(sp)\n fsd fs5, 144(sp)\n fsd fs6, 152(sp)\n fsd fs7, 160(sp)\n"
        " fsd fs8, 168(sp)\n fsd fs9, 176(sp)\n fsd fs10, 184(sp)\n fsd fs11, 192(sp)\n frrm t0\n sd t0, 200(sp)\n"
        " la t0, marks\n sd sp, 0(t0)\n li s0, 1901\n li s1, 2001\n li s2, 2101\n li s3, 2201\n li s4, 2301\n"
        " li s5, 2401\n li s6, 2501\n li s7, 2601\n li s8, 2701\n li s9, 2801\n li s10, 2901\n li s11, 3001\n"
        " fmv.d.x fs0, s0\n fmv.d.x fs1, s1\n fmv.d.x fs2, s2\n fmv.d.x fs3, s3\n fmv.d.x fs4, s4\n fmv.d.x fs5, s5\n"
        " fmv.d.x fs6, s6\n fmv.d.x fs7, s7\n fmv.d.x fs8, s8\n fmv.d.x fs9, s9\n fmv.d.x fs10, s10\n"
        " fmv.d.x fs11, s11\n mv t0, a0\n mv a0, a1\n mv a1, a2\n jalr t0\n la t0, saved_ans\n sd a0, 0(t0)\n"
        " li a0, 0\n li t0, 1901\n beq s0, t0, 1f\n li t1, 1\n or a0, a0, t1\n1:\n li t0, 2001\n beq s1, t0, 1f\n"
        " li t1, 2\n or a0, a0, t1\n1:\n li t0, 2101\n beq s2, t0, 1f\n li t1, 4\n or a0, a0, t1\n1:\n li t0, 2201\n"
        " beq s3, t0, 1f\n li t1, 8\n or a0, a0, t1\n1:\n li t0, 2301\n beq s4, t0, 1f\n li t1, 16\n or a0, a0, t1\n"
        "1:\n li t0, 2401\n beq s5, t0, 1f\n li t1, 32\n or a0, a0, t1\n1:\n li t0, 2501\n beq s6, t0, 1f\n li t1, 64\n"
        " or a0, a0, t1\n1:\n li t0, 2601\n beq s7, t0, 1f\n li t1, 128\n or a0, a0, t1\n1:\n li t0, 2701\n"
        " beq s8, t0, 1f\n li t1, 256\n or a0, a0, t1\n1:\n li t0, 2801\n beq s9, t0, 1f\n li t1, 512\n or a0, a0, t1\n"
        "1:\n li t0, 2901\n beq s10, t0, 1f\n li t1, 1024\n or a0, a0, t1\n1:\n li t0, 3001\n beq s11, t0, 1f\n"
        " li t1, 2048\n or a0, a0, t1\n1:\n la t0, marks\n ld t0, 0(t0)\n beq sp, t0, 1f\n li t1, 4096\n"
        " or a0, a0, t1\n mv sp, t0\n1:\n fmv.x.d t0, fs0\n li t1, 1901\n beq t0, t1, 1f\n li t1, 8192\n"
        " or a0, a0, t1\n1:\n fmv.x.d t0, fs1\n li t1, 2001\n beq t0, t1, 1f\n li t1, 16384\n or a0, a0, t1\n1:\n"
        " fmv.x.d t0, fs2\n li t1, 2101\n beq t0, t1, 1f\n li t1, 32768\n or a0, a0, t1\n1:\n fmv.x.d t0, fs3\n"
        " li t1, 2201\n beq t0, t1, 1f\n li t1, 65536\n or a0, a0, t1\n1:\n fmv.x.d t0, fs4\n li t1, 2301\n"
        " beq t0, t1, 1f\n li t1, 131072\n or a0, a0, t1\n1:\n fmv.x.d t0, fs5\n li t1, 2401\n beq t0, t1, 1f\n"
        " li t1, 262144\n or a0, a0, t1\n1:\n fmv.x.d t0, fs6\n li t1, 2501\n beq t0, t1, 1f\n li t1, 524288\n"
        " or a0, a0, t1\n1:\n fmv.x.d t0, fs7\n li t1, 2601\n beq t0, t1, 1f\n li t1, 1048576\n or a0, a0, t1\n1:\n"
        " fmv.x.d t0, fs8\n li t1, 2701\n beq t0, t1, 1f\n li t1, 2097152\n or a0, a0, t1\n1:\n fmv.x.d t0, fs9\n"
        " li t1, 2801\n beq t0, t1, 1f\n li t1, 4194304\n or a0, a0, t1\n1:\n fmv.x.d t0, fs10\n li t1, 2901\n"
        " beq t0, t1, 1f\n li t1, 8388608\n or a0, a0, t1\n1:\n fmv.x.d t0, fs11\n li t1, 3001\n beq t0, t1, 1f\n"
        " li t1, 16777216\n or a0, a0, t1\n1:\n frrm t0\n ld t1, 200(sp)\n beq t0, t1, 1f\n li t1, 33554432\n"
        " or a0, a0, t1\n1:\n ld ra, 0(sp)\n ld s0, 8(sp)\n ld s1, 16(sp)\n ld s2, 24(sp)\n ld s3, 32(sp)\n"
        " ld s4, 40(sp)\n ld s5, 48(sp)\n ld s6, 56(sp)\n ld s7, 64(sp)\n ld s8, 72(sp)\n ld s9, 80(sp)\n"
        " ld s10, 88(sp)\n ld s11, 96(sp)\n fld fs0, 104(sp)\n fld fs1, 112(sp)\n fld fs2, 120(sp)\n fld fs3, 128(sp)\n"
        " fld fs4, 136(sp)\n fld fs5, 144(sp)\n fld fs6, 152(sp)\n fld fs7, 160(sp)\n fld fs8, 168(sp)\n"
        " fld fs9, 176(sp)\n fld fs10, 184(sp)\n fld fs11, 192(sp)\n addi sp, sp, 224\n ret\n.bss\n.p2align 3\n"
        "marks: .quad 0\n.globl saved_ans\nsaved_ans: .quad 0\n.text\n");
#elif defined(__arm__)
/* the same on t32a: r0-r3, r12, lr and d0-d7 are the caller's; p_wreck2 works the answer out first */
long p_wreck2(long a, double x) { return a + (long)x; }
/* aligned: 8, AAPCS's at a call. saved: marks in r4-r11 and d8-d15 (bits 8192 up), sp 4096 */
__asm__(".syntax unified\n.thumb\n.text\n.globl p_wreck\n.type p_wreck,%function\n.thumb_func\np_wreck:\n"
        " push {r4, lr}\n bl p_wreck2\n mvn r1, #0\n mov r2, r1\n mov r3, r1\n mov r12, r1\n vmov d0, r1, r1\n"
        " vmov d1, r1, r1\n vmov d2, r1, r1\n vmov d3, r1, r1\n vmov d4, r1, r1\n vmov d5, r1, r1\n"
        " vmov d6, r1, r1\n vmov d7, r1, r1\n pop {r4, pc}\n.globl p_aligned\n.type p_aligned,%function\n"
        ".thumb_func\np_aligned:\n ldr r0, [sp, #8]\n mov r1, sp\n and r1, r1, #7\n subs r0, r0, r1\n bx lr\n"
        ".globl saved\n.type saved,%function\n.thumb_func\nsaved:\n push {r4-r11, lr}\n sub sp, sp, #4\n"
        " vpush {d8-d15}\n ldr r12, =marks\n str sp, [r12]\n movw r4, #1901\n movw r5, #2001\n movw r6, #2101\n"
        " movw r7, #2201\n movw r8, #2301\n movw r9, #2401\n movw r10, #2501\n movw r11, #2601\n"
        " vmov d8, r4, r4\n vmov d9, r5, r5\n vmov d10, r6, r6\n vmov d11, r7, r7\n vmov d12, r8, r8\n"
        " vmov d13, r9, r9\n vmov d14, r10, r10\n vmov d15, r11, r11\n mov r12, r0\n mov r0, r1\n mov r1, r2\n"
        " blx r12\n ldr r1, =saved_ans\n str r0, [r1]\n movs r0, #0\n movw r1, #1901\n cmp r4, r1\n beq 1f\n"
        " orr r0, r0, #1\n1:\n movw r1, #2001\n cmp r5, r1\n beq 1f\n orr r0, r0, #2\n1:\n movw r1, #2101\n"
        " cmp r6, r1\n beq 1f\n orr r0, r0, #4\n1:\n movw r1, #2201\n cmp r7, r1\n beq 1f\n orr r0, r0, #8\n1:\n"
        " movw r1, #2301\n cmp r8, r1\n beq 1f\n orr r0, r0, #16\n1:\n movw r1, #2401\n cmp r9, r1\n beq 1f\n"
        " orr r0, r0, #32\n1:\n movw r1, #2501\n cmp r10, r1\n beq 1f\n orr r0, r0, #64\n1:\n movw r1, #2601\n"
        " cmp r11, r1\n beq 1f\n orr r0, r0, #128\n1:\n ldr r1, =marks\n ldr r1, [r1]\n cmp sp, r1\n beq 1f\n"
        " orr r0, r0, #4096\n mov sp, r1\n1:\n vmov r1, r2, d8\n movw r3, #1901\n cmp r1, r3\n bne 2f\n"
        " cmp r2, r3\n beq 1f\n2:\n orr r0, r0, #8192\n1:\n vmov r1, r2, d9\n movw r3, #2001\n cmp r1, r3\n"
        " bne 2f\n cmp r2, r3\n beq 1f\n2:\n orr r0, r0, #16384\n1:\n vmov r1, r2, d10\n movw r3, #2101\n"
        " cmp r1, r3\n bne 2f\n cmp r2, r3\n beq 1f\n2:\n orr r0, r0, #32768\n1:\n vmov r1, r2, d11\n"
        " movw r3, #2201\n cmp r1, r3\n bne 2f\n cmp r2, r3\n beq 1f\n2:\n orr r0, r0, #65536\n1:\n"
        " vmov r1, r2, d12\n movw r3, #2301\n cmp r1, r3\n bne 2f\n cmp r2, r3\n beq 1f\n2:\n"
        " orr r0, r0, #131072\n1:\n vmov r1, r2, d13\n movw r3, #2401\n cmp r1, r3\n bne 2f\n cmp r2, r3\n"
        " beq 1f\n2:\n orr r0, r0, #262144\n1:\n vmov r1, r2, d14\n movw r3, #2501\n cmp r1, r3\n bne 2f\n"
        " cmp r2, r3\n beq 1f\n2:\n orr r0, r0, #524288\n1:\n vmov r1, r2, d15\n movw r3, #2601\n cmp r1, r3\n"
        " bne 2f\n cmp r2, r3\n beq 1f\n2:\n orr r0, r0, #1048576\n1:\n vpop {d8-d15}\n add sp, sp, #4\n"
        " pop {r4-r11, pc}\n.ltorg\n.bss\n.p2align 2\nmarks: .long 0\n.globl saved_ans\nsaved_ans: .long 0\n"
        ".text\n");
#elif defined(__riscv) && __riscv_xlen == 32
/* the same on rv32 (ilp32, no float registers): a0-a7, t0-t6 and ra are the caller's */
long p_wreck2(long a, double x) { return a + (long)x; }
/* aligned: 16. saved: marks in s0-s11, sp 4096 */
__asm__(".text\n.globl p_wreck\np_wreck:\n addi sp, sp, -16\n sw ra, 12(sp)\n call p_wreck2\n lw ra, 12(sp)\n"
        " addi sp, sp, 16\n li a1, -1\n mv a2, a1\n mv a3, a1\n mv a4, a1\n mv a5, a1\n mv a6, a1\n mv a7, a1\n"
        " mv t0, a1\n mv t1, a1\n mv t2, a1\n mv t3, a1\n mv t4, a1\n mv t5, a1\n mv t6, a1\n ret\n"
        ".globl p_aligned\np_aligned:\n andi t0, sp, 15\n sub a0, a6, t0\n ret\n.globl saved\nsaved:\n"
        " addi sp, sp, -64\n sw ra, 0(sp)\n sw s0, 4(sp)\n sw s1, 8(sp)\n sw s2, 12(sp)\n sw s3, 16(sp)\n"
        " sw s4, 20(sp)\n sw s5, 24(sp)\n sw s6, 28(sp)\n sw s7, 32(sp)\n sw s8, 36(sp)\n sw s9, 40(sp)\n"
        " sw s10, 44(sp)\n sw s11, 48(sp)\n la t0, marks\n sw sp, 0(t0)\n li s0, 1901\n li s1, 2001\n"
        " li s2, 2101\n li s3, 2201\n li s4, 2301\n li s5, 2401\n li s6, 2501\n li s7, 2601\n li s8, 2701\n"
        " li s9, 2801\n li s10, 2901\n li s11, 3001\n mv t0, a0\n mv a0, a1\n mv a1, a2\n jalr t0\n"
        " la t0, saved_ans\n sw a0, 0(t0)\n li a0, 0\n li t0, 1901\n beq s0, t0, 1f\n li t1, 1\n or a0, a0, t1\n"
        "1:\n li t0, 2001\n beq s1, t0, 1f\n li t1, 2\n or a0, a0, t1\n1:\n li t0, 2101\n beq s2, t0, 1f\n"
        " li t1, 4\n or a0, a0, t1\n1:\n li t0, 2201\n beq s3, t0, 1f\n li t1, 8\n or a0, a0, t1\n1:\n"
        " li t0, 2301\n beq s4, t0, 1f\n li t1, 16\n or a0, a0, t1\n1:\n li t0, 2401\n beq s5, t0, 1f\n"
        " li t1, 32\n or a0, a0, t1\n1:\n li t0, 2501\n beq s6, t0, 1f\n li t1, 64\n or a0, a0, t1\n1:\n"
        " li t0, 2601\n beq s7, t0, 1f\n li t1, 128\n or a0, a0, t1\n1:\n li t0, 2701\n beq s8, t0, 1f\n"
        " li t1, 256\n or a0, a0, t1\n1:\n li t0, 2801\n beq s9, t0, 1f\n li t1, 512\n or a0, a0, t1\n1:\n"
        " li t0, 2901\n beq s10, t0, 1f\n li t1, 1024\n or a0, a0, t1\n1:\n li t0, 3001\n beq s11, t0, 1f\n"
        " li t1, 2048\n or a0, a0, t1\n1:\n la t0, marks\n lw t0, 0(t0)\n beq sp, t0, 1f\n li t1, 4096\n"
        " or a0, a0, t1\n mv sp, t0\n1:\n lw ra, 0(sp)\n lw s0, 4(sp)\n lw s1, 8(sp)\n lw s2, 12(sp)\n"
        " lw s3, 16(sp)\n lw s4, 20(sp)\n lw s5, 24(sp)\n lw s6, 28(sp)\n lw s7, 32(sp)\n lw s8, 36(sp)\n"
        " lw s9, 40(sp)\n lw s10, 44(sp)\n lw s11, 48(sp)\n addi sp, sp, 64\n ret\n.bss\n.p2align 2\n"
        "marks: .long 0\n.globl saved_ans\nsaved_ans: .long 0\n.text\n");
#elif defined(__mips__)
/* the same on o32 (soft float): at, v0 v1, a0-a3, t0-t9 and ra are the caller's */
long p_wreck2(long a, double x) { return a + (long)x; }
/* aligned: 8, o32's. saved: marks in s0-s7 and fp, sp 4096 */
__asm__(".text\n.set noreorder\n.set noat\n.globl p_wreck\np_wreck:\n addiu $sp, $sp, -24\n sw $ra, 20($sp)\n"
        " jal p_wreck2\n nop\n lw $ra, 20($sp)\n addiu $sp, $sp, 24\n li $v1, -1\n move $at, $v1\n"
        " move $a0, $v1\n move $a1, $v1\n move $a2, $v1\n move $a3, $v1\n move $t0, $v1\n move $t1, $v1\n"
        " move $t2, $v1\n move $t3, $v1\n move $t4, $v1\n move $t5, $v1\n move $t6, $v1\n move $t7, $v1\n"
        " move $t8, $v1\n move $t9, $v1\n jr $ra\n nop\n.globl p_aligned\np_aligned:\n lw $v0, 24($sp)\n"
        " andi $t0, $sp, 7\n jr $ra\n subu $v0, $v0, $t0\n.globl saved\nsaved:\n addiu $sp, $sp, -64\n"
        " sw $ra, 16($sp)\n sw $s0, 20($sp)\n sw $s1, 24($sp)\n sw $s2, 28($sp)\n sw $s3, 32($sp)\n"
        " sw $s4, 36($sp)\n sw $s5, 40($sp)\n sw $s6, 44($sp)\n sw $s7, 48($sp)\n sw $fp, 52($sp)\n"
        " lui $t0, %hi(marks)\n sw $sp, %lo(marks)($t0)\n li $s0, 1901\n li $s1, 2001\n li $s2, 2101\n"
        " li $s3, 2201\n li $s4, 2301\n li $s5, 2401\n li $s6, 2501\n li $s7, 2601\n li $fp, 2701\n"
        " move $t9, $a0\n move $a0, $a1\n jalr $t9\n move $a1, $a2\n lui $t0, %hi(saved_ans)\n"
        " sw $v0, %lo(saved_ans)($t0)\n move $v0, $zero\n li $t0, 1901\n beq $s0, $t0, 1f\n nop\n"
        " ori $v0, $v0, 1\n1:\n li $t0, 2001\n beq $s1, $t0, 1f\n nop\n ori $v0, $v0, 2\n1:\n li $t0, 2101\n"
        " beq $s2, $t0, 1f\n nop\n ori $v0, $v0, 4\n1:\n li $t0, 2201\n beq $s3, $t0, 1f\n nop\n"
        " ori $v0, $v0, 8\n1:\n li $t0, 2301\n beq $s4, $t0, 1f\n nop\n ori $v0, $v0, 16\n1:\n li $t0, 2401\n"
        " beq $s5, $t0, 1f\n nop\n ori $v0, $v0, 32\n1:\n li $t0, 2501\n beq $s6, $t0, 1f\n nop\n"
        " ori $v0, $v0, 64\n1:\n li $t0, 2601\n beq $s7, $t0, 1f\n nop\n ori $v0, $v0, 128\n1:\n li $t0, 2701\n"
        " beq $fp, $t0, 1f\n nop\n ori $v0, $v0, 256\n1:\n lui $t0, %hi(marks)\n lw $t0, %lo(marks)($t0)\n"
        " beq $sp, $t0, 1f\n nop\n ori $v0, $v0, 4096\n move $sp, $t0\n1:\n lw $ra, 16($sp)\n lw $s0, 20($sp)\n"
        " lw $s1, 24($sp)\n lw $s2, 28($sp)\n lw $s3, 32($sp)\n lw $s4, 36($sp)\n lw $s5, 40($sp)\n"
        " lw $s6, 44($sp)\n lw $s7, 48($sp)\n lw $fp, 52($sp)\n jr $ra\n addiu $sp, $sp, 64\n.set at\n"
        ".set reorder\n.bss\n.p2align 2\nmarks: .long 0\n.globl saved_ans\nsaved_ans: .long 0\n.text\n");
#elif defined(__i386__)
/* the same on i386: arguments on the stack, ebx esi edi ebp saved, every xmm the caller's */
__asm__(".text\n.globl p_wreck\np_wreck:\n cvttsd2si 8(%esp),%eax\n add 4(%esp),%eax\n mov $-1,%ecx\n mov %ecx,%edx\n"
        " pcmpeqd %xmm0,%xmm0\n movaps %xmm0,%xmm1\n movaps %xmm0,%xmm2\n movaps %xmm0,%xmm3\n movaps %xmm0,%xmm4\n movaps %xmm0,%xmm5\n movaps %xmm0,%xmm6\n movaps %xmm0,%xmm7\n ret\n"
/* aligned: 1 when esp is 16 aligned before the call, and the last stack argument is right */
        ".globl p_aligned\np_aligned:\n lea 4(%esp),%eax\n and $15,%eax\n neg %eax\n add 28(%esp),%eax\n ret\n"
/* saved: marks in ebx esi edi ebp, mxcsr, x87 cw and df; calls the first argument with the next two; eax a bit per loss */
        ".globl saved\nsaved:\n push %ebx\n push %esi\n push %edi\n push %ebp\n sub $28,%esp\n"
        " stmxcsr 8(%esp)\n fnstcw 12(%esp)\n mov %esp,marks\n"
        " mov 52(%esp),%eax\n mov %eax,(%esp)\n mov 56(%esp),%eax\n mov %eax,4(%esp)\n mov 48(%esp),%eax\n"
        " mov $0x11111111,%ebx\n mov $0x22222222,%esi\n mov $0x33333333,%edi\n mov $0x44444444,%ebp\n"
        " call *%eax\n mov %eax,saved_ans\n xor %eax,%eax\n"
        " cmp $0x11111111,%ebx\n je 1f\n or $1,%eax\n1: cmp $0x22222222,%esi\n je 1f\n or $2,%eax\n"
        "1: cmp $0x33333333,%edi\n je 1f\n or $4,%eax\n1: cmp $0x44444444,%ebp\n je 1f\n or $8,%eax\n"
        "1: cmp %esp,marks\n je 1f\n or $64,%eax\n mov marks,%esp\n1: stmxcsr 16(%esp)\n mov 16(%esp),%ecx\n xor 8(%esp),%ecx\n test $0xffc0,%ecx\n je 1f\n or $128,%eax\n"
        "1: fnstcw 20(%esp)\n mov 20(%esp),%cx\n cmp 12(%esp),%cx\n je 1f\n or $256,%eax\n1: pushf\n pop %ecx\n test $0x400,%ecx\n je 1f\n or $512,%eax\n cld\n"
        "1: add $28,%esp\n pop %ebp\n pop %edi\n pop %esi\n pop %ebx\n ret\n"
        ".bss\nmarks: .long 0\n.globl saved_ans\nsaved_ans: .long 0\n.text\n");
#else
#error "seam-p.c: no stubs for this target"
#endif
extern long saved(void *, long, long), saved_ans;

long p_down(long n, long (*f)(long)) { return f(n - 1); }
long p_vsum(int n, va_list a) { long r = 0; for (int i = 0; i < n; i++) r = r * 3 + va_arg(a, long); return r; }
double p_dvsum(int n, va_list a) { double r = 0; for (int i = 0; i < n; i++) r = r * 2 + va_arg(a, double) + va_arg(a, int); return r; }
struct s24 p_big(long n) { struct s24 s = {n, n + 1, n + 2}; return s; }
static long vhand(int n, ...) { va_list a; va_start(a, n); long r = m_vtake(n, a); va_end(a); return r; }
static jmp_buf jb;
static long thrower(long n) { if (n == 2) longjmp(jb, 7); return m_back(n); }
static long live(long a, long b) { return m_live(a, b, 3, 4, 5, 6, 1.0, 2.0, 3.0); }
static void jumped(void) {
  int r = setjmp(jb);
  if (!r) { thrower(2); want("longjmp", 0, 1); } else want("longjmp", r, 7);
}
int main(void) {
  long fold = 0;
  for (int i = 1; i <= 12; i++) fold = fold * 3 + i;
  want("vsum", m_vsum(12, 1L, 2L, 3L, 4L, 5L, 6L, 7L, 8L, 9L, 10L, 11L, 12L), fold);
  want("vtake", vhand(12, 1L, 2L, 3L, 4L, 5L, 6L, 7L, 8L, 9L, 10L, 11L, 12L), fold);
  want("vcopy", m_vcopy(9, 1L, 2L, 3L, 4L, 5L, 6L, 7L, 8L, 9L), 0);
  double d = 0;
  for (int i = 1; i <= 10; i++) d = d * 2 + (i + .5) + i;
  want("dvsum", (long)(1024 * m_dvsum(10, 1.5, 1, 2.5, 2, 3.5, 3, 4.5, 4, 5.5, 5, 6.5, 6, 7.5, 7, 8.5, 8, 9.5, 9, 10.5, 10)), (long)(1024 * d));
  want("live", live(1, 2), LIVE);
  want("back", m_back(40), 820);
  want("big", m_big(5), 5 + 12 + 28);
  for (long n = 0; n < 40; n++) want("stack alignment", m_stack(n), 15);
#ifdef __x86_64__
  for (int k = 0; k < 4; k++) want("al", m_al(k), 1);
  want("saved over al", saved(m_al, 3, 0), 0);
#endif
  want("tail", m_tail(40, 2), 44);
  want("saved over live", saved(live, 1, 2), 0); want("saved live answer", saved_ans, LIVE);
  want("saved over m_live", saved(m_live, 1, 2), 0);
  want("saved over back", saved(m_back, 30, 0), 0);
  want("saved over stack", saved(m_stack, 9, 0), 0);
  want("saved over tail", saved(m_tail, 4, 5), 0);
  want("saved over big", saved(m_big, 3, 0), 0);
#ifdef HELD
  want("narrow", ((long (*)(long, long, long, long, long))m_narrow)(0x7fffff81, 0x7fffff82, 0x7fff8003, 0x7fff8004, 1), -127 + 0x82 * 2 + (0x8003 - 65536) * 3L + 0x8004 * 4L + 1);
#endif
  jumped();
  return nbad != 0;
}
