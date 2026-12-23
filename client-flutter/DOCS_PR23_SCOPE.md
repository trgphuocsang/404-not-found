# Bách Hóa 404 — Ghi chú nhánh feature/tv3-client (PR #23)

- Phạm vi phụ trách: luồng khách hàng (hạng thành viên, thanh toán, liên kết ngân hàng, đánh giá ứng dụng).
- API tham chiếu: https://four04-not-found-4m1b.onrender.com/

## Quy tắc an toàn & file không chỉnh sửa
- Không lưu số thẻ đầy đủ, CVV hoặc CCCD đầy đủ vào SharedPreferences.
- Các file khóa (không sửa): auth_service.dart, api_client.dart, api_config.dart, AndroidManifest.xml.

## Checklist trước khi xuất APK release
- Chạy flutter analyze và xử lý hết lỗi biên dịch.
- Xác nhận git status không dính file APK hoặc thư mục build/.
- Cài thử lên thiết bị thật (Samsung Galaxy S10+) bằng adb install -r.

- Verified: flutter analyze passed on feature/tv3-client.

## Kiem thu man hinh chon & loc ngan hang
- Kiem tra tim kiem ngan hang theo ten/viet tat khong phan biet hoa thuong.

## Kiem thu form them the tin dung
- Xac nhan validate dinh dang so the, ngay het han va CVV truoc khi luu.

## Kiem thu phuong thuc thanh toan
- Kiem tra dong bo trang thai mac dinh va hien thi UI nhat quan.

## Bao mat tai khoan & phien dang nhap
- Chi luu thong tin can thiet, khong luu raw card/CCCD trong bo nho cuc bo.

## Cai dat & Ho so ca nhan
- Ra soat dieu huong tu Profile sang Settings, Security va Review.

## Trai nghiem danh gia ung dung
- Kiem tra bottom sheet danh gia hien thi dung va dong an toan.

## Hang thanh vien (Loyalty Tiers)
- Da xu ly canh bao string interpolation va kiem tra hien thi moc diem.

## Tong ket san sang merge PR #23
- Da hoan thien 15 commit theo quy dinh, giu nguyen 4 file cau hinh chung.
