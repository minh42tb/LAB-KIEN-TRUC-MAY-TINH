
# Tinh nang tu chon TC2: Bien dich nguoc (Disassembler)
# Doc lai tung lenh 32 bit trong code_buf, in ca ma may hex va hop ngu tuong ung


.data
    vars:       .word 14, 25, 3, 96, 0, 0, 0, 0 # Mang 8 bien
    code_buf:   .space 512                      # Vung chua ma may
    reg_d:      .word 0                         # So thanh ghi tam dang dung
    code_ptr:   .word 0                         # Con tro ghi ma may

    opt_o1:     .word 1                         # Bat O1 de minh hoa giai ma imm am (-3)

    msg_tab:    .asciiz "   "
    msg_comma:  .asciiz ", "
    msg_lp:     .asciiz "("
    msg_rp:     .asciiz ")"
    msg_nl:     .asciiz "\n"
    msg_add:    .asciiz "add "
    msg_sub:    .asciiz "sub "
    msg_slt:    .asciiz "slt "
    msg_jr:     .asciiz "jr "
    msg_addi:   .asciiz "addi "
    msg_lw:     .asciiz "lw "
    msg_sw:     .asciiz "sw "
    msg_unk:    .asciiz "unknown"

    r_zero:     .asciiz "$zero"
    r_v0:       .asciiz "$v0"
    r_a0:       .asciiz "$a0"
    r_t0:       .asciiz "$t0"
    r_t1:       .asciiz "$t1"
    r_t2:       .asciiz "$t2"
    r_t3:       .asciiz "$t3"
    r_t4:       .asciiz "$t4"
    r_t5:       .asciiz "$t5"
    r_t6:       .asciiz "$t6"
    r_t7:       .asciiz "$t7"
    r_ra:       .asciiz "$ra"
    r_other:    .asciiz "$?"

.text
.globl main


# main: Sinh ma e = a + (b - 3) voi O1 bat roi goi disassemble de bien dich nguoc

main:
    sw      $zero, reg_d
    la      $t0, code_buf
    sw      $t0, code_ptr

    li      $a0, 0
    jal     gen_var                             # a
    li      $a0, 1
    jal     gen_var                             # b
    li      $a0, 3
    jal     gen_const                           # 3
    li      $a0, '-'
    jal     gen_op                              # - (voi O1 -> addi $t1, $t1, -3)
    li      $a0, '+'
    jal     gen_op                              # +
    li      $a0, 4
    jal     gen_end                             # e =

    jal     disassemble                         # In ma may hex + hop ngu

    li      $v0, 10
    syscall


# disassemble: Duyet code_buf -> code_ptr, giai ma R-type va I-type

disassemble:
    addi    $sp, $sp, -20
    sw      $ra, 16($sp)
    sw      $s0, 12($sp)
    sw      $s1, 8($sp)
    sw      $s2, 4($sp)
    sw      $s3, 0($sp)

    la      $s0, code_buf                       # $s0 = con tro duyet tu dau buffer
    lw      $s1, code_ptr                       # $s1 = dia chi ket thuc buffer

dis_loop:
    bge     $s0, $s1, dis_done                  # Duyet het -> thoat
    lw      $s2, 0($s0)                         # Lay lenh 32 bit hien tai

    move    $a0, $s2
    li      $v0, 34                             # In ma may dang hexa
    syscall
    li      $v0, 4
    la      $a0, msg_tab                        # In khoang trang ngan cach
    syscall

    srl     $t0, $s2, 26                        # Tach 6 bit cao (opcode)
    beqz    $t0, dis_r_type                     # opcode == 0 -> lenh R-type

    li      $t1, 8
    beq     $t0, $t1, dis_addi                  # op == 8 -> addi
    li      $t1, 35
    beq     $t0, $t1, dis_lw                    # op == 35 -> lw
    li      $t1, 43
    beq     $t0, $t1, dis_sw                    # op == 43 -> sw

    li      $v0, 4
    la      $a0, msg_unk                        # Lenh ngoai pham vi ho tro
    syscall
    j       dis_next

dis_r_type:
    andi    $t1, $s2, 0x3F                      # Tach 6 bit thap (funct)
    li      $t2, 0x20
    beq     $t1, $t2, dis_add                   # funct == 0x20 -> add
    li      $t2, 0x22
    beq     $t1, $t2, dis_sub                   # funct == 0x22 -> sub
    li      $t2, 0x2A
    beq     $t1, $t2, dis_slt                   # funct == 0x2A -> slt
    li      $t2, 0x08
    beq     $t1, $t2, dis_jr                    # funct == 0x08 -> jr
    li      $v0, 4
    la      $a0, msg_unk
    syscall
    j       dis_next

dis_add:
    la      $a0, msg_add
    j       dis_r_print
dis_sub:
    la      $a0, msg_sub
    j       dis_r_print
dis_slt:
    la      $a0, msg_slt
