.data                                   # Vùng DỮ LIỆU: khai báo các "biến", giống cái kho chứa đồ
    vars:       .word 14, 25, 3, 96, 0, 0, 0, 0# vars = 8 ô 4 byte chứa a,b,c,d,e,f,g,h. Nhóm m=4: a=14, b=25, c=3, d=96, còn lại 0
    code_buf:   .space 512              # code_buf: chừa 512 byte trống (= 128 lệnh) để GHI MÃ MÁY vào rồi chạy
    reg_d:      .word 0                 # reg_d: đang dùng bao nhiêu thanh ghi tạm ($t0..$t7). Không phải biến d
    code_ptr:   .word 0                 # code_ptr: địa chỉ ô trống kế tiếp trong code_buf (con trỏ ghi)

    msg_code:   .asciiz "Cac lenh ma may sinh ra (Hex):\n"# Chuỗi tiêu đề (khai báo nhưng KHÔNG được dùng)
    msg_res:    .asciiz "\nKet qua thuc thi e = a + (b - 3): "# Chuỗi kết quả của mốc 1 (khai báo nhưng KHÔNG được dùng)
    newline:    .asciiz "\n"            # Ký tự xuống dòng

    inbuf:      .space 128              # inbuf: chỗ chứa câu người dùng gõ (128 byte)
    str_ptr:    .word 0                 # str_ptr: con trỏ đang đọc tới ký tự nào trong câu
    line_start: .word 0                 # line_start: địa chỉ đầu câu, dùng để tính cột lỗi
    saved_sp:   .word 0                 # saved_sp: nhớ đỉnh ngăn xếp để thoát nhanh khi gặp lỗi
    err_code:   .word 0                 # err_code: mã lỗi 1, 2 hoặc 3
    err_col:    .word 0                 # err_col: cột bị lỗi (đếm từ 1)
    opt_o1:     .word 0                 # opt_o1: công tắc tối ưu O1 (0 = tắt, 1 = bật)

    prompt:     .asciiz "> "            # Dấu nhắc "> " chờ người dùng gõ
    msg_o1_0:   .asciiz "O1 = 0\n"      # Thông báo khi tắt O1
    msg_o1_1:   .asciiz "O1 = 1\n"      # Thông báo khi bật O1
    msg_eq:     .asciiz " = "           # Chuỗi " = " để in kiểu e = 36
    msg_err1:   .asciiz "Loi E"         # Phần đầu dòng báo lỗi
    msg_err2:   .asciiz " tai cot "     # Phần sau dòng báo lỗi

    demo1:      .asciiz "e = a + 5"     # Câu demo 1
    demo2:      .asciiz "e = a + (b - 3)"# Câu demo 2
    demo3:      .asciiz "f = d - b - c" # Câu demo 3
    demo4:      .asciiz "g = a + b > d - 70"# Câu demo 4 (OP của nhóm là >)
    demo5:      .asciiz "h = (a > b) + (c > d) - 1"# Câu demo 5
    demo6:      .asciiz "e = e + 1"     # Câu demo 6
    demo_list:  .word demo1, demo2, demo3, demo4, demo5, demo6, 0# Mảng chứa địa chỉ 6 câu demo, số 0 ở cuối báo hết

.text                                   # Vùng LỆNH: từ đây trở xuống là code
.globl main                             # Cho MARS biết nhãn main là điểm vào chương trình

main:                                   # Nhãn main: chương trình bắt đầu ở đây
    sw      $zero, opt_o1               # Tắt O1 lúc khởi động (ghi số 0 vào opt_o1)

main_loop:                              # Vòng lặp chính: hỏi - đọc - xử lý - lặp lại
    li      $v0, 4                      # $v0=4: chọn dịch vụ "in chuỗi"
    la      $a0, prompt                 # $a0 = địa chỉ chuỗi "> "
    syscall                             # syscall: nhờ MARS thực hiện, in "> " ra màn hình

    li      $v0, 8                      # $v0=8: chọn dịch vụ "đọc chuỗi từ bàn phím"
    la      $a0, inbuf                  # $a0 = nơi cất chuỗi đọc được (inbuf)
    li      $a1, 120                    # $a1 = đọc tối đa 119 ký tự (+1 ký tự kết thúc)
    syscall                             # syscall: dừng chờ người dùng gõ

    la      $t0, inbuf                  # $t0 = địa chỉ đầu câu vừa gõ
    lb      $t1, 0($t0)                 # $t1 = ký tự đầu tiên (lb = load byte, 1 ký tự)
    beq     $t1, 0, main_exit           # Ký tự đầu là 0 (rỗng) thì thoát
    beq     $t1, 10, main_exit          # Là 10 (Enter, tức dòng trống) thì thoát
    beq     $t1, 13, main_exit          # Là 13 (CR, kiểu xuống dòng Windows) thì thoát

    li      $t2, '!'                    # $t2 = mã của ký tự !
    beq     $t1, $t2, toggle_o1         # Nếu gõ ! thì nhảy đi bật/tắt O1

    li      $t2, '#'                    # $t2 = mã của ký tự #
    beq     $t1, $t2, run_demo          # Nếu gõ # thì chạy demo 6 câu

    la      $a0, inbuf                  # Còn lại là câu lệnh: $a0 = địa chỉ câu
    jal     process_line                # Gọi process_line (dịch, in mã, chạy). jal = nhảy và nhớ đường về trong $ra
    j       main_loop                   # Xong thì quay lại hỏi câu mới

