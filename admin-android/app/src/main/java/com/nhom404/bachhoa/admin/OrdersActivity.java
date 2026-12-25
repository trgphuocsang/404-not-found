package com.nhom404.bachhoa.admin;

import android.graphics.Color;
import android.os.Bundle;
import android.util.Log;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.EdgeToEdge;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.android.material.snackbar.Snackbar;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.nhom404.bachhoa.admin.model.OrderDetailResponse;
import com.nhom404.bachhoa.admin.model.OrderStatusRequest;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.network.ApiService;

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

        layoutLoading = findViewById(R.id.layoutLoading);
        layoutErrorOrEmpty = findViewById(R.id.layoutErrorOrEmpty);
        tvOrdersStatusMessage = findViewById(R.id.tvOrdersStatusMessage);
        rvOrders = findViewById(R.id.rvOrders);

        Button btnBack = findViewById(R.id.btnBackOrders);
        Button btnRefresh = findViewById(R.id.btnRefreshOrders);
        Button btnRetry = findViewById(R.id.btnRetryOrders);

        rvOrders.setLayoutManager(new LinearLayoutManager(this));
        ordersAdapter = new OrdersAdapter(this);
        rvOrders.setAdapter(ordersAdapter);

        if (btnBack != null) {
            btnBack.setOnClickListener(v -> finish());
        }
        btnRefresh.setOnClickListener(v -> {
            loadActiveShippers(null);
            loadOrders();
        });
        btnRetry.setOnClickListener(v -> {
            loadActiveShippers(null);
            loadOrders();
        });

        loadActiveShippers(null);
        loadOrders();
    }

    private void showLoadingState() {
        layoutLoading.setVisibility(View.VISIBLE);
        layoutErrorOrEmpty.setVisibility(View.GONE);
        rvOrders.setVisibility(View.GONE);
    }

    private void showSuccessState() {
        layoutLoading.setVisibility(View.GONE);
        if (orderItems.isEmpty()) {
            layoutErrorOrEmpty.setVisibility(View.VISIBLE);
            tvOrdersStatusMessage.setText("Hiện chưa có đơn giao hàng nào");
            rvOrders.setVisibility(View.GONE);
        } else {
            layoutErrorOrEmpty.setVisibility(View.GONE);
            rvOrders.setVisibility(View.VISIBLE);
            ordersAdapter.setOrders(orderItems);
        }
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
                showSuccessState();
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

        return new DeliveryOrder(code, customerName, phone, address, summary, total, status, shipper);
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

        View dialogView = getLayoutInflater().inflate(R.layout.dialog_order_detail, null);
        TextView tvStatus = dialogView.findViewById(R.id.tvDetailStatusBadge);
        TextView tvCustomer = dialogView.findViewById(R.id.tvDetailCustomer);
        TextView tvItems = dialogView.findViewById(R.id.tvDetailItems);
        TextView tvSummary = dialogView.findViewById(R.id.tvDetailSummary);

        tvStatus.setText("Trạng thái: " + OrdersAdapter.formatOrderStatus(status));

        String customerBlock = "Mã đơn: " + code
                + "\nKhách: " + customerName
                + "\nSĐT: " + (phone == null || phone.isEmpty() ? "-" : phone)
                + "\nĐịa chỉ: " + (address == null || address.isEmpty() ? "-" : address);
        tvCustomer.setText(customerBlock);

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
        String summaryBlock = "Tổng tiền: " + formattedMoney
                + "\nShipper: " + shipper;
        tvSummary.setText(summaryBlock);

        new AlertDialog.Builder(this)
                .setTitle("Chi tiết đơn #" + code)
                .setView(dialogView)
                .setPositiveButton("Đóng", null)
                .show();
    }

    @Override
    public void onAssignShipper(DeliveryOrder order, int position) {
        Integer orderId = resolveOrderId(order);
        if (orderId == null) {
            Toast.makeText(this, "Không xác định được ID đơn để gán giao", Toast.LENGTH_SHORT).show();
            return;
        }

        String targetStatus = resolveStatusForAssign(order.getStatus());
        if (targetStatus == null) {
            Toast.makeText(this, "Đơn đã kết thúc, không thể gán nhân viên giao", Toast.LENGTH_SHORT).show();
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
        String dialogSubtitle = "CHO_XAC_NHAN".equals(order.getStatus())
                ? "Gán giao & xác nhận đơn #" + order.getOrderCode()
                : "Gán nhân viên giao • #" + order.getOrderCode();

        new AlertDialog.Builder(this)
                .setTitle(dialogSubtitle)
                .setSingleChoiceItems(labels, checkedIndex, (dialog, which) -> selectedIndex[0] = which)
                .setPositiveButton("Xác nhận gán", (dialog, which) -> {
                    ShipperOption chosen = options.get(selectedIndex[0]);
                    patchAssignShipper(orderId, order, chosen, targetStatus, position);
                })
                .setNegativeButton("Hủy", null)
                .show();
    }

    private String resolveStatusForAssign(String currentStatus) {
        if ("CHO_XAC_NHAN".equals(currentStatus)) {
            return "DA_XAC_NHAN";
        }
        if ("DA_XAC_NHAN".equals(currentStatus) || "DANG_GIAO".equals(currentStatus)) {
            return currentStatus;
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
                notifyOrderChanged(position);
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

    private void notifyOrderChanged(int position) {
        if (position >= 0 && position < orderItems.size()) {
            ordersAdapter.notifyItemChanged(position);
        } else {
            ordersAdapter.notifyDataSetChanged();
        }
    }

    @Override
    public void onAdvanceStatus(DeliveryOrder order, int position) {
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
                notifyOrderChanged(position);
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
}