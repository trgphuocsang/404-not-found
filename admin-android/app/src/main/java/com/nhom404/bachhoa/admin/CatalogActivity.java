package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.graphics.drawable.GradientDrawable;
import android.util.Patterns;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.google.gson.JsonObject;
import com.google.gson.JsonParser;
import com.google.android.material.color.MaterialColors;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.android.material.textfield.TextInputLayout;
import com.google.android.material.textfield.TextInputEditText;
import com.nhom404.bachhoa.admin.ui.ContentStateView;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

/** Shared list and form UI for category and supplier management. */
public abstract class CatalogActivity extends AppCompatActivity {
    protected static class Field {
        final String key;
        final String label;
        final boolean required;
        final int maxLength;
        final int inputType;

        protected Field(String key, String label, boolean required, int maxLength, int inputType) {
            this.key = key;
            this.label = label;
            this.required = required;
            this.maxLength = maxLength;
            this.inputType = inputType;
        }
    }

    protected abstract String screenTitle();
    protected abstract String inactiveStatus();
    protected abstract Field[] fields();
    protected abstract String rowTitle(JsonObject item);
    protected abstract String rowDetails(JsonObject item);
    protected abstract Call<List<JsonObject>> fetch();
    protected abstract Call<JsonObject> create(JsonObject body);
    protected abstract Call<JsonObject> update(int id, JsonObject body);
    protected abstract Call<JsonObject> remove(int id);

    protected String value(JsonObject item, String key) {
        if (item == null || !item.has(key) || item.get(key).isJsonNull()) return "";
        return item.get(key).getAsString();
    }

    private ContentStateView state;
    private RecyclerView list;
    private RowsAdapter adapter;
    private Call<List<JsonObject>> listCall;
    private Call<JsonObject> mutationCall;
    private boolean saving;
    private AlertDialog formDialog;
    private EditText[] formInputs;
    private CheckBox formActive;
    private JsonObject formItem;

