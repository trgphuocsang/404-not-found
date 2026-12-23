# Bách Hóa 404 — Ghi chú nhánh feature/tv3-client (PR #23)

- Phạm vi phụ trách: luồng khách hàng (hạng thành viên, thanh toán, liên kết ngân hàng, đánh giá ứng dụng).
- API tham chiếu: https://four04-not-found-4m1b.onrender.com/

## Quy tắc an toàn & file không chỉnh sửa
- Không lưu số thẻ đầy đủ, CVV hoặc CCCD đầy đủ vào SharedPreferences.
- Các file khóa (không sửa): auth_service.dart, api_client.dart, api_config.dart, AndroidManifest.xml.
