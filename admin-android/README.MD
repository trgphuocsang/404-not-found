# Khung Admin dùng chung

## Thành phần dùng chung

- ContentStateView.java: Quản lý trạng thái giao diện.
- view_content_state.xml: Layout trạng thái.
- ProductListActivity.java: Ví dụ sử dụng thực tế.

## Hướng dẫn TV5

Thêm vào layout màn hình:

<include layout="@layout/view_content_state" />

Khởi tạo trong Activity:

ContentStateView contentState = new ContentStateView(
    findViewById(R.id.stateContainer)
);

Các trạng thái:

- showLoading(): Khi bắt đầu tải.
- showEmpty(): Khi danh sách rỗng.
- showError(() -> loadData()): Khi tải thất bại.
- hide(): Khi có dữ liệu hiển thị.

Tham khảo ProductListActivity.java để áp dụng.

## Khung màn hình Admin

`NavigationActivity` cung cấp vùng nội dung chung. Các màn hình nghiệp vụ mở từ các nút có biểu tượng trên trang chủ; cảnh báo kho nằm đầu trang và chức năng hiện theo vai trò. Cài đặt giao diện sáng/tối/theo thiết bị và đăng xuất nằm trong trang Tôi.

### Dùng cho màn hình mới

Cho Activity kế thừa `NavigationActivity` và gọi `setPageContent()` sau `super.onCreate()`.

```java
public class ProfileActivity extends NavigationActivity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setPageContent(R.layout.activity_profile);
    }
}
```

Đăng ký Activity trong `AndroidManifest.xml` và thêm nút mở màn hình vào menu trên trang chủ. Giữ logic nghiệp vụ trong Activity tương ứng.

## Giao diện và chuyển tab

- Các chức năng chính được mở từ trang chủ, không dùng bottom bar.
- Các màn hình TV4 dùng khoảng đệm ngoài 18–20dp, card bo góc vừa phải và khoảng cách giữa card 8–12dp để tránh dính sát mép và giảm chiều cao thẻ.
- TV5: đồng bộ phần đệm của màn hình bán hàng/đơn hàng và thu gọn card đơn để khớp mật độ hiển thị chung. Chỉ đổi trình bày, không đổi luồng nghiệp vụ của TV5.
- Giao diện TV5 được đối chiếu từ phiên bản `main` mới nhất đã có trong nhánh khi tạo thay đổi này.