toggle_o1:                              # Phần xử lý lệnh !
    lw      $t0, opt_o1                 # $t0 = trạng thái O1 hiện tại
    xori    $t0, $t0, 1                 # xor với 1 = đảo bit: 0 thành 1, 1 thành 0
    sw      $t0, opt_o1                 # Lưu trạng thái mới
    beqz    $t0, print_o1_0             # Nếu giờ bằng 0 thì nhảy tới in "O1 = 0"
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, msg_o1_1               # Chuỗi "O1 = 1"
    syscall                             # In ra
    j       main_loop                   # Quay lại vòng chính
print_o1_0:                             # Nhánh in O1 = 0
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, msg_o1_0               # Chuỗi "O1 = 0"
    syscall                             # In ra
    j       main_loop                   # Quay lại vòng chính

run_demo:                               # Phần xử lý lệnh # (demo)
    la      $s0, demo_list              # $s0 = địa chỉ đầu mảng demo_list
demo_loop:                              # Lặp qua từng câu demo
    lw      $t0, 0($s0)                 # $t0 = địa chỉ câu demo hiện tại
    beqz    $t0, main_loop              # Gặp số 0 (hết mảng) thì về vòng chính
    move    $a0, $t0                    # Đưa địa chỉ câu vào $a0 để in
    li      $v0, 4                      # Dịch vụ in chuỗi
    syscall                             # In câu demo (vd: e = a + 5)
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, newline                # Chuỗi xuống dòng
    syscall                             # In xuống dòng
    lw      $a0, 0($s0)                 # Nạp lại địa chỉ câu vào $a0 (vì $a0 vừa bị đổi)
    jal     process_line                # Dịch và chạy câu đó
    addi    $s0, $s0, 4                 # Sang phần tử kế (mỗi địa chỉ 4 byte)
    j       demo_loop                   # Lặp lại

main_exit:                              # Thoát chương trình
    li      $v0, 10                     # $v0=10: dịch vụ "kết thúc"
    syscall                             # syscall: dừng hẳn

enc_r:                                  # enc_r: ghép lệnh loại R. Vào: $a0=rs, $a1=rt, $a2=rd, $a3=funct. Ra: $v0
    andi    $t0, $a0, 0x1F              # Giữ 5 bit thấp của rs (0x1F = 11111)
    andi    $t1, $a1, 0x1F              # Giữ 5 bit của rt
    andi    $t2, $a2, 0x1F              # Giữ 5 bit của rd
    andi    $t3, $a3, 0x3F              # Giữ 6 bit của funct (0x3F = 111111)
    sll     $t0, $t0, 21                # Đẩy rs lên vị trí bit 25..21
    sll     $t1, $t1, 16                # Đẩy rt lên vị trí bit 20..16
    sll     $t2, $t2, 11                # Đẩy rd lên vị trí bit 15..11
    or      $v0, $t0, $t1               # OR = dán rs và rt lại (opcode = 0 nên khỏi cần dán)
    or      $v0, $v0, $t2               # Dán thêm rd
    or      $v0, $v0, $t3               # Dán thêm funct vào 6 bit cuối
    jr      $ra                         # jr $ra: quay về nơi đã gọi, kết quả ở $v0

enc_i:                                  # enc_i: ghép lệnh loại I. Vào: $a0=op, $a1=rs, $a2=rt, $a3=số immediate
    andi    $t0, $a0, 0x3F              # Giữ 6 bit của opcode
    andi    $t1, $a1, 0x1F              # Giữ 5 bit của rs
    andi    $t2, $a2, 0x1F              # Giữ 5 bit của rt
    andi    $t3, $a3, 0xFFFF            # Giữ 16 bit thấp của số (RẤT QUAN TRỌNG với số âm)
    sll     $t0, $t0, 26                # Đẩy opcode lên bit 31..26
    sll     $t1, $t1, 21                # Đẩy rs lên bit 25..21
    sll     $t2, $t2, 16                # Đẩy rt lên bit 20..16
    or      $v0, $t0, $t1               # Dán opcode với rs
    or      $v0, $v0, $t2               # Dán thêm rt
    or      $v0, $v0, $t3               # Dán 16 bit immediate
    jr      $ra                         # Quay về, mã máy ở $v0

