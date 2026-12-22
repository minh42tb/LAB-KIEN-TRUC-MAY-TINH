.data                                                      # Khai báo vùng dữ liệu (Data segment)
    vars:       .word 14, 25, 3, 96, 0, 0, 0, 0            # Mảng 8 biến a..h (a=14, b=25, c=3, d=96, e..h=0)
    code_buf:   .space 512                                 # Vùng nhớ 512 byte để chứa tối đa 128 lệnh mã máy sinh ra
    reg_d:      .word 0                                    # Độ sâu ngăn xếp thanh ghi tạm d (TR(d) = $t0..$t7)
    code_ptr:   .word 0                                    # Con trỏ trỏ tới địa chỉ ghi lệnh kế tiếp trong code_buf

    msg_code:   .asciiz "Cac lenh ma may sinh ra (Hex):\n" # Chuỗi thông báo (chưa dùng trong bản này)
    msg_res:    .asciiz "\nKet qua thuc thi e = a + (b - 3): " # Chuỗi thông báo (chưa dùng trong bản này)
    newline:    .asciiz "\n"                               # Ký tự xuống dòng

    inbuf:      .space 128                                 # Bộ đệm 128 byte lưu chuỗi câu lệnh người dùng nhập
    str_ptr:    .word 0                                    # Con trỏ vị trí ký tự đang đọc trong chuỗi nguồn
    line_start: .word 0                                    # Địa chỉ bắt đầu của dòng lệnh (để tính số cột lỗi)
    saved_sp:   .word 0                                    # Lưu $sp lúc vào compile để khôi phục nhanh khi gặp lỗi
    err_code:   .word 0                                    # Mã lỗi (1: cú pháp, 2: tràn số, 3: hết thanh ghi tạm)
    err_col:    .word 0                                    # Vị trí cột xảy ra lỗi (đếm từ 1)
    opt_o1:     .word 0                                    # Cờ tối ưu O1 (0 = tắt, 1 = bật)

    prompt:     .asciiz "> "                               # Dấu nhắc dòng lệnh
    msg_o1_0:   .asciiz "O1 = 0\n"                         # Thông báo khi tắt O1
    msg_o1_1:   .asciiz "O1 = 1\n"                         # Thông báo khi bật O1
    msg_eq:     .asciiz " = "                              # Chuỗi " = " khi in kết quả
    msg_err1:   .asciiz "Loi E"                            # Tiền tố thông báo lỗi
    msg_err2:   .asciiz " tai cot "                        # Chuỗi báo vị trí cột lỗi

    demo1:      .asciiz "e = a + 5"                        # Câu demo 1
    demo2:      .asciiz "e = a + (b - 3)"                  # Câu demo 2 (câu đo X1)
    demo3:      .asciiz "f = d - b - c"                    # Câu demo 3
    demo4:      .asciiz "g = a + b > d - 70"               # Câu demo 4
    demo5:      .asciiz "h = (a > b) + (c > d) - 1"        # Câu demo 5 (câu đo X2)
    demo6:      .asciiz "e = e + 1"                        # Câu demo 6
    demo_list:  .word demo1, demo2, demo3, demo4, demo5, demo6, 0 # Mảng con trỏ tới các câu demo, kết thúc bằng 0

.text                                                      # Khai báo vùng mã lệnh (Text segment)
.globl main                                                # Khai báo nhãn main là toàn cục

# ==============================================================================
# HÀM CHÍNH (MAIN LOOP - REPL)
# ==============================================================================
main:                                                      # Điểm bắt đầu chương trình
    sw      $zero, opt_o1                                  # Mặc định ban đầu: tắt tối ưu O1 (opt_o1 = 0)

main_loop:                                                 # Vòng lặp nhận và xử lý lệnh từ người dùng
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, prompt                                    # Nạp địa chỉ chuỗi "> "
    syscall                                                # Thực hiện in "> "

    li      $v0, 8                                         # Syscall 8: đọc chuỗi từ bàn phím
    la      $a0, inbuf                                     # Địa chỉ vùng nhớ lưu chuỗi nhập
    li      $a1, 120                                       # Số ký tự tối đa được đọc
    syscall                                                # Thực hiện đọc chuỗi

    la      $t0, inbuf                                     # $t0 trỏ vào đầu inbuf
    lb      $t1, 0($t0)                                    # Đọc ký tự đầu tiên vào $t1
    beq     $t1, 0, main_exit                              # Nếu chuỗi rỗng ('\0') -> thoát chương trình
    beq     $t1, 10, main_exit                             # Nếu nhấn Enter ('\n') -> thoát chương trình
    beq     $t1, 13, main_exit                             # Nếu gặp '\r' -> thoát chương trình

    li      $t2, '!'                                       # Nạp mã ASCII của '!'
    beq     $t1, $t2, toggle_o1                            # Nếu nhập '!' -> chuyển sang bật/tắt O1

    li      $t2, '#'                                       # Nạp mã ASCII của '#'
    beq     $t1, $t2, run_demo                             # Nếu nhập '#' -> chạy 6 câu demo

    la      $a0, inbuf                                     # Truyền địa chỉ câu lệnh vào $a0
    jal     process_line                                   # Gọi hàm biên dịch + in mã hex + chạy + in kết quả
    j       main_loop                                      # Quay lại vòng lặp nhận lệnh mới

