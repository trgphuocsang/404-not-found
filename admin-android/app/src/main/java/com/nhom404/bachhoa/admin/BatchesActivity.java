package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.widget.ScrollView;
import android.text.InputType;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ArrayAdapter;
import android.widget.Button;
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
import com.nhom404.bachhoa.admin.model.Product;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.ui.ContentStateView;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class BatchesActivity extends AppCompatActivity {
    private final List<JsonObject> rows = new ArrayList<>();
    private final List<JsonObject> visibleRows = new ArrayList<>();
    private final List<JsonObject> products = new ArrayList<>();
    private final List<JsonObject> suppliers = new ArrayList<>();
    private RecyclerView list;
    private ContentStateView state;
    private BatchAdapter adapter;
    private Call<List<JsonObject>> listCall;
    private Call<List<Product>> productCall;
    private Call<List<JsonObject>> supplierCall;
    private Call<JsonObject> saveCall;
    private Bundle pendingFormRestore;
    private View activeForm;
    private Spinner activeProductSpinner;
    private Spinner activeSupplierSpinner;
    private Button activeProductPicker;
    private int selectedProductIndex = -1;

    @Override protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_batches);
        findViewById(R.id.batchesBack).setOnClickListener(v -> finish());
        findViewById(R.id.batchesAdd).setOnClickListener(v -> openForm(null));
        state = new ContentStateView(findViewById(R.id.stateContainer));
        list = findViewById(R.id.batchesList);
        list.setLayoutManager(new LinearLayoutManager(this));
        HeaderScrollBehavior.attach(list, findViewById(R.id.batchesHeader));
        adapter = new BatchAdapter();
        list.setAdapter(adapter);
        EditText search = findViewById(R.id.batchesSearch);
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) { }
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) { applySearch(s.toString()); }
            @Override public void afterTextChanged(Editable s) { }
        });
        loadLots();
        if (savedInstanceState != null && savedInstanceState.getBoolean("lot_form_open")) {
            openForm(savedInstanceState);
        }
    }


    @Override protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        if (activeForm == null && pendingFormRestore != null) {
            outState.putAll(pendingFormRestore);
            return;
        }
        if (activeForm == null) return;
        outState.putBoolean("lot_form_open", true);
        outState.putInt("lot_product_position", selectedProductIndex);
        outState.putInt("lot_supplier_position", activeSupplierSpinner.getSelectedItemPosition());
        saveText(outState, activeForm, "Số lượng nhập", "lot_quantity");
        saveText(outState, activeForm, "Giá nhập mỗi đơn vị", "lot_cost");
        saveText(outState, activeForm, "Ngày sản xuất (YYYY-MM-DD, tùy chọn)", "lot_manufactured");
        saveText(outState, activeForm, "Hạn sử dụng (YYYY-MM-DD)", "lot_expiry");
        saveText(outState, activeForm, "Ghi chú (tùy chọn)", "lot_note");
    }

    private void saveText(Bundle state, View form, String hint, String key) {
        TextInputLayout box = form.findViewWithTag(hint);
        if (box != null && box.getEditText() != null) state.putString(key, box.getEditText().getText().toString());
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
                rows.clear(); rows.addAll(response.body()); applySearch(
                        ((EditText) findViewById(R.id.batchesSearch)).getText().toString());
            }
            @Override public void onFailure(Call<List<JsonObject>> call, Throwable error) {
                if (!call.isCanceled() && !inactive()) state.showError(() -> loadLots());
            }
        });
    }

    private void applySearch(String query) {
        String needle = query == null ? "" : query.trim().toLowerCase(java.util.Locale.ROOT);
        visibleRows.clear();
        for (JsonObject row : rows) {
            String searchable = (text(row, "ma_lo") + " " + text(row, "ten_san_pham") + " "
                    + text(row, "ten_ncc") + " " + text(row, "trang_thai")).toLowerCase(java.util.Locale.ROOT);
            if (searchable.contains(needle)) visibleRows.add(row);
        }
        adapter.notifyDataSetChanged();
        if (visibleRows.isEmpty()) { list.setVisibility(View.GONE); state.showEmpty(); }
        else { state.hide(); list.setVisibility(View.VISIBLE); }
    }

    private void openForm(Bundle restore) {
        pendingFormRestore = restore;
        loadSuppliersAndShowForm(pendingFormRestore);
    }

    private void loadSuppliersAndShowForm(Bundle restore) {
        if (supplierCall != null) supplierCall.cancel();
        supplierCall = ApiClient.getApiService(this).getSuppliers();
        supplierCall.enqueue(new Callback<List<JsonObject>>() {
            @Override public void onResponse(Call<List<JsonObject>> call, Response<List<JsonObject>> response) {
                if (call.isCanceled() || inactive()) return;
                if (!response.isSuccessful() || response.body() == null || response.body().isEmpty()) {
                    toast("Không tải được nhà cung cấp."); return;
                }
                suppliers.clear(); suppliers.addAll(response.body()); showForm(pendingFormRestore);
                pendingFormRestore = null;
            }
            @Override public void onFailure(Call<List<JsonObject>> call, Throwable error) {
                if (!call.isCanceled() && !inactive()) toast("Không tải được nhà cung cấp. Hãy thử lại.");
            }
        });
    }

    private void showForm(Bundle restore) {
        LinearLayout form = new LinearLayout(this); form.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(22 * getResources().getDisplayMetrics().density); form.setPadding(pad, pad, pad, pad);
        Spinner productSpinner = new Spinner(this); Spinner supplierSpinner = new Spinner(this);
        activeProductSpinner = productSpinner;
        activeSupplierSpinner = supplierSpinner;
        loadAllProducts();
        List<String> supplierNames = new ArrayList<>();
        for (JsonObject s : suppliers) supplierNames.add(s.get("ten_ncc").getAsString());
        productSpinner.setVisibility(View.GONE);
        Button productPicker = new Button(this);
        activeProductPicker = productPicker;
        supplierSpinner.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, supplierNames));
        form.addView(label("Nhà cung cấp (chọn trước)")); form.addView(supplierSpinner);
        form.addView(label("Sản phẩm")); form.addView(productPicker);
        supplierSpinner.setOnItemSelectedListener(new android.widget.AdapterView.OnItemSelectedListener() {
            @Override public void onItemSelected(android.widget.AdapterView<?> parent, View view, int position, long id) {
                selectedProductIndex = -1;
                productPicker.setText(products.isEmpty() ? "Đang tải sản phẩm..." : "Chọn sản phẩm");
                productPicker.setEnabled(position >= 0 && !products.isEmpty());
            }
            @Override public void onNothingSelected(android.widget.AdapterView<?> parent) {
                selectedProductIndex = -1; productPicker.setText("Chọn nhà cung cấp trước"); productPicker.setEnabled(false);
            }
        });
        productPicker.setEnabled(false);
        productPicker.setOnClickListener(v -> {
            if (products.isEmpty()) { loadAllProducts(); return; }
            showProductPicker(productPicker);
        });
        EditText quantity = field(form, "Số lượng nhập", InputType.TYPE_CLASS_NUMBER);
        EditText cost = field(form, "Giá nhập mỗi đơn vị", InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_DECIMAL);
        EditText manufactured = field(form, "Ngày sản xuất (YYYY-MM-DD, tùy chọn)", InputType.TYPE_CLASS_TEXT);
        EditText expiry = field(form, "Hạn sử dụng (YYYY-MM-DD)", InputType.TYPE_CLASS_TEXT);
        EditText note = field(form, "Ghi chú (tùy chọn)", InputType.TYPE_CLASS_TEXT);
        restoreText(restore, quantity, "lot_quantity"); restoreText(restore, cost, "lot_cost");
        restoreText(restore, manufactured, "lot_manufactured"); restoreText(restore, expiry, "lot_expiry");
        restoreText(restore, note, "lot_note");
        if (restore != null) {
            setSpinnerPosition(supplierSpinner, restore.getInt("lot_supplier_position", 0));
        }
        activeForm = form;
        ScrollView scroll = new ScrollView(this); scroll.addView(form);
        AlertDialog dialog = new MaterialAlertDialogBuilder(this).setTitle("Nhập hàng theo lô").setView(scroll)
                .setNegativeButton("Hủy", null).setPositiveButton("Lưu phiếu nhập", null).create();
        dialog.setOnDismissListener(ignored -> {
            activeForm = null; activeProductSpinner = null; activeSupplierSpinner = null;
        });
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
            if (selectedProductIndex < 0 || selectedProductIndex >= products.size()) { toast("Hãy chọn sản phẩm."); return; }
            JsonObject body = new JsonObject(); body.addProperty("sanPhamId", products.get(selectedProductIndex).get("id").getAsInt());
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

    private void loadProductsForSupplier(int supplierId) {
        if (productCall != null) productCall.cancel();
        if (activeProductPicker == null) return;
        activeProductPicker.setEnabled(false);
        activeProductPicker.setText("Đang tải sản phẩm...");
        productCall = ApiClient.getApiService(this).getProducts(null, 200, 0);
        productCall.enqueue(new Callback<List<Product>>() {
            @Override public void onResponse(Call<List<Product>> call, Response<List<Product>> response) {
                if (call.isCanceled() || inactive() || activeProductPicker == null) return;
                products.clear();
                if (response.isSuccessful() && response.body() != null) {
                    for (Product p : response.body()) {
                        JsonObject row = new JsonObject(); row.addProperty("id", p.getId()); row.addProperty("name", p.getName());
                        products.add(row);
                    }
                }
                activeProductPicker.setEnabled(!products.isEmpty());
                activeProductPicker.setText(products.isEmpty() ? "Không có sản phẩm" : "Chọn sản phẩm");
            }
            @Override public void onFailure(Call<List<Product>> call, Throwable error) {
                if (!call.isCanceled() && !inactive() && activeProductPicker != null) {
                    activeProductPicker.setText("Không tải được sản phẩm · chạm để thử lại");
                    activeProductPicker.setEnabled(true);
                }
            }
        });
    }

    private void loadAllProducts() {
        if (productCall != null) productCall.cancel();
        productCall = ApiClient.getApiService(this).getProducts(null, 200, 0);
        productCall.enqueue(new Callback<List<Product>>() {
            @Override public void onResponse(Call<List<Product>> call, Response<List<Product>> response) {
                if (call.isCanceled() || inactive() || activeProductPicker == null) return;
                products.clear();
                if (response.isSuccessful() && response.body() != null) for (Product p : response.body()) {
                    JsonObject row = new JsonObject(); row.addProperty("id", p.getId()); row.addProperty("name", p.getName()); products.add(row);
                }
                activeProductPicker.setEnabled(!products.isEmpty() && activeSupplierSpinner != null
                        && activeSupplierSpinner.getSelectedItemPosition() >= 0);
                activeProductPicker.setText(products.isEmpty() ? "Không có sản phẩm" : "Chọn sản phẩm");
            }
            @Override public void onFailure(Call<List<Product>> call, Throwable error) {
                if (!call.isCanceled() && !inactive() && activeProductPicker != null) {
                    activeProductPicker.setText("Không tải được sản phẩm · chạm để thử lại");
                }
            }
        });
    }

    private void showProductPicker(Button picker) {
        List<String> names = new ArrayList<>();
        for (JsonObject product : products) names.add(product.get("name").getAsString());
        String[] options = names.toArray(new String[0]);
        new MaterialAlertDialogBuilder(this)
                .setTitle("Chọn sản phẩm")
                .setItems(options, (dialog, position) -> {
                    selectedProductIndex = position;
                    picker.setText(options[position]);
                })
                .setNegativeButton("Đóng", null)
                .show();
    }

    private void restoreText(Bundle state, EditText field, String key) {
        if (state != null && state.containsKey(key)) field.setText(state.getString(key));
    }

    private void setSpinnerPosition(Spinner spinner, int position) {
        if (position >= 0 && position < spinner.getCount()) spinner.setSelection(position);
    }

    private TextView label(String text) { TextView view = new TextView(this); view.setText(text); view.setTextSize(14); view.setPadding(0, 10, 0, 2); return view; }
    private EditText field(LinearLayout parent, String hint, int type) {
        TextInputLayout box = new TextInputLayout(this); box.setHint(hint); box.setTag(hint);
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
            JsonObject row = visibleRows.get(position); h.name.setText(text(row, "ma_lo") + " · " + text(row, "ten_san_pham"));
            h.details.setText("Còn: " + text(row, "so_luong_con") + " " + text(row, "don_vi_tinh")
                    + "\nNhà cung cấp: " + text(row, "ten_ncc") + "\nHạn dùng: " + dateOnly(text(row, "han_su_dung"))
                    + "\nTrạng thái: " + statusLabel(text(row, "trang_thai")));
            h.itemView.setOnClickListener(v -> showLotDetails(row));
        }
        @Override public int getItemCount() { return visibleRows.size(); }
    }

    private void showLotDetails(JsonObject row) {
        LinearLayout content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        int pad = Math.round(16 * getResources().getDisplayMetrics().density);
        content.setPadding(pad, pad / 2, pad, 0);

        TextView productTitle = new TextView(this);
        productTitle.setText(text(row, "ten_san_pham"));
        productTitle.setTextSize(18);
        productTitle.setTypeface(null, android.graphics.Typeface.BOLD);
        productTitle.setTextColor(android.graphics.Color.rgb(32, 27, 36));
        content.addView(productTitle);

        TextView batchCode = new TextView(this);
        batchCode.setText("Mã lô  " + text(row, "ma_lo"));
        batchCode.setTextSize(14);
        batchCode.setTextColor(android.graphics.Color.rgb(103, 80, 164));
        LinearLayout.LayoutParams codeParams = new LinearLayout.LayoutParams(-1, -2);
        codeParams.bottomMargin = pad / 2;
        content.addView(batchCode, codeParams);

        LinearLayout table = new LinearLayout(this);
        table.setOrientation(LinearLayout.VERTICAL);
        String[][] values = {
                {"Số lượng nhập", text(row, "so_luong_nhap") + " " + text(row, "don_vi_tinh")},
                {"Số lượng còn", text(row, "so_luong_con") + " " + text(row, "don_vi_tinh")},
                {"Giá nhập", text(row, "gia_nhap")},
                {"Nhà cung cấp", text(row, "ten_ncc")},
                {"Ngày nhập", dateOnly(text(row, "ngay_nhap"))},
                {"Ngày sản xuất", dateOnly(text(row, "ngay_san_xuat"))},
                {"Hạn sử dụng", dateOnly(text(row, "han_su_dung"))},
                {"Trạng thái", statusLabel(text(row, "trang_thai"))},
                {"Ghi chú", text(row, "ghi_chu")}
        };
        for (int i = 0; i < values.length; i++) {
            LinearLayout line = new LinearLayout(this);
            line.setGravity(android.view.Gravity.CENTER_VERTICAL);
            line.setPadding(pad / 2, pad / 3, pad / 2, pad / 3);
            if (i % 2 == 0) line.setBackgroundColor(android.graphics.Color.rgb(246, 243, 249));
            TextView key = new TextView(this);
            key.setText(values[i][0]); key.setTextSize(14);
            key.setTextColor(android.graphics.Color.rgb(90, 86, 96));
            TextView value = new TextView(this);
            value.setText(values[i][1]); value.setTextSize(14);
            value.setGravity(android.view.Gravity.END);
            value.setTextColor(android.graphics.Color.rgb(32, 27, 36));
            line.addView(key, new LinearLayout.LayoutParams(0, -2, 0.42f));
            line.addView(value, new LinearLayout.LayoutParams(0, -2, 0.58f));
            table.addView(line, new LinearLayout.LayoutParams(-1, -2));
        }
        content.addView(table);
        ScrollView scroll = new ScrollView(this);
        scroll.addView(content);
        new MaterialAlertDialogBuilder(this).setTitle("Chi tiết lô hàng")
                .setView(scroll).setPositiveButton("Đóng", null).show();
    }

    private String dateOnly(String value) {
        if (value == null || value.equals("—")) return value;
        int separator = value.indexOf('T');
        if (separator < 0) separator = value.indexOf(' ');
        return separator > 0 ? value.substring(0, separator) : value;
    }

    private String statusLabel(String status) {
        switch (status) {
            case "CON_HANG": return "Còn hàng";
            case "HET_HANG": return "Hết hàng";
            case "HET_HAN": return "Hết hạn";
            case "DA_HUY": return "Đã hủy";
            default: return status;
        }
    }

    @Override protected void onDestroy() {
        if (listCall != null) listCall.cancel(); if (productCall != null) productCall.cancel();
        if (supplierCall != null) supplierCall.cancel(); if (saveCall != null) saveCall.cancel(); super.onDestroy();
    }
}