emit:                                   # emit: ghi 1 lệnh (trong $a0) vào code_buf
    lw      $t0, code_ptr               # $t0 = địa chỉ ô trống kế tiếp
    sw      $a0, 0($t0)                 # sw = ghi lệnh 32 bit vào ô đó
    addi    $t0, $t0, 4                 # Tăng con trỏ 4 byte (1 lệnh = 4 byte)
    sw      $t0, code_ptr               # Lưu con trỏ mới
    jr      $ra                         # Quay về

get_reg_num:                            # get_reg_num: đổi thứ tự d thành số hiệu thanh ghi TR(d)
    addi    $v0, $a0, 8                 # m=4 chẵn nên TR(d) = 8 + d (8 là $t0)
    jr      $ra                         # Quay về

gen_const:                              # gen_const: sinh lệnh nạp hằng số. Vào: $a0 = n
    addi    $sp, $sp, -8                # Xin 8 byte trên ngăn xếp (stack đi xuống nên trừ)
    sw      $ra, 4($sp)                 # Cất $ra (đường về), vì sắp gọi hàm khác bằng jal
    sw      $s0, 0($sp)                 # Cất $s0 cũ (quy ước: dùng $s thì phải trả lại)
    move    $s0, $a0                    # $s0 = n, giữ an toàn qua các lần gọi hàm
    lw      $a0, reg_d                  # $a0 = d hiện tại
    jal     get_reg_num                 # Đổi ra số thanh ghi TR(d)
    move    $a2, $v0                    # rt = TR(d) (thanh ghi đích)
    li      $a0, 8                      # opcode = 8 (lệnh addi)
    move    $a1, $zero                  # rs = 0 ($zero)
    move    $a3, $s0                    # immediate = n
    jal     enc_i                       # Ghép thành mã máy: addi TR(d), $zero, n
    move    $a0, $v0                    # Đưa mã máy vào $a0
    jal     emit                        # Ghi vào code_buf
    lw      $t0, reg_d                  # $t0 = d
    addi    $t0, $t0, 1                 # d + 1: đã dùng thêm 1 thanh ghi tạm
    sw      $t0, reg_d                  # Lưu d mới
    lw      $s0, 0($sp)                 # Lấy lại $s0 cũ
    lw      $ra, 4($sp)                 # Lấy lại đường về
    addi    $sp, $sp, 8                 # Trả 8 byte cho ngăn xếp
    jr      $ra                         # Quay về

gen_var:                                # gen_var: sinh lệnh nạp biến. Vào: $a0 = k (a=0, b=1, ...)
    addi    $sp, $sp, -8                # Xin 8 byte ngăn xếp
    sw      $ra, 4($sp)                 # Cất $ra
    sw      $s0, 0($sp)                 # Cất $s0
    sll     $s0, $a0, 2                 # offset = k x 4 (dịch trái 2 bit = nhân 4)
    lw      $a0, reg_d                  # $a0 = d
    jal     get_reg_num                 # Số thanh ghi TR(d)
    move    $a2, $v0                    # rt = TR(d)
    li      $a0, 35                     # opcode = 35 (lw)
    li      $a1, 4                      # rs = 4 ($a0, chứa địa chỉ bảng vars lúc chạy)
    move    $a3, $s0                    # immediate = offset
    jal     enc_i                       # Ghép mã máy: lw TR(d), 4k($a0)
    move    $a0, $v0                    # Đưa mã vào $a0
    jal     emit                        # Ghi vào code_buf
    lw      $t0, reg_d                  # $t0 = d
    addi    $t0, $t0, 1                 # d + 1
    sw      $t0, reg_d                  # Lưu d
    lw      $s0, 0($sp)                 # Lấy lại $s0
    lw      $ra, 4($sp)                 # Lấy lại $ra
    addi    $sp, $sp, 8                 # Trả ngăn xếp
    jr      $ra                         # Quay về

