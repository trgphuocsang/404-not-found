package com.nhom404.bachhoa.admin;

import android.view.View;
import android.view.Gravity;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AlertDialog;

import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.network.ApiService;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** Home summary cards and temporary alert lists. */
final class HomeAlertsController {
    private static final int EXPIRY_DAYS = 7;
    private final MainActivity activity;
    private final View container;
    private final TextView lowCount;
    private final TextView expiryCount;
    private final View retry;
    private Call<JsonObject> lowCall;
    private Call<JsonObject> expiryCall;
    private Call<JsonObject> detailCall;
    private Call<JsonObject> cancelLotCall;
    private AlertDialog dialog;
    private boolean lowFailed;
    private boolean expiryFailed;
    private boolean enabled;

    HomeAlertsController(MainActivity activity) {
        this.activity = activity;
        container = activity.findViewById(R.id.homeAlerts);
        lowCount = activity.findViewById(R.id.countLowStock);
        expiryCount = activity.findViewById(R.id.countExpiry);
        retry = activity.findViewById(R.id.retryHomeAlerts);
        activity.findViewById(R.id.cardLowStock).setOnClickListener(v -> showDetails(false));
        activity.findViewById(R.id.cardExpiry).setOnClickListener(v -> showDetails(true));
        retry.setOnClickListener(v -> refresh());
    }

    boolean setRole(String role) {
        boolean next = "CHU_CUA_HANG".equals(role) || "NHAN_VIEN_BAN_HANG".equals(role);
        boolean changed = enabled != next;
        enabled = next;
        container.setVisibility(next ? View.VISIBLE : View.GONE);
        if (!next) cancelCounts();
        return changed;
    }

    private ApiService api() { return ApiClient.getApiService(activity); }

    private boolean alive() { return !activity.isFinishing() && !activity.isDestroyed(); }

    void refresh() {
        if (!enabled || !alive()) return;
        cancelCounts();
        lowFailed = false;
        expiryFailed = false;
        retry.setVisibility(View.GONE);
        lowCount.setText("…");
        expiryCount.setText("…");
        lowCall = api().getLowStockAlerts();
        expiryCall = api().getExpiryAlerts(EXPIRY_DAYS);
        enqueueCount(lowCall, false);
        enqueueCount(expiryCall, true);
    }

    private void enqueueCount(Call<JsonObject> call, boolean expiry) {
        call.enqueue(new Callback<JsonObject>() {
            private void failed() {
                if (expiry) expiryFailed = true;
                else lowFailed = true;
                (expiry ? expiryCount : lowCount).setText("—");
                retry.setVisibility(View.VISIBLE);
            }

            @Override
            public void onResponse(Call<JsonObject> request, Response<JsonObject> response) {
                if (request.isCanceled() || !alive()) return;
                JsonObject body = response.body();
                if (!response.isSuccessful() || body == null || !body.has("tongSo")
                        || !body.get("tongSo").isJsonPrimitive()) {
                    failed();
                    return;
                }
                (expiry ? expiryCount : lowCount).setText(body.get("tongSo").getAsString());
            }

            @Override
            public void onFailure(Call<JsonObject> request, Throwable error) {
                if (!request.isCanceled() && alive()) failed();
            }
        });
    }

    private void showDetails(boolean expiry) {
        if (!enabled || !alive()) return;
        if (detailCall != null) detailCall.cancel();
        if (dialog != null) dialog.dismiss();
        int title = expiry ? R.string.home_alert_expiry : R.string.home_alert_low;
        Call<JsonObject> request = expiry ? api().getExpiryAlerts(EXPIRY_DAYS) : api().getLowStockAlerts();
        detailCall = request;
        dialog = new MaterialAlertDialogBuilder(activity)
                .setTitle(title)
                .setMessage(R.string.home_alert_loading)
                .setNegativeButton(R.string.home_alert_close, null)
                .show();
        dialog.setOnDismissListener(d -> {
            if (detailCall == request) {
                request.cancel();
                detailCall = null;
            }
        });
        request.enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                if (call.isCanceled() || !alive() || detailCall != call) return;
                JsonObject body = response.body();
                if (!response.isSuccessful() || body == null || !body.has("danhSach")
                        || !body.get("danhSach").isJsonArray()) {
                    showDetailError(expiry);
                    return;
                }
                JsonArray rows = body.getAsJsonArray("danhSach");
                List<JsonObject> items = new ArrayList<>();
                for (JsonElement row : rows) {
                    if (!row.isJsonObject()) continue;
                    JsonObject item = row.getAsJsonObject();
                    items.add(item);
                    if (expiry) {
                        String date = field(item, "han_su_dung");
                        if (date.length() >= 10) date = date.substring(0, 10);
                    }
                }
                detailCall = null;
                dialog.dismiss();
                MaterialAlertDialogBuilder builder = new MaterialAlertDialogBuilder(activity)
                        .setTitle(title)
                        .setNegativeButton(R.string.home_alert_close, null);
                if (items.isEmpty()) builder.setMessage(R.string.home_alert_empty);
                else {
                    LinearLayout cards = new LinearLayout(activity);
                    cards.setOrientation(LinearLayout.VERTICAL);
                    int gap = Math.round(8 * activity.getResources().getDisplayMetrics().density);
                    for (int i = 0; i < items.size(); i++) {
                        JsonObject item = items.get(i);
                        String heading = expiry ? field(item, "ten_san_pham") : field(item, "ten_san_pham");
                        String code = expiry ? field(item, "ma_lo") : field(item, "ma_san_pham");
                        String summary;
                        if (expiry) {
                            String date = field(item, "han_su_dung");
                            int separator = date.indexOf('T');
                            if (separator < 0) separator = date.indexOf(' ');
                            if (separator > 0) date = date.substring(0, separator);
                            summary = "Hạn dùng: " + date + "\nSố lượng còn: " + field(item, "so_luong_con");
                        } else {
                            summary = "Tồn khả dụng: " + field(item, "tong_ton_kha_dung")
                                    + "\nMức tồn tối thiểu: " + field(item, "ton_toi_thieu");
                        }
                        LinearLayout card = new LinearLayout(activity);
                        card.setOrientation(LinearLayout.VERTICAL);
                        card.setPadding(gap + gap / 2, gap, gap + gap / 2, gap);
                        card.setBackgroundColor(android.graphics.Color.rgb(246, 243, 249));
                        TextView titleView = new TextView(activity);
                        titleView.setText(heading); titleView.setTextSize(16);
                        titleView.setTypeface(null, android.graphics.Typeface.BOLD);
                        TextView codeView = new TextView(activity);
                        codeView.setText("Mã: " + code); codeView.setTextSize(13);
                        TextView summaryView = new TextView(activity);
                        summaryView.setText(summary); summaryView.setTextSize(14);
                        LinearLayout.LayoutParams titleLp = new LinearLayout.LayoutParams(-1, -2);
                        card.addView(titleView, titleLp); card.addView(codeView); card.addView(summaryView);
                        LinearLayout.LayoutParams cardLp = new LinearLayout.LayoutParams(-1, -2);
                        cardLp.bottomMargin = gap; cards.addView(card, cardLp);
                        if (expiry) card.setOnClickListener(v -> confirmExpiredLotCancellation(item));
                    }
                    android.widget.ScrollView scroll = new android.widget.ScrollView(activity);
                    scroll.addView(cards);
                    builder.setView(scroll);
                }
                dialog = builder.show();
                refresh();
            }