toggle_o1:                                                 # Nhánh bật/tắt cờ tối ưu O1
    lw      $t0, opt_o1                                    # Đọc giá trị opt_o1 hiện tại
    xori    $t0, $t0, 1                                    # Đảo bit (0 -> 1, 1 -> 0)
    sw      $t0, opt_o1                                    # Lưu lại giá trị mới vào opt_o1
    beqz    $t0, print_o1_0                                # Nếu bằng 0 -> in "O1 = 0"
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, msg_o1_1                                  # Nạp chuỗi "O1 = 1\n"
    syscall                                                # In ra màn hình
    j       main_loop                                      # Quay lại vòng lặp chính
print_o1_0:                                                # Nhánh in "O1 = 0"
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, msg_o1_0                                  # Nạp chuỗi "O1 = 0\n"
    syscall                                                # In ra màn hình
    j       main_loop                                      # Quay lại vòng lặp chính

run_demo:                                                  # Nhánh chạy lần lượt 6 câu demo
    la      $s0, demo_list                                 # $s0 trỏ tới đầu mảng demo_list
demo_loop:                                                 # Vòng lặp duyệt từng câu demo
    lw      $t0, 0($s0)                                    # Lấy địa chỉ chuỗi câu demo hiện tại
    beqz    $t0, main_loop                                 # Nếu gặp phần tử 0 (hết mảng) -> quay lại main_loop
    move    $a0, $t0                                       # Đưa địa chỉ chuỗi vào $a0
    li      $v0, 4                                         # Syscall 4: in chuỗi
    syscall                                                # In câu demo gốc ra màn hình
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, newline                                   # Nạp địa chỉ "\n"
    syscall                                                # Xuống dòng
    lw      $a0, 0($s0)                                    # Nạp lại địa chỉ câu demo vào $a0
    jal     process_line                                   # Biên dịch và thực thi câu demo
    addi    $s0, $s0, 4                                    # Dịch $s0 sang phần tử con trỏ kế tiếp (+4 byte)
    j       demo_loop                                      # Lặp tiếp câu demo sau

main_exit:                                                 # Nhánh kết thúc chương trình
    li      $v0, 10                                        # Syscall 10: thoát chương trình
    syscall                                                # Kết thúc

# ==============================================================================
# BỘ MÃ HÓA LỆNH (ENCODER): enc_r, enc_i
# ==============================================================================
enc_r:                                                     # Đóng gói lệnh R-type: ($a0=rs, $a1=rt, $a2=rd, $a3=funct)
    andi    $t0, $a0, 0x1F                                 # Giữ 5 bit thấp của rs
    andi    $t1, $a1, 0x1F                                 # Giữ 5 bit thấp của rt
    andi    $t2, $a2, 0x1F                                 # Giữ 5 bit thấp của rd
    andi    $t3, $a3, 0x3F                                 # Giữ 6 bit thấp của funct
    sll     $t0, $t0, 21                                   # Dịch rs lên vị trí bit 25..21
    sll     $t1, $t1, 16                                   # Dịch rt lên vị trí bit 20..16
    sll     $t2, $t2, 11                                   # Dịch rd lên vị trí bit 15..11
    or      $v0, $t0, $t1                                  # Ghép rs và rt vào $v0
    or      $v0, $v0, $t2                                  # Ghép tiếp rd vào $v0
    or      $v0, $v0, $t3                                  # Ghép tiếp funct vào $v0 (opcode=0, shamt=0)
    jr      $ra                                            # Trả về lệnh 32-bit trong $v0

enc_i:                                                     # Đóng gói lệnh I-type: ($a0=op, $a1=rs, $a2=rt, $a3=imm)
    andi    $t0, $a0, 0x3F                                 # Giữ 6 bit thấp của opcode
    andi    $t1, $a1, 0x1F                                 # Giữ 5 bit thấp của rs
    andi    $t2, $a2, 0x1F                                 # Giữ 5 bit thấp của rt
    andi    $t3, $a3, 0xFFFF                               # Giữ 16 bit thấp của immediate (giữ đúng bù 2 nếu âm)
    sll     $t0, $t0, 26                                   # Dịch opcode lên vị trí bit 31..26
    sll     $t1, $t1, 21                                   # Dịch rs lên vị trí bit 25..21
    sll     $t2, $t2, 16                                   # Dịch rt lên vị trí bit 20..16
    or      $v0, $t0, $t1                                  # Ghép opcode và rs vào $v0
    or      $v0, $v0, $t2                                  # Ghép tiếp rt vào $v0
    or      $v0, $v0, $t3                                  # Ghép tiếp immediate 16-bit vào $v0
    jr      $ra                                            # Trả về lệnh 32-bit trong $v0