gen_op:                                 # gen_op: sinh lệnh tính toán. Vào: $a0 = ký tự '+', '-' hoặc '>'
    addi    $sp, $sp, -16               # Xin 16 byte (4 ô)
    sw      $ra, 12($sp)                # Cất $ra
    sw      $s0, 8($sp)                 # Cất $s0
    sw      $s1, 4($sp)                 # Cất $s1
    sw      $s2, 0($sp)                 # Cất $s2
    move    $s0, $a0                    # $s0 = ký tự phép toán
    lw      $t0, reg_d                  # $t0 = d
    addi    $a0, $t0, -2                # d - 2: toán hạng TRÁI
    jal     get_reg_num                 # Đổi ra số thanh ghi
    move    $s1, $v0                    # $s1 = TR(d-2), cũng là nơi chứa kết quả
    lw      $t0, reg_d                  # $t0 = d
    addi    $a0, $t0, -1                # d - 1: toán hạng PHẢI
    jal     get_reg_num                 # Đổi ra số thanh ghi
    move    $s2, $v0                    # $s2 = TR(d-1)

    li      $t4, '>'                    # $t4 = ký tự '>' (OP của nhóm)
    beq     $s0, $t4, chk_gt            # Nếu là '>' thì sinh slt (không tối ưu O1 cho phép này)

    lw      $t4, opt_o1                 # $t4 = công tắc O1
    beqz    $t4, gop_no_o1              # O1 tắt thì sinh lệnh thường
    lw      $t4, code_ptr               # $t4 = con trỏ ghi mã
    lw      $t5, -4($t4)                # $t5 = lệnh VỪA SINH (ô ngay trước, -4)
    srl     $t6, $t5, 26                # Tách opcode (6 bit cao)
    bne     $t6, 8, gop_no_o1           # Không phải addi (8) thì không tối ưu được
    srl     $t6, $t5, 21                # Dịch để lấy trường rs
    andi    $t6, $t6, 0x1F              # Giữ 5 bit: rs
    bnez    $t6, gop_no_o1              # rs khác $zero thì không phải lệnh nạp hằng
    srl     $t6, $t5, 16                # Dịch để lấy trường rt
    andi    $t6, $t6, 0x1F              # Giữ 5 bit: rt
    bne     $t6, $s2, gop_no_o1         # rt phải đúng là TR(d-1), nếu không thì bỏ qua
    andi    $t7, $t5, 0xFFFF            # Lấy 16 bit immediate (chính là hằng số n)
    sll     $t7, $t7, 16                # Đẩy lên đầu...
    sra     $t7, $t7, 16                # ...rồi sra kéo xuống: mở rộng dấu (giữ đúng số âm)
    li      $t6, '-'                    # $t6 = ký tự '-'
    bne     $s0, $t6, gop_o1_emit       # Nếu là phép cộng thì giữ nguyên n
    sub     $t7, $zero, $t7             # Nếu là phép trừ thì đổi n thành -n
gop_o1_emit:                            # Sinh lệnh tối ưu
    addi    $t4, $t4, -4                # Lùi con trỏ 4 byte = XÓA lệnh addi vừa sinh
    sw      $t4, code_ptr               # Lưu con trỏ mới
    li      $a0, 8                      # opcode = addi
    move    $a1, $s1                    # rs = TR(d-2)
    move    $a2, $s1                    # rt = TR(d-2)
    move    $a3, $t7                    # immediate = n hoặc -n
    jal     enc_i                       # Ghép: addi TR(d-2), TR(d-2), n
    move    $a0, $v0                    # Đưa mã vào $a0
    jal     emit                        # Ghi vào code_buf
    j       gop_done                    # Nhảy tới phần giảm d

gop_no_o1:                              # Trường hợp + hoặc - không tối ưu
    move    $a0, $s1                    # rs = TR(d-2) (trái)
    move    $a1, $s2                    # rt = TR(d-1) (phải)
    move    $a2, $s1                    # rd = TR(d-2) (kết quả)
    li      $a3, 0x20                   # funct = 0x20 (add)
    li      $t4, '+'                    # $t4 = '+'
    beq     $s0, $t4, emit_op_end       # Đúng là cộng thì đi ghép lệnh
    li      $a3, 0x22                   # Ngược lại funct = 0x22 (sub)
    j       emit_op_end                 # Đi ghép lệnh

chk_gt:                                 # Phép a > b: dùng slt và ĐỔI CHỖ (a>b giống b<a)
    move    $a0, $s2                    # rs = TR(d-1) (b, vế phải)
    move    $a1, $s1                    # rt = TR(d-2) (a, vế trái)
    move    $a2, $s1                    # rd = TR(d-2)
    li      $a3, 0x2A                   # funct = 0x2A (slt)

emit_op_end:                            # Ghép và ghi lệnh loại R
    jal     enc_r                       # Gọi enc_r
    move    $a0, $v0                    # Đưa mã vào $a0
    jal     emit                        # Ghi vào code_buf

gop_done:                               # Kết thúc gen_op
    lw      $t0, reg_d                  # $t0 = d
    addi    $t0, $t0, -1                # 2 toán hạng thành 1 kết quả nên d - 1
    sw      $t0, reg_d                  # Lưu d
    lw      $s2, 0($sp)                 # Lấy lại $s2
    lw      $s1, 4($sp)                 # Lấy lại $s1
    lw      $s0, 8($sp)                 # Lấy lại $s0
    lw      $ra, 12($sp)                # Lấy lại $ra
    addi    $sp, $sp, 16                # Trả 16 byte
    jr      $ra                         # Quay về

