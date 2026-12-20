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

## Navbar dùng chung (TV4 và TV5)

- `NavigationActivity` chứa navbar và xử lý chuyển Activity.
- `activity_navigation_shell.xml` chứa vùng nội dung và navbar.
- `menu_bottom_navigation.xml` khai báo thứ tự, tên và icon của các mục.
- `updateNavigationRole()` điều khiển hiển thị mục theo vai trò. Hiện chủ cửa hàng và cả hai vai trò nhân viên đều thấy Bán tại quầy.

### Dùng cho màn hình mới

Cho Activity kế thừa `NavigationActivity`, trả về ID của mục tương ứng trong `getTabId()` và gọi `setPageContent()` sau `super.onCreate()`.

```java
public class ProfileActivity extends NavigationActivity {
    @Override
    protected int getTabId() { return R.id.navProfile; }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setPageContent(R.layout.activity_profile);
    }
}
```

Đăng ký Activity trong `AndroidManifest.xml`. Khi thêm mục mới, cập nhật menu, icon và nhánh chuyển màn hình trong `NavigationActivity`. Navbar hiện tối đa 5 mục.

`OrdersActivity` và `ProductListActivity` dùng navbar chung. `PosActivity` mở riêng, không có navbar. Giữ logic nghiệp vụ trong Activity tương ứng.
