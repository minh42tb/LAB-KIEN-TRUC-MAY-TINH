
# Chuong trinh do so lenh bien dich bang Tools -> Instruction Counter tren MARS
# Chi goi compile dung 1 lan cho expr_x1 hoac expr_x2 roi thoat (khong in I/O)


.data
    vars:       .word 14, 25, 3, 96, 0, 0, 0, 0 # Mang 8 bien khoi tao
    code_buf:   .space 512                      # Vung chua ma may
    reg_d:      .word 0                         # So thanh ghi tam dang dung
    code_ptr:   .word 0                         # Con tro ghi ma may

    str_ptr:    .word 0                         # Con tro doc chuoi
    line_start: .word 0                         # Dia chi dau dong
    saved_sp:   .word 0                         # $sp goc de unwind khi loi
    err_code:   .word 0                         # Ma loi
    err_col:    .word 0                         # Cot loi
    opt_o1:     .word 0                         # Co O1 (0 = tat, 1 = bat)

    expr_x1:    .asciiz "e = a + (b - 3)"       # Bieu thuc do X1
    expr_x2:    .asciiz "h = (a > b) + (c > d) - 1" # Bieu thuc do X2

.text
.globl main


# main: Doi 0 <-> 1 cho opt_o1 va expr_x1 <-> expr_x2 de do 4 truong hop Bang 14

main:
    li      $t0, 0                              # 0 = O1 tat, 1 = O1 bat
    sw      $t0, opt_o1

    la      $a0, expr_x1                        # Chon expr_x1 hoac expr_x2
    jal     compile                             # Chi goi compile 1 lan de dem chinh xac

    li      $v0, 10                             # Thoat ngay, khong ton lenh in I/O
    syscall

# enc_r: Ma hoa lenh R-type (rs, rt, rd, funct) 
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

# enc_i: Ma hoa lenh I-type (op, rs, rt, imm 16 bit) 
enc_i:
    andi    $t0, $a0, 0x3F
    andi    $t1, $a1, 0x1F
    andi    $t2, $a2, 0x1F
    andi    $t3, $a3, 0xFFFF                    # Che 16 bit thap cho imm
    sll     $t0, $t0, 26
    sll     $t1, $t1, 21
    sll     $t2, $t2, 16
    or      $v0, $t0, $t1
    or      $v0, $v0, $t2
    or      $v0, $v0, $t3
    jr      $ra

# emit: Ghi 1 lenh 32 bit vao code_buf 
emit:
    lw      $t0, code_ptr
    sw      $a0, 0($t0)
    addi    $t0, $t0, 4
    sw      $t0, code_ptr
    jr      $ra

# get_reg_num: Anh xa d -> so thanh ghi $t0..$t7 (8 + d) 
get_reg_num:
    addi    $v0, $a0, 8
    jr      $ra

# --- gen_const: Sinh addi TR(d), $zero, n ---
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

# gen_var: Sinh lw TR(d), (4*k)($a0) 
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

# gen_op: Sinh lenh tinh toan (+, -, >) va ap dung toi uu O1 neu bat 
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
    move    $s1, $v0                            # TR(d-2)
    lw      $t0, reg_d
    addi    $a0, $t0, -1
    jal     get_reg_num
    move    $s2, $v0                            # TR(d-1)

    li      $t4, '>'
    beq     $s0, $t4, chk_gt

    lw      $t4, opt_o1
    beqz    $t4, gop_no_o1                      # Neu O1 tat -> bo qua toi uu
    lw      $t4, code_ptr
    lw      $t5, -4($t4)                        # Doc lai lenh vua sinh
    srl     $t6, $t5, 26                        # op == 8 (addi)?
    bne     $t6, 8, gop_no_o1
    srl     $t6, $t5, 21                        # rs == 0 ($zero)?
    andi    $t6, $t6, 0x1F
    bnez    $t6, gop_no_o1
    srl     $t6, $t5, 16                        # rt == TR(d-1)?
    andi    $t6, $t6, 0x1F
    bne     $t6, $s2, gop_no_o1
    andi    $t7, $t5, 0xFFFF                    # Sign-extend imm
    sll     $t7, $t7, 16
    sra     $t7, $t7, 16
    li      $t6, '-'
    bne     $s0, $t6, gop_o1_emit
    sub     $t7, $zero, $t7                     # Neu phep tru -> doi dau thanh -n
gop_o1_emit:
    addi    $t4, $t4, -4                        # Lui code_ptr ghi de lenh cu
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
    li      $a3, 0x20                           # add
    li      $t4, '+'
    beq     $s0, $t4, emit_op_end
    li      $a3, 0x22                           # sub
    j       emit_op_end

chk_gt:                                         # x > y <=> slt TR(d-2), y, x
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
    addi    $t0, $t0, -1                        # Giam d
    sw      $t0, reg_d
    lw      $s2, 0($sp)
    lw      $s1, 4($sp)
    lw      $s0, 8($sp)
    lw      $ra, 12($sp)
    addi    $sp, $sp, 16
    jr      $ra