dis_r_print:                                    # In dang: op rd, rs, rt
    li      $v0, 4
    syscall
    srl     $a0, $s2, 11                        # Tach rd (bit 15..11)
    andi    $a0, $a0, 0x1F
    jal     print_reg
    li      $v0, 4
    la      $a0, msg_comma
    syscall
    srl     $a0, $s2, 21                        # Tach rs (bit 25..21)
    andi    $a0, $a0, 0x1F
    jal     print_reg
    li      $v0, 4
    la      $a0, msg_comma
    syscall
    srl     $a0, $s2, 16                        # Tach rt (bit 20..16)
    andi    $a0, $a0, 0x1F
    jal     print_reg
    j       dis_next

dis_jr:                                         # In dang: jr rs
    li      $v0, 4
    la      $a0, msg_jr
    syscall
    srl     $a0, $s2, 21                        # Tach rs
    andi    $a0, $a0, 0x1F
    jal     print_reg
    j       dis_next

dis_addi:                                       # In dang: addi rt, rs, imm (co dau)
    li      $v0, 4
    la      $a0, msg_addi
    syscall
    srl     $a0, $s2, 16                        # Tach rt
    andi    $a0, $a0, 0x1F
    jal     print_reg
    li      $v0, 4
    la      $a0, msg_comma
    syscall
    srl     $a0, $s2, 21                        # Tach rs
    andi    $a0, $a0, 0x1F
    jal     print_reg
    li      $v0, 4
    la      $a0, msg_comma
    syscall
    andi    $a0, $s2, 0xFFFF                    # Tach 16 bit imm
    sll     $a0, $a0, 16                        # Mo rong dau de in dung so am (-3)
    sra     $a0, $a0, 16
    li      $v0, 1
    syscall
    j       dis_next

dis_lw:
    la      $a0, msg_lw
    j       dis_mem_print
dis_sw:
    la      $a0, msg_sw
dis_mem_print:                                  # In dang: lw/sw rt, offset(rs)
    li      $v0, 4
    syscall
    srl     $a0, $s2, 16                        # Tach rt
    andi    $a0, $a0, 0x1F
    jal     print_reg
    li      $v0, 4
    la      $a0, msg_comma
    syscall
    andi    $a0, $s2, 0xFFFF                    # Sign-extend offset
    sll     $a0, $a0, 16
    sra     $a0, $a0, 16
    li      $v0, 1
    syscall
    li      $v0, 4
    la      $a0, msg_lp
    syscall
    srl     $a0, $s2, 21                        # Tach rs
    andi    $a0, $a0, 0x1F
    jal     print_reg
    li      $v0, 4
    la      $a0, msg_rp
    syscall

dis_next:
    li      $v0, 4
    la      $a0, msg_nl
    syscall
    addi    $s0, $s0, 4                         # Chuyen sang lenh ke tiep
    j       dis_loop

dis_done:
    lw      $s3, 0($sp)
    lw      $s2, 4($sp)
    lw      $s1, 8($sp)
    lw      $s0, 12($sp)
    lw      $ra, 16($sp)
    addi    $sp, $sp, 20
    jr      $ra


# print_reg: Doi so hieu thanh ghi ($a0) sang ten chuan ($zero, $v0, $a0, $t0..$t7, $ra)

print_reg:
    li      $v0, 4
    beq     $a0, 0, pr_zero
    beq     $a0, 2, pr_v0
    beq     $a0, 4, pr_a0
    beq     $a0, 8, pr_t0
    beq     $a0, 9, pr_t1
    beq     $a0, 10, pr_t2
    beq     $a0, 11, pr_t3
    beq     $a0, 12, pr_t4
    beq     $a0, 13, pr_t5
    beq     $a0, 14, pr_t6
    beq     $a0, 15, pr_t7
    beq     $a0, 31, pr_ra
    la      $a0, r_other                        # Ngoai danh sach -> in "$?"
    syscall
    jr      $ra
pr_zero: la $a0, r_zero
    syscall
    jr $ra
pr_v0:   la $a0, r_v0
    syscall
    jr $ra
pr_a0:   la $a0, r_a0
    syscall
    jr $ra
pr_t0:   la $a0, r_t0
    syscall
    jr $ra
pr_t1:   la $a0, r_t1
    syscall
    jr $ra
pr_t2:   la $a0, r_t2
    syscall
    jr $ra
pr_t3:   la $a0, r_t3
    syscall
    jr $ra
pr_t4:   la $a0, r_t4
    syscall
    jr $ra
pr_t5:   la $a0, r_t5
    syscall
    jr $ra
pr_t6:   la $a0, r_t6
    syscall
    jr $ra
pr_t7:   la $a0, r_t7
    syscall
    jr $ra
pr_ra:   la $a0, r_ra
    syscall
    jr $ra

# --- Cac thu tuc sinh ma dung chung tu GD1 ---
enc_r:
    andi    $t0, $a0, 0x1F
    andi    $t1, $a1, 0x1F
    andi    $t2, $a2, 0x1F
    andi    $t3, $a3, 0x3F
    sll     $t0, $t0, 21
    sll     $t1, $t1, 16
    sll     $t2, $t2, 11
    or      $v0, $t0, $t1
    or      $v0, $v0, $t2
    or      $v0, $v0, $t3
    jr      $ra