gen_end:                                # gen_end: sinh 3 lệnh cuối. Vào: $a0 = k (biến được gán)
    addi    $sp, $sp, -12               # Xin 12 byte
    sw      $ra, 8($sp)                 # Cất $ra
    sw      $s0, 4($sp)                 # Cất $s0
    sw      $s1, 0($sp)                 # Cất $s1
    sll     $s0, $a0, 2                 # offset của biến = k x 4

    li      $a0, 0                      # d = 0: kết quả cuối luôn nằm ở TR(0)
    jal     get_reg_num                 # Lấy số thanh ghi của TR(0)
    move    $s1, $v0                    # $s1 = 8 ($t0)

    li      $a0, 43                     # opcode = 43 (sw)
    li      $a1, 4                      # rs = 4 ($a0)
    move    $a2, $s1                    # rt = TR(0)
    move    $a3, $s0                    # immediate = offset
    jal     enc_i                       # Ghép: sw $t0, offset($a0) (lưu kết quả vào biến)
    move    $a0, $v0                    # Đưa mã vào $a0
    jal     emit                        # Ghi mã

    move    $a0, $s1                    # rs = TR(0)
    move    $a1, $zero                  # rt = $zero
    li      $a2, 2                      # rd = 2 ($v0)
    li      $a3, 0x20                   # funct = add
    jal     enc_r                       # Ghép: add $v0, $t0, $zero (trả kết quả)
    move    $a0, $v0                    # Đưa mã vào $a0
    jal     emit                        # Ghi mã

    li      $a0, 31                     # rs = 31 ($ra)
    move    $a1, $zero                  # rt = 0
    move    $a2, $zero                  # rd = 0
    li      $a3, 8                      # funct = 8 (jr)
    jal     enc_r                       # Ghép: jr $ra (để mã sinh ra biết đường quay về)
    move    $a0, $v0                    # Đưa mã vào $a0
    jal     emit                        # Ghi mã

    lw      $s1, 0($sp)                 # Lấy lại $s1
    lw      $s0, 4($sp)                 # Lấy lại $s0
    lw      $ra, 8($sp)                 # Lấy lại $ra
    addi    $sp, $sp, 12                # Trả 12 byte
    jr      $ra                         # Quay về

process_line:                           # process_line: xử lý trọn 1 câu. Vào: $a0 = địa chỉ câu
    addi    $sp, $sp, -16               # Xin 16 byte
    sw      $ra, 12($sp)                # Cất $ra
    sw      $s0, 8($sp)                 # Cất $s0
    sw      $s1, 4($sp)                 # Cất $s1
    sw      $s2, 0($sp)                 # Cất $s2

    move    $s0, $a0                    # $s0 = địa chỉ câu
    jal     compile                     # Gọi compile để dịch ($a0 vẫn là câu)
    bnez    $v0, pl_error               # $v0 khác 0 nghĩa là có lỗi, đi in lỗi

    move    $s1, $v1                    # $s1 = chỉ số biến được gán (compile trả ở $v1)
    la      $s2, code_buf               # $s2 = đầu vùng mã
    lw      $s0, code_ptr               # $s0 = cuối vùng mã (tái sử dụng $s0)
pl_print_code:                          # Vòng in từng lệnh mã máy
    bge     $s2, $s0, pl_run            # In hết rồi thì đi chạy mã
    lw      $a0, 0($s2)                 # $a0 = 1 lệnh mã máy
    li      $v0, 34                     # $v0=34: dịch vụ in số dạng hexa
    syscall                             # In ra, vd 0x8c880000
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, newline                # Chuỗi xuống dòng
    syscall                             # In xuống dòng
    addi    $s2, $s2, 4                 # Sang lệnh kế
    j       pl_print_code               # Lặp

pl_run:                                 # CHẠY mã vừa sinh
    la      $a0, vars                   # $a0 = địa chỉ bảng biến (mã sinh ra cần nó)
    la      $t9, code_buf               # $t9 = địa chỉ vùng mã
    jalr    $t9                         # jalr: nhảy vào vùng mã để chạy, $ra nhớ đường về (cần bật Self-modifying code)

    move    $s2, $v0                    # $s2 = kết quả mã vừa trả về
    addi    $a0, $s1, 'a'               # Đổi số biến thành chữ: 0+'a'='a', 4+'a'='e'
    li      $v0, 11                     # $v0=11: dịch vụ in 1 ký tự
    syscall                             # In tên biến
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, msg_eq                 # Chuỗi " = "
    syscall                             # In " = "
    move    $a0, $s2                    # $a0 = giá trị kết quả
    li      $v0, 1                      # $v0=1: dịch vụ in số nguyên
    syscall                             # In giá trị
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, newline                # Chuỗi xuống dòng
    syscall                             # In xuống dòng
    j       pl_done                     # Xong, đi dọn ngăn xếp