# gen_end: Sinh sw, add $v0, jr $ra 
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

# compile: Bo phan tich va sinh ma cho 1 cau lenh
compile:
    addi    $sp, $sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)

    sw      $sp, saved_sp
    sw      $zero, err_code
    sw      $zero, err_col

    sw      $a0, line_start
    sw      $a0, str_ptr
    la      $t0, code_buf
    sw      $t0, code_ptr
    sw      $zero, reg_d

    jal     peek
    li      $t0, 'a'
    blt     $v0, $t0, err_e1
    li      $t0, 'h'
    bgt     $v0, $t0, err_e1
    subi    $s0, $v0, 'a'
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr

    jal     peek
    li      $t0, '='
    bne     $v0, $t0, err_e1
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr

    jal     expr

    jal     peek
    beq     $v0, 0, cmp_ok
    beq     $v0, 10, cmp_ok
    beq     $v0, 13, cmp_ok
    j       err_e1

cmp_ok:
    move    $a0, $s0
    jal     gen_end
    li      $v0, 0
    move    $v1, $s0
    j       cmp_exit

err_e1:
    li      $a0, 1
    j       raise_err
err_e2:
    li      $a0, 2
    j       raise_err
err_e3:
    li      $a0, 3
    j       raise_err

raise_err:
    lw      $sp, saved_sp
    sw      $a0, err_code
    lw      $t0, line_start
    lw      $t1, str_ptr
    sub     $t2, $t1, $t0
    addi    $t2, $t2, 1
    sw      $t2, err_col
    move    $v0, $a0
    li      $v1, 0

cmp_exit:
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp, $sp, 8
    jr      $ra

# peek: Bo qua khoang trang, tra ky tu hien tai 
peek:
    lw      $t1, str_ptr
peek_loop:
    lb      $v0, 0($t1)
    li      $t0, ' '
    beq     $v0, $t0, peek_skip
    li      $t0, 9
    beq     $v0, $t0, peek_skip
    sw      $t1, str_ptr
    jr      $ra
peek_skip:
    addi    $t1, $t1, 1
    j       peek_loop

#  expr: sum { '>' sum } 
expr:
    addi    $sp, $sp, -4
    sw      $ra, 0($sp)

    jal     sum
expr_loop:
    jal     peek
    li      $t0, '>'
    bne     $v0, $t0, expr_done
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr
    jal     sum
    li      $a0, '>'
    jal     gen_op
    j       expr_loop
expr_done:
    lw      $ra, 0($sp)
    addi    $sp, $sp, 4
    jr      $ra

# sum: factor { ('+' | '-') factor } 
sum:
    addi    $sp, $sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)

    jal     factor
sum_loop:
    jal     peek
    li      $t0, '+'
    beq     $v0, $t0, sum_op
    li      $t0, '-'
    beq     $v0, $t0, sum_op
    j       sum_done
sum_op:
    move    $s0, $v0
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr
    jal     factor
    move    $a0, $s0
    jal     gen_op
    j       sum_loop
sum_done:
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp, $sp, 8
    jr      $ra

# factor: number | var | '(' expr ')' 
factor:
    addi    $sp, $sp, -4
    sw      $ra, 0($sp)

    jal     peek
    li      $t0, '('
    beq     $v0, $t0, fac_paren

    li      $t0, '0'
    blt     $v0, $t0, fac_check_var
    li      $t0, '9'
    ble     $v0, $t0, fac_num

fac_check_var:
    li      $t0, 'a'
    blt     $v0, $t0, err_e1
    li      $t0, 'h'
    bgt     $v0, $t0, err_e1
    subi    $a0, $v0, 'a'
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr
    lw      $t0, reg_d
    bge     $t0, 8, err_e3
    jal     gen_var
    j       fac_done

fac_paren:
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr
    jal     expr
    jal     peek
    li      $t0, ')'
    bne     $v0, $t0, err_e1
    lw      $t0, str_ptr
    addi    $t0, $t0, 1
    sw      $t0, str_ptr
    j       fac_done

fac_num:
    lw      $t3, str_ptr
    move    $t9, $t3
    li      $t1, 0
num_loop:
    lb      $t2, 0($t3)
    li      $t0, '0'
    blt     $t2, $t0, num_done
    li      $t0, '9'
    bgt     $t2, $t0, num_done
    subi    $t2, $t2, 48
    mul     $t1, $t1, 10
    add     $t1, $t1, $t2
    li      $t0, 32767
    bgt     $t1, $t0, num_overflow
    addi    $t3, $t3, 1
    j       num_loop

num_overflow:
    sw      $t9, str_ptr
    j       err_e2

num_done:
    sw      $t3, str_ptr
    lw      $t0, reg_d
    bge     $t0, 8, err_e3
    move    $a0, $t1
    jal     gen_const

fac_done:
    lw      $ra, 0($sp)
    addi    $sp, $sp, 4
    jr      $ra