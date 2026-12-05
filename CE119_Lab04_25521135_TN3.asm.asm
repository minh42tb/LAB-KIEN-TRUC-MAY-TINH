.data
div_pairs:
        .word 100,        7
        .word 0xFFFFFFFF, 10
        .word 7,          10
        .word 25521135,   10
        .word 12345,      0

.text
.globl main
main:
        la    $s0, div_pairs
        li    $s1, 5

loop_32:
        beqz  $s1, exit_32
        lw    $s2, 0($s0)           # A
        lw    $s3, 4($s0)           # B

        # 1. divu_sw
        move  $a0, $s2
        move  $a1, $s3
        jal   divu_sw
        move  $a0, $v0              # thuong
        move  $a1, $v1              # so du
        jal   print_pair

        # 2. divu (phan cung)
        divu  $s2, $s3
        mflo  $a0                   # thuong
        mfhi  $a1                   # so du
        jal   print_pair

        # Xuong dong ngan cach giua cac cap
        li    $a0, 10
        li    $v0, 11
        syscall

        addi  $s0, $s0, 8
        addi  $s1, $s1, -1
        j     loop_32

exit_32:
        li    $v0, 10
        syscall

divu_sw:
        bnez  $a1, divu_init
        li    $v0, 0xFFFFFFFF
        move  $v1, $a0
        jr    $ra

divu_init:
        move  $v1, $a0              # So du (32 bit thap)
        li    $t0, 0                # So du (32 bit cao)
        move  $t1, $a1              # So chia (32 bit cao)
        li    $t2, 0                # So chia (32 bit thap)
        li    $v0, 0                # Thuong
        li    $t3, 33               # 33 buoc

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