pl_error:                               # In thông báo lỗi
    lw      $t0, err_code               # $t0 = mã lỗi
    lw      $t1, err_col                # $t1 = cột lỗi
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, msg_err1               # Chuỗi "Loi E"
    syscall                             # In "Loi E"
    move    $a0, $t0                    # $a0 = mã lỗi
    li      $v0, 1                      # Dịch vụ in số
    syscall                             # In 1, 2 hoặc 3
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, msg_err2               # Chuỗi " tai cot "
    syscall                             # In " tai cot "
    move    $a0, $t1                    # $a0 = số cột
    li      $v0, 1                      # Dịch vụ in số
    syscall                             # In số cột
    li      $v0, 4                      # Dịch vụ in chuỗi
    la      $a0, newline                # Chuỗi xuống dòng
    syscall                             # In xuống dòng

pl_done:                                # Dọn dẹp trước khi về
    lw      $s2, 0($sp)                 # Lấy lại $s2
    lw      $s1, 4($sp)                 # Lấy lại $s1
    lw      $s0, 8($sp)                 # Lấy lại $s0
    lw      $ra, 12($sp)                # Lấy lại $ra
    addi    $sp, $sp, 16                # Trả 16 byte
    jr      $ra                         # Quay về

compile:                                # compile: dịch 1 câu. Ra: $v0=0 thành công (hoặc 1/2/3), $v1=số biến
    addi    $sp, $sp, -8                # Xin 8 byte
    sw      $ra, 4($sp)                 # Cất $ra
    sw      $s0, 0($sp)                 # Cất $s0

    sw      $sp, saved_sp               # Chụp lại $sp: nếu lỗi sâu trong đệ quy thì nhảy thẳng về mức này
    sw      $zero, err_code             # Xóa mã lỗi cũ
    sw      $zero, err_col              # Xóa cột lỗi cũ

    sw      $a0, line_start             # Nhớ đầu câu
    sw      $a0, str_ptr                # Con trỏ đọc bắt đầu ở đầu câu
    la      $t0, code_buf               # $t0 = đầu vùng mã
    sw      $t0, code_ptr               # Con trỏ ghi mã về đầu (ghi đè mã cũ)
    sw      $zero, reg_d                # d = 0

    jal     peek                        # Xem ký tự đầu tiên (bỏ qua dấu cách)
    li      $t0, 'a'                    # So với 'a'
    blt     $v0, $t0, err_e1            # Nhỏ hơn 'a': không phải biến, lỗi E1
    li      $t0, 'h'                    # So với 'h'
    bgt     $v0, $t0, err_e1            # Lớn hơn 'h': lỗi E1
    subi    $s0, $v0, 'a'               # $s0 = số biến bên trái dấu = (a=0..h=7)
    lw      $t0, str_ptr                # $t0 = con trỏ đọc
    addi    $t0, $t0, 1                 # Đọc qua tên biến
    sw      $t0, str_ptr                # Lưu con trỏ

    jal     peek                        # Xem ký tự kế
    li      $t0, '='                    # Phải là dấu =
    bne     $v0, $t0, err_e1            # Không phải thì lỗi E1
    lw      $t0, str_ptr                # $t0 = con trỏ đọc
    addi    $t0, $t0, 1                 # Đọc qua dấu =
    sw      $t0, str_ptr                # Lưu con trỏ

    jal     expr                        # Phân tích vế phải (và sinh mã luôn)

    jal     peek                        # Sau biểu thức còn gì không?
    beq     $v0, 0, cmp_ok              # Hết chuỗi: tốt
    beq     $v0, 10, cmp_ok             # Gặp Enter: tốt
    beq     $v0, 13, cmp_ok             # Gặp CR: tốt
    j       err_e1                      # Còn ký tự thừa: lỗi E1

cmp_ok:                                 # Dịch thành công
    move    $a0, $s0                    # $a0 = số biến được gán
    jal     gen_end                     # Sinh sw, add $v0, jr $ra
    li      $v0, 0                      # $v0 = 0 (không lỗi)
    move    $v1, $s0                    # $v1 = số biến
    j       cmp_exit                    # Đi ra

err_e1:                                 # Lỗi cú pháp
    li      $a0, 1                      # Mã lỗi 1
    j       raise_err                   # Đi xử lý lỗi
