# Trinh bien dich JIT bieu thuc sinh ma may MIPS - Nhom 8 (m = 4, OP = '>')
# Tham so: a=14, b=25, c=3, d=96, e=f=g=h=0 | TR(d) = $t0..$t7 (8 + d)

.data
    vars:       .word 14, 25, 3, 96, 0, 0, 0, 0 # Mang 8 bien (offset = k * 4)
    code_buf:   .space 512                      # Vung chua ma may JIT (toi da 128 lenh)
    reg_d:      .word 0                         # So thanh ghi tam dang dung (d = 0..8)
    code_ptr:   .word 0                         # Con tro vi tri ghi lenh tiep theo

    msg_code:   .asciiz "Cac lenh ma may sinh ra (Hex):\n"
    msg_res:    .asciiz "\nKet qua thuc thi e = a + (b - 3): "
    newline:    .asciiz "\n"

    inbuf:      .space 128                      # Bo dem doc chuoi nguon tu ban phim
    str_ptr:    .word 0                         # Con tro vi tri ky tu dang doc
    line_start: .word 0                         # Luu dia chi dau dong de tinh cot loi
    saved_sp:   .word 0                         # Luu $sp dau compile de thoat loi an toan
    err_code:   .word 0                         # Ma loi (1: cu phap, 2: tran so, 3: het thanh ghi)
    err_col:    .word 0                         # Vi tri cot bi loi (dem tu 1)
    opt_o1:     .word 0                         # Co toi uu O1 (0 = tat, 1 = bat)

    prompt:     .asciiz "> "
    msg_o1_0:   .asciiz "O1 = 0\n"
    msg_o1_1:   .asciiz "O1 = 1\n"
    msg_eq:     .asciiz " = "
    msg_err1:   .asciiz "Loi E"
    msg_err2:   .asciiz " tai cot "

    demo1:      .asciiz "e = a + 5"             # 14 + 5 = 19
    demo2:      .asciiz "e = a + (b - 3)"       # 14 + 22 = 36
    demo3:      .asciiz "f = d - b - c"         # (96 - 25) - 3 = 68
    demo4:      .asciiz "g = a + b > d - 70"    # (14+25) > (96-70) => 39 > 26 = 1
    demo5:      .asciiz "h = (a > b) + (c > d) - 1" # 0 + 0 - 1 = -1
    demo6:      .asciiz "e = e + 1"             # 36 + 1 = 37
    demo_list:  .word demo1, demo2, demo3, demo4, demo5, demo6, 0

.text
.globl main

# main: Vong lap giao dien chinh (>, !, #, dong trong)
main:
    sw      $zero, opt_o1                       # Mac dinh tat toi uu O1

main_loop:
    li      $v0, 4
    la      $a0, prompt                         # In dau nhac "> "
    syscall

    li      $v0, 8                              # Syscall 8: doc chuoi nguon
    la      $a0, inbuf
    li      $a1, 120
    syscall

    la      $t0, inbuf
    lb      $t1, 0($t0)                         # Lay ky tu dau tien
    beq     $t1, 0, main_exit                   # Chuoi rong -> thoat
    beq     $t1, 10, main_exit                  # '\n' -> thoat
    beq     $t1, 13, main_exit                  # '\r' -> thoat

    li      $t2, '!'
    beq     $t1,$t2, toggle_o1                 # '!' -> bat/tat toi uu O1

    li      $t2, '#'
    beq     $t1,$t2, run_demo                  # '#' -> chay 6 cau demo Bang 13

    la      $a0, inbuf
    jal     process_line                        # Bien dich, in hex va chay cau lenh
    j       main_loop

toggle_o1:
    lw      $t0, opt_o1
    xori    $t0,$t0, 1                         # Dao bit 0 <-> 1
    sw      $t0, opt_o1
    beqz    $t0, print_o1_0
    li      $v0, 4
    la      $a0, msg_o1_1                       # In "O1 = 1"
    syscall
    j       main_loop
print_o1_0:
    li      $v0, 4
    la      $a0, msg_o1_0                       # In "O1 = 0"
    syscall
    j       main_loop

run_demo:
    la      $s0, demo_list                      # Tro toi mang 6 cau demo
demo_loop:
    lw      $t0, 0($s0)                         # Lay dia chi cau demo tiep theo
    beqz    $t0, main_loop                      # Gap 0 -> het demo, quay ve vong lap
    move    $a0,$t0
    li      $v0, 4                              # In cau demo ra man hinh
    syscall
    li      $v0, 4
    la      $a0, newline
    syscall
    lw      $a0, 0($s0)
    jal     process_line                        # Bien dich va chay cau demo
    addi    $s0,$s0, 4                         # Chuyen sang con tro tiep theo
    j       demo_loop

