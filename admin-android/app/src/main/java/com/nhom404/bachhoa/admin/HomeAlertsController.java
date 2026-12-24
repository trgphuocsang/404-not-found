package com.nhom404.bachhoa.admin;

import android.view.View;
import android.widget.TextView;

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
                List<String> labels = new ArrayList<>();
                for (JsonElement row : rows) {
                    if (!row.isJsonObject()) continue;
                    JsonObject item = row.getAsJsonObject();
                    if (expiry) {
                        String date = field(item, "han_su_dung");
                        if (date.length() >= 10) date = date.substring(0, 10);
                        labels.add(activity.getString(R.string.home_alert_expiry_row,
                                field(item, "ma_lo"), field(item, "ten_san_pham"),
                                date, field(item, "so_luong_con")));
                    } else {
                        labels.add(activity.getString(R.string.home_alert_low_row,
                                field(item, "ma_san_pham"), field(item, "ten_san_pham"),
                                field(item, "tong_ton_kha_dung"), field(item, "ton_toi_thieu")));
                    }
                }
                detailCall = null;
                dialog.dismiss();
                MaterialAlertDialogBuilder builder = new MaterialAlertDialogBuilder(activity)
                        .setTitle(title)
                        .setNegativeButton(R.string.home_alert_close, null);
                if (labels.isEmpty()) builder.setMessage(R.string.home_alert_empty);
                else builder.setItems(labels.toArray(new String[0]), (d, which) -> {});
                dialog = builder.show();
                refresh();
            }

            @Override
            public void onFailure(Call<JsonObject> call, Throwable error) {
                if (!call.isCanceled() && alive() && detailCall == call) showDetailError(expiry);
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
        if (dialog != null) dialog.dismiss();
    }
}

