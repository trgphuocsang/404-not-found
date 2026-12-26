package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.text.Editable;
import android.text.TextWatcher;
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
import android.widget.ScrollView;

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
    private final List<JsonObject> visibleRows = new ArrayList<>();
    private final List<JsonObject> lots = new ArrayList<>();
    private RecyclerView list;
    private ContentStateView state;
    private StocktakeAdapter adapter;
    private Call<List<JsonObject>> listCall, lotCall;
    private Call<JsonObject> saveCall;
    private View activeForm;
    private Spinner activeLotSpinner;
    private EditText activeQuantity;
    private EditText activeReason;
    private CheckBox activeUpdateStock;
    private Bundle pendingFormRestore;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState); setContentView(R.layout.activity_stocktake);
        findViewById(R.id.stocktakeBack).setOnClickListener(v -> finish());
        findViewById(R.id.stocktakeAdd).setOnClickListener(v -> openForm(null));
        state = new ContentStateView(findViewById(R.id.stateContainer));
        list = findViewById(R.id.stocktakeList); list.setLayoutManager(new LinearLayoutManager(this));
        HeaderScrollBehavior.attach(list, findViewById(R.id.stocktakeHeader));
        adapter = new StocktakeAdapter(); list.setAdapter(adapter); load();
        EditText search = findViewById(R.id.stocktakeSearch);
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) { }
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) { applySearch(s.toString()); }
            @Override public void afterTextChanged(Editable s) { }
        });
        if (savedInstanceState != null && savedInstanceState.getBoolean("stocktake_form_open")) {
            openForm(savedInstanceState);
        }
    }

    @Override protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        if (activeForm == null && pendingFormRestore != null) { outState.putAll(pendingFormRestore); return; }
        if (activeForm == null) return;
        outState.putBoolean("stocktake_form_open", true);
        outState.putInt("stocktake_lot_position", activeLotSpinner.getSelectedItemPosition());
        outState.putString("stocktake_quantity", activeQuantity.getText().toString());
        outState.putString("stocktake_reason", activeReason.getText().toString());
        outState.putBoolean("stocktake_update", activeUpdateStock.isChecked());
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
                rows.clear(); rows.addAll(r.body());
                applySearch(((EditText) findViewById(R.id.stocktakeSearch)).getText().toString());
            }
            @Override public void onFailure(Call<List<JsonObject>> c, Throwable e) {
                if (!c.isCanceled() && !inactive()) state.showError(() -> load());
            }
        });
    }
    private void applySearch(String query) {
        String needle = query == null ? "" : query.trim().toLowerCase(java.util.Locale.ROOT);
        visibleRows.clear();
        for (JsonObject row : rows) {
            String searchable = (value(row, "ma_kiem_ke") + " " + value(row, "ma_lo") + " "
                    + value(row, "ten_san_pham") + " " + value(row, "trang_thai")).toLowerCase(java.util.Locale.ROOT);
            if (searchable.contains(needle)) visibleRows.add(row);
        }
        adapter.notifyDataSetChanged();
        if (visibleRows.isEmpty()) { list.setVisibility(View.GONE); state.showEmpty(); }
        else { state.hide(); list.setVisibility(View.VISIBLE); }
    }
    private void openForm(Bundle restore) {
        pendingFormRestore = restore;
        if (lotCall != null) lotCall.cancel();
        lotCall = ApiClient.getApiService(this).getLots();
        lotCall.enqueue(new Callback<List<JsonObject>>() {
            @Override public void onResponse(Call<List<JsonObject>> c, Response<List<JsonObject>> r) {
                if (c.isCanceled() || inactive()) return;
                if (!r.isSuccessful() || r.body() == null || r.body().isEmpty()) { toast("Không tải được lô hàng để kiểm kê."); return; }
                lots.clear();
                for (JsonObject lot : r.body()) if (!"DA_HUY".equals(value(lot, "trang_thai"))) lots.add(lot);
                if (lots.isEmpty()) { toast("Không có lô hàng đang hoạt động để kiểm kê."); return; }
                showForm(pendingFormRestore);
                pendingFormRestore = null;
            }
            @Override public void onFailure(Call<List<JsonObject>> c, Throwable e) {
                if (!c.isCanceled() && !inactive()) toast("Không tải được lô hàng. Hãy thử lại.");
            }
        });
    }
    private void showForm(Bundle restore) {
        LinearLayout form = new LinearLayout(this); form.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(22 * getResources().getDisplayMetrics().density); form.setPadding(pad, pad, pad, pad);
        Spinner spinner = new Spinner(this); List<String> choices = new ArrayList<>();
        for (JsonObject lot : lots) choices.add(value(lot, "ma_lo") + " · " + value(lot, "ten_san_pham")
                + " (sổ: " + value(lot, "so_luong_con") + ")");
        spinner.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, choices)); form.addView(spinner);
        if (restore != null) {
            int position = restore.getInt("stocktake_lot_position", 0);
            if (position >= 0 && position < spinner.getCount()) spinner.setSelection(position);
        }
        TextInputLayout quantityBox = new TextInputLayout(this, null, com.google.android.material.R.attr.textInputOutlinedStyle);
        quantityBox.setHint("Số lượng thực tế"); TextInputEditText quantity = new TextInputEditText(quantityBox.getContext());
        quantity.setInputType(InputType.TYPE_CLASS_NUMBER); quantityBox.addView(quantity);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = pad / 2; form.addView(quantityBox, lp);
        TextInputLayout reasonBox = new TextInputLayout(this, null, com.google.android.material.R.attr.textInputOutlinedStyle);
        reasonBox.setHint("Lý do chênh lệch (tùy chọn)"); TextInputEditText reason = new TextInputEditText(reasonBox.getContext());
        reasonBox.addView(reason); form.addView(reasonBox, lp);
        CheckBox updateStock = new CheckBox(this); updateStock.setText("Cập nhật tồn kho theo số lượng thực tế"); form.addView(updateStock);
        if (restore != null) {
            quantity.setText(restore.getString("stocktake_quantity", ""));
            reason.setText(restore.getString("stocktake_reason", ""));
            updateStock.setChecked(restore.getBoolean("stocktake_update", false));
        }
        TextView difference = new TextView(this); difference.setTextColor(getColor(android.R.color.darker_gray));
        difference.setPadding(0, pad / 3, 0, pad / 3); form.addView(difference);
        Runnable updateDifference = () -> {
            JsonObject selectedLot = lots.get(spinner.getSelectedItemPosition());
            String actualText = quantity.getText().toString().trim();
            if (actualText.isEmpty()) {
                difference.setText("Số lượng sổ sách: " + value(selectedLot, "so_luong_con") + " · Nhập số thực tế để xem chênh lệch.");
                return;
            }
            try {
                int delta = Integer.parseInt(actualText) - selectedLot.get("so_luong_con").getAsInt();
                difference.setText("Sổ sách: " + value(selectedLot, "so_luong_con") + " · Chênh lệch dự kiến: "
                        + (delta > 0 ? "+" : "") + delta);
            } catch (NumberFormatException invalid) {
                difference.setText("Nhập số nguyên không âm để xem chênh lệch.");
            }
        };
        quantity.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) { }
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) { updateDifference.run(); }
            @Override public void afterTextChanged(Editable s) { }
        });
        spinner.setOnItemSelectedListener(new android.widget.AdapterView.OnItemSelectedListener() {
            @Override public void onItemSelected(android.widget.AdapterView<?> parent, View view, int position, long id) { updateDifference.run(); }
            @Override public void onNothingSelected(android.widget.AdapterView<?> parent) { }
        });
        activeForm = form; activeLotSpinner = spinner; activeQuantity = quantity;
        activeReason = reason; activeUpdateStock = updateStock;
        TextView note = new TextView(this); note.setText("Nếu bỏ chọn, phiếu lệch sẽ chờ duyệt và tồn kho giữ nguyên.");
        note.setTextColor(getColor(android.R.color.darker_gray)); form.addView(note);
        ScrollView scroll = new ScrollView(this); scroll.addView(form);
        AlertDialog dialog = new MaterialAlertDialogBuilder(this).setTitle("Tạo phiếu kiểm kê").setView(scroll)
                .setNegativeButton("Hủy", null).setPositiveButton("Ghi nhận", null).create();
        dialog.setOnDismissListener(ignored -> {
            activeForm = null; activeLotSpinner = null; activeQuantity = null;
            activeReason = null; activeUpdateStock = null;
        });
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
                    dialog.dismiss();
                    JsonObject result = r.body();
                    if (result == null) { toast("Đã gửi phiếu kiểm kê. Tải lại lịch sử để xem kết quả."); load(); return; }
                    new MaterialAlertDialogBuilder(StocktakeActivity.this)
                            .setTitle("Đã ghi nhận kiểm kê")
                            .setMessage("Số lượng sổ sách: " + value(result, "so_luong_he_thong")
                                    + "\nSố lượng thực tế: " + value(result, "so_luong_thuc_te")
                                    + "\nChênh lệch: " + value(result, "chenh_lech")
                                    + "\nTrạng thái: " + value(result, "trang_thai"))
                            .setPositiveButton("Đóng", null).show();
                    load();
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
            JsonObject row = visibleRows.get(position); h.name.setText(value(row, "ma_kiem_ke") + " · " + value(row, "ten_san_pham"));
            h.details.setText("Lô: " + value(row, "ma_lo") + "\nSổ sách: " + value(row, "so_luong_he_thong")
                    + " · Thực tế: " + value(row, "so_luong_thuc_te") + " · Chênh lệch: " + value(row, "chenh_lech")
                    + "\nTrạng thái: " + value(row, "trang_thai") + " · Ngày: " + value(row, "ngay_kiem_ke"));
        }
        @Override public int getItemCount() { return visibleRows.size(); }
    }
    @Override protected void onDestroy() {
        if (listCall != null) listCall.cancel(); if (lotCall != null) lotCall.cancel();
        if (saveCall != null) saveCall.cancel(); super.onDestroy();
    }
}