main_exit:
    li      $v0, 10                             # Ket thuc chuong trinh
    syscall


# enc_r: Ma hoa lenh R-type (op=0, shamt=0)
# Tham so: $a0=rs, $a1=rt,$a2=rd, $a3=funct \vert{} Tra ve:$v0=ma may 32 bit

enc_r:
    andi    $t0,$a0, 0x1F                      # Lay 5 bit thap cua rs
    andi    $t1,$a1, 0x1F                      # Lay 5 bit thap cua rt
    andi    $t2,$a2, 0x1F                      # Lay 5 bit thap cua rd
    andi    $t3,$a3, 0x3F                      # Lay 6 bit thap cua funct
    sll     $t0,$t0, 21                        # Dich rs len bit 25..21
    sll     $t1,$t1, 16                        # Dich rt len bit 20..16
    sll     $t2,$t2, 11                        # Dich rd len bit 15..11
    or      $v0, $t0,$t1                       # Ghep cac truong bang phep OR
    or      $v0, $v0,$t2
    or      $v0, $v0,$t3
    jr      $ra


# enc_i: Ma hoa lenh I-type
# Tham so: $a0=op, $a1=rs,$a2=rt, $a3=imm \vert{} Tra ve:$v0=ma may 32 bit

enc_i:
    andi    $t0,$a0, 0x3F                      # Lay 6 bit thap cua opcode
    andi    $t1,$a1, 0x1F                      # Lay 5 bit thap cua rs
    andi    $t2,$a2, 0x1F                      # Lay 5 bit thap cua rt
    andi    $t3,$a3, 0xFFFF                    # Che 16 bit thap (tranh hong lenh khi imm am)
    sll     $t0,$t0, 26                        # Dich op len bit 31..26
    sll     $t1,$t1, 21                        # Dich rs len bit 25..21
    sll     $t2,$t2, 16                        # Dich rt len bit 20..16
    or      $v0, $t0,$t1                       # Ghep 4 truong thanh lenh 32 bit
    or      $v0, $v0,$t2
    or      $v0, $v0,$t3
    jr      $ra


# emit: Ghi 1 lenh 32 bit ($a0) vao code_buf va tang code_ptr len 4

emit:
    lw      $t0, code_ptr
    sw      $a0, 0($t0)                         # Ghi ma may vao o nho hien tai
    addi    $t0,$t0, 4                         # Chuyen sang word ke tiep
    sw      $t0, code_ptr
    jr      $ra


# get_reg_num: Tinh so hieu thanh ghi tam TR(d) voi m = 4 (chan -> $t0..$t7)
# Tham so: $a0 = d \vert{} Tra ve:$v0 = 8 + d

get_reg_num:
    addi    $v0,$a0, 8                         # d=0->$t0(8), d=1->$t1(9)...
    jr      $ra


# gen_const: Sinh lenh addi TR(d), $zero, n roi tang reg_d

gen_const:
    addi    $sp,$sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)
    move    $s0,$a0                            # Luu hang so n
    lw      $a0, reg_d
    jal     get_reg_num                         # Lay thanh ghi dich TR(d)
    move    $a2,$v0                            # rt = TR(d)
    li      $a0, 8                              # op addi = 8
    move    $a1, $zero                          # rs = $zero (0)
    move    $a3,$s0                            # imm = n
    jal     enc_i
    move    $a0,$v0
    jal     emit                                # Ghi lenh vao code_buf
    lw      $t0, reg_d
    addi    $t0,$t0, 1                         # Tang do sau ngan xep thanh ghi tam d
    sw      $t0, reg_d
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp,$sp, 8
    jr      $ra


# gen_var: Sinh lenh lw TR(d), (4*k)($a0) roi tang reg_d

gen_var:
    addi    $sp,$sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)
    sll     $s0,$a0, 2                         # offset = k * 4
    lw      $a0, reg_d
    jal     get_reg_num
    move    $a2,$v0                            # rt = TR(d)
    li      $a0, 35                             # op lw = 35
    li      $a1, 4                              # rs = $a0 (4)
    move    $a3,$s0                            # imm = offset
    jal     enc_i
    move    $a0,$v0
    jal     emit
    lw      $t0, reg_d
    addi    $t0,$t0, 1                         # Tang d
    sw      $t0, reg_d
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp,$sp, 8
    jr      $ra