err_e2:                                 # Lỗi số quá lớn
    li      $a0, 2                      # Mã lỗi 2
    j       raise_err                   # Đi xử lý lỗi
err_e3:                                 # Lỗi hết thanh ghi tạm
    li      $a0, 3                      # Mã lỗi 3
    j       raise_err                   # Đi xử lý lỗi

raise_err:                              # Xử lý chung cho mọi lỗi
    lw      $sp, saved_sp               # Khôi phục $sp: bỏ hết các khung đệ quy dang dở
    sw      $a0, err_code               # Lưu mã lỗi
    lw      $t0, line_start             # $t0 = đầu câu
    lw      $t1, str_ptr                # $t1 = vị trí đang đọc (chỗ sai)
    sub     $t2, $t1, $t0               # Khoảng cách = vị trí sai - đầu câu
    addi    $t2, $t2, 1                 # +1 vì cột đếm từ 1
    sw      $t2, err_col                # Lưu cột lỗi
    move    $v0, $a0                    # $v0 = mã lỗi
    li      $v1, 0                      # $v1 = 0

cmp_exit:                               # Lối ra chung của compile
    lw      $s0, 0($sp)                 # Lấy lại $s0
    lw      $ra, 4($sp)                 # Lấy lại $ra
    addi    $sp, $sp, 8                 # Trả 8 byte
    jr      $ra                         # Quay về

peek:                                   # peek: nhìn ký tự hiện tại (bỏ dấu cách/tab), CHƯA đọc qua
    lw      $t1, str_ptr                # $t1 = con trỏ đọc
peek_loop:                              # Vòng bỏ khoảng trắng
    lb      $v0, 0($t1)                 # $v0 = ký tự tại con trỏ
    li      $t0, ' '                    # So với dấu cách
    beq     $v0, $t0, peek_skip         # Là dấu cách thì bỏ qua
    li      $t0, 9                      # 9 = mã ký tự Tab
    beq     $v0, $t0, peek_skip         # Là Tab thì bỏ qua
    sw      $t1, str_ptr                # Lưu vị trí ký tự thật
    jr      $ra                         # Quay về, ký tự ở $v0
peek_skip:                              # Bỏ qua 1 khoảng trắng
    addi    $t1, $t1, 1                 # Con trỏ + 1 byte
    j       peek_loop                   # Lặp

expr:                                   # expr: tầng 3 = sum { > sum }
    addi    $sp, $sp, -4                # Xin 4 byte
    sw      $ra, 0($sp)                 # Cất $ra (đệ quy nên bắt buộc)

    jal     sum                         # Đọc sum đầu tiên
expr_loop:                              # Lặp khi còn dấu >
    jal     peek                        # Xem ký tự kế
    li      $t0, '>'                    # So với '>'
    bne     $v0, $t0, expr_done         # Không phải thì xong
    lw      $t0, str_ptr                # $t0 = con trỏ
    addi    $t0, $t0, 1                 # Đọc qua '>'
    sw      $t0, str_ptr                # Lưu con trỏ
    jal     sum                         # Đọc sum bên phải
    li      $a0, '>'                    # Phép toán '>'
    jal     gen_op                      # Sinh lệnh slt
    j       expr_loop                   # Lặp (tính từ trái sang phải)
expr_done:                              # Kết thúc expr
    lw      $ra, 0($sp)                 # Lấy lại $ra
    addi    $sp, $sp, 4                 # Trả 4 byte
    jr      $ra                         # Quay về

sum:                                    # sum: tầng 2 = factor { + hoặc - factor }
    addi    $sp, $sp, -8                # Xin 8 byte
    sw      $ra, 4($sp)                 # Cất $ra
    sw      $s0, 0($sp)                 # Cất $s0 (dùng giữ dấu +/-)

    jal     factor                      # Đọc factor đầu tiên
sum_loop:                               # Lặp khi còn + hoặc -
    jal     peek                        # Xem ký tự kế
    li      $t0, '+'                    # So với '+'
    beq     $v0, $t0, sum_op            # Là + thì xử lý
    li      $t0, '-'                    # So với '-'
    beq     $v0, $t0, sum_op            # Là - thì xử lý
    j       sum_done                    # Không phải cả hai thì xong
sum_op:                                 # Gặp + hoặc -
    move    $s0, $v0                    # $s0 = nhớ dấu (vì factor sẽ làm đổi $v0)
    lw      $t0, str_ptr                # $t0 = con trỏ
    addi    $t0, $t0, 1                 # Đọc qua dấu
    sw      $t0, str_ptr                # Lưu con trỏ
    jal     factor                      # Đọc factor bên phải
    move    $a0, $s0                    # $a0 = dấu đã nhớ
    jal     gen_op                      # Sinh add hoặc sub
    j       sum_loop                    # Lặp
