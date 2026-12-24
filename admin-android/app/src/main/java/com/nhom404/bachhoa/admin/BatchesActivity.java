package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.text.InputType;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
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

public class BatchesActivity extends AppCompatActivity {
    private final List<JsonObject> rows = new ArrayList<>();
    private final List<JsonObject> products = new ArrayList<>();
    private final List<JsonObject> suppliers = new ArrayList<>();
    private RecyclerView list;
    private ContentStateView state;
    private BatchAdapter adapter;
    private Call<List<JsonObject>> listCall;
    private Call<List<JsonObject>> productCall;
    private Call<List<JsonObject>> supplierCall;
    private Call<JsonObject> saveCall;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_batches);
        findViewById(R.id.batchesBack).setOnClickListener(v -> finish());
        findViewById(R.id.batchesAdd).setOnClickListener(v -> openForm());
        state = new ContentStateView(findViewById(R.id.stateContainer));
        list = findViewById(R.id.batchesList);
        list.setLayoutManager(new LinearLayoutManager(this));
        adapter = new BatchAdapter();
        list.setAdapter(adapter);
        loadLots();
    }

    private boolean inactive() { return isFinishing() || isDestroyed(); }

    private void loadLots() {
        if (listCall != null) listCall.cancel();
        list.setVisibility(View.GONE);
        state.showLoading();
        listCall = ApiClient.getApiService(this).getLots();
        listCall.enqueue(new Callback<List<JsonObject>>() {
            @Override public void onResponse(Call<List<JsonObject>> call, Response<List<JsonObject>> response) {
                if (call.isCanceled() || inactive()) return;
                if (!response.isSuccessful() || response.body() == null) {
                    state.showError(() -> loadLots()); return;
                }
                rows.clear(); rows.addAll(response.body()); adapter.notifyDataSetChanged();
                if (rows.isEmpty()) { state.showEmpty(); return; }
                state.hide(); list.setVisibility(View.VISIBLE);
            }
            @Override public void onFailure(Call<List<JsonObject>> call, Throwable error) {
                if (!call.isCanceled() && !inactive()) state.showError(() -> loadLots());
            }
        });
    }

    private void openForm() {
        if (productCall != null) productCall.cancel();
        productCall = ApiClient.getApiService(this).getProducts(null, 200, 0);
        productCall.enqueue(new Callback<List<com.nhom404.bachhoa.admin.model.Product>>() {
            @Override public void onResponse(Call<List<com.nhom404.bachhoa.admin.model.Product>> call,
                                             Response<List<com.nhom404.bachhoa.admin.model.Product>> response) {
                if (call.isCanceled() || inactive()) return;
                if (!response.isSuccessful() || response.body() == null || response.body().isEmpty()) {
                    toast("Không tải được danh sách sản phẩm."); return;
                }
                products.clear();
                for (com.nhom404.bachhoa.admin.model.Product p : response.body()) {
                    JsonObject row = new JsonObject(); row.addProperty("id", p.getId()); row.addProperty("name", p.getName());
                    products.add(row);
                }
                loadSuppliersAndShowForm();
            }
            @Override public void onFailure(Call<List<com.nhom404.bachhoa.admin.model.Product>> call, Throwable error) {
                if (!call.isCanceled() && !inactive()) toast("Không tải được sản phẩm. Hãy thử lại.");
            }
        });
    }

    private void loadSuppliersAndShowForm() {
        if (supplierCall != null) supplierCall.cancel();
        supplierCall = ApiClient.getApiService(this).getSuppliers();
        supplierCall.enqueue(new Callback<List<JsonObject>>() {
            @Override public void onResponse(Call<List<JsonObject>> call, Response<List<JsonObject>> response) {
                if (call.isCanceled() || inactive()) return;
                if (!response.isSuccessful() || response.body() == null || response.body().isEmpty()) {
                    toast("Không tải được nhà cung cấp."); return;
                }
                suppliers.clear(); suppliers.addAll(response.body()); showForm();
            }
            @Override public void onFailure(Call<List<JsonObject>> call, Throwable error) {
                if (!call.isCanceled() && !inactive()) toast("Không tải được nhà cung cấp. Hãy thử lại.");
            }
        });
    }

    private void showForm() {
        LinearLayout form = new LinearLayout(this); form.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(22 * getResources().getDisplayMetrics().density); form.setPadding(pad, pad, pad, pad);
        Spinner productSpinner = new Spinner(this); Spinner supplierSpinner = new Spinner(this);
        List<String> productNames = new ArrayList<>();
        for (JsonObject p : products) productNames.add(p.get("name").getAsString());
        List<String> supplierNames = new ArrayList<>();
        for (JsonObject s : suppliers) supplierNames.add(s.get("ten_ncc").getAsString());
        productSpinner.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, productNames));
        supplierSpinner.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, supplierNames));
        form.addView(label("Sản phẩm")); form.addView(productSpinner); form.addView(label("Nhà cung cấp")); form.addView(supplierSpinner);
        EditText quantity = field(form, "Số lượng nhập", InputType.TYPE_CLASS_NUMBER);
        EditText cost = field(form, "Giá nhập mỗi đơn vị", InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_DECIMAL);
        EditText manufactured = field(form, "Ngày sản xuất (YYYY-MM-DD, tùy chọn)", InputType.TYPE_CLASS_TEXT);
        EditText expiry = field(form, "Hạn sử dụng (YYYY-MM-DD)", InputType.TYPE_CLASS_TEXT);
        EditText note = field(form, "Ghi chú (tùy chọn)", InputType.TYPE_CLASS_TEXT);
        AlertDialog dialog = new MaterialAlertDialogBuilder(this).setTitle("Nhập hàng theo lô").setView(form)
                .setNegativeButton("Hủy", null).setPositiveButton("Lưu phiếu nhập", null).create();
        dialog.setOnShowListener(ignored -> dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            String qtyText = quantity.getText().toString().trim(); String costText = cost.getText().toString().trim();
            String expiryText = expiry.getText().toString().trim();
            int qty; double price;
            try { qty = Integer.parseInt(qtyText); price = Double.parseDouble(costText); }
            catch (NumberFormatException bad) { toast("Số lượng và giá nhập phải là số hợp lệ."); return; }
            if (qty <= 0 || price < 0 || !expiryText.matches("\\d{4}-\\d{2}-\\d{2}")) {
                toast("Nhập số lượng lớn hơn 0, giá không âm và hạn dùng đúng YYYY-MM-DD."); return;
            }
            String made = manufactured.getText().toString().trim();
            if (!made.isEmpty() && !made.matches("\\d{4}-\\d{2}-\\d{2}")) { toast("Ngày sản xuất phải theo YYYY-MM-DD."); return; }
            JsonObject body = new JsonObject(); body.addProperty("sanPhamId", products.get(productSpinner.getSelectedItemPosition()).get("id").getAsInt());
            body.addProperty("nhaCungCapId", suppliers.get(supplierSpinner.getSelectedItemPosition()).get("id").getAsInt());
            body.addProperty("soLuongNhap", qty); body.addProperty("giaNhap", price); body.addProperty("hanSuDung", expiryText);
            if (!made.isEmpty()) body.addProperty("ngaySanXuat", made);
            String noteText = note.getText().toString().trim(); if (!noteText.isEmpty()) body.addProperty("ghiChu", noteText);
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(false);
            saveCall = ApiClient.getApiService(this).createLot(body);
            saveCall.enqueue(new Callback<JsonObject>() {
                @Override public void onResponse(Call<JsonObject> c, Response<JsonObject> r) {
                    if (c.isCanceled() || inactive()) return;
                    if (!r.isSuccessful()) { dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true); toast("Không tạo được lô (HTTP " + r.code() + ")."); return; }
                    dialog.dismiss(); toast("Đã tạo phiếu nhập lô."); loadLots();
                }
                @Override public void onFailure(Call<JsonObject> c, Throwable e) {
                    if (!c.isCanceled() && !inactive()) { dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true); toast("Chưa nhận được kết quả. Tải lại danh sách lô trước khi thử lại."); }
                }
            });
        }));
        dialog.show();
    }

    private TextView label(String text) { TextView view = new TextView(this); view.setText(text); view.setTextSize(14); view.setPadding(0, 10, 0, 2); return view; }
    private EditText field(LinearLayout parent, String hint, int type) {
        TextInputLayout box = new TextInputLayout(this, null, com.google.android.material.R.attr.textInputOutlinedStyle); box.setHint(hint);
        TextInputEditText input = new TextInputEditText(box.getContext()); input.setInputType(type); box.addView(input);
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        lp.topMargin = Math.round(8 * getResources().getDisplayMetrics().density); parent.addView(box, lp); return input;
    }
    private String text(JsonObject row, String key) { return row.has(key) && !row.get(key).isJsonNull() ? row.get(key).getAsString() : "—"; }
    private void toast(String message) { Toast.makeText(this, message, Toast.LENGTH_LONG).show(); }

    private class BatchAdapter extends RecyclerView.Adapter<BatchAdapter.Holder> {
        class Holder extends RecyclerView.ViewHolder { TextView name, details; Holder(View v) { super(v); name = v.findViewById(R.id.batchName); details = v.findViewById(R.id.batchDetails); } }
        @NonNull @Override public Holder onCreateViewHolder(@NonNull ViewGroup parent, int type) {
            return new Holder(LayoutInflater.from(parent.getContext()).inflate(R.layout.item_batch, parent, false));
        }
        @Override public void onBindViewHolder(@NonNull Holder h, int position) {
            JsonObject row = rows.get(position); h.name.setText(text(row, "ma_lo") + " · " + text(row, "ten_san_pham"));
            h.details.setText("Còn: " + text(row, "so_luong_con") + " " + text(row, "don_vi_tinh")
                    + "\nNhà cung cấp: " + text(row, "ten_ncc") + "\nHạn dùng: " + text(row, "han_su_dung")
                    + "\nTrạng thái: " + text(row, "trang_thai"));
        }
        @Override public int getItemCount() { return rows.size(); }
    }

    @Override protected void onDestroy() {
        if (listCall != null) listCall.cancel(); if (productCall != null) productCall.cancel();
        if (supplierCall != null) supplierCall.cancel(); if (saveCall != null) saveCall.cancel(); super.onDestroy();
    }
}