# gen_op: Sinh lenh TR(d-2) = TR(d-2) OP TR(d-1), ho tro toi uu O1, roi giam d

gen_op:
    addi    $sp,$sp, -16
    sw      $ra, 12($sp)
    sw      $s0, 8($sp)
    sw      $s1, 4($sp)
    sw      $s2, 0($sp)
    move    $s0,$a0                            # Luu ky tu phep toan (+, -, >)
    lw      $t0, reg_d
    addi    $a0,$t0, -2
    jal     get_reg_num
    move    $s1, $v0                            # $s1 = TR(d-2) (toan hang trai / dich)
    lw      $t0, reg_d
    addi    $a0,$t0, -1
    jal     get_reg_num
    move    $s2, $v0                            # $s2 = TR(d-1) (toan hang phai)

    li      $t4, '>'
    beq     $s0,$t4, chk_gt                    # Phep '>' khong ap dung O1

    lw      $t4, opt_o1
    beqz    $t4, gop_no_o1                      # Neu O1 tat -> sinh add/sub thuong

    lw      $t4, code_ptr
    lw      $t5, -4($t4)                        # Doc lai lenh vua sinh truoc do
    srl     $t6,$t5, 26                        # Tach opcode
    bne     $t6, 8, gop_no_o1                   # Phai la addi (op = 8)
    srl     $t6,$t5, 21                        # Tach rs
    andi    $t6,$t6, 0x1F
    bnez    $t6, gop_no_o1                      # rs phai la $zero (0)
    srl     $t6,$t5, 16                        # Tach rt
    andi    $t6,$t6, 0x1F
    bne     $t6,$s2, gop_no_o1                 # rt phai trung TR(d-1) ($s2)

    andi    $t7,$t5, 0xFFFF                    # Lay 16 bit imm
    sll     $t7,$t7, 16                        # Mo rong dau (sign-extend)
    sra     $t7,$t7, 16
    li      $t6, '-'
    bne     $s0,$t6, gop_o1_emit
    sub     $t7, $zero,$t7                     # Neu la '-', dao dau imm thanh -n
gop_o1_emit:
    addi    $t4,$t4, -4                        # Lui code_ptr de ghi de lenh cu
    sw      $t4, code_ptr
    li      $a0, 8                              # op addi
    move    $a1,$s1                            # rs = TR(d-2)
    move    $a2,$s1                            # rt = TR(d-2)
    move    $a3,$t7                            # imm = n hoac -n
    jal     enc_i
    move    $a0,$v0
    jal     emit
    j       gop_done

gop_no_o1:
    move    $a0,$s1                            # rs = TR(d-2)
    move    $a1,$s2                            # rt = TR(d-1)
    move    $a2,$s1                            # rd = TR(d-2)
    li      $a3, 0x20                           # funct add = 0x20
    li      $t4, '+'
    beq     $s0,$t4, emit_op_end
    li      $a3, 0x22                           # funct sub = 0x22
    j       emit_op_end

chk_gt:                                         # x > y <=> slt TR(d-2), y, x (doi cho nguon)
    move    $a0,$s2                            # rs = TR(d-1) (y)
    move    $a1,$s1                            # rt = TR(d-2) (x)
    move    $a2,$s1                            # rd = TR(d-2)
    li      $a3, 0x2A                           # funct slt = 0x2A

emit_op_end:
    jal     enc_r
    move    $a0,$v0
    jal     emit

gop_done:
    lw      $t0, reg_d
    addi    $t0,$t0, -1                        # Giam d vi 2 toan hang gop thanh 1
    sw      $t0, reg_d
    lw      $s2, 0($sp)
    lw      $s1, 4($sp)
    lw      $s0, 8($sp)
    lw      $ra, 12($sp)
    addi    $sp,$sp, 16
    jr      $ra


# gen_end: Sinh 3 lenh ket thuc: sw TR(0), 4k($a0); add$v0, TR(0), $zero; jr$ra

gen_end:
    addi    $sp,$sp, -12
    sw      $ra, 8($sp)
    sw      $s0, 4($sp)
    sw      $s1, 0($sp)
    sll     $s0,$a0, 2                         # offset bien dich = k * 4

    li      $a0, 0
    jal     get_reg_num
    move    $s1,$v0                            # $s1 = TR(0) ($t0 = 8)

    li      $a0, 43                             # 1. sw TR(0), offset($a0)
    li      $a1, 4
    move    $a2,$s1
    move    $a3,$s0
    jal     enc_i
    move    $a0,$v0
    jal     emit

    move    $a0,$s1                            # 2. add $v0, TR(0),$zero
    move    $a1,$zero
    li      $a2, 2
    li      $a3, 0x20
    jal     enc_r
    move    $a0,$v0
    jal     emit

    li      $a0, 31                             # 3. jr $ra
    move    $a1,$zero
    move    $a2,$zero
    li      $a3, 8
    jal     enc_r
    move    $a0,$v0
    jal     emit

    lw      $s1, 0($sp)
    lw      $s0, 4($sp)
    lw      $ra, 8($sp)
    addi    $sp,$sp, 12
    jr      $ra


