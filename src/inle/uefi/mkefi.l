; src/inle/uefi/mkefi.l -- the firmware seam in holo IR, linked with mooncc's loader objects
; into the PE32+ for the ESP (BOOTX64.EFI / BOOTAA64.EFI). runs after holo/{elf,obj,link,pe}.l.
; the thunks are laid first so the PE entry is the first text byte. x86-64 UEFI is ms_abi
; against sysv C, so both directions shuffle; a64 is AAPCS64, so only efi_go and efi_stay
; carry weight.
;   efiboot -- firmware enters here.
;   efi_call -- every UEFI service goes back OUT through this; efi_back, a protocol of ours IN.
;   efi_call_on(top, fn, a, b, c) -- one service on the stack ending at top: StartImage, whose
;     child may write over low memory, ours stack and all, once it has left boot services.
;   efi_go(tables, entry) -- the instructions C cannot spell: interrupts off,
;     our tables in, jump to the kernel. never returns.

;; -- x86-64: ms_abi in, sysv out -------------------------------------------
;; rsi/rdi are ms callee-saved and sysv scratch: the only registers saved (the loader C
;; keeps off the floats; sub 8 aligns for sysv). holo: r1=rcx r2=rdx r5=rsi r6=rdi r7=r8 r8=r9.
(borrow 'posix)
(: efi-ir-x64
    '((label efiboot)
      (push r5)                   ; rsi
      (push r6)                   ; rdi
      (sub sp sp 8)
      (mov r6 r1)                 ; rdi = ImageHandle
      (mov r5 r2)                 ; rsi = SystemTable*
      (call efi_main)
      (add sp sp 8)
      (pop r6)
      (pop r5)
      (ret)                       ; rax = the EFI status, back to firmware
      (label efi_call)
      (mov r0 r6)                 ; rax = fn
      (sub sp sp 56)              ; shadow 32 + arg5 slot + 16-alignment
      (st sp 32 r8)               ; e (sysv r9) -> the stack arg
      (mov r8 r7)                 ; ms r9 = d (sysv r8)
      (mov r7 r1)                 ; ms r8 = c (sysv rcx)
      (mov r1 r5)                 ; ms rcx = a (sysv rsi); b rides rdx as-is
      (callr r0)
      (add sp sp 56)
      (ret)
      ;; efi_call6: a sixth (LoadImage's out handle) rides the sysv stack at entry+8
      (label efi_call6)
      (ld r0 sp 8)                ; f
      (sub sp sp 56)
      (st sp 40 r0)
      (st sp 32 r8)               ; e
      (mov r0 r6)                 ; fn
      (mov r8 r7)
      (mov r7 r1)
      (mov r1 r5)
      (callr r0)
      (add sp sp 56)
      (ret)
      ;; efi_call_on: sysv (top fn a b c) to ms fn(a, b, c) on top's stack. rsi, ms callee-saved,
      ;; keeps ours; top is 16-aligned, so the shadow leaves the call aligned
      (label efi_call_on)
      (mov r0 r5)                 ; rax = fn
      (mov r5 sp)                 ; rsi = our stack
      (mov sp r6)                 ; theirs
      (sub sp sp 32)              ; shadow
      (mov r6 r1)                 ; b (sysv rcx), by rdi
      (mov r1 r2)                 ; ms rcx = a (sysv rdx)
      (mov r2 r6)                 ; ms rdx = b; c rides r8 as-is
      (callr r0)
      (mov sp r5)
      (ret)
      ;; efi_back: a protocol we install, called by firmware or a child image. `this` (rcx)
      ;; leads with the ms entry, then the sysv C it lands in: fn(this, rdx, r8, r9, arg5)
      (label efi_back)
      (push r5)
      (push r6)
      (sub sp sp 8)
      (ld r0 r1 8)                ; this->fn
      (mov r6 r1)                 ; rdi = this
      (mov r5 r2)                 ; rsi = ms rdx
      (mov r2 r7)                 ; rdx = ms r8
      (mov r1 r8)                 ; rcx = ms r9
      (ld r7 sp 64)               ; r8 = the ms stack arg, past the shadow, the two pushes and the pad
      (callr r0)
      (add sp sp 8)
      (pop r6)
      (pop r5)
      (ret)
      ;; efi_go(pml4, entry): the new tables identity-map the low 4G, so the loader and its
      ;; stack ride through. EFER.NXE first: the tables NX the hhdm, and bit 63 is reserved
      ;; while NXE is clear. rdmsr/wrmsr spare rdi and rsi.
      (label efi_go)
      (raw (250))                 ; cli
      ;; efi_stay(pml4, entry): the same with interrupts left on, the firmware's to field
      (label efi_stay)
      (raw (185 128 0 0 192))     ; mov $0xC0000080, %ecx -- EFER
      (raw (15 50))               ; rdmsr
      (raw (13 0 8 0 0))          ; or $0x800, %eax -- NXE
      (raw (15 48))               ; wrmsr
      (raw (15 34 223))           ; mov cr3, rdi
      (jmpr r5))                  ; jmp rsi -- kmain, never back

;; -- a64: AAPCS64 both ways ---------------------------------------------
;; x0..x5 carry (fn a b c d e) in and (a b c d e) out: efi_call is a shuffle and a tail
;; jump. UEFI hands efiboot x0/x1 where efi_main(handle, st) wants them.
   efi-ir-a64
    '((label efiboot)
      (jmp efi_main)              ; x0/x1 already right; LR rides through
      (label efi_call)
      (mov r6 r0)                 ; x6 = fn, then slide a..e down one register
      (mov r0 r1) (mov r1 r2) (mov r2 r3) (mov r3 r4) (mov r4 r5)
      (jmpr r6)
      ;; efi_call6 carries a sixth (LoadImage's out handle) from x6 to x5, so fn rides x7
      (label efi_call6)
      (mov r7 r0)
      (mov r0 r1) (mov r1 r2) (mov r2 r3) (mov r3 r4) (mov r4 r5) (mov r5 r6)
      (jmpr r7)
      ;; efi_call_on keeps this stack: (top fn a b c) slides to fn(a, b, c)
      (label efi_call_on)
      (mov r9 r1)
      (mov r0 r2) (mov r1 r3) (mov r2 r4)
      (jmpr r9)
      ;; efi_back: a protocol we install. `this` leads with this entry, then the C it lands in,
      ;; which takes the arguments as they came
      (label efi_back)
      (ld r9 r0 8)
      (jmpr r9)
      ;; efi_stay(ttbr1, entry, tcr): the guest's switch. TTBR0, MAIR and VBAR stay the
      ;; firmware's, interrupts on; TTBR1 walked from here
      (label efi_stay)
      (msr ttbr1_el1 r0)
      (msr tcr_el1 r2)
      (dsb ish)
      (tlbi vmalle1 zr)
      (dsb ish)
      (isb)
      (jmpr r1)
      ;; efi_go(tables, entry): x0 is TTBR0's root, TTBR1's the page after (loader.c lays them
      ;; adjacent). the MMU is on and both maps identity this code: a switch, made by TLBI + ISB.
      (label efi_go)
      (msri daifset 15)           ; firmware stops servicing at ExitBootServices
      (dsb sy)
      (li r2 0xff00)              ; MAIR: attr0 Device-nGnRnE, attr1 Normal WB
      (msr mair_el1 r2)
      (li r2 0x2B5103510)         ; TCR: 48-bit VA both halves, 4K, 40-bit PA
      (msr tcr_el1 r2)
      (msr ttbr0_el1 r0)
      (add r2 r0 4096)
      (msr ttbr1_el1 r2)
      (isb)                       ; the new regime in force first, so no walk refills from the old
      (dsb ish)
      (tlbi vmalle1 zr)
      (dsb ish)
      (isb)
      (jmpr r1))                  ; the kernel's entry, never back

   efi-exports '("efi_back" "efi_call" "efi_call6" "efi_call_on" "efi_go" "efi_stay")
   (efi-tgt arch) (arch @ "a64" 'a64 'x64)
   (efi-ir arch)  (arch @ "a64" efi-ir-a64 efi-ir-x64)
   (mkboot out arch objs)
    (: srcs (map (f \ uread f @ r
                       (two? r ? [f <>r] (say err ("mkefi: cannot open " + f), quit 1)))
                 objs)
       (pelink (efi-tgt arch)
               (["efi0" (string (objelf (efi-tgt arch) (efi-ir arch) () efi-exports () () () () () () ()))] .  srcs)
               out)))
