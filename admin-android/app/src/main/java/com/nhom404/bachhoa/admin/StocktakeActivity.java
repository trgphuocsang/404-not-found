package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.text.InputType;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.Spinner;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.gson.JsonObject;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.android.material.textfield.TextInputLayout;
import com.google.android.material.textfield.TextInputEditText;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.ui.ContentStateView;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class StocktakeActivity extends AppCompatActivity {
    private final List<JsonObject> rows = new ArrayList<>();
    private final List<JsonObject> lots = new ArrayList<>();
    private RecyclerView list;
    private ContentStateView state;
    private StocktakeAdapter adapter;
    private Call<List<JsonObject>> listCall, lotCall;
    private Call<JsonObject> saveCall;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState); setContentView(R.layout.activity_stocktake);
        findViewById(R.id.stocktakeBack).setOnClickListener(v -> finish());
        findViewById(R.id.stocktakeAdd).setOnClickListener(v -> openForm());
        state = new ContentStateView(findViewById(R.id.stateContainer));
        list = findViewById(R.id.stocktakeList); list.setLayoutManager(new LinearLayoutManager(this));
        adapter = new StocktakeAdapter(); list.setAdapter(adapter); load();
    }
    private boolean inactive() { return isFinishing() || isDestroyed(); }
    private String value(JsonObject row, String key) {
        return row.has(key) && !row.get(key).isJsonNull() ? row.get(key).getAsString() : "—";
    }
    private void load() {
        if (listCall != null) listCall.cancel(); list.setVisibility(View.GONE); state.showLoading();
        listCall = ApiClient.getApiService(this).getStocktakes();
        listCall.enqueue(new Callback<List<JsonObject>>() {
            @Override public void onResponse(Call<List<JsonObject>> c, Response<List<JsonObject>> r) {
                if (c.isCanceled() || inactive()) return;
                if (!r.isSuccessful() || r.body() == null) { state.showError(() -> load()); return; }
                rows.clear(); rows.addAll(r.body()); adapter.notifyDataSetChanged();
                if (rows.isEmpty()) { state.showEmpty(); return; } state.hide(); list.setVisibility(View.VISIBLE);
            }
            @Override public void onFailure(Call<List<JsonObject>> c, Throwable e) {
                if (!c.isCanceled() && !inactive()) state.showError(() -> load());
            }
        });
    }
    private void openForm() {
        if (lotCall != null) lotCall.cancel();
        lotCall = ApiClient.getApiService(this).getLots();
        lotCall.enqueue(new Callback<List<JsonObject>>() {
            @Override public void onResponse(Call<List<JsonObject>> c, Response<List<JsonObject>> r) {
                if (c.isCanceled() || inactive()) return;
                if (!r.isSuccessful() || r.body() == null || r.body().isEmpty()) { toast("Không tải được lô hàng để kiểm kê."); return; }
                lots.clear();
                for (JsonObject lot : r.body()) if (!"DA_HUY".equals(value(lot, "trang_thai"))) lots.add(lot);
                if (lots.isEmpty()) { toast("Không có lô hàng đang hoạt động để kiểm kê."); return; }
                showForm();
            }
            @Override public void onFailure(Call<List<JsonObject>> c, Throwable e) {
                if (!c.isCanceled() && !inactive()) toast("Không tải được lô hàng. Hãy thử lại.");
            }
        });
    }
    private void showForm() {
        LinearLayout form = new LinearLayout(this); form.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(22 * getResources().getDisplayMetrics().density); form.setPadding(pad, pad, pad, pad);
        Spinner spinner = new Spinner(this); List<String> choices = new ArrayList<>();
        for (JsonObject lot : lots) choices.add(value(lot, "ma_lo") + " · " + value(lot, "ten_san_pham")
                + " (sổ: " + value(lot, "so_luong_con") + ")");
        spinner.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, choices)); form.addView(spinner);
        TextInputLayout quantityBox = new TextInputLayout(this, null, com.google.android.material.R.attr.textInputOutlinedStyle);
        quantityBox.setHint("Số lượng thực tế"); TextInputEditText quantity = new TextInputEditText(quantityBox.getContext());
        quantity.setInputType(InputType.TYPE_CLASS_NUMBER); quantityBox.addView(quantity);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = pad / 2; form.addView(quantityBox, lp);
        TextInputLayout reasonBox = new TextInputLayout(this, null, com.google.android.material.R.attr.textInputOutlinedStyle);
        reasonBox.setHint("Lý do chênh lệch (tùy chọn)"); TextInputEditText reason = new TextInputEditText(reasonBox.getContext());
        reasonBox.addView(reason); form.addView(reasonBox, lp);
        CheckBox updateStock = new CheckBox(this); updateStock.setText("Cập nhật tồn kho theo số lượng thực tế"); form.addView(updateStock);
        TextView note = new TextView(this); note.setText("Nếu bỏ chọn, phiếu lệch sẽ chờ duyệt và tồn kho giữ nguyên.");
        note.setTextColor(getColor(android.R.color.darker_gray)); form.addView(note);
        AlertDialog dialog = new MaterialAlertDialogBuilder(this).setTitle("Tạo phiếu kiểm kê").setView(form)
                .setNegativeButton("Hủy", null).setPositiveButton("Ghi nhận", null).create();
        dialog.setOnShowListener(ignored -> dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            int actual; try { actual = Integer.parseInt(quantity.getText().toString().trim()); }
            catch (NumberFormatException bad) { quantity.setError("Nhập số nguyên không âm"); return; }
            if (actual < 0) { quantity.setError("Số lượng không thể âm"); return; }
            JsonObject lot = lots.get(spinner.getSelectedItemPosition()); JsonObject body = new JsonObject();
            body.addProperty("loHangId", lot.get("id").getAsInt()); body.addProperty("soLuongThucTe", actual);
            String why = reason.getText().toString().trim(); if (!why.isEmpty()) body.addProperty("lyDo", why);
            body.addProperty("capNhatTon", updateStock.isChecked());
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(false);
            saveCall = ApiClient.getApiService(this).createStocktake(body);
            saveCall.enqueue(new Callback<JsonObject>() {
                @Override public void onResponse(Call<JsonObject> c, Response<JsonObject> r) {
                    if (c.isCanceled() || inactive()) return;
                    if (!r.isSuccessful()) { dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true); toast("Không tạo được phiếu kiểm kê (HTTP " + r.code() + ")."); return; }
                    dialog.dismiss(); toast("Đã ghi nhận phiếu kiểm kê."); load();
                }
                @Override public void onFailure(Call<JsonObject> c, Throwable e) {
                    if (!c.isCanceled() && !inactive()) { dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true); toast("Chưa rõ kết quả ghi nhận. Tải lại lịch sử trước khi thử lại."); }
                }
            });
        })); dialog.show();
    }
    private void toast(String message) { Toast.makeText(this, message, Toast.LENGTH_LONG).show(); }
    private class StocktakeAdapter extends RecyclerView.Adapter<StocktakeAdapter.Holder> {
        class Holder extends RecyclerView.ViewHolder { TextView name, details; Holder(View v) { super(v); name = v.findViewById(R.id.batchName); details = v.findViewById(R.id.batchDetails); } }
        @NonNull @Override public Holder onCreateViewHolder(@NonNull ViewGroup parent, int type) {
            return new Holder(LayoutInflater.from(parent.getContext()).inflate(R.layout.item_batch, parent, false));
        }
        @Override public void onBindViewHolder(@NonNull Holder h, int position) {
            JsonObject row = rows.get(position); h.name.setText(value(row, "ma_kiem_ke") + " · " + value(row, "ten_san_pham"));
            h.details.setText("Lô: " + value(row, "ma_lo") + "\nSổ sách: " + value(row, "so_luong_he_thong")
                    + " · Thực tế: " + value(row, "so_luong_thuc_te") + " · Chênh lệch: " + value(row, "chenh_lech")
                    + "\nTrạng thái: " + value(row, "trang_thai") + " · Ngày: " + value(row, "ngay_kiem_ke"));
        }
        @Override public int getItemCount() { return rows.size(); }
    }
    @Override protected void onDestroy() {
        if (listCall != null) listCall.cancel(); if (lotCall != null) lotCall.cancel();
        if (saveCall != null) saveCall.cancel(); super.onDestroy();
    }
}