# process_line: Goi compile, neu thanh cong thi in hex, chay jalr va in ket qua

process_line:
    addi    $sp,$sp, -16
    sw      $ra, 12($sp)
    sw      $s0, 8($sp)
    sw      $s1, 4($sp)
    sw      $s2, 0($sp)

    move    $s0,$a0
    jal     compile
    bnez    $v0, pl_error                       # $v0 != 0 -> bao loi, khong chay code

    move    $s1,$v1                            # Luu chi so bien ben trai dau '='
    la      $s2, code_buf
    lw      $s0, code_ptr
pl_print_code:
    bge     $s2,$s0, pl_run                    # In xong het lenh -> nhay toi pl_run
    lw      $a0, 0($s2)
    li      $v0, 34                             # Syscall 34: in ma may dang hex
    syscall
    li      $v0, 4
    la      $a0, newline
    syscall
    addi    $s2,$s2, 4
    j       pl_print_code

pl_run:
    la      $a0, vars                           # Truyen dia chi mang vars vao $a0
    la      $t9, code_buf                       # Nap dia chi ma may JIT vao $t9
    jalr    $t9                                 # Nhay vao code_buf de thuc thi

    move    $s2,$v0                            # Luu gia tri tra ve tu $v0
    addi    $a0,$s1, 'a'                       # Chuyen chi so 0..7 thanh 'a'..'h'
    li      $v0, 11
    syscall
    li      $v0, 4
    la      $a0, msg_eq                         # In " = "
    syscall
    move    $a0,$s2
    li      $v0, 1                              # In gia tri so nguyen
    syscall
    li      $v0, 4
    la      $a0, newline
    syscall
    j       pl_done

pl_error:
    lw      $t0, err_code
    lw      $t1, err_col
    li      $v0, 4
    la      $a0, msg_err1                       # In "Loi E"
    syscall
    move    $a0,$t0
    li      $v0, 1                              # In ma loi 1, 2, 3
    syscall
    li      $v0, 4
    la      $a0, msg_err2                       # In " tai cot "
    syscall
    move    $a0,$t1
    li      $v0, 1                              # In vi tri cot
    syscall
    li      $v0, 4
    la      $a0, newline
    syscall

pl_done:
    lw      $s2, 0($sp)
    lw      $s1, 4($sp)
    lw      $s0, 8($sp)
    lw      $ra, 12($sp)
    addi    $sp,$sp, 16
    jr      $ra


# compile: Khoi tao trang thai, doc cau stmt -> var '=' expr
# Tra ve: $v0 = 0 (OK) hoac 1/2/3 (loi),$v1 = chi so bien dich

compile:
    addi    $sp,$sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)

    sw      $sp, saved_sp                       # Luu $sp goc de unwind stack khi loi
    sw      $zero, err_code
    sw      $zero, err_col

    sw      $a0, line_start
    sw      $a0, str_ptr
    la      $t0, code_buf
    sw      $t0, code_ptr                       # Dua code_ptr ve dau buffer
    sw      $zero, reg_d                        # Reset d = 0

    jal     peek                                # Doc ten bien ben trai (a..h)
    li      $t0, 'a'
    blt     $v0,$t0, err_e1
    li      $t0, 'h'
    bgt     $v0,$t0, err_e1
    subi    $s0, $v0, 'a'                       # $s0 = chi so bien dich k (0..7)
    lw      $t0, str_ptr
    addi    $t0,$t0, 1
    sw      $t0, str_ptr

    jal     peek                                # Kiem tra dau '='
    li      $t0, '='
    bne     $v0,$t0, err_e1
    lw      $t0, str_ptr
    addi    $t0,$t0, 1
    sw      $t0, str_ptr

    jal     expr                                # Phan tich bieu thuc ben phai

    jal     peek                                # Kiem tra het chuoi (khong du ky tu thua)
    beq     $v0, 0, cmp_ok
    beq     $v0, 10, cmp_ok
    beq     $v0, 13, cmp_ok
    j       err_e1

cmp_ok:
    move    $a0,$s0
    jal     gen_end
    li      $v0, 0
    move    $v1,$s0
    j       cmp_exit

