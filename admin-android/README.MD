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