    private static final String STATE_FORM_OPEN = "catalog_form_open";
    private static final String STATE_FORM_ITEM = "catalog_form_item";
    private static final String STATE_FORM_VALUES = "catalog_form_values";
    private static final String STATE_FORM_ACTIVE = "catalog_form_active";

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_catalog);
        ((TextView) findViewById(R.id.catalogTitle)).setText(screenTitle());
        ((TextView) findViewById(R.id.catalogSubtitle)).setText(
                this instanceof CategoryActivity
                        ? R.string.catalog_category_subtitle : R.string.catalog_supplier_subtitle);
        ((TextView) findViewById(R.id.catalogAdd)).setText(
                this instanceof CategoryActivity ? R.string.catalog_add_category : R.string.catalog_add_supplier);
        findViewById(R.id.catalogBack).setOnClickListener(v -> finish());
        findViewById(R.id.catalogAdd).setOnClickListener(v -> showForm(null));
        state = new ContentStateView(findViewById(R.id.stateContainer));
        list = findViewById(R.id.catalogList);
        list.setClipToPadding(false);
        list.setLayoutManager(new LinearLayoutManager(this));
        HeaderScrollBehavior.attach(list, findViewById(R.id.catalogHeader));
        adapter = new RowsAdapter();
        list.setAdapter(adapter);
        EditText search = findViewById(R.id.catalogSearch);
        search.addTextChangedListener(new TextWatcher() {
            @Override public void beforeTextChanged(CharSequence s, int start, int count, int after) { }
            @Override public void onTextChanged(CharSequence s, int start, int before, int count) { adapter.filter(s.toString()); }
            @Override public void afterTextChanged(Editable s) { }
        });
        load();
        if (savedInstanceState != null && savedInstanceState.getBoolean(STATE_FORM_OPEN)) {
            String savedItem = savedInstanceState.getString(STATE_FORM_ITEM);
            JsonObject item = savedItem == null || savedItem.isEmpty()
                    ? null : JsonParser.parseString(savedItem).getAsJsonObject();
            showForm(item, savedInstanceState.getStringArrayList(STATE_FORM_VALUES),
                    savedInstanceState.getBoolean(STATE_FORM_ACTIVE, true));
        }
    }


    private boolean inactive() {
        return isFinishing() || isDestroyed();
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private void load() {
        if (listCall != null) listCall.cancel();
        list.setVisibility(View.GONE);
        state.showLoading();
        listCall = fetch();
        listCall.enqueue(new Callback<List<JsonObject>>() {
            @Override
            public void onResponse(Call<List<JsonObject>> call, Response<List<JsonObject>> response) {
                if (call.isCanceled() || inactive()) return;
                if (!response.isSuccessful() || response.body() == null) {
                    state.showError(() -> load());
                    return;
                }
                adapter.replace(response.body());
            }

            @Override
            public void onFailure(Call<List<JsonObject>> call, Throwable error) {
                if (!call.isCanceled() && !inactive()) state.showError(() -> load());
            }
        });
    }

    private void showForm(JsonObject item) {
        showForm(item, null, item == null || "HOAT_DONG".equals(value(item, "trang_thai")));
    }

    private void showForm(JsonObject item, ArrayList<String> restoredValues, boolean restoredActive) {
        if (saving) return;
        Field[] specs = fields();
        EditText[] inputs = new EditText[specs.length];
        ScrollView scroll = new ScrollView(this);
        LinearLayout form = new LinearLayout(this);
        form.setOrientation(LinearLayout.VERTICAL);
        int padding = dp(24);
        form.setPadding(padding, padding, padding, padding);
        scroll.addView(form);
        for (int i = 0; i < specs.length; i++) {
            Field field = specs[i];
            TextInputLayout inputLayout = new TextInputLayout(this, null,
                    com.google.android.material.R.attr.textInputOutlinedStyle);
            inputLayout.setHint(field.label + (field.required ? " *" : ""));
            EditText input = new TextInputEditText(inputLayout.getContext());
            input.setInputType(field.inputType);
            input.setText(value(item, field.key));
            if (restoredValues != null && i < restoredValues.size()) {
                input.setText(restoredValues.get(i));
            }
            inputs[i] = input;
            LinearLayout.LayoutParams inputParams = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            inputParams.bottomMargin = dp(12);
            inputLayout.addView(input, new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));
            form.addView(inputLayout, inputParams);
        }
        CheckBox active = new CheckBox(this);
        active.setText(this instanceof SupplierActivity ? "Đang hợp tác" : "Đang hoạt động");
        active.setMinHeight(dp(48));
        active.setChecked(restoredValues == null
                ? item == null || "HOAT_DONG".equals(value(item, "trang_thai"))
                : restoredActive);
        form.addView(active);

        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle((item == null ? "Thêm " : "Sửa ") + screenTitle())
                .setView(scroll)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Lưu", null)
                .create();
        formDialog = dialog;
        formInputs = inputs;
        formActive = active;
        formItem = item;
        dialog.setOnDismissListener(ignored -> {
            if (formDialog == dialog) {
                formDialog = null;
                formInputs = null;
                formActive = null;
                formItem = null;
            }
        });
        dialog.setOnShowListener(ignored -> dialog.getButton(AlertDialog.BUTTON_POSITIVE)
                .setOnClickListener(v -> {
                    if (saving) return;
                    JsonObject body = new JsonObject();
                    for (int i = 0; i < specs.length; i++) {
                        Field field = specs[i];
                        String text = inputs[i].getText().toString().trim();
                        if (field.required && text.isEmpty()) {
                            inputs[i].setError("Vui lòng nhập " + field.label);
                            return;
                        }
                        if (field.maxLength > 0 && text.length() > field.maxLength) {
                            inputs[i].setError("Tối đa " + field.maxLength + " ký tự");
                            return;
                        }
                        if ("so_dien_thoai".equals(field.key) && !text.matches("[0-9]{10,11}")) {
                            inputs[i].setError("Số điện thoại phải gồm 10–11 chữ số");
                            return;
                        }
                        if ("email".equals(field.key) && !text.isEmpty()
                                && !Patterns.EMAIL_ADDRESS.matcher(text).matches()) {
                            inputs[i].setError("Email không hợp lệ");
                            return;
                        }
                        // Omit an empty code so the server can generate it on creation.
                        if (field.key.startsWith("ma_") && text.isEmpty()) {
                            if (item != null) {
                                inputs[i].setError("Mã không được để trống");
                                return;
                            }
                            continue;
                        }
                        body.addProperty(field.key, text);
                    }
                    body.addProperty("trang_thai", active.isChecked() ? "HOAT_DONG" : inactiveStatus());
                    int id = item == null ? 0 : item.get("id").getAsInt();
                    Call<JsonObject> call = item == null ? create(body) : update(id, body);
                    mutate(call, dialog, "Đã lưu dữ liệu");
                }));
        dialog.show();
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        if (formDialog != null && formDialog.isShowing() && formInputs != null) {
            outState.putBoolean(STATE_FORM_OPEN, true);
            if (formItem != null) outState.putString(STATE_FORM_ITEM, formItem.toString());
            ArrayList<String> values = new ArrayList<>();
            for (EditText input : formInputs) values.add(input.getText().toString());
            outState.putStringArrayList(STATE_FORM_VALUES, values);
            outState.putBoolean(STATE_FORM_ACTIVE, formActive != null && formActive.isChecked());
        }
        super.onSaveInstanceState(outState);
    }

    private void confirmDelete(JsonObject item) {
        if (saving) return;
        new MaterialAlertDialogBuilder(this)
                .setTitle("Xác nhận xóa")
                .setMessage("Bạn có chắc muốn xóa " + rowTitle(item) + "?")
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Xóa", (dialog, which) -> {
                    if (!saving) mutate(remove(item.get("id").getAsInt()), null, "Đã xóa dữ liệu");
                }).show();
    }

    private void mutate(Call<JsonObject> call, AlertDialog dialog, String success) {
        saving = true;
        mutationCall = call;
        if (dialog != null) {
            dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(false);
            dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(false);
            dialog.setCancelable(false);
        }
        call.enqueue(new Callback<JsonObject>() {
            private void release() {
                saving = false;
                if (dialog != null && dialog.isShowing()) {
                    dialog.getButton(AlertDialog.BUTTON_POSITIVE).setEnabled(true);
                    dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(true);
                    dialog.setCancelable(true);
                }
            }

            @Override
            public void onResponse(Call<JsonObject> request, Response<JsonObject> response) {
                if (inactive()) return;
                release();
                if (!response.isSuccessful()) {
                    String message = response.code() == 409
                            ? "Dữ liệu trùng hoặc đang được sử dụng. Vui lòng kiểm tra lại."
                            : "Không thực hiện được (HTTP " + response.code() + ").";
                    Toast.makeText(CatalogActivity.this, message, Toast.LENGTH_LONG).show();
                    return;
                }
                if (dialog != null) dialog.dismiss();
                Toast.makeText(CatalogActivity.this, success, Toast.LENGTH_SHORT).show();
                load();
            }

            @Override
            public void onFailure(Call<JsonObject> request, Throwable error) {
                if (inactive() || request.isCanceled()) return;
                release();
                if (dialog != null) dialog.dismiss();
                Toast.makeText(CatalogActivity.this,
                        "Chưa nhận được kết quả. Kiểm tra danh sách trước khi thử lại.",
                        Toast.LENGTH_LONG).show();
                load();
            }
        });
    }

    @Override
    protected void onDestroy() {
        if (listCall != null) listCall.cancel();
        if (mutationCall != null) mutationCall.cancel();
        super.onDestroy();
    }

    private class RowsAdapter extends RecyclerView.Adapter<RowsAdapter.Holder> {
        private final List<JsonObject> rows = new ArrayList<>();
        private final List<JsonObject> allRows = new ArrayList<>();

        void replace(List<JsonObject> data) {
            allRows.clear();
            allRows.addAll(data);
            filter(((EditText) findViewById(R.id.catalogSearch)).getText().toString());
        }

        void filter(String query) {
            String needle = query == null ? "" : query.trim().toLowerCase(java.util.Locale.ROOT);
            rows.clear();
            for (JsonObject item : allRows) {
                String searchable = (rowTitle(item) + " " + rowDetails(item) + " "
                        + value(item, "nguoi_lien_he") + " " + value(item, "email")).toLowerCase(java.util.Locale.ROOT);
                if (searchable.contains(needle)) rows.add(item);
            }
            notifyDataSetChanged();
            if (rows.isEmpty()) { list.setVisibility(View.GONE); state.showEmpty(); }
            else { state.hide(); list.setVisibility(View.VISIBLE); }
        }

        class Holder extends RecyclerView.ViewHolder {
            final TextView title;
            final TextView details;
            final TextView status;
            Holder(View view) {
                super(view);
                title = view.findViewById(R.id.catalogRowTitle);
                details = view.findViewById(R.id.catalogRowDetails);
                status = view.findViewById(R.id.catalogRowStatus);
            }
        }

        @NonNull
        @Override
        public Holder onCreateViewHolder(@NonNull ViewGroup parent, int type) {
            View view = LayoutInflater.from(parent.getContext())
                    .inflate(R.layout.item_catalog, parent, false);
            return new Holder(view);
        }

        @Override
        public void onBindViewHolder(@NonNull Holder holder, int position) {
            JsonObject item = rows.get(position);
            holder.title.setText(rowTitle(item));
            holder.details.setText(rowDetails(item));
            boolean active = "HOAT_DONG".equals(value(item, "trang_thai"));
            holder.status.setText(thisIsSupplier()
                    ? (active ? R.string.catalog_supplier_active : R.string.catalog_supplier_inactive)
                    : (active ? R.string.catalog_active : R.string.catalog_inactive));
            int background = MaterialColors.getColor(holder.status, active
                    ? com.google.android.material.R.attr.colorSecondaryContainer
                    : com.google.android.material.R.attr.colorSurfaceContainerHighest);
            int foreground = MaterialColors.getColor(holder.status, active
                    ? com.google.android.material.R.attr.colorOnSecondaryContainer
                    : com.google.android.material.R.attr.colorOnSurfaceVariant);
            GradientDrawable pill = new GradientDrawable();
            pill.setColor(background);
            pill.setCornerRadius(dp(24));
            holder.status.setBackground(pill);
            holder.status.setTextColor(foreground);
            holder.itemView.findViewById(R.id.catalogEdit).setOnClickListener(v -> showForm(item));
            holder.itemView.findViewById(R.id.catalogDelete).setOnClickListener(v -> confirmDelete(item));
        }

        @Override
        public int getItemCount() { return rows.size(); }
    }

    private boolean thisIsSupplier() {
        return this instanceof SupplierActivity;
    }
}