err_e1:
    li      $a0, 1                              # Loi cu phap
    j       raise_err
err_e2:
    li      $a0, 2                              # Loi tran so > 32767
    j       raise_err
err_e3:
    li      $a0, 3                              # Loi vuot qua 8 thanh ghi tam
    j       raise_err

raise_err:
    lw      $sp, saved_sp                       # Thu hoi toan bo frame de quy bi bo do
    sw      $a0, err_code
    lw      $t0, line_start
    lw      $t1, str_ptr
    sub     $t2, $t1,$t0
    addi    $t2,$t2, 1                         # Cot dem tu 1
    sw      $t2, err_col
    move    $v0,$a0
    li      $v1, 0

cmp_exit:
    lw      $s0, 0($sp)
    lw      $ra, 4($sp)
    addi    $sp,$sp, 8
    jr      $ra


# peek: Bo qua khoang trang (' ' va tab), tra ve ky tu hien tai vao $v0

peek:
    lw      $t1, str_ptr
peek_loop:
    lb      $v0, 0($t1)
    li      $t0, ' '
    beq     $v0,$t0, peek_skip
    li      $t0, 9
    beq     $v0,$t0, peek_skip
    sw      $t1, str_ptr                        # Luu lai vi tri ky tu khac dau cach
    jr      $ra
peek_skip:
    addi    $t1,$t1, 1
    j       peek_loop


# expr: Xu ly luat expr -> sum { '>' sum } (tang uu tien thap nhat)

expr:
    addi    $sp, $sp, -4
    sw      $ra, 0($sp)

    jal     sum
expr_loop:
    jal     peek
    li      $t0, '>'
    bne     $v0, $t0, expr_done
    lw      $t0, str_ptr
    addi    $t0, $t0, 1                         # Doc qua '>'
    sw      $t0, str_ptr
    jal     sum
    li      $a0, '>'
    jal     gen_op
    j       expr_loop
expr_done:
    lw      $ra, 0($sp)
    addi    $sp,$sp, 4
    jr      $ra


# sum: Xu ly luat sum -> factor { '+' factor | '-' factor }

sum:
    addi    $sp, $sp, -8
    sw      $ra, 4($sp)
    sw      $s0, 0($sp)                         # Luu $s0 vi phai giu dau '+' / '-' qua factor

    jal     factor
sum_loop:
    jal     peek
    li      $t0, '+'
    beq     $v0, $t0, sum_op
    li      $t0, '-'
    beq     $v0, $t0, sum_op
    j       sum_done
sum_op:
    move    $s0, $v0                            # Nho dau '+' hoac '-'
    lw      $t0, str_ptr
    addi    $t0, $t0, 1                         # Doc qua dau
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

# factor: Xu ly luat factor -> number | var | '(' expr ')'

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
    bge     $t0, 8, err_e3                      # Qua 8 thanh ghi tam -> E3
    jal     gen_var
    j       fac_done

fac_paren:
    lw      $t0, str_ptr
    addi    $t0, $t0, 1                         # Doc qua '('
    sw      $t0, str_ptr
    jal     expr                                # Goi de quy lai expr
    jal     peek
    li      $t0, ')'
    bne     $v0, $t0, err_e1                    # Thieu ')' -> E1
    lw      $t0, str_ptr
    addi    $t0, $t0, 1                         # Doc qua ')'
    sw      $t0, str_ptr
    j       fac_done

fac_num:
    lw      $t3, str_ptr
    move    $t9, $t3                            # Luu vi tri chu so dau de bao dung cot E2
    li      $t1, 0                              # n = 0
num_loop:
    lb      $t2, 0($t3)
    li      $t0, '0'
    blt     $t2, $t0, num_done
    li      $t0, '9'
    bgt     $t2, $t0, num_done
    subi    $t2, $t2, 48                        # ASCII - '0'
    mul     $t1, $t1, 10
    add     $t1, $t1, $t2                       # n = n * 10 + digit
    li      $t0, 32767
    bgt     $t1, $t0, num_overflow              # Kiem tra tran sau MOI chu so
    addi    $t3, $t3, 1
    j       num_loop

num_overflow:
    sw      $t9, str_ptr                        # Dua str_ptr ve chu so dau tien
    j       err_e2

num_done:
    lw      $t0, reg_d
    bge     $t0, 8, err_e3
    sw      $t3, str_ptr
    move    $a0, $t1
    jal     gen_const

fac_done:
    lw      $ra, 0($sp)
    addi    $sp, $sp, 4
    jr      $ra
