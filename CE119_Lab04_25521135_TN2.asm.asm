.data
test_pairs:
        .word 0xFFFFFFFF, 0xFFFFFFFF
        .word 0x80000000, 0x80000000
        .word 0x7FFFFFFF, 0x80000000
        .word 25521135,   25521135
        .word -25521135,  25521135

.text
.globl main
main:
        la    $s0, test_pairs
        li    $s1, 5

test_loop:
        beqz  $s1, test_exit
        lw    $s2, 0($s0)           # A
        lw    $s3, 4($s0)           # B

        # 1. multu_sw
        move  $a0, $s2
        move  $a1, $s3
        jal   multu_sw
        move  $a0, $v1              # cao
        move  $a1, $v0              # thap
        jal   print_pair

        # 2. multu (phan cung)
        multu $s2, $s3
        mfhi  $a0                   # cao
        mflo  $a1                   # thap
        jal   print_pair

        # 3. mult_sw
        move  $a0, $s2
        move  $a1, $s3
        jal   mult_sw
        move  $a0, $v1              # cao
        move  $a1, $v0              # thap
        jal   print_pair

        # 4. mult (phan cung)
        mult  $s2, $s3
        mfhi  $a0                   # cao
        mflo  $a1                   # thap
        jal   print_pair

        # Xuong dong ngan cach giua cac cap
        li    $a0, 10
        li    $v0, 11
        syscall

        addi  $s0, $s0, 8
        addi  $s1, $s1, -1
        j     test_loop

test_exit:
        li    $v0, 10
        syscall

multu_sw:
        move  $t0, $a0              # $t0 = So bi nhan (32 bit thap)
        li    $t1, 0                # $t1 = So bi nhan (32 bit cao)
        li    $v0, 0                # $v0 = Tich (32 bit thap)
        li    $v1, 0                # $v1 = Tich (32 bit cao)
        li    $t2, 32               # bien dem 32 vong

multu_loop:
        beqz  $t2, multu_done

        andi  $t3, $a1, 1           # lay bit 0 cua So nhan
        beqz  $t3, multu_shift

        addu  $v0, $v0, $t0         # cong 32 bit thap
        sltu  $t4, $v0, $t0         # lay bit nho C
        addu  $v1, $v1, $t1         # cong 32 bit cao
        addu  $v1, $v1, $t4         # cong them bit nho C

multu_shift:
        srl   $t3, $t0, 31          # bit 31 cua $t0
        sll   $t1, $t1, 1           # dich trai 32 bit cao
        or    $t1, $t1, $t3         # chen bit 31 vao bit 0 cua $t1
        sll   $t0, $t0, 1           # dich trai 32 bit thap
        srl   $a1, $a1, 1           # dich phai So nhan

        addi  $t2, $t2, -1
        j     multu_loop

multu_done:
        jr    $ra

mult_sw:
        addi  $sp, $sp, -8
        sw    $ra, 4($sp)

        xor   $t0, $a0, $a1         # bit 31 = 1 neu A va B trai dau
        srl   $t0, $t0, 31
        sw    $t0, 0($sp)

        bgez  $a0, abs_b
        subu  $a0, $zero, $a0

abs_b:
        bgez  $a1, call_multu
        subu  $a1, $zero, $a1

call_multu:
        jal   multu_sw

        lw    $t0, 0($sp)
        beqz  $t0, mult_done

        nor   $v0, $v0, $zero
        nor   $v1, $v1, $zero
        addiu  $v0, $v0, 1
        sltiu  $t1, $v0, 1
        addu  $v1, $v1, $t1

mult_done:
        lw    $ra, 4($sp)
        addi  $sp, $sp, 8
        jr    $ra

#----------------------------------------------------------------
# print_pair (cap san): in $a0 va $a1 dang hex, cach nhau dau cach, roi xuong dong
#   vao: $a0, $a1 ; dung: $t9, $v0 ; khong goi thu tuc khac
#----------------------------------------------------------------
print_pair:
        move  $t9, $a1
        li    $v0, 34               # in so nguyen dang hex
        syscall
        li    $a0, 32               # dau cach
        li    $v0, 11
        syscall
        move  $a0, $t9
        li    $v0, 34
        syscall
        li    $a0, 10               # xuong dong
        li    $v0, 11
        syscall
        jr    $ra