enc_i:
    andi    $t0, $a0, 0x3F
    andi    $t1, $a1, 0x1F
    andi    $t2, $a2, 0x1F
    andi    $t3, $a3, 0xFFFF
    sll     $t0, $t0, 26
    sll     $t1, $t1, 21
    sll     $t2, $t2, 16
    or      $v0, $t0, $t1
    or      $v0, $v0, $t2
    or      $v0, $v0, $t3
    jr      $ra

emit:
    lw      $t0, code_ptr
    sw      $a0, 0($t0)
    addi    $t0, $t0, 4
    sw      $t0, code_ptr
    jr      $ra

get_reg_num:
    addi    $v0, $a0, 8
    jr      $ra

gen_const:
    addi    $sp, $sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)
    move    $s0, $a0
    lw      $a0, reg_d
    jal     get_reg_num
    move    $a2, $v0
    li      $a0, 8
    move    $a1, $zero
    move    $a3, $s0
    jal     enc_i
    move    $a0, $v0
    jal     emit
    lw      $t0, reg_d
    addi    $t0, $t0, 1
    sw      $t0, reg_d
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp, $sp, 8
    jr      $ra

gen_var:
    addi    $sp, $sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)
    sll     $s0, $a0, 2
    lw      $a0, reg_d
    jal     get_reg_num
    move    $a2, $v0
    li      $a0, 35
    li      $a1, 4
    move    $a3, $s0
    jal     enc_i
    move    $a0, $v0
    jal     emit
    lw      $t0, reg_d
    addi    $t0, $t0, 1
    sw      $t0, reg_d
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp, $sp, 8
    jr      $ra

gen_op:
    addi    $sp, $sp, -16
    sw      $ra, 12($sp)
    sw      $s0, 8($sp)
    sw      $s1, 4($sp)
    sw      $s2, 0($sp)
    move    $s0, $a0
    lw      $t0, reg_d
    addi    $a0, $t0, -2
    jal     get_reg_num
    move    $s1, $v0
    lw      $t0, reg_d
    addi    $a0, $t0, -1
    jal     get_reg_num
    move    $s2, $v0

    li      $t4, '>'
    beq     $s0, $t4, chk_gt

    lw      $t4, opt_o1
    beqz    $t4, gop_no_o1
    lw      $t4, code_ptr
    lw      $t5, -4($t4)
    srl     $t6, $t5, 26
    bne     $t6, 8, gop_no_o1
    srl     $t6, $t5, 21
    andi    $t6, $t6, 0x1F
    bnez    $t6, gop_no_o1
    srl     $t6, $t5, 16
    andi    $t6, $t6, 0x1F
    bne     $t6, $s2, gop_no_o1
    andi    $t7, $t5, 0xFFFF
    sll     $t7, $t7, 16
    sra     $t7, $t7, 16
    li      $t6, '-'
    bne     $s0, $t6, gop_o1_emit
    sub     $t7, $zero, $t7
gop_o1_emit:
    addi    $t4, $t4, -4
    sw      $t4, code_ptr
    li      $a0, 8
    move    $a1, $s1
    move    $a2, $s1
    move    $a3, $t7
    jal     enc_i
    move    $a0, $v0
    jal     emit
    j       gop_done

gop_no_o1:
    move    $a0, $s1
    move    $a1, $s2
    move    $a2, $s1
    li      $a3, 0x20
    li      $t4, '+'
    beq     $s0, $t4, emit_op_end
    li      $a3, 0x22
    j       emit_op_end

chk_gt:
    move    $a0, $s2
    move    $a1, $s1
    move    $a2, $s1
    li      $a3, 0x2A

emit_op_end:
    jal     enc_r
    move    $a0, $v0
    jal     emit

gop_done:
    lw      $t0, reg_d
    addi    $t0, $t0, -1
    sw      $t0, reg_d
    lw      $s2, 0($sp)
    lw      $s1, 4($sp)
    lw      $s0, 8($sp)
    lw      $ra, 12($sp)
    addi    $sp, $sp, 16
    jr      $ra

gen_end:
    addi    $sp, $sp, -12
    sw      $ra, 8($sp)
    sw      $s0, 4($sp)
    sw      $s1, 0($sp)
    sll     $s0, $a0, 2

    li      $a0, 0
    jal     get_reg_num
    move    $s1, $v0

    li      $a0, 43
    li      $a1, 4
    move    $a2, $s1
    move    $a3, $s0
    jal     enc_i
    move    $a0, $v0
    jal     emit

    move    $a0, $s1
    move    $a1, $zero
    li      $a2, 2
    li      $a3, 0x20
    jal     enc_r
    move    $a0, $v0
    jal     emit

    li      $a0, 31
    move    $a1, $zero
    move    $a2, $zero
    li      $a3, 8
    jal     enc_r
    move    $a0, $v0
    jal     emit

    lw      $s1, 0($sp)
    lw      $s0, 4($sp)
    lw      $ra, 8($sp)
    addi    $sp, $sp, 12
    jr      $ra