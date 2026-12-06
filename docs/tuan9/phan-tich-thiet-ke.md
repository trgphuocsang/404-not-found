# PHÂN TÍCH VÀ THIẾT KẾ HỆ THỐNG – MỐC TUẦN 9

**Học phần:** INT4211 – Lập trình trên các thiết bị di động (HK261)  
**Đề tài 04:** Hệ thống quản lý cửa hàng bách hóa khu dân cư  
**Nhóm:** `404-not-found`  
**Repository:** https://github.com/trgphuocsang/404-not-found

> Tài liệu mô tả phân tích nghiệp vụ, tác nhân, Use Case, kiến trúc hệ thống, thiết kế cơ sở dữ liệu (13 bảng), thiết kế API, quy tắc xuất kho **FEFO** & tính lãi gộp, cùng kế hoạch phối hợp của nhóm `404-not-found` theo hiện trạng repository.

---

## Mục lục

1. [Tổng quan hệ thống](#1-tổng-quan-hệ-thống)
2. [Bối cảnh, vấn đề và mục tiêu](#2-bối-cảnh-vấn-đề-và-mục-tiêu)
3. [Phạm vi và yêu cầu chức năng](#3-phạm-vi-và-yêu-cầu-chức-năng)
4. [Tác nhân và phân quyền](#4-tác-nhân-và-phân-quyền)
5. [Quy trình nghiệp vụ chính](#5-quy-trình-nghiệp-vụ-chính)
6. [Sơ đồ Use Case & Đặc tả Use Case trọng yếu](#6-sơ-đồ-use-case--đặc-tả-use-case-trọng-yếu)
7. [Kiến trúc hệ thống](#7-kiến-trúc-hệ-thống)
8. [Thiết kế cơ sở dữ liệu & Sơ đồ ERD](#8-thiết-kế-cơ-sở-dữ-liệu--sơ-đồ-erd)
9. [Thiết kế API và hiện trạng triển khai](#9-thiết-kế-api-và-hiện-trạng-triển-khai)
10. [Quy tắc nghiệp vụ FEFO và tính lãi gộp](#10-quy-tắc-nghiệp-vụ-fefo-và-tính-lãi-gộp)
11. [Yêu cầu phi chức năng và bảo mật](#11-yêu-cầu-phi-chức-năng-và-bảo-mật)
12. [Phân công thành viên và kế hoạch thực hiện](#12-phân-công-thành-viên-và-kế-hoạch-thực-hiện)
13. [Định hướng kiểm thử và nghiệm thu](#13-định-hướng-kiểm-thử-và-nghiệm-thu)

---

## 1. Tổng quan hệ thống

**Hệ thống quản lý cửa hàng bách hóa khu dân cư** hỗ trợ cửa hàng quản lý danh mục, sản phẩm, nhà cung cấp, nhập kho theo lô, bán hàng tại quầy (POS), xử lý đơn giao hàng, kiểm kê, hủy hàng hết hạn, khuyến mãi, thông báo và báo cáo kinh doanh.

Hệ thống gồm 4 thành phần chính:
- **Admin App (`admin-android/`):** Ứng dụng Android (Java + XML) dành cho Chủ cửa hàng, Nhân viên bán hàng và Nhân viên giao hàng.
- **Client App (`client-flutter/`):** Ứng dụng di động (Flutter + Dart) dành cho Khách hàng khu dân cư.
- **Backend (`backend/`):** Dịch vụ REST API (Node.js + Express) xử lý toàn bộ nghiệp vụ, xác thực JWT, phân quyền và transaction.
- **Database (`database/`):** Cơ sở dữ liệu PostgreSQL (hỗ trợ PostgreSQL Local & Supabase).

**Điểm nhấn nghiệp vụ bắt buộc:** Quản lý tồn kho theo từng **Lô hàng (`lo_hang`)** và áp dụng nguyên tắc **FEFO (First Expired, First Out)** — khi bán hàng ưu tiên xuất lô có hạn sử dụng gần nhất trước, đồng thời lưu giá nhập thực tế của từng lô đã xuất tại bảng `chi_tiet_don_lo` để tính lãi gộp chính xác.

> **Nguyên tắc kiến trúc:** Ứng dụng di động chỉ gửi yêu cầu và hiển thị kết quả. Mọi quyết định về giá bán, khuyến mãi, phân quyền, trừ tồn kho và tính tiền đều được xử lý tập trung tại Backend.

---

## 2. Bối cảnh, vấn đề và mục tiêu

### 2.1. Bối cảnh và vấn đề thực tế
Cửa hàng bách hóa khu dân cư kinh doanh nhiều nhóm mặt hàng thiết yếu (sữa, đồ uống, thực phẩm khô, đồ đông lạnh, hóa mỹ phẩm...) với nhiều nguồn nhập và hạn sử dụng khác nhau. Cùng một sản phẩm có thể tồn tại nhiều lô hàng với ngày nhập, hạn sử dụng và giá nhập không giống nhau. Nếu chỉ theo dõi tổng tồn kho cộng dồn:
- Khó xác định lô hàng nào cần ưu tiên bán trước hoặc sắp hết hạn để xả hàng kịp thời.
- Không truy xuất được giá vốn thực tế của từng đơn hàng khi giá nhập biến động giữa các đợt nhập.
- Dễ thất thoát khi kiểm kê, hủy hàng hết hạn và tổng hợp doanh thu – lãi gộp thủ công.

### 2.2. Mục tiêu hệ thống
- Quản lý tập trung tài khoản, danh mục, sản phẩm, nhà cung cấp, lô hàng, đơn hàng và dữ liệu liên quan.
- Theo dõi chính xác `so_luong_nhap`, `so_luong_con`, `gia_nhap`, `ngay_nhap` và `han_su_dung` theo từng lô.
- Tự động cảnh báo sản phẩm dưới mức `ton_toi_thieu` và lô hàng sắp hết hạn (dưới 7 ngày).
- Thực thi xuất kho **FEFO** trong PostgreSQL Transaction có khóa dòng, ngăn chặn xuất hàng hết hạn và chống tồn kho âm.
- Cung cấp số liệu doanh thu thuần, giá vốn thực tế, lãi gộp theo danh mục, hàng tồn lâu và hàng hủy.

---

## 3. Phạm vi và yêu cầu chức năng

### 3.1. Phạm vi ứng dụng Admin (Android – Java + XML)
| Nhóm chức năng | Mô tả nghiệp vụ |
|---|---|
| Tài khoản & phân quyền | Đăng nhập, lưu JWT token, tự đăng xuất khi hết hạn token; hiển thị menu theo vai trò. |
| Danh mục & sản phẩm | Quản lý danh mục, sản phẩm, mã vạch (`ma_vach`), đơn vị tính, giá bán niêm yết, `ton_toi_thieu` và ảnh. |
| Nhà cung cấp | Thêm, xem, cập nhật thông tin và trạng thái hợp tác của nhà cung cấp. |
| Nhập kho theo lô | Chọn sản phẩm & nhà cung cấp, nhập số lượng, giá nhập, ngày sản xuất, hạn sử dụng; theo dõi `so_luong_con` từng lô. |
| Cảnh báo & hủy hàng | Xem danh sách sản phẩm dưới mức tồn tối thiểu, lô cận hạn (< 7 ngày) và lập phiếu hủy lô hết hạn/hư hỏng. |
| Kiểm kê kho | Nhập số lượng thực tế theo lô, đối chiếu với tồn hệ thống và ghi nhận chênh lệch. |
| Bán hàng tại quầy (POS) | Tra cứu hoặc quét mã vạch sản phẩm, lập hóa đơn; Backend tự động trừ tồn kho theo FEFO. |
| Quản lý đơn giao | Xem đơn đặt từ Client, xác nhận đơn, gán nhân viên giao hàng và cập nhật trạng thái giao. |
| Khuyến mãi | Tạo, sửa, quản lý chương trình giảm giá theo lô cận hạn (`LO_CAN_HAN`), sản phẩm (`SAN_PHAM`) hoặc đơn hàng (`DON_HANG`). |
| Báo cáo – thống kê | Xem báo cáo doanh thu, lãi gộp theo danh mục, hàng tồn lâu và thống kê hàng hủy. |

### 3.2. Phạm vi ứng dụng Client (Flutter – Dart)
- Đăng ký tài khoản khách hàng, đăng nhập và lưu token bằng `shared_preferences`.
- Duyệt sản phẩm theo danh mục, tìm kiếm theo tên và xem chi tiết sản phẩm.
- Hiển thị tình trạng hàng hóa theo nhãn (*Còn hàng*, *Sắp hết*, *Hết hàng*).
- Quản lý giỏ hàng, chọn khung giờ giao hàng và đặt đơn.
- Xem các chương trình khuyến mãi hàng cận hạn do Backend cung cấp.
- Theo dõi trạng thái đơn hàng và xem lịch sử mua hàng.
- Lưu danh sách sản phẩm **mua thường xuyên** để đặt lại nhanh và nhận thông báo trong ứng dụng.

### 3.3. Giới hạn phạm vi
- Thông báo khuyến mãi và trạng thái đơn hàng được lưu tại bảng `thong_bao` để Client tải về hiển thị trong ứng dụng; phạm vi hiện tại không yêu cầu dịch vụ Push Notification khi ứng dụng đã đóng.
- Hình ảnh sản phẩm, danh mục và ảnh đại diện lưu trên Supabase Storage; CSDL chỉ lưu URL dạng `TEXT`, không lưu nhị phân/base64.

---

## 4. Tác nhân và phân quyền

Cột `vai_tro` trong bảng `nguoi_dung` và middleware `phanQuyen(...vaiTroChoPhep)` tại Backend thống nhất 4 vai trò:

| Mã vai trò (`vai_tro`) | Tác nhân | Ứng dụng sử dụng | Trách nhiệm và quyền chính |
|---|---|---|---|
| `CHU_CUA_HANG` | Chủ cửa hàng | Android Admin | Toàn quyền quản trị hệ thống: tài khoản, danh mục, sản phẩm, nhà cung cấp, nhập kho, kiểm kê, hủy hàng, khuyến mãi, xử lý đơn giao và xem báo cáo doanh thu – lãi gộp. |
| `NHAN_VIEN_BAN_HANG` | Nhân viên bán hàng | Android Admin | Bán hàng tại quầy (POS), quét mã vạch, lập hóa đơn, kiểm kê kho và hỗ trợ xác nhận đơn giao. |
| `NHAN_VIEN_GIAO_HANG` | Nhân viên giao hàng | Android Admin | Xem các đơn giao hàng được phân công và cập nhật trạng thái giao hàng. |
| `KHACH_HANG` | Khách hàng | Flutter Client | Đăng ký/đăng nhập, duyệt & tìm kiếm sản phẩm, đặt đơn giao hàng, xem lịch sử đơn, quản lý danh sách mua thường xuyên và đọc thông báo. |

> Việc ẩn/hiện giao diện trên app chỉ phục vụ trải nghiệm người dùng; kiểm tra JWT (`xacThuc`) và phân quyền (`phanQuyen`) luôn được thực thi tại Backend.

---

## 5. Quy trình nghiệp vụ chính

### 5.1. Nhập hàng theo lô
1. Chủ cửa hàng hoặc nhân viên được phân quyền chọn sản phẩm và nhà cung cấp.
2. Nhập số lượng nhập (`so_luong_nhap > 0`), giá nhập (`gia_nhap >= 0`), ngày sản xuất (nếu có) và hạn sử dụng (`han_su_dung`).
3. Backend kiểm tra hợp lệ và tạo bản ghi mới trong `lo_hang` với `so_luong_con = so_luong_nhap`, `trang_thai = 'CON_HANG'`.

### 5.2. Bán hàng tại quầy (POS)
1. Nhân viên bán hàng tra cứu hoặc quét mã vạch sản phẩm (`ma_vach`) và nhập số lượng cần bán.
2. Ứng dụng gửi danh sách sản phẩm và số lượng lên Backend (không tự gửi đơn giá hay mức giảm giá cuối cùng).
3. Backend lấy giá bán và khuyến mãi hợp lệ từ CSDL, mở PostgreSQL Transaction, khóa các lô còn hạn theo thứ tự FEFO và trừ tồn kho.
4. Backend ghi nhận `don_hang`, `chi_tiet_don` và các bản ghi truy vết `chi_tiet_don_lo` kèm giá nhập tại thời điểm bán, sau đó trả hóa đơn về ứng dụng.

### 5.3. Khách hàng đặt đơn giao
1. Khách hàng chọn sản phẩm, số lượng, thông tin người nhận, địa chỉ và khung giờ giao trên ứng dụng Flutter.
2. Backend kiểm tra sản phẩm, áp dụng khuyến mãi hợp lệ và kiểm tra tồn khả dụng theo lô.
3. Nếu đủ tồn, Backend tạo đơn (`loai_don = 'GIAO_HANG'`, trạng thái ban đầu `CHO_XAC_NHAN`) và phân bổ xuất lô FEFO trong cùng Transaction.
4. Nhân viên cửa hàng xác nhận đơn (`DA_XAC_NHAN`), phân công nhân viên giao (`DANG_GIAO`) và cập nhật khi hoàn thành (`HOAN_THANH`).

### 5.4. Kiểm kê và hủy hàng hết hạn
- **Kiểm kê (`kiem_ke`):** Nhân viên chọn lô hàng, nhập `so_luong_thuc_te`; hệ thống ghi nhận `so_luong_he_thong`, tính `chenh_lech = so_luong_thuc_te - so_luong_he_thong`, lý do và người thực hiện.
- **Hủy hàng (`huy_hang`):** Đối với lô quá hạn hoặc hư hỏng, lập phiếu hủy ghi nhận `so_luong_huy`, `don_gia_von`, `tong_gia_tri_huy`, nguyên nhân (`HET_HAN`, `HU_HONG`, `KHAC`) và cập nhật lô về `so_luong_con = 0`, `trang_thai = 'DA_HUY'`.

### 5.5. Cảnh báo tồn thấp và hàng cận hạn
- **Tồn tối thiểu:** Tổng hợp tổng `so_luong_con` của các lô `CON_HANG` chưa hết hạn theo từng `san_pham`; cảnh báo nếu nhỏ hơn `san_pham.ton_toi_thieu`.
- **Hàng cận hạn:** Liệt kê các lô `CON_HANG` có `so_luong_con > 0` và `han_su_dung` nằm trong khoảng từ `CURRENT_DATE` đến `CURRENT_DATE + 7`.

---

## 6. Sơ đồ Use Case & Đặc tả Use Case trọng yếu

> [!NOTE]
> Sơ đồ dưới đây mô tả chi tiết sự phân quyền tương tác giữa **4 tác nhân** và các nhóm **Use Case nghiệp vụ** trên hệ thống (bên cạnh sơ đồ tổng quát dạng ảnh vector [`use_case_.svg`](../diagrams/use_case_.svg)).

```mermaid
flowchart LR
    subgraph TacNhan["Tác nhân hệ thống"]
        KH["Khách hàng\n(KHACH_HANG)"]
        NVB["Nhân viên bán hàng\n(NHAN_VIEN_BAN_HANG)"]
        NVG["Nhân viên giao hàng\n(NHAN_VIEN_GIAO_HANG)"]
        CHU["Chủ cửa hàng\n(CHU_CUA_HANG)"]
    end

    subgraph HeThong["Hệ thống Quản lý Cửa hàng Bách hóa (404-not-found)"]
        UC01["UC01: Đăng ký tài khoản khách hàng"]
        UC02["UC02: Đăng nhập & cấp JWT theo vai trò"]
        UC03["UC03: Quản lý danh mục, sản phẩm, mã vạch & NCC"]
        UC04["UC04: Nhập hàng theo lô (giá nhập, HSD)"]
        UC05["UC05: Bán hàng tại quầy & quét mã vạch (FEFO)"]
        UC06["UC06: Duyệt sản phẩm, đặt đơn giao & chọn khung giờ"]
        UC07["UC07: Xác nhận, phân công & cập nhật trạng thái giao"]
        UC08["UC08: Kiểm kê kho, cảnh báo tồn thấp/cận hạn & hủy lô"]
        UC09["UC09: Quản lý khuyến mãi lô cận hạn / sản phẩm / đơn"]
        UC10["UC10: Xem báo cáo doanh thu & lãi gộp thực tế"]
        UC11["UC11: Lưu mua thường xuyên & nhận thông báo"]
    end

    KH --> UC01
    KH --> UC02
    KH --> UC06
    KH --> UC11

    NVB --> UC02
    NVB --> UC05
    NVB --> UC07
    NVB --> UC08

    NVG --> UC02
    NVG --> UC07

    CHU --> UC02
    CHU --> UC03
    CHU --> UC04
    CHU --> UC05
    CHU --> UC07
    CHU --> UC08
    CHU --> UC09
    CHU --> UC10
```

<details>
<summary><b>Xem thêm: Sơ đồ Use Case tổng quát dạng ảnh vector (draw.io / SVG)</b></summary>

![Sơ đồ Use Case tổng quát](../diagrams/use_case_.svg)

</details>

| Mã UC | Tên Use Case | Tác nhân | Tiền điều kiện & Luồng chính | Ngoại lệ & Tình trạng |
|---|---|---|---|---|
| **UC01** | Đăng ký tài khoản khách hàng | Khách hàng | Nhập họ tên, SĐT, mật khẩu, email (tùy chọn); Backend kiểm tra hợp lệ, băm `bcrypt` và tạo tài khoản `KHACH_HANG`. | Trùng SĐT/email (409), thiếu dữ liệu (400). **Đã có API `POST /auth/dang-ky`.** |
| **UC02** | Đăng nhập & cấp JWT | 4 tác nhân | Nhập SĐT và mật khẩu; Backend kiểm tra `bcrypt`, kiểm tra `trang_thai = 'HOAT_DONG'` và cấp JWT kèm `vai_tro`. | Sai thông tin (401), tài khoản bị khóa (403). **Đã có API `POST /auth/dang-nhap`.** |
| **UC03** | Quản lý danh mục, sản phẩm & NCC | Chủ cửa hàng | Tạo, xem, cập nhật danh mục, sản phẩm (`ma_vach` duy nhất) và thông tin nhà cung cấp. | Trùng mã/barcode (409), giá/tồn tối thiểu âm (400). **Đã có CSDL; API đang triển khai.** |
| **UC04** | Nhập hàng theo lô | Chủ cửa hàng | Chọn sản phẩm & NCC; nhập `so_luong_nhap`, `gia_nhap`, ngày sản xuất, `han_su_dung`; Backend tạo lô mới. | Số lượng $\le 0$, giá $< 0$ hoặc ngày SX $>$ HSD. **Đã có CSDL; API đang triển khai.** |
| **UC05** | Bán hàng tại quầy (FEFO) | Chủ cửa hàng, NV bán hàng | Quét mã vạch/chọn sản phẩm; Backend khóa các lô theo `han_su_dung ASC`, trừ tồn và ghi `chi_tiet_don_lo`. | Không đủ tồn: `ROLLBACK` toàn bộ giao dịch. **Đã có CSDL & chỉ mục FEFO; API đang triển khai.** |
| **UC06** | Duyệt sản phẩm & đặt đơn giao | Khách hàng | Duyệt/tìm sản phẩm, chọn địa chỉ, khung giờ giao; Backend kiểm tra tồn FEFO, tính tiền và tạo đơn. | Hết hàng hoặc khuyến mãi hết hạn/hết lượt. **Đã có CSDL; API đang triển khai.** |
| **UC07** | Xử lý & cập nhật trạng thái đơn giao | Chủ cửa hàng, NV bán hàng, NV giao hàng | Xác nhận đơn (`DA_XAC_NHAN`), phân công NV giao (`DANG_GIAO`) và cập nhật hoàn thành (`HOAN_THANH`). | Sai luồng chuyển trạng thái hoặc không phải đơn được gán. **Đã có CSDL; API đang triển khai.** |
| **UC08** | Kiểm kê, cảnh báo & hủy lô hết hạn | Chủ cửa hàng, NV bán hàng | Xem cảnh báo tồn thấp/cận hạn (< 7 ngày), lập phiếu kiểm kê (`kiem_ke`) hoặc tiêu hủy lô (`huy_hang`). | Số lượng thực tế âm hoặc hủy vượt tồn còn. **Đã có CSDL; API đang triển khai.** |
| **UC09** | Quản lý khuyến mãi | Chủ cửa hàng | Tạo, sửa chương trình giảm giá áp dụng cho `LO_CAN_HAN`, `SAN_PHAM` hoặc `DON_HANG`. | Sai khoảng ngày, tỷ lệ % $> 100$ hoặc chọn nhầm lô khác sản phẩm. **Đã có CSDL; API đang triển khai.** |
| **UC10** | Xem báo cáo doanh thu & lãi gộp | Chủ cửa hàng | Chọn khoảng thời gian; Backend tổng hợp doanh thu thuần trừ tổng `thanh_tien_gia_von` từ `chi_tiet_don_lo`. | Khoảng ngày không hợp lệ (400). **Đã có truy vấn chuẩn; API đang triển khai.** |
| **UC11** | Mua thường xuyên & thông báo | Khách hàng | Lưu sản phẩm mua quen, bật nhận thông báo khi có khuyến mãi cận hạn và xem thông báo đơn hàng. | Chỉ đọc dữ liệu thuộc tài khoản đang đăng nhập. **Đã có CSDL; API đang triển khai.** |

---

## 7. Kiến trúc hệ thống

Hệ thống tổ chức theo mô hình **Client – Server**. Hai ứng dụng di động giao tiếp với máy chủ qua **REST API (HTTPS/JSON)**; không ứng dụng nào kết nối trực tiếp tới PostgreSQL.

| Thành phần | Công nghệ / Thư viện | Trách nhiệm & Hiện trạng trên Repository |
|---|---|---|
| **Admin App** (`admin-android/`) | Android Studio, Java, XML, Retrofit 2 + Gson | Đã dựng khung ứng dụng, kết nối API (`ApiClient`, `ApiService`, `AuthInterceptor`, `SessionManager`), kiểm tra kết nối và màn hình đăng nhập (`LoginActivity`, `MainActivity`). |
| **Client App** (`client-flutter/`) | Flutter, Dart | Giao diện khách hàng (đang chuẩn bị triển khai trong `client-flutter/`). |
| **Backend** (`backend/`) | Node.js, Express 4, `pg`, `bcrypt`, `jsonwebtoken` | Đã dựng khung server, `errorHandler`, middleware `xacThuc` & `phanQuyen`, route `/health` và `/auth` (`dang-ky`, `dang-nhap`, `toi`, `kiem-tra-admin`). |
| **Database** (`database/`) | PostgreSQL 15+ (Local & Supabase) | Đã hoàn thiện `schema.sql` (13 bảng, 26 chỉ mục), `seed.sql` (1,719 bản ghi) và kiểm thử thực tế trên PostgreSQL 18. |
| **Image Storage** | Supabase Storage | Lưu trữ ảnh sản phẩm, danh mục, ảnh đại diện; CSDL lưu URL. |
| **Deployment** | Render | Triển khai Backend Web Service để Admin và Client kết nối qua Internet. |

```mermaid
flowchart LR
    subgraph ClientSide["Ứng dụng Di động (Không kết nối trực tiếp DB)"]
        Admin["Android Admin\n(Java, XML, Retrofit 2)"]
        Client["Flutter Client\n(Dart, shared_preferences)"]
    end

    subgraph ServerSide["Backend API Server (Render)"]
        API["Node.js + Express\n(JWT, bcrypt, FEFO Transaction)"]
    end

    subgraph DataSide["Lưu trữ & Dữ liệu (Supabase)"]
        DB[("PostgreSQL\n13 bảng nghiệp vụ")]
        Storage[("Supabase Storage\nLưu ảnh sản phẩm / avatar")]
    end

    Admin -->|"HTTPS REST API + Bearer JWT"| API
    Client -->|"HTTPS REST API + Bearer JWT"| API
    API -->|"pg Pool (SQL tham số hóa $1, $2)"| DB
    API -->|"Upload ảnh & lấy URL"| Storage
```

---

## 8. Thiết kế cơ sở dữ liệu & Sơ đồ ERD

Tài liệu chi tiết và hướng dẫn tự khởi tạo Database Local (`bach_hoa_404`) xem tại: [**`database/README.md`**](../../database/README.md).

> [!NOTE]
> **Tính toàn vẹn dữ liệu:** Tất cả **13 bảng** liên kết chặt chẽ qua khóa chính (`PK`), khóa ngoại (`FK`), khóa duy nhất (`UK`) và ràng buộc `CHECK`, bảo đảm xuất kho **FEFO** trong Transaction không bao giờ làm tồn kho âm và giữ nguyên giá vốn lịch sử tại thời điểm bán.

```mermaid
erDiagram
    nguoi_dung {
        int id PK
        varchar ma_nguoi_dung UK
        varchar ho_ten
        varchar so_dien_thoai UK
        varchar email UK
        varchar vai_tro
        varchar trang_thai
    }
    danh_muc {
        int id PK
        varchar ma_danh_muc UK
        varchar ten_danh_muc UK
        varchar trang_thai
    }
    nha_cung_cap {
        int id PK
        varchar ma_ncc UK
        varchar ten_ncc
        varchar so_dien_thoai UK
        varchar trang_thai
    }
    san_pham {
        int id PK
        varchar ma_san_pham UK
        varchar ma_vach UK
        int danh_muc_id FK
        varchar ten_san_pham
        numeric gia_ban
        int ton_toi_thieu
    }
    lo_hang {
        int id PK
        varchar ma_lo UK
        int san_pham_id FK
        int nha_cung_cap_id FK
        int nguoi_nhap_id FK
        int so_luong_nhap
        int so_luong_con
        numeric gia_nhap
        date han_su_dung
        varchar trang_thai
    }
    khuyen_mai {
        int id PK
        varchar ma_khuyen_mai UK
        varchar loai_khuyen_mai
        varchar pham_vi_ap_dung
        int san_pham_id FK
        int lo_hang_id FK
        numeric gia_tri_giam
        timestamptz ngay_bat_dau
        timestamptz ngay_ket_thuc
    }
    don_hang {
        int id PK
        varchar ma_don_hang UK
        int khach_hang_id FK
        int nhan_vien_ban_id FK
        int nhan_vien_giao_id FK
        int khuyen_mai_id FK
        varchar loai_don
        varchar trang_thai
        numeric tong_tien_hang
        numeric tien_giam_gia
        numeric tong_thanh_toan
    }
    chi_tiet_don {
        int id PK
        int don_hang_id FK
        int san_pham_id FK
        int khuyen_mai_id FK
        int so_luong
        numeric don_gia_ban
        numeric tien_giam
        numeric thanh_tien
    }
    chi_tiet_don_lo {
        int id PK
        int chi_tiet_don_id FK
        int lo_hang_id FK
        int so_luong_xuat
        numeric gia_nhap_tai_thoi_diem_ban
        numeric thanh_tien_gia_von
    }
    kiem_ke {
        int id PK
        varchar ma_kiem_ke UK
        int lo_hang_id FK
        int nguoi_kiem_ke_id FK
        int so_luong_he_thong
        int so_luong_thuc_te
        int chenh_lech
    }
    huy_hang {
        int id PK
        varchar ma_phieu_huy UK
        int lo_hang_id FK
        int nguoi_huy_id FK
        int so_luong_huy
        numeric tong_gia_tri_huy
        varchar nguyen_nhan
    }
    mua_thuong_xuyen {
        int id PK
        int khach_hang_id FK
        int san_pham_id FK
        int so_luong_mac_dinh
        boolean nhan_thong_bao_km
    }
    thong_bao {
        int id PK
        int nguoi_nhan_id FK
        varchar loai_thong_bao
        int don_hang_id FK
        int khuyen_mai_id FK
        int lo_hang_id FK
        boolean da_doc
    }

    danh_muc ||--o{ san_pham : "phan_loai"
    san_pham ||--o{ lo_hang : "nhap_lo"
    nha_cung_cap ||--o{ lo_hang : "cung_ung"
    nguoi_dung ||--o{ lo_hang : "nhap_kho"
    san_pham ||--o{ khuyen_mai : "km_san_pham"
    lo_hang ||--o{ khuyen_mai : "km_lo_can_han"
    nguoi_dung ||--o{ don_hang : "mua_ban_giao"
    khuyen_mai ||--o{ don_hang : "ap_dung_don"
    don_hang ||--|{ chi_tiet_don : "gom_dong_don"
    san_pham ||--o{ chi_tiet_don : "dat_mua"
    chi_tiet_don ||--|{ chi_tiet_don_lo : "tach_lo_FEFO"
    lo_hang ||--o{ chi_tiet_don_lo : "xuat_tu_lo"
    lo_hang ||--o{ kiem_ke : "kiem_ke_lo"
    nguoi_dung ||--o{ kiem_ke : "thuc_hien"
    lo_hang ||--o{ huy_hang : "tieu_huy_lo"
    nguoi_dung ||--o{ huy_hang : "lap_phieu_huy"
    nguoi_dung ||--o{ mua_thuong_xuyen : "mua_quen"
    san_pham ||--o{ mua_thuong_xuyen : "duoc_luu"
    nguoi_dung ||--o{ thong_bao : "nhan_tb"
    don_hang ||--o{ thong_bao : "tb_don_hang"
    lo_hang ||--o{ thong_bao : "tb_can_han"
```

<details>
<summary><b>Xem thêm: Sơ đồ ERD đầy đủ dạng ảnh vector (erd.svg)</b></summary>

![Sơ đồ Thực thể liên kết (ERD)](../diagrams/erd.svg)

</details>

### 8.1. Tổng hợp 13 bảng nghiệp vụ (theo [`database/schema.sql`](../../database/schema.sql))
| STT | Bảng | Vai trò chính | Số bản ghi mẫu (`seed.sql`) |
|---:|---|---|---:|
| 1 | `nguoi_dung` | Tài khoản, mật khẩu băm `bcrypt`, SĐT (`CHECK` 10–11 số), vai trò và trạng thái. | 35 |
| 2 | `danh_muc` | Phân loại 10 ngành hàng bách hóa. | 10 |
| 3 | `nha_cung_cap` | Thông tin đối tác cung ứng hàng hóa. | 12 |
| 4 | `san_pham` | Mã sản phẩm, mã vạch (`UNIQUE`), danh mục, đơn vị tính, `gia_ban`, `ton_toi_thieu`. | 160 |
| 5 | `lo_hang` | Tồn kho theo từng lô: `so_luong_nhap`, `so_luong_con`, `gia_nhap`, `ngay_nhap`, `han_su_dung`, `trang_thai`. | 340 |
| 6 | `khuyen_mai` | Giảm giá theo `LO_CAN_HAN` (khớp khóa ngoại phức hợp `(lo_hang_id, san_pham_id)`), `SAN_PHAM` hoặc `DON_HANG`. | 20 |
| 7 | `don_hang` | Đơn `TAI_QUAY` và `GIAO_HANG`, thông tin giao nhận, trạng thái thanh toán và công thức tổng tiền. | 120 |
| 8 | `chi_tiet_don` | Từng dòng sản phẩm trong đơn (`so_luong`, `don_gia_ban`, `tien_giam`, `thanh_tien`). | 420 |
| 9 | `chi_tiet_don_lo` | Truy vết từng lô đã xuất theo FEFO kèm `gia_nhap_tai_thoi_diem_ban` và `thanh_tien_gia_von`. | 447 |
| 10 | `kiem_ke` | Biên bản kiểm kê theo lô (`so_luong_he_thong`, `so_luong_thuc_te`, `chenh_lech`). | 25 |
| 11 | `huy_hang` | Phiếu tiêu hủy lô hết hạn/hư hỏng (`so_luong_huy`, `don_gia_von`, `tong_gia_tri_huy`). | 20 |
| 12 | `mua_thuong_xuyen` | Danh sách sản phẩm mua quen của khách hàng và đăng ký nhận tin khuyến mãi. | 60 |
| 13 | `thong_bao` | Thông báo `KHUYEN_MAI`, `DON_HANG`, `CANH_BAO_KHO`, `HE_THONG`. | 50 |

### 8.2. Ràng buộc toàn vẹn & Chỉ mục nổi bật
- Toàn bộ trường tiền tệ dùng `NUMERIC(12, 2)`; thời gian dùng `TIMESTAMPTZ` và `DATE`; tên bảng/cột chuẩn `snake_case` tiếng Việt không dấu.
- Bảng `lo_hang` có ràng buộc `chk_lo_hang_so_luong_con` (`0 <= so_luong_con <= so_luong_nhap`) và `chk_lo_hang_logic_ton_kho` đảm bảo đồng bộ trạng thái `HET_HANG` / `DA_HUY` khi `so_luong_con = 0`.
- Bảng `khuyen_mai` có khóa ngoại phức hợp `fk_khuyen_mai_lo_khop_san_pham` và `chk_khuyen_mai_logic_pham_vi` chống gán nhầm lô của sản phẩm khác.
- Chỉ mục chuyên biệt `idx_lo_hang_fefo ON lo_hang(san_pham_id, han_su_dung ASC, ngay_nhap ASC, id ASC) WHERE trang_thai = 'CON_HANG' AND so_luong_con > 0` tối ưu hóa truy vấn khóa dòng khi bán hàng.

---

## 9. Thiết kế API và hiện trạng triển khai

Các endpoint sử dụng RESTful JSON, header `Authorization: Bearer <token>` cho API cần đăng nhập và truy vấn tham số hóa (`$1, $2...`) chống SQL Injection.

| Nhóm chức năng | Endpoint thiết kế | Hiện trạng trên Repository |
|---|---|---|
| Health Check | `GET /health` | **Đã hoàn thành** (`backend/src/routes/health.js`) |
| Xác thực & Phân quyền | `POST /auth/dang-ky`, `POST /auth/dang-nhap`, `GET /auth/toi`, `GET /auth/kiem-tra-admin` | **Đã hoàn thành** (`backend/src/routes/auth.js`) |
| Danh mục & Sản phẩm | `GET/POST/PATCH/DELETE /danh-muc`, `GET /san-pham`, `GET /san-pham/ma-vach/:ma`, CRUD `/san-pham` | Thiết kế / Đang triển khai |
| Nhà cung cấp | `GET/POST/PATCH /nha-cung-cap` | Thiết kế / Đang triển khai |
| Nhập kho & Cảnh báo | `POST /lo-hang`, `GET /lo-hang`, `GET /canh-bao/ton-thap`, `GET /canh-bao/can-han?ngay=7` | Thiết kế / Đang triển khai |
| Bán tại quầy & Đơn giao | `POST /ban-tai-quay`, `POST /don-hang`, `GET /don-hang/:id`, `PATCH /don-hang/:id/trang-thai` | Thiết kế / Đang triển khai |
| Kiểm kê & Hủy hàng | `POST /kiem-ke`, `GET /kiem-ke`, `POST /huy-hang`, `GET /huy-hang` | Thiết kế / Đang triển khai |
| Khuyến mãi | `GET/POST/PATCH /khuyen-mai` | Thiết kế / Đang triển khai |
| Mua thường xuyên & Thông báo | `GET/POST /mua-thuong-xuyen`, `GET /thong-bao` | Thiết kế / Đang triển khai |
| Báo cáo & Upload | `GET /bao-cao/lai-gop?tu=&den=`, `GET /bao-cao-thong-ke`, `POST /upload/anh` | Thiết kế / Đang triển khai |

*(Chi tiết request/response mẫu sẽ được cập nhật vào tài liệu API khi hoàn thiện các route ở giai đoạn tiếp theo).*

---

## 10. Quy tắc nghiệp vụ FEFO và tính lãi gộp

### 10.1. Nguyên tắc xuất kho FEFO (First Expired, First Out)
Khi bán hàng, Backend chỉ chọn các lô hàng thỏa mãn đồng thời:
- `trang_thai = 'CON_HANG'`
- `so_luong_con > 0`
- `han_su_dung >= CURRENT_DATE`

Thứ tự ưu tiên xuất kho: `ORDER BY han_su_dung ASC, ngay_nhap ASC, id ASC`.

### 10.2. Ví dụ minh họa phân bổ đa lô
Giả sử sản phẩm X còn 3 lô khả dụng:
| Mã lô | Hạn sử dụng | Số lượng còn | Giá nhập / đơn vị |
|---|---|---:|---:|
| `LO-A` | 10/12/2026 | 5 | 8.000đ |
| `LO-B` | 20/12/2026 | 10 | 8.500đ |
| `LO-C` | 05/01/2027 | 8 | 9.000đ |

Khi khách mua **7 đơn vị**:
- Backend xuất **5 đơn vị** từ `LO-A` (trừ về `0`, chuyển trạng thái `HET_HANG`) và xuất tiếp **2 đơn vị** từ `LO-B` (`LO-B` còn `8`, `LO-C` giữ nguyên `8`).
- Bảng `chi_tiet_don_lo` ghi 2 bản ghi tương ứng với giá vốn: $5 \times 8.000 + 2 \times 8.500 = 57.000\text{đ}$.

### 10.3. Quy trình Transaction chống bán vượt tồn kho

> [!IMPORTANT]
> Mọi giao dịch bán hàng tại quầy (`TAI_QUAY`) hoặc đặt đơn giao (`GIAO_HANG`) phải thực hiện trong cùng một PostgreSQL Transaction kèm khóa dòng `SELECT ... FOR UPDATE` để tránh xung đột khi nhiều người mua đồng thời.

```mermaid
sequenceDiagram
    actor User as Nhân viên / Khách hàng
    participant API as Backend (Node.js)
    participant DB as PostgreSQL (lo_hang & don_hang)

    User->>API: Gửi yêu cầu tạo đơn (san_pham_id, so_luong)
    API->>DB: BEGIN Transaction
    API->>DB: SELECT lo_hang WHERE san_pham_id = $1 AND trang_thai = 'CON_HANG' AND han_su_dung >= CURRENT_DATE ORDER BY han_su_dung ASC FOR UPDATE
    DB-->>API: Danh sách lô khả dụng đã khóa dòng

    alt Tổng so_luong_con < so_luong mua
        API->>DB: ROLLBACK
        API-->>User: 409 / 400 (Không đủ tồn kho khả dụng)
    else Đủ tồn kho khả dụng
        loop Phân bổ từng lô theo thứ tự FEFO
            API->>DB: UPDATE lo_hang SET so_luong_con = so_luong_con - x (đổi HET_HANG nếu = 0)
            API->>DB: INSERT chi_tiet_don_lo (so_luong_xuat, gia_nhap_tai_thoi_diem_ban, thanh_tien_gia_von)
        end
        API->>DB: INSERT don_hang & chi_tiet_don
        API->>DB: COMMIT
        API-->>User: 201 Created (Trả hóa đơn / đơn hàng)
    end
```

1. Mở PostgreSQL Transaction (`BEGIN`).
2. Truy vấn và khóa dòng các lô khả dụng theo thứ tự FEFO bằng `SELECT ... FOR UPDATE`.
3. Kiểm tra tổng `SUM(so_luong_con)`: nếu nhỏ hơn số lượng cần mua thì `ROLLBACK` ngay lập tức và trả lỗi không đủ tồn.
4. Phân bổ số lượng xuất lần lượt qua từng lô, cập nhật `so_luong_con` (và `trang_thai = 'HET_HANG'` nếu bằng `0`).
5. Lưu bản ghi `don_hang`, `chi_tiet_don` và `chi_tiet_don_lo` (ghi nhận `gia_nhap_tai_thoi_diem_ban` và `thanh_tien_gia_von`).
6. Thực hiện `COMMIT` khi toàn bộ các bước thành công; nếu có bất kỳ lỗi nào thì `ROLLBACK` toàn bộ.

### 10.4. Công thức tính giá vốn và lãi gộp
- **Giá vốn dòng xuất:** `thanh_tien_gia_von = so_luong_xuat * gia_nhap_tai_thoi_diem_ban`.
- **Doanh thu thuần hàng hóa:** `chi_tiet_don.thanh_tien` đã trừ khuyến mãi cấp dòng (`chi_tiet_don.tien_giam`), còn giảm giá toàn đơn lưu riêng tại `don_hang.tien_giam_gia` (không trừ trùng 2 lần).
- **Lãi gộp:** Tổng doanh thu thuần trừ tổng `SUM(chi_tiet_don_lo.thanh_tien_gia_von)`. Tuyệt đối không lấy giá nhập của lô mới nhất để tính lại giá vốn cho đơn hàng cũ.

---

## 11. Yêu cầu phi chức năng và bảo mật

| Nhóm yêu cầu | Quy chuẩn áp dụng |
|---|---|
| Bảo mật mật khẩu | Băm mật khẩu bằng `bcrypt` (`SALT_ROUNDS = 10`), không lưu hoặc trả mật khẩu gốc trong response. |
| Xác thực & Phân quyền | Dùng JWT (`jsonwebtoken`) có thời hạn; mọi route bảo vệ phải đi qua `xacThuc` và `phanQuyen` tại Backend. |
| Chống SQL Injection | 100% câu truy vấn PostgreSQL dùng tham số hóa `$1, $2...`. |
| Toàn vẹn dữ liệu | Transaction + `FOR UPDATE` + ràng buộc `CHECK (so_luong_con >= 0)` chống âm kho khi mua đồng thời. |
| Bảo mật cấu hình | Không commit `.env`, `DATABASE_URL`, `JWT_SECRET` hoặc khóa Supabase lên GitHub. |
| Hiệu năng & Khả dụng | Sử dụng chỉ mục trên khóa ngoại, `ma_vach`, `han_su_dung`; ứng dụng xử lý đầy đủ trạng thái loading, thành công và lỗi mạng. |

---

## 12. Phân công thành viên và kế hoạch thực hiện

| Thành viên | Vai trò | Phạm vi phụ trách chính |
|---|---|---|
| **Phước Điều** | Backend lõi, FEFO, hạ tầng & GitHub | `auth`, `lo-hang`, bán tại quầy, đơn hàng, kiểm kê, cảnh báo, lãi gộp, upload ảnh, deploy Render. |
| **Thành Ân** | CSDL, phân tích, Backend phụ trợ, kiểm thử & báo cáo | Use Case, ERD, `schema.sql`, `seed.sql`, `database/README.md`, route phụ trợ (`danh-muc`, `san-pham`, `nha-cung-cap`, `khuyen-mai`, `mua-thuong-xuyen`, `thong-bao`, báo cáo thống kê), tài liệu API & 25 ca kiểm thử. |
| **Thúy Vy** | Flutter Client | Toàn bộ ứng dụng khách hàng Flutter, tích hợp REST API, xuất APK release, phối hợp video demo. |
| **Khải Đông** | Android Admin – Khung app & Kho | Đăng nhập, phân quyền, khung Retrofit + Interceptor, quản lý danh mục, sản phẩm, nhà cung cấp, nhập lô, kiểm kê, cảnh báo. |
| **Phước Sang** | Android Admin – Bán hàng & Vận hành | Bán hàng tại quầy (quét mã vạch), xử lý đơn giao, báo cáo/biểu đồ doanh thu – lãi gộp, khuyến mãi. |

### Mốc phối hợp dự kiến
| Thời gian | Mục tiêu cần đạt |
|---|---|
| **Tuần 8** | Chốt nhóm, đề tài, phân công vai trò; khởi tạo repo; thiết lập Supabase & Render. |
| **Tuần 9** | Chốt Use Case, ERD, `schema.sql`, `seed.sql`, tài liệu phân tích; hoàn thiện `/health`, `/auth` và dựng khung ứng dụng Admin/Client. |
| **Tuần 10–11** | Deploy Backend lên Render, hoàn thiện luồng đăng nhập $\rightarrow$ danh sách sản phẩm $\rightarrow$ nhập lô trên ứng dụng thật. |
| **Tuần 12–13** | Hoàn thiện bán hàng FEFO, đơn giao, kiểm kê, hủy hàng, khuyến mãi và báo cáo lãi gộp. |
| **Tuần 14–15** | Hoàn thiện tối thiểu 25 ca kiểm thử thực tế, APK release, báo cáo đồ án cuối kỳ và video demo. |

---

## 13. Định hướng kiểm thử và nghiệm thu

### 13.1. Kết quả đã kiểm thử thực tế ở giai đoạn CSDL
- Đã kiểm thử thực tế trên **PostgreSQL 18**: khởi tạo thành công đủ **13 bảng**, **26 chỉ mục tự tạo**, nạp **1,719 bản ghi mẫu** (`seed.sql`).
- Đạt **10/10** kịch bản kiểm thử ràng buộc (`PK`, `FK`, `Composite FK`, `UNIQUE`, `CHECK`), `0` sai lệch tồn kho và `0` vi phạm thứ tự xuất kho FEFO tại đúng thời điểm bán (`ngay_xuat`).

### 13.2. Nhóm 25 ca kiểm thử định hướng toàn hệ thống (tuần 12–14)
1. **Xác thực & Phân quyền:** Đăng ký hợp lệ/thiếu trường/trùng SĐT; đăng nhập đúng/sai/tài khoản bị khóa; truy cập thiếu token (401) hoặc sai vai trò (403).
2. **Danh mục, Sản phẩm & Nhà cung cấp:** Thêm/sửa/lọc; chặn trùng `ma_vach`; chặn giá âm.
3. **Kho, FEFO & Concurrency:** Nhập lô hợp lệ/sai HSD; bán 1 lô; bán tách nhiều lô theo FEFO; chặn bán lô hết hạn; rollback khi thiếu tồn; kiểm thử 2 giao dịch mua đồng thời không gây âm kho.
4. **Kiểm kê, Hủy hàng & Khuyến mãi:** Lập phiếu kiểm kê khớp/lệch; hủy lô hết hạn; áp dụng khuyến mãi theo lô cận hạn/sản phẩm/đơn hàng.
5. **Đơn giao, Báo cáo & Ứng dụng:** Đặt đơn và cập nhật trạng thái; kiểm tra báo cáo doanh thu & lãi gộp khớp dữ liệu `chi_tiet_don_lo`; xử lý mất mạng và hết hạn token trên Android/Flutter.
