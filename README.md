# 404-not-found

# HỆ THỐNG QUẢN LÝ CỬA HÀNG BÁCH HÓA KHU DÂN CƯ

| | |
|---|---|
| **API đang chạy** | https://four04-not-found-4m1b.onrender.com (kiểm tra: [`/health`](https://four04-not-found-4m1b.onrender.com/health), [`/danh-muc`](https://four04-not-found-4m1b.onrender.com/danh-muc), [`/san-pham`](https://four04-not-found-4m1b.onrender.com/san-pham), [`/khuyen-mai`](https://four04-not-found-4m1b.onrender.com/khuyen-mai)) |
| **Phân tích & Thiết kế** | [docs/phan-tich-thiet-ke.md](docs/phan-tich-thiet-ke.md) |
| **Cơ sở dữ liệu** | [database/README.md](database/README.md) (`13 bảng` · `FEFO`) |

## Giới thiệu

Dự án xây dựng hệ thống quản lý cửa hàng bách hóa gồm 3 thành phần:

- **Admin App:** Android (Java + XML) – Quản lý cửa hàng, sản phẩm, kho hàng và hoạt động kinh doanh.
- **Client App:** Flutter (Dart) – Ứng dụng dành cho khách hàng, hỗ trợ tìm kiếm, mua sắm và theo dõi đơn hàng.
- **Backend:** Node.js + Express – Xử lý nghiệp vụ, xác thực, phân quyền và kết nối cơ sở dữ liệu.
- **Database:** PostgreSQL.

**Điểm nhấn:** Quản lý tồn kho theo từng lô và áp dụng nguyên tắc **FEFO (First Expired, First Out)** – ưu tiên xuất bán lô hàng có hạn sử dụng gần nhất trước.

## Cấu trúc dự án

```text
404-not-found/
│
├── admin-android/       # Ứng dụng Android Admin
│
├── client-flutter/      # Ứng dụng Flutter Client
│
├── backend/             # Backend Node.js + Express
│
├── database/            # Schema và dữ liệu mẫu
│
├── docs/                # Tài liệu phân tích, thiết kế và API
│
└── README.md
```

## PHÂN TÍCH VÀ THIẾT KẾ HỆ THỐNG

### 1. Sơ đồ Use Case tổng quát

![Sơ đồ Use Case tổng quát](docs/diagrams/use_case_.svg)

### 2. Sơ đồ Thực thể liên kết (ERD) & Cơ sở dữ liệu

![Sơ đồ ERD Hệ thống quản lý cửa hàng bách hóa](docs/diagrams/erd.svg)

- **Cơ sở dữ liệu:** PostgreSQL gồm **13 bảng nghiệp vụ**, quản lý tồn kho theo từng lô (`lo_hang`), xuất bán theo nguyên tắc **FEFO** và truy vết giá vốn thực tế tại bảng `chi_tiet_don_lo`.
- **Hướng dẫn cài đặt & khởi tạo Database:** Xem tại [**`database/README.md`**](database/README.md).

### 3. Tài liệu Phân tích & Thiết kế hệ thống (Tuần 9)

- Xem chi tiết phân tích nghiệp vụ, tác nhân, Use Case, kiến trúc, API và quy tắc FEFO tại: [**`docs/phan-tich-thiet-ke.md`**](docs/phan-tich-thiet-ke.md).


## 🛠️ Công nghệ sử dụng

| Thành phần | Công nghệ |
|---|---|
| Admin App | Java, XML, Retrofit 2 |
| Client App | Flutter, Dart |
| Backend | Node.js, Express |
| Database | PostgreSQL, Supabase |
| Image Storage | Supabase Storage |
| Authentication | JWT, bcrypt |
| Deployment | Render |
| Version Control | Git, GitHub |

## 👥 Phân công thành viên

| Thành viên| Nhiệm vụ |
|---|---|
| Phước Điều| Backend lõi, FEFO, hạ tầng và GitHub
| Thành Ân  | Database, Backend phụ trợ, kiểm thử và báo cáo 
| Thúy Vy   | Phát triển Flutter Client
| Khải Đông | Android Admin – Khung ứng dụng và quản lý kho 
| Phước Sang| Android Admin – Bán hàng và vận hành 

## 🌿 Quy trình Git

- Không commit trực tiếp lên `main`.
- Mỗi thành viên làm việc trên branch riêng.
- Tạo Pull Request trước khi merge vào `main`.
- Pull code mới nhất trước khi bắt đầu công việc.
- Sử dụng tài khoản GitHub cá nhân khi commit.

**Quy ước branch:**

```bash
feature/tvX-ten-chuc-nang
```

**Một số lệnh Git cơ bản:**

```bash
# Cập nhật code mới nhất
git checkout main
git pull origin main

# Tạo branch cá nhân
git checkout -b feature/tv1-auth

# Commit thay đổi
git add .
git commit -m "feat: implement authentication"

# Push branch lên GitHub
git push -u origin feature/tv1-auth
```

## Hướng dẫn chạy Backend

- **API Online (Render):** `https://four04-not-found-4m1b.onrender.com` (kiểm tra trạng thái: `GET /health`).
- **Chạy trên máy cá nhân (Local):**
  1. Khởi tạo CSDL PostgreSQL từ `database/schema.sql` và `database/seed.sql` (xem chi tiết tại `database/README.md`).
  2. Tạo file `backend/.env` dựa theo `backend/.env.example` và điền `DATABASE_URL`, `JWT_SECRET`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`.
  3. Cài thư viện và khởi động server:
     ```bash
     cd backend
     npm install
     npm start
     ```

##  Tài khoản thử mỗi vai trò

Mật khẩu mặc định của toàn bộ tài khoản mẫu trong `database/seed.sql`: `MatKhau@123`

| Vai trò | Số điện thoại đăng nhập | Mật khẩu |
| Chủ cửa hàng (`CHU_CUA_HANG`) | `0901000001` | `MatKhau@123` |
| Nhân viên bán hàng (`NHAN_VIEN_BAN_HANG`) | `0901000002` | `MatKhau@123` |
| Nhân viên giao hàng (`NHAN_VIEN_GIAO_HANG`) | `0901000006` | `MatKhau@123` |
| Khách hàng (`KHACH_HANG`) | `0912000009` | `MatKhau@123` |

##  Lưu ý
- Mỗi thành viên tối thiểu 15 commit có ý nghĩa trong quá trình thực hiện.
- Không tự ý chỉnh sửa phần code do thành viên khác phụ trách.
- Thông báo cho nhóm khi có thay đổi liên quan đến API.
- Mọi nghiệp vụ quan trọng phải được xử lý tại Backend.