# ==============================================================================
# CÁC HÀM SINH MÃ (CODE GENERATOR): emit, get_reg_num, gen_*
# ==============================================================================
emit:                                                      # Ghi lệnh 32-bit ($a0) vào vùng nhớ code_buf
    lw      $t0, code_ptr                                  # Đọc địa chỉ ghi hiện tại
    sw      $a0, 0($t0)                                    # Ghi lệnh $a0 vào địa chỉ đó
    addi    $t0, $t0, 4                                    # Tăng con trỏ thêm 4 byte (1 lệnh MIPS)
    sw      $t0, code_ptr                                  # Lưu lại con trỏ code_ptr mới
    jr      $ra                                            # Quay về hàm gọi

get_reg_num:                                               # Đổi độ sâu d ($a0) thành số hiệu thanh ghi tạm $t0..$t7
    addi    $v0, $a0, 8                                    # $t0 có số hiệu 8 -> TR(d) = d + 8
    jr      $ra                                            # Trả về số hiệu thanh ghi trong $v0

gen_const:                                                 # Sinh lệnh nạp hằng số: addi TR(d), $zero, n ($a0=n)
    addi    $sp, $sp, -8                                   # Cấp phát 8 byte trên stack
    sw      $ra, 4($sp)                                    # Lưu $ra
    sw      $s0, 0($sp)                                    # Lưu $s0
    move    $s0, $a0                                       # Lưu giá trị hằng số n vào $s0
    lw      $a0, reg_d                                     # Nạp d hiện tại vào $a0
    jal     get_reg_num                                    # Lấy số hiệu thanh ghi TR(d)
    move    $a2, $v0                                       # rt = TR(d)
    li      $a0, 8                                         # op = 8 (addi)
    move    $a1, $zero                                     # rs = 0 ($zero)
    move    $a3, $s0                                       # imm = n
    jal     enc_i                                          # Mã hóa lệnh addi TR(d), $zero, n
    move    $a0, $v0                                       # Đưa mã máy 32-bit vào $a0
    jal     emit                                           # Ghi lệnh vào code_buf
    lw      $t0, reg_d                                     # Đọc lại d
    addi    $t0, $t0, 1                                    # Tăng d lên 1
    sw      $t0, reg_d                                     # Lưu d mới
    lw      $s0, 0($sp)                                    # Khôi phục $s0
    lw      $ra, 4($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 8                                    # Giải phóng stack
    jr      $ra                                            # Quay về

gen_var:                                                   # Sinh lệnh nạp biến: lw TR(d), 4k($a0) ($a0=chỉ số k)
    addi    $sp, $sp, -8                                   # Cấp phát 8 byte trên stack
    sw      $ra, 4($sp)                                    # Lưu $ra
    sw      $s0, 0($sp)                                    # Lưu $s0
    sll     $s0, $a0, 2                                    # Tính offset = k * 4 (dịch trái 2 bit)
    lw      $a0, reg_d                                     # Nạp d hiện tại vào $a0
    jal     get_reg_num                                    # Lấy số hiệu thanh ghi TR(d)
    move    $a2, $v0                                       # rt = TR(d)
    li      $a0, 35                                        # op = 35 (lw)
    li      $a1, 4                                         # rs = 4 ($a0 - địa chỉ đầu mảng vars)
    move    $a3, $s0                                       # imm = 4k
    jal     enc_i                                          # Mã hóa lệnh lw TR(d), 4k($a0)
    move    $a0, $v0                                       # Đưa mã máy vào $a0
    jal     emit                                           # Ghi lệnh vào code_buf
    lw      $t0, reg_d                                     # Đọc lại d
    addi    $t0, $t0, 1                                    # Tăng d lên 1
    sw      $t0, reg_d                                     # Lưu d mới
    lw      $s0, 0($sp)                                    # Khôi phục $s0
    lw      $ra, 4($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 8                                    # Giải phóng stack
    jr      $ra                                            # Quay về

gen_op:                                                    # Sinh lệnh toán tử: '+', '-', '>' ($a0=ký tự toán tử)
    addi    $sp, $sp, -16                                  # Cấp phát 16 byte trên stack
    sw      $ra, 12($sp)                                   # Lưu $ra
    sw      $s0, 8($sp)                                    # Lưu $s0
    sw      $s1, 4($sp)                                    # Lưu $s1
    sw      $s2, 0($sp)                                    # Lưu $s2
    move    $s0, $a0                                       # $s0 = ký tự toán tử ('+', '-', '>')
    lw      $t0, reg_d                                     # Đọc d
    addi    $a0, $t0, -2                                   # Tính d - 2 (toán hạng trái)
    jal     get_reg_num                                    # Lấy số hiệu TR(d-2)
    move    $s1, $v0                                       # $s1 = TR(d-2)
    lw      $t0, reg_d                                     # Đọc d
    addi    $a0, $t0, -1                                   # Tính d - 1 (toán hạng phải)
    jal     get_reg_num                                    # Lấy số hiệu TR(d-1)
    move    $s2, $v0                                       # $s2 = TR(d-1)

    li      $t4, '>'                                       # Nạp mã ASCII của '>'
    beq     $s0, $t4, chk_gt                               # Nếu là '>' thì nhảy thẳng tới chk_gt (không tối ưu O1)

    # --- KIỂM TRA TỐI ƯU O1 (Constant Folding / Immediate Folding) ---
    lw      $t4, opt_o1                                    # Đọc cờ opt_o1
    beqz    $t4, gop_no_o1                                 # Nếu O1 tắt -> sinh lệnh R-type bình thường
    lw      $t4, code_ptr                                  # Đọc con trỏ code_ptr hiện tại
    lw      $t5, -4($t4)                                   # Đọc lại lệnh vừa ghi ngay trước đó
    srl     $t6, $t5, 26                                   # Tách 6 bit opcode (bit 31..26)
    bne     $t6, 8, gop_no_o1                              # Nếu không phải addi (op=8) -> không gộp
    srl     $t6, $t5, 21                                   # Tách 5 bit rs (bit 25..21)
    andi    $t6, $t6, 0x1F                                 # Lọc 5 bit
    bnez    $t6, gop_no_o1                                 # Nếu rs khác $zero (0) -> không gộp
    srl     $t6, $t5, 16                                   # Tách 5 bit rt (bit 20..16)
    andi    $t6, $t6, 0x1F                                 # Lọc 5 bit
    bne     $t6, $s2, gop_no_o1                            # Nếu rt khác TR(d-1) -> không gộp
    andi    $t7, $t5, 0xFFFF                               # Tách 16 bit immediate n
    sll     $t7, $t7, 16                                   # Dịch trái 16 bit để đưa bit dấu lên bit 31
    sra     $t7, $t7, 16                                   # Dịch phải số học 16 bit để mở rộng dấu (sign-extend)
    li      $t6, '-'                                       # Nạp mã ASCII của '-'
    bne     $s0, $t6, gop_o1_emit                          # Nếu là '+' -> giữ nguyên n
    sub     $t7, $zero, $t7                                # Nếu là '-' -> đổi dấu thành -n
gop_o1_emit:                                               # Thực hiện gộp lệnh bằng cách ghi đè lệnh trước
    addi    $t4, $t4, -4                                   # Lùi code_ptr lại 4 byte (xóa lệnh addi cũ)
    sw      $t4, code_ptr                                  # Cập nhật lại code_ptr
    li      $a0, 8                                         # op = 8 (addi)
    move    $a1, $s1                                       # rs = TR(d-2)
    move    $a2, $s1                                       # rt = TR(d-2)
    move    $a3, $t7                                       # imm = +n hoặc -n
    jal     enc_i                                          # Mã hóa lệnh addi TR(d-2), TR(d-2), ±n
    move    $a0, $v0                                       # Đưa mã máy vào $a0
    jal     emit                                           # Ghi đè vào vị trí lệnh cũ
    j       gop_done                                       # Nhảy tới bước giảm d

gop_no_o1:                                                 # Không tối ưu O1: sinh lệnh add / sub
    move    $a0, $s1                                       # rs = TR(d-2)
    move    $a1, $s2                                       # rt = TR(d-1)
    move    $a2, $s1                                       # rd = TR(d-2)
    li      $a3, 0x20                                      # funct = 0x20 (add)
    li      $t4, '+'                                       # Nạp mã ASCII của '+'
    beq     $s0, $t4, emit_op_end                          # Nếu là '+' -> giữ funct=0x20 và ghi lệnh
    li      $a3, 0x22                                      # Nếu là '-' -> đổi funct = 0x22 (sub)
    j       emit_op_end                                    # Nhảy tới ghi lệnh

chk_gt:                                                    # Xử lý toán tử '>': dùng slt đảo chỗ (a > b <=> b < a)
    move    $a0, $s2                                       # rs = TR(d-1) (b)
    move    $a1, $s1                                       # rt = TR(d-2) (a)
    move    $a2, $s1                                       # rd = TR(d-2)
    li      $a3, 0x2A                                      # funct = 0x2A (slt)

emit_op_end:                                               # Ghi lệnh R-type (add / sub / slt)
    jal     enc_r                                          # Mã hóa lệnh R-type
    move    $a0, $v0                                       # Đưa mã máy vào $a0
    jal     emit                                           # Ghi vào code_buf

gop_done:                                                  # Kết thúc gen_op
    lw      $t0, reg_d                                     # Đọc lại d
    addi    $t0, $t0, -1                                   # Giảm d đi 1 (vì 2 toán hạng đã gộp thành 1)
    sw      $t0, reg_d                                     # Lưu d mới
    lw      $s2, 0($sp)                                    # Khôi phục $s2
    lw      $s1, 4($sp)                                    # Khôi phục $s1
    lw      $s0, 8($sp)                                    # Khôi phục $s0
    lw      $ra, 12($sp)                                   # Khôi phục $ra
    addi    $sp, $sp, 16                                   # Giải phóng stack
    jr      $ra                                            # Quay về

gen_end:                                                   # Sinh 3 lệnh kết thúc ($a0 = chỉ số k của biến đích)
    addi    $sp, $sp, -12                                  # Cấp phát 12 byte trên stack
    sw      $ra, 8($sp)                                    # Lưu $ra
    sw      $s0, 4($sp)                                    # Lưu $s0
    sw      $s1, 0($sp)                                    # Lưu $s1
    sll     $s0, $a0, 2                                    # Tính offset = k * 4

    li      $a0, 0                                         # Lấy thanh ghi tạm ở đáy (d = 0)
    jal     get_reg_num                                    # Trả về 8 ($t0)
    move    $s1, $v0                                       # $s1 = $t0 (8)

    # Lệnh 1: sw $t0, 4k($a0) -> Lưu kết quả vào biến đích trong RAM
    li      $a0, 43                                        # op = 43 (sw)
    li      $a1, 4                                         # rs = 4 ($a0)
    move    $a2, $s1                                       # rt = $t0 (8)
    move    $a3, $s0                                       # imm = 4k
    jal     enc_i                                          # Mã hóa lệnh sw
    move    $a0, $v0                                       # Đưa mã máy vào $a0
    jal     emit                                           # Ghi vào code_buf

    # Lệnh 2: add $v0, $t0, $zero -> Copy kết quả vào $v0 để trả về
    move    $a0, $s1                                       # rs = $t0 (8)
    move    $a1, $zero                                     # rt = $zero (0)
    li      $a2, 2                                         # rd = $v0 (2)
    li      $a3, 0x20                                      # funct = 0x20 (add)
    jal     enc_r                                          # Mã hóa lệnh add
    move    $a0, $v0                                       # Đưa mã máy vào $a0
    jal     emit                                           # Ghi vào code_buf

    # Lệnh 3: jr $ra -> Trả quyền điều khiển về chương trình chính
    li      $a0, 31                                        # rs = $ra (31)
    move    $a1, $zero                                     # rt = 0
    move    $a2, $zero                                     # rd = 0
    li      $a3, 8                                         # funct = 0x08 (jr)
    jal     enc_r                                          # Mã hóa lệnh jr
    move    $a0, $v0                                       # Đưa mã máy vào $a0
    jal     emit                                           # Ghi vào code_buf

    lw      $s1, 0($sp)                                    # Khôi phục $s1
    lw      $s0, 4($sp)                                    # Khôi phục $s0
    lw      $ra, 8($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 12                                   # Giải phóng stack
    jr      $ra                                            # Quay về

# ==============================================================================
# XỬ LÝ MỘT DÒNG LỆNH: BIÊN DỊCH -> IN HEX -> THỰC THI -> IN KẾT QUẢ
# ==============================================================================
process_line:                                              # $a0 = địa chỉ chuỗi câu lệnh
    addi    $sp, $sp, -16                                  # Cấp phát 16 byte trên stack
    sw      $ra, 12($sp)                                   # Lưu $ra
    sw      $s0, 8($sp)                                    # Lưu $s0
    sw      $s1, 4($sp)                                    # Lưu $s1
    sw      $s2, 0($sp)                                    # Lưu $s2

    move    $s0, $a0                                       # Lưu địa chỉ chuỗi vào $s0
    jal     compile                                        # Gọi hàm biên dịch
    bnez    $v0, pl_error                                  # Nếu $v0 != 0 (có lỗi) -> nhảy tới pl_error

    move    $s1, $v1                                       # Lưu chỉ số biến đích k ($v1) vào $s1
    la      $s2, code_buf                                  # $s2 trỏ tới đầu vùng mã máy
    lw      $s0, code_ptr                                  # $s0 trỏ tới cuối vùng mã máy đã sinh
pl_print_code:                                             # Vòng lặp in từng lệnh mã máy dạng Hex
    bge     $s2, $s0, pl_run                               # In xong hết -> nhảy sang chạy mã máy
    lw      $a0, 0($s2)                                    # Nạp 1 lệnh 32-bit vào $a0
    li      $v0, 34                                        # Syscall 34: in số nguyên dạng Hex (0x...)
    syscall                                                # In mã lệnh hex
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, newline                                   # Nạp "\n"
    syscall                                                # Xuống dòng
    addi    $s2, $s2, 4                                    # Sang lệnh tiếp theo (+4 byte)
    j       pl_print_code                                  # Lặp tiếp

pl_run:                                                    # Thực thi trực tiếp mã máy vừa sinh trong RAM
    la      $a0, vars                                      # Truyền địa chỉ mảng vars vào $a0
    la      $t9, code_buf                                  # Nạp địa chỉ đầu code_buf vào $t9
    jalr    $t9                                            # Nhảy vào thực thi mã máy sinh ra!

    move    $s2, $v0                                       # Lưu kết quả trả về ($v0) vào $s2
    addi    $a0, $s1, 'a'                                  # Đổi chỉ số k thành ký tự biến ('a'..'h')
    li      $v0, 11                                        # Syscall 11: in 1 ký tự
    syscall                                                # In tên biến đích
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, msg_eq                                    # Nạp " = "
    syscall                                                # In " = "
    move    $a0, $s2                                       # Đưa giá trị kết quả vào $a0
    li      $v0, 1                                         # Syscall 1: in số nguyên
    syscall                                                # In giá trị kết quả
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, newline                                   # Nạp "\n"
    syscall                                                # Xuống dòng
    j       pl_done                                        # Hoàn tất

pl_error:                                                  # Nhánh in thông báo lỗi "Loi E<mã> tai cot <cột>"
    lw      $t0, err_code                                  # Đọc mã lỗi
    lw      $t1, err_col                                   # Đọc số cột lỗi
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, msg_err1                                  # Nạp "Loi E"
    syscall                                                # In "Loi E"
    move    $a0, $t0                                       # Đưa mã lỗi vào $a0
    li      $v0, 1                                         # Syscall 1: in số nguyên
    syscall                                                # In mã lỗi (1, 2, hoặc 3)
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, msg_err2                                  # Nạp " tai cot "
    syscall                                                # In " tai cot "
    move    $a0, $t1                                       # Đưa số cột lỗi vào $a0
    li      $v0, 1                                         # Syscall 1: in số nguyên
    syscall                                                # In số cột
    li      $v0, 4                                         # Syscall 4: in chuỗi
    la      $a0, newline                                   # Nạp "\n"
    syscall                                                # Xuống dòng

pl_done:                                                   # Khôi phục thanh ghi và thoát process_line
    lw      $s2, 0($sp)                                    # Khôi phục $s2
    lw      $s1, 4($sp)                                    # Khôi phục $s1
    lw      $s0, 8($sp)                                    # Khôi phục $s0
    lw      $ra, 12($sp)                                   # Khôi phục $ra
    addi    $sp, $sp, 16                                   # Giải phóng stack
    jr      $ra                                            # Quay về

# ==============================================================================
# TRÌNH BIÊN DỊCH (PARSER ĐỆ QUY XUỐNG)
# ==============================================================================
compile:                                                   # Biên dịch 1 dòng gán: <var> = <expr>
    addi    $sp, $sp, -8                                   # Cấp phát 8 byte trên stack
    sw      $ra, 4($sp)                                    # Lưu $ra
    sw      $s0, 0($sp)                                    # Lưu $s0

    sw      $sp, saved_sp                                  # Lưu $sp hiện tại để unwind stack nếu gặp lỗi sâu bên trong
    sw      $zero, err_code                                # Xóa mã lỗi cũ
    sw      $zero, err_col                                 # Xóa vị trí cột lỗi cũ

    sw      $a0, line_start                                # Lưu địa chỉ đầu dòng
    sw      $a0, str_ptr                                   # Đặt con trỏ đọc ký tự ở đầu dòng
    la      $t0, code_buf                                  # Lấy địa chỉ đầu code_buf
    sw      $t0, code_ptr                                  # Đặt con trỏ ghi mã máy về đầu code_buf
    sw      $zero, reg_d                                   # Reset độ sâu thanh ghi tạm d = 0

    jal     peek                                           # Bỏ qua khoảng trắng, xem ký tự tiếp theo
    li      $t0, 'a'                                       # Nạp 'a'
    blt     $v0, $t0, err_e1                               # Nếu < 'a' -> lỗi cú pháp E1
    li      $t0, 'h'                                       # Nạp 'h'
    bgt     $v0, $t0, err_e1                               # Nếu > 'h' -> lỗi cú pháp E1
    subi    $s0, $v0, 'a'                                  # Tính chỉ số biến đích k = ký tự - 'a'
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ ký tự tên biến
    sw      $t0, str_ptr                                   # Lưu lại str_ptr

    jal     peek                                           # Bỏ qua khoảng trắng, tìm dấu '='
    li      $t0, '='                                       # Nạp '='
    bne     $v0, $t0, err_e1                               # Nếu không phải '=' -> lỗi E1
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ ký tự '='
    sw      $t0, str_ptr                                   # Lưu lại str_ptr

    jal     expr                                           # Phân tích và sinh mã cho biểu thức vế phải

    jal     peek                                           # Kiểm tra ký tự thừa sau biểu thức
    beq     $v0, 0, cmp_ok                                 # Nếu là '\0' -> hợp lệ
    beq     $v0, 10, cmp_ok                                # Nếu là '\n' -> hợp lệ
    beq     $v0, 13, cmp_ok                                # Nếu là '\r' -> hợp lệ
    j       err_e1                                         # Còn ký tự lạ -> lỗi cú pháp E1

cmp_ok:                                                    # Biên dịch thành công
    move    $a0, $s0                                       # Truyền chỉ số biến đích k
    jal     gen_end                                        # Sinh 3 lệnh kết thúc (sw, add $v0, jr $ra)
    li      $v0, 0                                         # $v0 = 0 (không có lỗi)
    move    $v1, $s0                                       # $v1 = chỉ số biến đích k
    j       cmp_exit                                       # Nhảy tới thoát compile

err_e1:                                                    # Báo lỗi E1 (lỗi cú pháp)
    li      $a0, 1                                         # Mã lỗi = 1
    j       raise_err                                      # Chuyển tới xử lý lỗi
err_e2:                                                    # Báo lỗi E2 (số vượt 32767)
    li      $a0, 2                                         # Mã lỗi = 2
    j       raise_err                                      # Chuyển tới xử lý lỗi
err_e3:                                                    # Báo lỗi E3 (d >= 8, hết thanh ghi tạm)
    li      $a0, 3                                         # Mã lỗi = 3
    j       raise_err                                      # Chuyển tới xử lý lỗi

raise_err:                                                 # Xử lý lỗi chung (nhảy thẳng về compile)
    lw      $sp, saved_sp                                  # Khôi phục $sp về đúng mức của hàm compile
    sw      $a0, err_code                                  # Lưu mã lỗi
    lw      $t0, line_start                                # Địa chỉ đầu dòng
    lw      $t1, str_ptr                                   # Địa chỉ ký tự đang lỗi
    sub     $t2, $t1, $t0                                  # Khoảng cách tính từ đầu dòng (0-based)
    addi    $t2, $t2, 1                                    # Cộng 1 để thành số cột (1-based)
    sw      $t2, err_col                                   # Lưu số cột lỗi
    move    $v0, $a0                                       # Trả mã lỗi qua $v0
    li      $v1, 0                                         # $v1 = 0

cmp_exit:                                                  # Khôi phục và thoát compile
    lw      $s0, 0($sp)                                    # Khôi phục $s0
    lw      $ra, 4($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 8                                    # Giải phóng stack
    jr      $ra                                            # Quay về

peek:                                                      # Bỏ qua dấu cách và Tab, trả về ký tự tiếp theo ($v0)
    lw      $t1, str_ptr                                   # Đọc str_ptr hiện tại
peek_loop:                                                 # Vòng lặp bỏ qua khoảng trắng
    lb      $v0, 0($t1)                                    # Đọc ký tự tại $t1
    li      $t0, ' '                                       # Nạp dấu cách (' ')
    beq     $v0, $t0, peek_skip                            # Nếu là dấu cách -> bỏ qua
    li      $t0, 9                                         # Nạp phím Tab (ASCII 9)
    beq     $v0, $t0, peek_skip                            # Nếu là Tab -> bỏ qua
    sw      $t1, str_ptr                                   # Cập nhật lại str_ptr tới ký tự không phải khoảng trắng
    jr      $ra                                            # Trả về ký tự đó trong $v0
peek_skip:                                                 # Tăng con trỏ bỏ qua 1 khoảng trắng
    addi    $t1, $t1, 1                                    # Dịch $t1 sang ký tự tiếp theo
    j       peek_loop                                      # Lặp lại

expr:                                                      # Ngữ pháp: expr -> sum ( '>' sum )*
    addi    $sp, $sp, -4                                   # Cấp phát 4 byte stack
    sw      $ra, 0($sp)                                    # Lưu $ra

    jal     sum                                            # Phân tích toán hạng sum đầu tiên
expr_loop:                                                 # Lặp nếu gặp toán tử '>'
    jal     peek                                           # Xem ký tự kế tiếp
    li      $t0, '>'                                       # Nạp '>'
    bne     $v0, $t0, expr_done                            # Nếu không phải '>' -> xong expr
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ ký tự '>'
    sw      $t0, str_ptr                                   # Lưu lại str_ptr
    jal     sum                                            # Phân tích toán hạng sum bên phải '>'
    li      $a0, '>'                                       # Truyền toán tử '>'
    jal     gen_op                                         # Sinh lệnh slt đảo chỗ
    j       expr_loop                                      # Lặp tiếp nếu còn '>'
expr_done:                                                 # Kết thúc expr
    lw      $ra, 0($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 4                                    # Giải phóng stack
    jr      $ra                                            # Quay về

sum:                                                       # Ngữ pháp: sum -> factor ( ('+'|'-') factor )*
    addi    $sp, $sp, -8                                   # Cấp phát 8 byte stack
    sw      $ra, 4($sp)                                    # Lưu $ra
    sw      $s0, 0($sp)                                    # Lưu $s0

    jal     factor                                         # Phân tích toán hạng factor đầu tiên
sum_loop:                                                  # Lặp nếu gặp '+' hoặc '-'
    jal     peek                                           # Xem ký tự kế tiếp
    li      $t0, '+'                                       # Nạp '+'
    beq     $v0, $t0, sum_op                               # Nếu là '+' -> xử lý phép toán
    li      $t0, '-'                                       # Nạp '-'
    beq     $v0, $t0, sum_op                               # Nếu là '-' -> xử lý phép toán
    j       sum_done                                       # Nếu khác -> xong sum
sum_op:                                                    # Xử lý toán tử '+' hoặc '-'
    move    $s0, $v0                                       # Lưu tạm ký tự toán tử vào $s0
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ ký tự '+' hoặc '-'
    sw      $t0, str_ptr                                   # Lưu lại str_ptr
    jal     factor                                         # Phân tích toán hạng factor bên phải
    move    $a0, $s0                                       # Đưa toán tử ('+' hoặc '-') vào $a0
    jal     gen_op                                         # Gọi gen_op (có áp dụng tối ưu O1 nếu bật)
    j       sum_loop                                       # Lặp tiếp nếu còn '+' hoặc '-'
sum_done:                                                  # Kết thúc sum
    lw      $s0, 0($sp)                                    # Khôi phục $s0
    lw      $ra, 4($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 8                                    # Giải phóng stack
    jr      $ra                                            # Quay về

factor:                                                    # Ngữ pháp: factor -> '(' expr ')' | số | biến
    addi    $sp, $sp, -4                                   # Cấp phát 4 byte stack
    sw      $ra, 0($sp)                                    # Lưu $ra

    jal     peek                                           # Xem ký tự kế tiếp
    li      $t0, '('                                       # Nạp '('
    beq     $v0, $t0, fac_paren                            # Nếu là '(' -> xử lý biểu thức trong ngoặc

    li      $t0, '0'                                       # Nạp '0'
    blt     $v0, $t0, fac_check_var                        # Nếu < '0' -> kiểm tra có phải biến không
    li      $t0, '9'                                       # Nạp '9'
    ble     $v0, $t0, fac_num                              # Nếu '0'..'9' -> xử lý số nguyên

fac_check_var:                                             # Xử lý toán hạng là biến ('a'..'h')
    li      $t0, 'a'                                       # Nạp 'a'
    blt     $v0, $t0, err_e1                               # Nếu < 'a' -> lỗi cú pháp E1
    li      $t0, 'h'                                       # Nạp 'h'
    bgt     $v0, $t0, err_e1                               # Nếu > 'h' -> lỗi cú pháp E1
    subi    $a0, $v0, 'a'                                  # Tính chỉ số k = ký tự - 'a'
    lw      $t0, reg_d                                     # Đọc độ sâu d hiện tại
    bge     $t0, 8, err_e3                                 # Nếu d >= 8 -> hết thanh ghi tạm -> lỗi E3 (kiểm tra trước)
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ ký tự biến
    sw      $t0, str_ptr                                   # Lưu lại str_ptr
    jal     gen_var                                        # Sinh lệnh lw TR(d), 4k($a0)
    j       fac_done                                       # Xong factor

fac_paren:                                                 # Xử lý biểu thức trong ngoặc '(' expr ')'
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ '('
    sw      $t0, str_ptr                                   # Lưu lại str_ptr
    jal     expr                                           # Đệ quy phân tích biểu thức bên trong ngoặc
    jal     peek                                           # Xem ký tự sau biểu thức
    li      $t0, ')'                                       # Nạp ')'
    bne     $v0, $t0, err_e1                               # Thiếu ')' -> lỗi cú pháp E1
    lw      $t0, str_ptr                                   # Đọc str_ptr
    addi    $t0, $t0, 1                                    # Tiêu thụ ')'
    sw      $t0, str_ptr                                   # Lưu lại str_ptr
    j       fac_done                                       # Xong factor

fac_num:                                                   # Xử lý hằng số nguyên (không âm, <= 32767)
    lw      $t3, str_ptr                                   # $t3 duyệt từng chữ số
    move    $t9, $t3                                       # Lưu vị trí đầu của số vào $t9 (để báo đúng cột nếu tràn)
    li      $t1, 0                                         # $t1 tích lũy giá trị số = 0
num_loop:                                                  # Vòng lặp đọc từng chữ số
    lb      $t2, 0($t3)                                    # Đọc ký tự tại $t3
    li      $t0, '0'                                       # Nạp '0'
    blt     $t2, $t0, num_done                             # Không phải chữ số nữa -> dừng
    li      $t0, '9'                                       # Nạp '9'
    bgt     $t2, $t0, num_done                             # Không phải chữ số nữa -> dừng
    subi    $t2, $t2, 48                                   # Chuyển ký tự '0'..'9' thành số 0..9
    mul     $t1, $t1, 10                                   # $t1 = $t1 * 10
    add     $t1, $t1, $t2                                  # $t1 = $t1 + chữ số mới
    li      $t0, 32767                                     # Giới hạn tối đa của số có dấu 16-bit
    bgt     $t1, $t0, num_overflow                         # Nếu > 32767 -> tràn số -> lỗi E2
    addi    $t3, $t3, 1                                    # Sang ký tự tiếp theo
    j       num_loop                                       # Lặp tiếp

num_overflow:                                              # Xử lý tràn hằng số (> 32767)
    sw      $t9, str_ptr                                   # Đưa str_ptr về đầu số để báo đúng cột
    j       err_e2                                         # Nhảy tới lỗi E2

num_done:                                                  # Đọc xong hằng số hợp lệ
    lw      $t0, reg_d                                     # Đọc độ sâu d hiện tại
    bge     $t0, 8, err_e3                                 # Nếu d >= 8 -> hết thanh ghi tạm -> lỗi E3 (kiểm tra trước)
    sw      $t3, str_ptr                                   # Cập nhật str_ptr sau chữ số cuối

    move    $a0, $t1                                       # Truyền giá trị số vào $a0
    jal     gen_const                                      # Sinh lệnh addi TR(d), $zero, n

fac_done:                                                  # Kết thúc factor
    lw      $ra, 0($sp)                                    # Khôi phục $ra
    addi    $sp, $sp, 4                                    # Giải phóng stack
    jr      $ra                                            # Quay về