.data
pairs:  .word 0x7FFFFFFF, 0x00000001
        .word 0xFFFFFFFF, 0x00000001
        .word 0x80000000, 0x80000000
        .word 0x00000001, 0x00000002
        .word 0x80000000, 0xFFFFFFFF

.text
.globl main

main:
        la    $s0, pairs            # con tro duyet mang pairs
        li    $s1, 5                # so luong cap can kiem tra

loop:
        beqz  $s1, exit             # het 5 cap thi ket thuc
        lw    $a0, 0($s0)           # nap A vao $a0
        lw    $a1, 4($s0)           # nap B vao $a1

        jal   add_flags             # goi add_flags -> $v0 = tong, $v1 = C + 2V

        move  $a0, $v0              # truyen tong vao $a0
        move  $a1, $v1              # truyen ma co vao $a1
        jal   print_pair            # in ket qua dang hex

        addi  $s0, $s0, 8           # chuyen sang cap (A, B) tiep theo
        addi  $s1, $s1, -1          # giam bien dem
        j     loop

exit:
        li    $v0, 10               # thoat chuong trinh
        syscall

add_flags:
        addu  $v0, $a0, $a1         #  $v0 = tong 32 bit thap
        sltu  $t0, $v0, $a0         #  C = 1 neu tong < A (khong dau)
        xor   $t1, $a0, $a1         #  bit 31 = 0 neu A, B cung dau
        nor   $t1, $t1, $zero       #  bit 31 = 1 neu A, B cung dau
        xor   $t2, $v0, $a0         #  bit 31 = 1 neu tong khac dau A
        and   $t1, $t1, $t2         #  bit 31 = 1 neu tran co dau (V)
        srl   $t1, $t1, 31          #  dua bit V ve bit 0
        sll   $t1, $t1, 1           #  tinh 2*V
        or    $v1, $t0, $t1         #  $v1 = C + 2V
        jr    $ra                   #  tro ve main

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