.data
# 5 cap kiem thu theo Bang 16
div_s_pairs:
        .word 7,          2
        .word -7,         2
        .word 7,          -2
        .word -7,         -2
        .word 0x80000000, -1

buf:    .space 16

.text
.globl main
main:
        la    $s0, div_s_pairs
        li    $s1, 5

loop_mr:
        beqz  $s1, test_itoa_min
        lw    $s2, 0($s0)           # A
        lw    $s3, 4($s0)           # B

        # 1. Goi div_sw -> in (thuong, so du) bang itoa
        move  $a0, $s2
        move  $a1, $s3
        jal   div_sw
        move  $s4, $v0              # thuong
        move  $s5, $v1              # so du

        move  $a0, $s4
        la    $a1, buf
        jal   itoa
        la    $a0, buf
        li    $v0, 4
        syscall

        li    $a0, 44               # ','
        li    $v0, 11
        syscall
        li    $a0, 32               # ' '
        li    $v0, 11
        syscall

        move  $a0, $s5
        la    $a1, buf
        jal   itoa
        la    $a0, buf
        li    $v0, 4
        syscall

        li    $a0, 9                # tab '\t'
        li    $v0, 11
        syscall

        # 2. Goi div (MARS) -> in (thuong, so du) bang syscall 1
        div   $s2, $s3
        mflo  $a0
        li    $v0, 1
        syscall

        li    $a0, 44               # ','
        li    $v0, 11
        syscall
        li    $a0, 32               # ' '
        li    $v0, 11
        syscall

        mfhi  $a0
        li    $v0, 1
        syscall

        li    $a0, 10               # xuong dong
        li    $v0, 11
        syscall

        addi  $s0, $s0, 8
        addi  $s1, $s1, -1
        j     loop_mr

test_itoa_min:
        # Kiem tra rieng itoa(-2147483648)
        li    $a0, 0x80000000
        la    $a1, buf
        jal   itoa
        la    $a0, buf
        li    $v0, 4
        syscall

        li    $v0, 10
        syscall


# div_sw: chia 2 so co dau bu 2 32-bit
#   vao: $a0 = A (so bi chia), $a1 = B (so chia)
#   ra : $v0 = thuong, $v1 = so du = A - thuong * B

div_sw:
        addi  $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)           # luu A goc
        sw    $s1, 4($sp)           # luu B goc
        sw    $s2, 0($sp)           # luu co dau thuong

        move  $s0, $a0
        move  $s1, $a1

        # Neu B == 0 -> goi thang divu_sw xu ly chia cho 0
        bnez  $a1, div_s_check_sign
        jal   divu_sw
        j     div_s_exit

div_s_check_sign:
        xor   $s2, $a0, $a1         # bit 31 = 1 neu A va B trai dau
        srl   $s2, $s2, 31

        bgez  $a0, div_s_abs_b
        subu  $a0, $zero, $a0       # |A| (khong dau)

div_s_abs_b:
        bgez  $a1, div_s_call
        subu  $a1, $zero, $a1       # |B| (khong dau)

div_s_call:
        jal   divu_sw               # $v0 = |A| / |B|

        # Dao dau thuong neu A va B trai dau
        beqz  $s2, div_s_rem
        subu  $v0, $zero, $v0

div_s_rem:
        # Tinh so du theo cong thuc slide: So du = So bi chia - Thuong * So chia
        mul   $t0, $v0, $s1         # Thuong * So chia (32 bit thap)
        subu  $v1, $s0, $t0         # So du = A - Thuong * B

div_s_exit:
        lw    $s2, 0($sp)
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addi  $sp, $sp, 16
        jr    $ra


# itoa: doi so co dau 32-bit sang chuoi thap phan (in '-' roi goi utoa)
#   vao: $a0 = gia tri co dau, $a1 = dia chi vung dem
#   ra : $v0 = do dai chuoi (tinh ca dau '-' neu co)

itoa:
        addi  $sp, $sp, -8
        sw    $ra, 4($sp)
        sw    $s0, 0($sp)

        bgez  $a0, itoa_pos         # neu >= 0 thi goi thang utoa

        li    $t0, 45               # ky tu '-'
        sb    $t0, 0($a1)           # ghi '-' vao byte dau
        subu  $a0, $zero, $a0       # lay tri tuyet doi (xu ly duoc ca 0x80000000)
        addi  $a1, $a1, 1           # dich con tro vung dem sang phai 1 byte
        jal   utoa
        addi  $v0, $v0, 1           # cong them 1 ky tu cho dau '-'
        j     itoa_done

itoa_pos:
        jal   utoa

itoa_done:
        lw    $s0, 0($sp)
        lw    $ra, 4($sp)
        addi  $sp, $sp, 8
        jr    $ra

# utoa, rev_range, divu_sw 
utoa:
        addi  $sp, $sp, -16
        sw    $ra, 12($sp)
        sw    $s0, 8($sp)
        sw    $s1, 4($sp)
        sw    $s2, 0($sp)

        move  $s0, $a1
        move  $s1, $a0
        li    $s2, 0

        bnez  $s1, utoa_loop
        li    $t0, 48
        sb    $t0, 0($s0)
        sb    $zero, 1($s0)
        li    $v0, 1
        j     utoa_exit

utoa_loop:
        beqz  $s1, utoa_reverse
        move  $a0, $s1
        li    $a1, 10
        jal   divu_sw

        move  $s1, $v0
        addi  $t0, $v1, 48
        add   $t1, $s0, $s2
        sb    $t0, 0($t1)
        addi  $s2, $s2, 1
        j     utoa_loop

utoa_reverse:
        add   $t1, $s0, $s2
        sb    $zero, 0($t1)

        move  $a0, $s0
        li    $a1, 0
        addi  $a2, $s2, -1
        jal   rev_range

        move  $v0, $s2

utoa_exit:
        lw    $s2, 0($sp)
        lw    $s1, 4($sp)
        lw    $s0, 8($sp)
        lw    $ra, 12($sp)
        addi  $sp, $sp, 16
        jr    $ra

rev_range:
        bge   $a1, $a2, rev_done
        add   $t0, $a0, $a1
        add   $t1, $a0, $a2
        lbu   $t2, 0($t0)
        lbu   $t3, 0($t1)
        sb    $t3, 0($t0)
        sb    $t2, 0($t1)
        addi  $a1, $a1, 1
        addi  $a2, $a2, -1
        j     rev_range
rev_done:
        jr    $ra

divu_sw:
        bnez  $a1, divu_init
        li    $v0, 0xFFFFFFFF
        move  $v1, $a0
        jr    $ra

divu_init:
        move  $v1, $a0
        li    $t0, 0
        move  $t1, $a1
        li    $t2, 0
        li    $v0, 0
        li    $t3, 33

divu_loop:
        beqz  $t3, divu_done

        sltu  $t4, $t0, $t1
        bnez  $t4, divu_shift_only
        bne   $t0, $t1, divu_sub
        sltu  $t4, $v1, $t2
        bnez  $t4, divu_shift_only

divu_sub:
        sltu  $t4, $v1, $t2
        subu  $v1, $v1, $t2
        subu  $t0, $t0, $t1
        subu  $t0, $t0, $t4

        sll   $v0, $v0, 1
        ori   $v0, $v0, 1
        j     divu_shift_div

divu_shift_only:
        sll   $v0, $v0, 1

divu_shift_div:
        sll   $t4, $t1, 31
        srl   $t2, $t2, 1
        or    $t2, $t2, $t4
        srl   $t1, $t1, 1

        addi  $t3, $t3, -1
        j     divu_loop

divu_done:
        jr    $ra