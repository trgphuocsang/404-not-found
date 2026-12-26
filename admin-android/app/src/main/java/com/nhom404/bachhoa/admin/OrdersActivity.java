package com.nhom404.bachhoa.admin;

import android.graphics.Color;
import android.os.Bundle;
import android.text.InputType;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import android.content.res.ColorStateList;
import android.graphics.drawable.ColorDrawable;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.ListView;

import androidx.activity.EdgeToEdge;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.chip.Chip;
import com.google.android.material.chip.ChipGroup;
import com.google.android.material.snackbar.Snackbar;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.nhom404.bachhoa.admin.model.OrderDetailResponse;
import com.nhom404.bachhoa.admin.model.OrderStatusRequest;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.network.ApiService;
import com.nhom404.bachhoa.admin.session.SessionManager;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import okhttp3.ResponseBody;
import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class OrdersActivity extends AppCompatActivity implements OrdersAdapter.OnOrderActionListener {

    private static final String TAG = "Nhom404_Orders";

    private static final class ShipperOption {
        final int id;
        final String label;

        ShipperOption(int id, String label) {
            this.id = id;
            this.label = label;
        }
    }

    private final List<DeliveryOrder> orderItems = new ArrayList<>();
    private final Map<String, Integer> orderIdByCode = new HashMap<>();
    private final List<ShipperOption> activeShippers = new ArrayList<>();

    private LinearLayout layoutLoading;
    private LinearLayout layoutErrorOrEmpty;
    private TextView tvOrdersStatusMessage;
    private RecyclerView rvOrders;
    private OrdersAdapter ordersAdapter;
    private ApiService apiService;
    private boolean isShipper;
    private String activeStatusFilter = "ALL";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        EdgeToEdge.enable(this);
        setContentView(R.layout.activity_orders);

        ViewCompat.setOnApplyWindowInsetsListener(
                findViewById(R.id.ordersRoot),
                (view, insets) -> {
                    Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
                    view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
                    return insets;
                }
        );

        apiService = ApiClient.getApiService(this);
        String role = new SessionManager(this).getRole();
        isShipper = "NHAN_VIEN_GIAO_HANG".equals(role);

        layoutLoading = findViewById(R.id.layoutLoading);
        layoutErrorOrEmpty = findViewById(R.id.layoutErrorOrEmpty);
        tvOrdersStatusMessage = findViewById(R.id.tvOrdersStatusMessage);
        rvOrders = findViewById(R.id.rvOrders);

        TextView tvOrdersTitle = findViewById(R.id.tvOrdersTitle);
        if (isShipper && tvOrdersTitle != null) {
            tvOrdersTitle.setText("ĐƠN GIAO CỦA TÔI");
        }

        Button btnBack = findViewById(R.id.btnBackOrders);
        Button btnRefresh = findViewById(R.id.btnRefreshOrders);
        Button btnRetry = findViewById(R.id.btnRetryOrders);

        rvOrders.setLayoutManager(new LinearLayoutManager(this));
        ordersAdapter = new OrdersAdapter(this);
        rvOrders.setAdapter(ordersAdapter);
        setupFilterChips();

        if (btnBack != null) {
            btnBack.setOnClickListener(v -> finish());
        }
        btnRefresh.setOnClickListener(v -> {
            if (!isShipper) {
                loadActiveShippers(null);
            }
            loadOrders();
        });
        btnRetry.setOnClickListener(v -> {
            if (!isShipper) {
                loadActiveShippers(null);
            }
            loadOrders();
        });

        if (!isShipper) {
            loadActiveShippers(null);
        }
        loadOrders();
    }

    private void setupFilterChips() {
        ChipGroup chipGroup = findViewById(R.id.chipGroupOrderStatus);
        Chip chipPending = findViewById(R.id.chipFilterPending);
        if (isShipper && chipPending != null) {
            chipPending.setVisibility(View.GONE);
        }
        if (chipGroup == null) {
            return;
        }
        chipGroup.setOnCheckedStateChangeListener((group, checkedIds) -> {
            if (checkedIds.isEmpty()) {
                activeStatusFilter = "ALL";
            } else {
                int id = checkedIds.get(0);
                if (id == R.id.chipFilterPending) {
                    activeStatusFilter = DeliveryOrder.STATUS_PENDING;
                } else if (id == R.id.chipFilterConfirmed) {
                    activeStatusFilter = DeliveryOrder.STATUS_CONFIRMED;
                } else if (id == R.id.chipFilterDelivering) {
                    activeStatusFilter = DeliveryOrder.STATUS_DELIVERING;
                } else if (id == R.id.chipFilterCompleted) {
                    activeStatusFilter = "HOAN_THANH";
                } else if (id == R.id.chipFilterCancelled) {
                    activeStatusFilter = DeliveryOrder.STATUS_CANCELLED;
                } else {
                    activeStatusFilter = "ALL";
                }
            }
            if (layoutLoading.getVisibility() != View.VISIBLE) {
                applyFilter();
            }
        });
    }

    private void showLoadingState() {
        layoutLoading.setVisibility(View.VISIBLE);
        layoutErrorOrEmpty.setVisibility(View.GONE);
        rvOrders.setVisibility(View.GONE);
    }

    private void applyFilter() {
        layoutLoading.setVisibility(View.GONE);
        if (orderItems.isEmpty()) {
            layoutErrorOrEmpty.setVisibility(View.VISIBLE);
            tvOrdersStatusMessage.setText("Hiện chưa có đơn giao hàng nào");
            rvOrders.setVisibility(View.GONE);
            ordersAdapter.setOrders(new ArrayList<>());
            return;
        }

        List<DeliveryOrder> filtered = new ArrayList<>();
        for (DeliveryOrder item : orderItems) {
            if (matchesStatusFilter(item.getStatus())) {
                filtered.add(item);
            }
        }

        if (filtered.isEmpty()) {
            layoutErrorOrEmpty.setVisibility(View.VISIBLE);
            tvOrdersStatusMessage.setText("Không có đơn nào ở trạng thái đã chọn");
            rvOrders.setVisibility(View.GONE);
        } else {
            layoutErrorOrEmpty.setVisibility(View.GONE);
            rvOrders.setVisibility(View.VISIBLE);
        }
        ordersAdapter.setOrders(filtered);
    }

    private boolean matchesStatusFilter(String status) {
        if ("ALL".equals(activeStatusFilter)) {
            return true;
        }
        String normalized = status == null ? "" : status.trim();
        if ("HOAN_THANH".equals(activeStatusFilter)) {
            return "HOAN_THANH".equals(normalized) || DeliveryOrder.STATUS_DELIVERED.equals(normalized);
        }
        return activeStatusFilter.equals(normalized);
    }

    private void showErrorState(String message) {
        Log.e(TAG, message);
        layoutLoading.setVisibility(View.GONE);
        layoutErrorOrEmpty.setVisibility(View.VISIBLE);
        rvOrders.setVisibility(View.GONE);
        tvOrdersStatusMessage.setText(message);
    }

    private void loadOrders() {
        showLoadingState();
        apiService.getOrders(null).enqueue(new Callback<List<JsonObject>>() {
            @Override
            public void onResponse(@NonNull Call<List<JsonObject>> call,
                                   @NonNull Response<List<JsonObject>> response) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    showErrorState("Không tải được danh sách đơn (HTTP " + response.code() + ")");
                    return;
                }

                orderItems.clear();
                orderIdByCode.clear();
                for (JsonObject obj : response.body()) {
                    DeliveryOrder order = mapOrder(obj);
                    if (order != null) {
                        orderItems.add(order);
                    }
                }
                applyFilter();
            }

            @Override
            public void onFailure(@NonNull Call<List<JsonObject>> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                showErrorState("Lỗi kết nối mạng: " + t.getMessage());
            }
        });
    }

    private DeliveryOrder mapOrder(JsonObject obj) {
        if (obj == null) {
            return null;
        }

        int id = getInt(obj, -1, "id", "don_hang_id", "donHangId");
        String code = getString(obj, id > 0 ? String.valueOf(id) : "", "ma_don_hang", "maDonHang", "code");
        if (id > 0 && !code.isEmpty()) {
            orderIdByCode.put(code, id);
        }

        String loaiDon = getString(obj, "", "loai_don", "loaiDon");
        String customerName = getString(obj, "", "nguoi_nhan", "ten_khach_hang", "tenKhachHang");
        if (customerName.isEmpty()) {
            customerName = "TAI_QUAY".equals(loaiDon) ? "Khách tại quầy" : "Khách lẻ";
        }

        String phone = getString(obj, "", "so_dien_thoai_nhan", "soDienThoai", "phone");
        String address = getString(obj, "", "dia_chi_giao", "diaChiGiao", "address");
        if (address.isEmpty() && "TAI_QUAY".equals(loaiDon)) {
            address = "Bán tại quầy (POS)";
        }

        String note = getString(obj, "", "ghi_chu", "ghiChu");
        String khungGio = getString(obj, "", "khung_gio_giao", "khungGioGiao");
        String summary = !note.isEmpty() ? note : khungGio;

        long total = getLong(obj, 0L, "tong_thanh_toan", "tong_tien_hang", "tongTien");
        String status = getString(obj, DeliveryOrder.STATUS_PENDING, "trang_thai", "trangThai");
        String shipper = getString(obj, "", "ten_nhan_vien_giao", "nhanVienGiao", "shipperName");
        String paymentMethod = getString(obj, "", "phuong_thuc_thanh_toan", "phuongThucThanhToan");
        String paymentStatus = getString(obj, "", "trang_thai_thanh_toan", "trangThaiThanhToan");
        String expectedDate = formatDateOnly(getString(obj, "", "ngay_giao_du_kien", "ngayGiaoDuKien"));
        String cancelReason = getString(obj, "", "ly_do_huy", "lyDoHuy");

        return new DeliveryOrder(
                code,
                customerName,
                phone,
                address,
                summary,
                total,
                status,
                shipper,
                paymentMethod,
                paymentStatus,
                khungGio,
                expectedDate,
                cancelReason
        );
    }

    private Integer resolveOrderId(DeliveryOrder order) {
        if (order == null) {
            return null;
        }
        Integer id = orderIdByCode.get(order.getOrderCode());
        if (id != null && id > 0) {
            return id;
        }
        try {
            int parsed = Integer.parseInt(order.getOrderCode().replaceAll("\\D+", ""));
            return parsed > 0 ? parsed : null;
        } catch (NumberFormatException ignored) {
            return null;
        }
    }

    @Override
    public void onViewDetail(DeliveryOrder order) {
        Integer orderId = resolveOrderId(order);
        if (orderId == null) {
            showDetailDialog(order, null);
            return;
        }

        apiService.getOrderDetail(orderId).enqueue(new Callback<OrderDetailResponse>() {
            @Override
            public void onResponse(@NonNull Call<OrderDetailResponse> call,
                                   @NonNull Response<OrderDetailResponse> response) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    showDetailDialog(order, null);
                    return;
                }
                showDetailDialog(order, response.body());
            }

            @Override
            public void onFailure(@NonNull Call<OrderDetailResponse> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                showDetailDialog(order, null);
            }
        });
    }

    private void showDetailDialog(DeliveryOrder fallbackOrder, OrderDetailResponse detail) {
        JsonObject donHang = detail != null ? detail.donHang : null;

        String loaiDon = donHang != null
                ? getString(donHang, "", "loai_don", "loaiDon")
                : "";
        String code = donHang != null
                ? getString(donHang, fallbackOrder.getOrderCode(), "ma_don_hang", "maDonHang", "id")
                : fallbackOrder.getOrderCode();
        String customerName = donHang != null
                ? getString(donHang, "", "nguoi_nhan", "ten_khach_hang", "tenKhachHang")
                : fallbackOrder.getCustomerName();
        if (customerName == null || customerName.trim().isEmpty()) {
            customerName = "TAI_QUAY".equals(loaiDon) ? "Khách tại quầy" : fallbackOrder.getCustomerName();
        }

        String phone = donHang != null
                ? getString(donHang, fallbackOrder.getCustomerPhone(), "so_dien_thoai_nhan", "soDienThoai")
                : fallbackOrder.getCustomerPhone();
        String address = donHang != null
                ? getString(donHang, "", "dia_chi_giao", "diaChiGiao")
                : fallbackOrder.getAddress();
        if (address == null || address.trim().isEmpty()) {
            address = "TAI_QUAY".equals(loaiDon) ? "Bán tại quầy (POS)" : fallbackOrder.getAddress();
        }

        long total = donHang != null
                ? getLong(donHang, fallbackOrder.getTotalAmount(), "tong_thanh_toan", "tong_tien_hang")
                : fallbackOrder.getTotalAmount();
        String status = donHang != null
                ? getString(donHang, fallbackOrder.getStatus(), "trang_thai", "trangThai")
                : fallbackOrder.getStatus();
        String shipper = donHang != null
                ? getString(donHang, fallbackOrder.getAssignedShipper(), "ten_nhan_vien_giao", "nhanVienGiao")
                : fallbackOrder.getAssignedShipper();
        if (shipper == null || shipper.trim().isEmpty()) {
            shipper = "Chưa phân công";
        }
        String ghiChu = donHang != null
                ? getString(donHang, fallbackOrder.getItemsSummary(), "ghi_chu", "ghiChu")
                : fallbackOrder.getItemsSummary();
        String paymentMethod = donHang != null
                ? getString(donHang, fallbackOrder.getPaymentMethod(), "phuong_thuc_thanh_toan", "phuongThucThanhToan")
                : fallbackOrder.getPaymentMethod();
        String paymentStatus = donHang != null
                ? getString(donHang, fallbackOrder.getPaymentStatus(), "trang_thai_thanh_toan", "trangThaiThanhToan")
                : fallbackOrder.getPaymentStatus();
        String deliverySlot = donHang != null
                ? getString(donHang, fallbackOrder.getDeliverySlot(), "khung_gio_giao", "khungGioGiao")
                : fallbackOrder.getDeliverySlot();
        String expectedDate = donHang != null
                ? formatDateOnly(getString(donHang, fallbackOrder.getExpectedDeliveryDate(), "ngay_giao_du_kien", "ngayGiaoDuKien"))
                : fallbackOrder.getExpectedDeliveryDate();
        String cancelReason = donHang != null
                ? getString(donHang, fallbackOrder.getCancelReason(), "ly_do_huy", "lyDoHuy")
                : fallbackOrder.getCancelReason();

        View dialogView = getLayoutInflater().inflate(R.layout.dialog_order_detail, null);
        TextView tvStatus = dialogView.findViewById(R.id.tvDetailStatusBadge);
        TextView tvCustomer = dialogView.findViewById(R.id.tvDetailCustomer);
        TextView tvItems = dialogView.findViewById(R.id.tvDetailItems);
        TextView tvSummary = dialogView.findViewById(R.id.tvDetailSummary);

        tvStatus.setText("Trạng thái: " + OrdersAdapter.formatOrderStatus(status));

        StringBuilder customerBuilder = new StringBuilder();
        customerBuilder.append("Mã đơn: ").append(code)
                .append("\nKhách: ").append(customerName)
                .append("\nSĐT: ").append(phone == null || phone.isEmpty() ? "-" : phone)
                .append("\nĐịa chỉ: ").append(address == null || address.isEmpty() ? "-" : address);
        if ((expectedDate != null && !expectedDate.isEmpty())
                || (deliverySlot != null && !deliverySlot.isEmpty())) {
            customerBuilder.append("\nLịch giao: ");
            if (expectedDate != null && !expectedDate.isEmpty()) {
                customerBuilder.append(expectedDate);
            }
            if (deliverySlot != null && !deliverySlot.isEmpty()) {
                if (expectedDate != null && !expectedDate.isEmpty()) {
                    customerBuilder.append(" • ");
                }
                customerBuilder.append(deliverySlot);
            }
        }
        tvCustomer.setText(customerBuilder.toString());

        StringBuilder itemsBuilder = new StringBuilder();
        if (detail != null && detail.chiTiet != null && !detail.chiTiet.isEmpty()) {
            for (JsonObject item : detail.chiTiet) {
                String name = getString(item, "Sản phẩm", "ten_san_pham", "tenSanPham", "ten", "name");
                int qty = getInt(item, 0, "so_luong", "soLuong", "quantity");
                if (itemsBuilder.length() > 0) {
                    itemsBuilder.append("\n");
                }
                itemsBuilder.append("• ").append(qty > 0 ? qty + "x " : "").append(name);
            }
        } else if (ghiChu != null && !ghiChu.trim().isEmpty()) {
            itemsBuilder.append("• ").append(ghiChu);
        } else {
            itemsBuilder.append("Không có ghi chú");
        }
        tvItems.setText(itemsBuilder.toString());

        String formattedMoney = String.format(Locale.getDefault(), "%,d đ", total).replace(',', '.');
        String paymentSummary = formatPaymentSummary(paymentMethod, paymentStatus);        StringBuilder summaryBuilder = new StringBuilder();
        summaryBuilder.append("Tổng tiền: ").append(formattedMoney);
        if (!paymentSummary.isEmpty()) {
            summaryBuilder.append("\nThanh toán: ").append(paymentSummary);
        }
        summaryBuilder.append("\nShipper: ").append(shipper);
        String cleanNote = formatCleanNote(ghiChu);
        if (!cleanNote.isEmpty()) {
            summaryBuilder.append("\nGhi chú: ").append(cleanNote);
        }
        if (DeliveryOrder.STATUS_CANCELLED.equals(status)
                && cancelReason != null
                && !cancelReason.trim().isEmpty()) {
            summaryBuilder.append("\nLý do hủy: ").append(cancelReason.trim());
        }
        tvSummary.setText(summaryBuilder.toString());

        int pad = Math.round(6 * getResources().getDisplayMetrics().density);
        dialogView.setPadding(pad, pad, pad, 0);

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle("Chi tiết đơn #" + code)
                .setView(dialogView)
                .setPositiveButton("Đóng", null)
                .create();

        dialog.setOnShowListener(d -> styleDialogWindowAndButtons(dialog, "#5B4B8C", null));
        dialog.show();
    }

    @Override
    public void onAssignShipper(DeliveryOrder order, int position) {
        if (isShipper) {
            return;
        }
        Integer orderId = resolveOrderId(order);
        if (orderId == null) {
            Toast.makeText(this, "Không xác định được ID đơn để gán giao", Toast.LENGTH_SHORT).show();
            return;
        }

        String targetStatus = resolveStatusForAssign(order.getStatus());
        if (targetStatus == null) {
            Toast.makeText(this, "Chỉ được gán hoặc đổi nhân viên giao khi đơn chưa giao", Toast.LENGTH_SHORT).show();
            return;
        }

        if (!activeShippers.isEmpty()) {
            showAssignShipperDialog(orderId, order, targetStatus, position);
            return;
        }

        Snackbar.make(rvOrders, "Đang tải danh sách nhân viên giao hàng...", Snackbar.LENGTH_SHORT).show();
        loadActiveShippers(() -> {
            if (!activeShippers.isEmpty()) {
                showAssignShipperDialog(orderId, order, targetStatus, position);
            }
        });
    }

    private void loadActiveShippers(Runnable onSuccessAfterEmpty) {
        apiService.getActiveShippers().enqueue(new Callback<List<JsonObject>>() {
            @Override
            public void onResponse(@NonNull Call<List<JsonObject>> call,
                                   @NonNull Response<List<JsonObject>> response) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                if (!response.isSuccessful() || response.body() == null) {
                    if (onSuccessAfterEmpty != null) {
                        Snackbar.make(
                                rvOrders,
                                "Không tải được danh sách nhân viên giao (HTTP " + response.code() + ")",
                                Snackbar.LENGTH_LONG
                        ).show();
                    }
                    return;
                }

                List<ShipperOption> loaded = new ArrayList<>();
                for (JsonObject obj : response.body()) {
                    int id = getInt(obj, -1, "id");
                    if (id <= 0) continue;
                    String ma = getString(obj, "", "ma_nguoi_dung", "maNguoiDung");
                    String hoTen = getString(obj, "", "ho_ten", "hoTen");
                    String label = ma.isEmpty() ? hoTen : (ma + " - " + hoTen);
                    if (label.trim().isEmpty()) {
                        label = "Shipper #" + id;
                    }
                    loaded.add(new ShipperOption(id, label));
                }

                activeShippers.clear();
                activeShippers.addAll(loaded);

                if (onSuccessAfterEmpty != null) {
                    if (activeShippers.isEmpty()) {
                        Snackbar.make(
                                rvOrders,
                                "Hiện chưa có nhân viên giao hàng nào đang hoạt động",
                                Snackbar.LENGTH_LONG
                        ).show();
                    } else {
                        onSuccessAfterEmpty.run();
                    }
                }
            }

            @Override
            public void onFailure(@NonNull Call<List<JsonObject>> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                Log.w(TAG, "Không tải được danh sách shipper", t);
                if (onSuccessAfterEmpty != null) {
                    Snackbar.make(
                            rvOrders,
                            "Lỗi mạng khi tải danh sách nhân viên giao",
                            Snackbar.LENGTH_LONG
                    ).show();
                }
            }
        });
    }

    private void showAssignShipperDialog(int orderId,
                                         DeliveryOrder order,
                                         String targetStatus,
                                         int position) {
        final List<ShipperOption> options = new ArrayList<>(activeShippers);
        final String[] labels = new String[options.size()];
        int checkedIndex = 0;
        String current = order.getAssignedShipper();
        for (int i = 0; i < options.size(); i++) {
            labels[i] = options.get(i).label;
            if (current != null && (current.equals(labels[i]) || labels[i].endsWith(" - " + current))) {
                checkedIndex = i;
            }
        }

        final int[] selectedIndex = {checkedIndex};
        String dialogTitle = "CHO_XAC_NHAN".equals(order.getStatus())
                ? "Gán giao & xác nhận đơn #" + order.getOrderCode()
                : "Gán nhân viên giao • #" + order.getOrderCode();

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(dialogTitle)
                .setSingleChoiceItems(labels, checkedIndex, (d, which) -> selectedIndex[0] = which)
                .setPositiveButton("Xác nhận gán", (d, which) -> {
                    ShipperOption chosen = options.get(selectedIndex[0]);
                    patchAssignShipper(orderId, order, chosen, targetStatus, position);
                })
                .setNegativeButton("Hủy", null)
                .create();

        dialog.setOnShowListener(d -> {
            styleDialogWindowAndButtons(dialog, "#5B4B8C", "#6B7280");
            ListView listView = dialog.getListView();
            if (listView != null) {
                int vPad = Math.round(8 * getResources().getDisplayMetrics().density);
                listView.setPadding(0, vPad, 0, vPad);
                listView.setDivider(new ColorDrawable(Color.parseColor("#ECE7F3")));
                listView.setDividerHeight(1);
            }
        });
        dialog.show();
    }

    private String resolveStatusForAssign(String currentStatus) {
        if (DeliveryOrder.STATUS_PENDING.equals(currentStatus)) {
            return DeliveryOrder.STATUS_CONFIRMED;
        }
        return null;
    }

    private void patchAssignShipper(int orderId,
                                    DeliveryOrder order,
                                    ShipperOption chosen,
                                    String targetStatus,
                                    int position) {
        OrderStatusRequest body = new OrderStatusRequest(
                targetStatus,
                chosen.id,
                "Gán nhân viên giao từ Admin Android"
        );
        Log.d(TAG, "PATCH /don-hang/" + orderId + "/trang-thai body=" + targetStatus + ", shipperId=" + chosen.id);

        apiService.updateOrderStatus(orderId, body).enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call,
                                   @NonNull Response<JsonObject> response) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                if (!response.isSuccessful()) {
                    String errDetail = readErrorBody(response.errorBody());
                    Log.e(TAG, "Gán giao HTTP " + response.code() + " (orderId=" + orderId + ", shipperId=" + chosen.id + "): " + errDetail);
                    String msg = "Gán giao thất bại (HTTP " + response.code() + ")";
                    if (!errDetail.isEmpty()) {
                        msg += ": " + errDetail;
                    }
                    Snackbar.make(rvOrders, msg, Snackbar.LENGTH_LONG).show();
                    return;
                }
                String updatedStatus = response.body() != null
                        ? getString(response.body(), targetStatus, "trang_thai", "trangThai")
                        : targetStatus;
                order.setStatus(updatedStatus);
                order.setAssignedShipper(chosen.label);
                applyFilter();
                Snackbar.make(rvOrders, "Đã gán " + chosen.label + " cho đơn #" + order.getOrderCode(), Snackbar.LENGTH_SHORT).show();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                Log.e(TAG, "Lỗi mạng khi gán giao", t);
                Snackbar.make(rvOrders, "Lỗi mạng khi gán nhân viên giao", Snackbar.LENGTH_SHORT).show();
            }
        });
    }

    @Override
    public void onCancelOrder(DeliveryOrder order, int position) {
        if (order == null) {
            return;
        }
        String status = order.getStatus() == null ? "" : order.getStatus().trim();
        if (DeliveryOrder.STATUS_DELIVERED.equals(status)
                || "HOAN_THANH".equals(status)
                || DeliveryOrder.STATUS_CANCELLED.equals(status)) {
            Toast.makeText(this, "Đơn đã hoàn tất hoặc đã hủy, không thể hủy", Toast.LENGTH_SHORT).show();
            return;
        }
        if (isShipper && DeliveryOrder.STATUS_PENDING.equals(status)) {
            Toast.makeText(this, "Đơn chưa được cửa hàng xác nhận", Toast.LENGTH_SHORT).show();
            return;
        }

        Integer orderId = resolveOrderId(order);
        if (orderId == null) {
            Toast.makeText(this, "Không xác định được ID đơn để hủy", Toast.LENGTH_SHORT).show();
            return;
        }

        float density = getResources().getDisplayMetrics().density;
        int padH = Math.round(20 * density);
        int padV = Math.round(10 * density);
        int innerPad = Math.round(12 * density);

        LinearLayout container = new LinearLayout(this);
        container.setOrientation(LinearLayout.VERTICAL);
        container.setPadding(padH, padV, padH, padV);

        TextView tvHintLabel = new TextView(this);
        tvHintLabel.setText("Lý do hủy đơn (bắt buộc)");
        tvHintLabel.setTextColor(Color.parseColor("#3B334A"));
        tvHintLabel.setTextSize(13f);
        LinearLayout.LayoutParams labelParams = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT
        );
        labelParams.bottomMargin = Math.round(6 * density);
        container.addView(tvHintLabel, labelParams);

        EditText edtReason = new EditText(this);
        edtReason.setHint(isShipper
                ? "VD: Khách không nghe máy, từ chối nhận..."
                : "Nhập lý do hủy đơn...");
        edtReason.setTextColor(Color.parseColor("#1E1A26"));
        edtReason.setHintTextColor(Color.parseColor("#8A8299"));
        edtReason.setTextSize(14f);
        edtReason.setGravity(Gravity.TOP | Gravity.START);
        edtReason.setInputType(
                InputType.TYPE_CLASS_TEXT
                        | InputType.TYPE_TEXT_FLAG_CAP_SENTENCES
                        | InputType.TYPE_TEXT_FLAG_MULTI_LINE
        );
        edtReason.setMinLines(2);
        edtReason.setMaxLines(4);
        edtReason.setPadding(innerPad, innerPad, innerPad, innerPad);
        edtReason.setBackgroundTintList(ColorStateList.valueOf(Color.parseColor("#5B4B8C")));
        container.addView(edtReason);

        String title = isShipper
                ? "Giao thất bại • #" + order.getOrderCode()
                : "Hủy đơn hàng #" + order.getOrderCode();

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle(title)
                .setMessage("Khách: " + order.getCustomerName() + "\nĐơn sẽ hủy và hoàn tồn kho về lô.")
                .setView(container)
                .setNegativeButton("Đóng", null)
                .setPositiveButton("Xác nhận hủy", null)
                .create();

        dialog.setOnShowListener(d -> {
            styleDialogWindowAndButtons(dialog, "#B3261E", "#6B7280");
            Button btnPos = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            if (btnPos != null) {
                btnPos.setOnClickListener(v -> {
                    String reason = edtReason.getText() == null ? "" : edtReason.getText().toString().trim();
                    if (reason.isEmpty()) {
                        edtReason.setError("Vui lòng nhập lý do");
                        edtReason.requestFocus();
                        return;
                    }
                    dialog.dismiss();
                    patchCancelOrder(orderId, order, reason);
                });
            }
        });
        dialog.show();
    }

    private void patchCancelOrder(int orderId, DeliveryOrder order, String reason) {
        OrderStatusRequest body = new OrderStatusRequest(DeliveryOrder.STATUS_CANCELLED, null, null, reason);
        apiService.updateOrderStatus(orderId, body).enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call,
                                   @NonNull Response<JsonObject> response) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                if (!response.isSuccessful()) {
                    String errDetail = readErrorBody(response.errorBody());
                    Log.e(TAG, "Hủy đơn HTTP " + response.code() + " (orderId=" + orderId + "): " + errDetail);
                    String msg = "Hủy đơn thất bại (HTTP " + response.code() + ")";
                    if (!errDetail.isEmpty()) {
                        msg += ": " + errDetail;
                    }
                    Snackbar.make(rvOrders, msg, Snackbar.LENGTH_LONG).show();
                    return;
                }
                order.setStatus(DeliveryOrder.STATUS_CANCELLED);
                order.setCancelReason(reason);
                applyFilter();
                Snackbar.make(rvOrders, "Đã hủy đơn #" + order.getOrderCode(), Snackbar.LENGTH_SHORT).show();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                Log.e(TAG, "Lỗi mạng khi hủy đơn", t);
                Snackbar.make(rvOrders, "Lỗi mạng khi hủy đơn", Snackbar.LENGTH_SHORT).show();
            }
        });
    }

    @Override
    public void onAdvanceStatus(DeliveryOrder order, int position) {
        if (isShipper && DeliveryOrder.STATUS_PENDING.equals(order.getStatus())) {
            Toast.makeText(this, "Đơn chưa được cửa hàng xác nhận", Toast.LENGTH_SHORT).show();
            return;
        }
        String nextStatus = order.getNextWorkflowStatus();
        if (nextStatus == null) {
            Toast.makeText(this, "Đơn hàng đã ở trạng thái cuối", Toast.LENGTH_SHORT).show();
            return;
        }

        Integer orderId = resolveOrderId(order);
        if (orderId == null) {
            Toast.makeText(this, "Không xác định được ID đơn để cập nhật", Toast.LENGTH_SHORT).show();
            return;
        }

        String currentLabel = OrdersAdapter.formatOrderStatus(order.getStatus());
        String nextLabel = OrdersAdapter.formatOrderStatus(nextStatus);
        String positiveText = "DANG_GIAO".equals(nextStatus) ? "Bắt đầu giao" : "Xác nhận";
        String shipperInfo = (order.getAssignedShipper() != null && !order.getAssignedShipper().trim().isEmpty())
                ? "\nNhân viên giao: " + order.getAssignedShipper().trim()
                : "";
        final int targetId = orderId;

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle("Cập nhật đơn #" + order.getOrderCode())
                .setMessage(currentLabel + "  →  " + nextLabel + shipperInfo)
                .setNegativeButton("Hủy", null)
                .setPositiveButton(positiveText, (d, which) ->
                        patchOrderStatus(targetId, order, nextStatus, "Cập nhật từ Admin Android", nextLabel, position))
                .create();
        dialog.setOnShowListener(d -> {
            Button btnPos = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            Button btnNeg = dialog.getButton(AlertDialog.BUTTON_NEGATIVE);
            if (btnPos != null) {
                btnPos.setTextColor(Color.parseColor("#1E6B52"));
            }
            if (btnNeg != null) {
                btnNeg.setTextColor(Color.parseColor("#6B7280"));
            }
        });
        dialog.show();
    }

    private void patchOrderStatus(int orderId,
                                  DeliveryOrder order,
                                  String nextStatus,
                                  String note,
                                  String nextLabel,
                                  int position) {
        OrderStatusRequest body = new OrderStatusRequest(nextStatus, null, note);
        apiService.updateOrderStatus(orderId, body).enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(@NonNull Call<JsonObject> call,
                                   @NonNull Response<JsonObject> response) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                if (!response.isSuccessful()) {
                    String errDetail = readErrorBody(response.errorBody());
                    Log.e(TAG, "Đổi trạng thái HTTP " + response.code() + " (orderId=" + orderId + "): " + errDetail);
                    String msg = "Đổi trạng thái thất bại (HTTP " + response.code() + ")";
                    if (!errDetail.isEmpty()) {
                        msg += ": " + errDetail;
                    }
                    Snackbar.make(rvOrders, msg, Snackbar.LENGTH_LONG).show();
                    return;
                }
                order.setStatus(nextStatus);
                if ("HOAN_THANH".equals(nextStatus)) {
                    order.setPaymentStatus("DA_THANH_TOAN");
                }
                applyFilter();
                Snackbar.make(rvOrders, "Đơn #" + order.getOrderCode() + " -> " + nextLabel, Snackbar.LENGTH_SHORT).show();
            }

            @Override
            public void onFailure(@NonNull Call<JsonObject> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed()) {
                    return;
                }
                Log.e(TAG, "Lỗi mạng khi cập nhật trạng thái", t);
                Snackbar.make(rvOrders, "Lỗi mạng khi cập nhật trạng thái", Snackbar.LENGTH_SHORT).show();
            }
        });
    }

    private static String readErrorBody(ResponseBody body) {
        if (body == null) {
            return "";
        }
        try {
            String raw = body.string().trim();
            if (raw.isEmpty()) {
                return "";
            }
            JsonElement el = JsonParser.parseString(raw);
            if (el.isJsonObject()) {
                JsonObject obj = el.getAsJsonObject();
                String msg = getString(obj, "", "message", "error", "chiTiet");
                if (!msg.isEmpty()) {
                    return msg;
                }
            }
            return raw.length() > 140 ? raw.substring(0, 140) + "..." : raw;
        } catch (Exception ignored) {
            return "";
        }
    }

    private static String formatDateOnly(String raw) {
        if (raw == null) {
            return "";
        }
        String trimmed = raw.trim();
        return trimmed.length() >= 10 ? trimmed.substring(0, 10) : trimmed;
    }

    private static String getString(JsonObject obj, String fallback, String... keys) {
        for (String key : keys) {
            if (obj.has(key) && !obj.get(key).isJsonNull()) {
                JsonElement el = obj.get(key);
                if (el.isJsonPrimitive()) {
                    return el.getAsString();
                }
            }
        }
        return fallback;
    }

    private static int getInt(JsonObject obj, int fallback, String... keys) {
        for (String key : keys) {
            if (obj.has(key) && !obj.get(key).isJsonNull()) {
                try {
                    return obj.get(key).getAsInt();
                } catch (Exception ignored) {
                }
            }
        }
        return fallback;
    }

    private static long getLong(JsonObject obj, long fallback, String... keys) {
        for (String key : keys) {
            if (obj.has(key) && !obj.get(key).isJsonNull()) {
                try {
                    JsonElement el = obj.get(key);
                    if (el.isJsonPrimitive()) {
                        if (el.getAsJsonPrimitive().isNumber()) {
                            return Math.round(el.getAsDouble());
                        }
                        String raw = el.getAsString().trim();
                        if (!raw.isEmpty()) {
                            return new BigDecimal(raw).longValue();
                        }
                    }
                } catch (Exception ignored) {
                }
            }
        }
        return fallback;
    }
    private static String formatPaymentSummary(String method, String status) {
        String m = method == null ? "" : method.trim();
        String s = status == null ? "" : status.trim();

        String methodLabel;
        switch (m) {
            case "CHUYEN_KHOAN":
            case "BANK_QR":
                methodLabel = "Chuyển khoản";
                break;
            case "TIEN_MAT":
            case "COD":
                methodLabel = "Tiền mặt";
                break;
            default:
                methodLabel = m;
        }

        String statusLabel;
        switch (s) {
            case "CHUA_THANH_TOAN":
                statusLabel = "Chưa thanh toán";
                break;
            case "DA_THANH_TOAN":
                statusLabel = "Đã thanh toán";
                break;
            case "CHO_DOI_SOAT":
                statusLabel = "Chờ đối soát";
                break;
            default:
                statusLabel = s;
        }

        if (!methodLabel.isEmpty() && !statusLabel.isEmpty()) {
            return methodLabel + " • " + statusLabel;
        }
        return !methodLabel.isEmpty() ? methodLabel : statusLabel;
    }
    private static String formatCleanNote(String rawNote) {
        if (rawNote == null) {
            return "";
        }
        return rawNote
                .replaceAll("\\[[^\\]]*=[^\\]]*\\]|\\[\\s*\\]", " ")
                .replaceAll("(?i)\\bpaymentMethod=[^\\s·\\]]+", " ")
                .replaceAll("(\\s*·\\s*){2,}", " · ")
                .replaceAll("(^\\s*[·,\\s]+|[·,\\s]+$)", "")
                .replaceAll("\\s{2,}", " ")
                .trim();
    }
    private void styleDialogWindowAndButtons(AlertDialog dialog,
                                             String positiveHex,
                                             String negativeHex) {
        if (dialog.getWindow() != null) {
            int width = (int) (getResources().getDisplayMetrics().widthPixels * 0.90f);
            dialog.getWindow().setLayout(width, ViewGroup.LayoutParams.WRAP_CONTENT);
        }

        Button btnPos = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
        Button btnNeg = dialog.getButton(AlertDialog.BUTTON_NEGATIVE);

        if (btnPos != null) {
            btnPos.setAllCaps(false);
            if (positiveHex != null) {
                btnPos.setTextColor(Color.parseColor(positiveHex));
            }
        }
        if (btnNeg != null) {
            btnNeg.setAllCaps(false);
            if (negativeHex != null) {
                btnNeg.setTextColor(Color.parseColor(negativeHex));
            }
        }
    }
}