sum_done:                               # Kết thúc sum
    lw      $s0, 0($sp)                 # Lấy lại $s0
    lw      $ra, 4($sp)                 # Lấy lại $ra
    addi    $sp, $sp, 8                 # Trả 8 byte
    jr      $ra                         # Quay về

factor:                                 # factor: tầng 1 = số, biến, hoặc (expr)
    addi    $sp, $sp, -4                # Xin 4 byte
    sw      $ra, 0($sp)                 # Cất $ra

    jal     peek                        # Xem ký tự kế
    li      $t0, '('                    # So với '('
    beq     $v0, $t0, fac_paren         # Là ngoặc mở thì sang fac_paren

    li      $t0, '0'                    # So với '0'
    blt     $v0, $t0, fac_check_var     # Nhỏ hơn '0' thì không phải số
    li      $t0, '9'                    # So với '9'
    ble     $v0, $t0, fac_num           # Trong khoảng '0'..'9' là số

fac_check_var:                          # Kiểm tra có phải biến không
    li      $t0, 'a'                    # So với 'a'
    blt     $v0, $t0, err_e1            # Nhỏ hơn: lỗi E1
    li      $t0, 'h'                    # So với 'h'
    bgt     $v0, $t0, err_e1            # Lớn hơn: lỗi E1
    subi    $a0, $v0, 'a'               # $a0 = số biến (ký tự - 'a')
    lw      $t0, str_ptr                # $t0 = con trỏ
    addi    $t0, $t0, 1                 # Đọc qua tên biến (đọc trước khi kiểm tra E3 nên cột E3 bị lệch 1)
    sw      $t0, str_ptr                # Lưu con trỏ
    lw      $t0, reg_d                  # $t0 = d
    bge     $t0, 8, err_e3              # Đã dùng đủ 8 thanh ghi thì lỗi E3
    jal     gen_var                     # Sinh lệnh lw
    j       fac_done                    # Xong

fac_paren:                              # Xử lý ngoặc
    lw      $t0, str_ptr                # $t0 = con trỏ
    addi    $t0, $t0, 1                 # Đọc qua '('
    sw      $t0, str_ptr                # Lưu con trỏ
    jal     expr                        # ĐỆ QUY: gọi lại expr cho phần trong ngoặc
    jal     peek                        # Xem ký tự kế
    li      $t0, ')'                    # Phải là ')'
    bne     $v0, $t0, err_e1            # Thiếu ngoặc đóng: lỗi E1
    lw      $t0, str_ptr                # $t0 = con trỏ
    addi    $t0, $t0, 1                 # Đọc qua ')'
    sw      $t0, str_ptr                # Lưu con trỏ
    j       fac_done                    # Xong

fac_num:                                # Đọc một số
    lw      $t3, str_ptr                # $t3 = con trỏ
    move    $t9, $t3                    # $t9 = nhớ vị trí chữ số ĐẦU (để báo lỗi E2)
    li      $t1, 0                      # n = 0
num_loop:                               # Lặp từng chữ số
    lb      $t2, 0($t3)                 # $t2 = 1 ký tự
    li      $t0, '0'                    # So với '0'
    blt     $t2, $t0, num_done          # Không phải chữ số: hết số
    li      $t0, '9'                    # So với '9'
    bgt     $t2, $t0, num_done          # Không phải chữ số: hết số
    subi    $t2, $t2, 48                # Ký tự thành số: '7'(55) - 48 = 7
    mul     $t1, $t1, 10                # n = n x 10
    add     $t1, $t1, $t2               # n = n + chữ số mới
    li      $t0, 32767                  # Giới hạn 32767 (số dương lớn nhất 16 bit)
    bgt     $t1, $t0, num_overflow      # Vượt thì lỗi E2 (kiểm tra sau MỖI chữ số)
    addi    $t3, $t3, 1                 # Sang ký tự kế
    j       num_loop                    # Lặp

num_overflow:                           # Số quá lớn
    sw      $t9, str_ptr                # Đặt con trỏ về chữ số đầu để báo đúng cột
    j       err_e2                      # Lỗi E2

num_done:                               # Đọc xong số
    sw      $t3, str_ptr                # Lưu con trỏ sau số (lưu trước khi kiểm E3: nguyên nhân cột 29 thay vì 28)
    lw      $t0, reg_d                  # $t0 = d
    bge     $t0, 8, err_e3              # Hết thanh ghi thì lỗi E3
    move    $a0, $t1                    # $a0 = n
    jal     gen_const                   # Sinh lệnh addi

fac_done:                               # Kết thúc factor
    lw      $ra, 0($sp)                 # Lấy lại $ra
    addi    $sp, $sp, 4                 # Trả 4 byte
    jr      $ra                         # Quay về