            @Override
            public void onFailure(Call<JsonObject> call, Throwable error) {
                if (!call.isCanceled() && alive() && detailCall == call) showDetailError(expiry);
            }
        });
    }

    private void confirmExpiredLotCancellation(JsonObject lot) {
        String remainingDays = field(lot, "so_ngay_con_lai");
        int days;
        try { days = Integer.parseInt(remainingDays); }
        catch (NumberFormatException invalid) { return; }
        if (days > 0 || "DA_HUY".equals(field(lot, "trang_thai"))) {
            Toast.makeText(activity, "Chỉ có thể hủy lô đã hết hạn.", Toast.LENGTH_SHORT).show();
            return;
        }
        String batchCode = field(lot, "ma_lo");
        new MaterialAlertDialogBuilder(activity)
                .setTitle("Xác nhận hủy lô hết hạn")
                .setMessage("Hủy " + batchCode + " (" + field(lot, "ten_san_pham")
                        + ")? Số lượng còn sẽ được đưa về 0 và ghi phiếu hủy.")
                .setNegativeButton("Quay lại", null)
                .setPositiveButton("Hủy lô", (confirm, which) -> cancelExpiredLot(lot))
                .show();
    }

    private void cancelExpiredLot(JsonObject lot) {
        if (!alive()) return;
        if (cancelLotCall != null) cancelLotCall.cancel();
        JsonObject body = new JsonObject();
        body.addProperty("nguyenNhan", "HET_HAN");
        cancelLotCall = api().cancelLot(lot.get("lo_hang_id").getAsInt(), body);
        cancelLotCall.enqueue(new Callback<JsonObject>() {
            @Override public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                if (call.isCanceled() || !alive()) return;
                if (!response.isSuccessful()) {
                    Toast.makeText(activity, "Không hủy được lô (HTTP " + response.code() + ").",
                            Toast.LENGTH_LONG).show();
                    return;
                }
                Toast.makeText(activity, "Đã hủy lô hết hạn và ghi phiếu hủy.", Toast.LENGTH_LONG).show();
                refresh();
                showDetails(true);
            }
            @Override public void onFailure(Call<JsonObject> call, Throwable error) {
                if (!call.isCanceled() && alive()) {
                    Toast.makeText(activity, "Chưa rõ kết quả hủy. Hãy tải lại cảnh báo trước khi thử lại.",
                            Toast.LENGTH_LONG).show();
                    refresh();
                }
            }
        });
    }

    private void showDetailError(boolean expiry) {
        detailCall = null;
        if (dialog != null) dialog.dismiss();
        dialog = new MaterialAlertDialogBuilder(activity)
                .setTitle(expiry ? R.string.home_alert_expiry : R.string.home_alert_low)
                .setMessage(R.string.home_alert_error)
                .setNegativeButton(R.string.home_alert_close, null)
                .setPositiveButton(R.string.state_retry, (d, which) -> showDetails(expiry))
                .show();
    }

    private static String field(JsonObject item, String key) {
        return item.has(key) && item.get(key).isJsonPrimitive() ? item.get(key).getAsString() : "—";
    }

    private void cancelCounts() {
        if (lowCall != null) lowCall.cancel();
        if (expiryCall != null) expiryCall.cancel();
    }

    void dispose() {
        cancelCounts();
        if (detailCall != null) detailCall.cancel();
        if (cancelLotCall != null) cancelLotCall.cancel();
        if (dialog != null) dialog.dismiss();
    }
}

