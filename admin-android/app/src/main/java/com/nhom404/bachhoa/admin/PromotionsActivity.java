package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.text.TextUtils;
import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.widget.AdapterView;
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

import com.google.android.material.snackbar.Snackbar;
import com.nhom404.bachhoa.admin.network.ApiClient;

import java.util.ArrayList;
import java.util.List;

public class PromotionsActivity extends AppCompatActivity implements PromotionsAdapter.OnPromotionAction {

    private static final String TAG = "Nhom404_Promotions";
    private static final String STATE_DIALOG_OPEN = "state_dialog_open";
    private static final String STATE_EDIT_ID = "state_edit_id";
    private static final String STATE_EDIT_ACTIVE = "state_edit_active";
    private static final String STATE_DISCOUNT_TYPE = "state_discount_type";
    private static final String STATE_PRODUCT_ID = "state_product_id";
    private static final String STATE_NAME = "state_name";
    private static final String STATE_DISCOUNT = "state_discount";
    private static final String STATE_PRODUCT = "state_product";
    private static final String STATE_BATCH = "state_batch";
    private static final String STATE_REASON_POS = "state_reason_pos";
    private static final String STATE_START = "state_start";
    private static final String STATE_END = "state_end";

    private final String[] reasons = {
            Promotion.REASON_CAN_HAN,
            Promotion.REASON_XA_KHO,
            Promotion.REASON_KHAC
    };

    private PromotionRepository repository;
    private PromotionsAdapter adapter;
    private final List<Promotion.NearExpiryBatch> nearExpiryBatches = new ArrayList<>();
    private final List<Promotion> allPromotions = new ArrayList<>();
    private boolean showOngoing = true;

    private LinearLayout layoutLoading;
    private LinearLayout layoutState;
    private TextView tvStateMessage;
    private RecyclerView rvPromotions;

    private AlertDialog currentDialog;
    private String activeEditId;
    private boolean activeEditActive = true;
    private String activeDiscountType = "PHAN_TRAM";
    private String activeProductId = "";
    private EditText activeEdtName, activeEdtDiscount, activeEdtProduct, activeEdtBatch, activeEdtStart, activeEdtEnd;
    private Spinner activeSpReason;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_promotions);

        repository = new ApiPromotionRepository(ApiClient.getApiService(this));

        layoutLoading = findViewById(R.id.layoutLoading);
        layoutState = findViewById(R.id.layoutEmpty);
        tvStateMessage = findViewById(R.id.tvStatus);
        rvPromotions = findViewById(R.id.rvPromotions);
        com.google.android.material.button.MaterialButtonToggleGroup filter = findViewById(R.id.promotionFilter);
        filter.check(R.id.promotionOngoing);
        filter.addOnButtonCheckedListener((group, checkedId, isChecked) -> {
            if (!isChecked) return;
            showOngoing = checkedId == R.id.promotionOngoing;
            renderPromotionFilter();
        });

        Button btnBack = findViewById(R.id.btnBack);
        Button btnAdd = findViewById(R.id.btnAdd);
        Button btnRetry = findViewById(R.id.btnRetry);

        btnBack.setOnClickListener(v -> finish());
        btnAdd.setOnClickListener(v -> openFormDialog(null, null));
        btnRetry.setOnClickListener(v -> loadPromotions());

        rvPromotions.setLayoutManager(new LinearLayoutManager(this));
        adapter = new PromotionsAdapter(this);
        rvPromotions.setAdapter(adapter);

        loadNearExpiryFromTv4();
        loadPromotions();

        if (savedInstanceState != null && savedInstanceState.getBoolean(STATE_DIALOG_OPEN, false)) {
            openFormDialog(null, savedInstanceState);
        }
    }

    private void loadNearExpiryFromTv4() {
        repository.getNearExpiryBatchesFromTv4(new PromotionCallback<List<Promotion.NearExpiryBatch>>() {
            @Override
            public void onSuccess(List<Promotion.NearExpiryBatch> data) {
                nearExpiryBatches.clear();
                if (data != null) {
                    nearExpiryBatches.addAll(data);
                }
            }

            @Override
            public void onError(String message) {
                Log.w(TAG, "Khong lay duoc danh sach can han TV4: " + message);
            }
        });
    }

    private void loadPromotions() {
        layoutLoading.setVisibility(View.VISIBLE);
        layoutState.setVisibility(View.GONE);
        rvPromotions.setVisibility(View.GONE);

        repository.getPromotions(new PromotionCallback<List<Promotion>>() {
            @Override
            public void onSuccess(List<Promotion> data) {
                if (isFinishing() || isDestroyed()) return;
                layoutLoading.setVisibility(View.GONE);
                if (data == null || data.isEmpty()) {
                    allPromotions.clear();
                    layoutState.setVisibility(View.VISIBLE);
                    tvStateMessage.setText(showOngoing ? "Chưa có khuyến mãi đang diễn ra" : "Chưa có khuyến mãi đã kết thúc");
                } else {
                    allPromotions.clear();
                    allPromotions.addAll(data);
                    renderPromotionFilter();
                }
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                layoutLoading.setVisibility(View.GONE);
                layoutState.setVisibility(View.VISIBLE);
                tvStateMessage.setText("Lỗi mạng: " + message);
            }
        });
    }

    private void renderPromotionFilter() {
        List<Promotion> visible = new ArrayList<>();
        for (Promotion promotion : allPromotions) {
            if (promotion.isActive() == showOngoing) visible.add(promotion);
        }
        adapter.setItems(visible);
        if (visible.isEmpty()) {
            rvPromotions.setVisibility(View.GONE);
            layoutState.setVisibility(View.VISIBLE);
            tvStateMessage.setText(showOngoing ? "Chưa có khuyến mãi đang diễn ra" : "Chưa có khuyến mãi đã kết thúc");
        } else {
            layoutState.setVisibility(View.GONE);
            rvPromotions.setVisibility(View.VISIBLE);
        }
    }

    private void openFormDialog(Promotion editing, Bundle restoredState) {
        View view = LayoutInflater.from(this).inflate(R.layout.dialog_promotion_form, null);

        Spinner spNear = view.findViewById(R.id.spNearExpiry);
        EditText edtName = view.findViewById(R.id.edtPromoName);
        EditText edtDiscount = view.findViewById(R.id.edtDiscount);
        EditText edtProduct = view.findViewById(R.id.edtProductName);
        EditText edtBatch = view.findViewById(R.id.edtBatchId);
        Spinner spReason = view.findViewById(R.id.spReason);
        EditText edtStart = view.findViewById(R.id.edtStartDate);
        EditText edtEnd = view.findViewById(R.id.edtEndDate);

        activeEdtName = edtName;
        activeEdtDiscount = edtDiscount;
        activeEdtProduct = edtProduct;
        activeEdtBatch = edtBatch;
        activeSpReason = spReason;
        activeEdtStart = edtStart;
        activeEdtEnd = edtEnd;

        List<String> nearLabels = new ArrayList<>();
        nearLabels.add("-- Lấy nhanh từ hàng cận hạn (< 7 ngày) --");
        for (Promotion.NearExpiryBatch b : nearExpiryBatches) {
            nearLabels.add(b.getLabel());
        }
        spNear.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, nearLabels));
        spReason.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_spinner_dropdown_item, reasons));

        boolean isEditing = editing != null;
        if (restoredState != null) {
            activeEditId = restoredState.getString(STATE_EDIT_ID, null);
            activeEditActive = restoredState.getBoolean(STATE_EDIT_ACTIVE, true);
            activeDiscountType = restoredState.getString(STATE_DISCOUNT_TYPE, "PHAN_TRAM");
            activeProductId = restoredState.getString(STATE_PRODUCT_ID, "");
            isEditing = activeEditId != null;

            edtName.setText(restoredState.getString(STATE_NAME, ""));
            edtDiscount.setText(restoredState.getString(STATE_DISCOUNT, ""));
            edtProduct.setText(restoredState.getString(STATE_PRODUCT, ""));
            edtBatch.setText(restoredState.getString(STATE_BATCH, ""));
            spReason.setSelection(restoredState.getInt(STATE_REASON_POS, 0));
            edtStart.setText(restoredState.getString(STATE_START, "2026-12-23"));
            edtEnd.setText(restoredState.getString(STATE_END, "2026-12-30"));
        } else if (editing != null) {
            activeEditId = editing.getId();
            activeEditActive = editing.isActive();
            activeDiscountType = editing.getDiscountType() != null ? editing.getDiscountType() : "PHAN_TRAM";
            activeProductId = editing.getProductId() != null ? editing.getProductId() : "";

            edtName.setText(editing.getName());
            edtDiscount.setText(String.valueOf(editing.getDiscountPercent()));
            edtProduct.setText(editing.getProductName());
            edtBatch.setText(editing.getBatchId() != null ? editing.getBatchId() : "");
            edtStart.setText(editing.getStartDate());
            edtEnd.setText(editing.getEndDate());
            for (int i = 0; i < reasons.length; i++) {
                if (reasons[i].equals(editing.getReason())) {
                    spReason.setSelection(i);
                    break;
                }
            }
        } else {
            activeEditId = null;
            activeEditActive = true;
            activeDiscountType = "PHAN_TRAM";
            activeProductId = "";
            edtStart.setText("2026-12-23");
            edtEnd.setText("2026-12-30");
        }

        final String editId = activeEditId;
        final boolean editActive = activeEditActive;
        final String discountType = activeDiscountType;
        final String[] selectedProductId = {activeProductId};

        spNear.setOnItemSelectedListener(new AdapterView.OnItemSelectedListener() {
            boolean first = true;

            @Override
            public void onItemSelected(AdapterView<?> parent, View v, int position, long id) {
                if (first) {
                    first = false;
                    return;
                }
                if (position > 0 && position <= nearExpiryBatches.size()) {
                    Promotion.NearExpiryBatch chosen = nearExpiryBatches.get(position - 1);
                    selectedProductId[0] = chosen.getProductId();
                    activeProductId = chosen.getProductId();
                    edtProduct.setText(chosen.getProductName());
                    edtBatch.setText(chosen.getBatchId());
                    edtEnd.setText(chosen.getExpiryDate());
                    spReason.setSelection(0);
                    if (TextUtils.isEmpty(edtName.getText().toString().trim())) {
                        edtName.setText("KM cận hạn - " + chosen.getProductName());
                    }
                    if (TextUtils.isEmpty(edtDiscount.getText().toString().trim())) {
                        edtDiscount.setText("25");
                    }
                }
            }

            @Override
            public void onNothingSelected(AdapterView<?> parent) { }
        });

        currentDialog = new AlertDialog.Builder(this)
                .setTitle(!isEditing ? "Tạo khuyến mãi" : "Sửa khuyến mãi")
                .setView(view)
                .setPositiveButton("Lưu", null)
                .setNegativeButton("Hủy", (d, w) -> clearDialogState())
                .setOnDismissListener(d -> clearDialogState())
                .create();

        final boolean finalIsEditing = isEditing;
        currentDialog.setOnShowListener(d -> currentDialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(v -> {
            String name = edtName.getText().toString().trim();
            String discountStr = edtDiscount.getText().toString().trim();
            String productName = edtProduct.getText().toString().trim();
            String batchId = edtBatch.getText().toString().trim();
            String reason = reasons[spReason.getSelectedItemPosition()];
            String start = edtStart.getText().toString().trim();
            String end = edtEnd.getText().toString().trim();

            if (TextUtils.isEmpty(name)) {
                edtName.setError("Nhập tên khuyến mãi");
                return;
            }
            if (TextUtils.isEmpty(discountStr)) {
                edtDiscount.setError("Nhập % giảm");
                return;
            }

            int discount;
            try {
                discount = Integer.parseInt(discountStr);
            } catch (NumberFormatException e) {
                edtDiscount.setError("Giá trị giảm không hợp lệ");
                return;
            }
            if (discount <= 0) {
                edtDiscount.setError("Giá trị giảm phải lớn hơn 0");
                return;
            }
            if ("PHAN_TRAM".equals(discountType) && discount > 90) {
                edtDiscount.setError("% giảm từ 1 đến 90");
                return;
            }
            if (TextUtils.isEmpty(productName)) {
                edtProduct.setError("Nhập tên sản phẩm áp dụng");
                return;
            }
            if (TextUtils.isEmpty(start) || TextUtils.isEmpty(end) || end.compareTo(start) < 0) {
                Toast.makeText(this, "Ngày bắt đầu / kết thúc không hợp lệ", Toast.LENGTH_SHORT).show();
                return;
            }

            if (!finalIsEditing) {
                Promotion created = new Promotion(
                        null, name, "PHAN_TRAM", discount, selectedProductId[0], productName,
                        batchId.isEmpty() ? null : batchId, reason, start, end, true
                );
                repository.createPromotion(created, new PromotionCallback<Promotion>() {
                    @Override
                    public void onSuccess(Promotion data) {
                        if (isFinishing() || isDestroyed()) return;
                        if (currentDialog != null) currentDialog.dismiss();
                        Snackbar.make(rvPromotions, "Đã tạo khuyến mãi " + data.getName(), Snackbar.LENGTH_SHORT).show();
                        loadPromotions();
                    }

                    @Override
                    public void onError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        Toast.makeText(PromotionsActivity.this, "Lỗi: " + message, Toast.LENGTH_SHORT).show();
                    }
                });
            } else {
                Promotion updated = new Promotion(
                        editId, name, discountType, discount, selectedProductId[0], productName,
                        batchId.isEmpty() ? null : batchId, reason, start, end, editActive
                );
                repository.updatePromotion(updated, new PromotionCallback<Promotion>() {
                    @Override
                    public void onSuccess(Promotion data) {
                        if (isFinishing() || isDestroyed()) return;
                        if (currentDialog != null) currentDialog.dismiss();
                        Snackbar.make(rvPromotions, "Đã cập nhật khuyến mãi", Snackbar.LENGTH_SHORT).show();
                        loadPromotions();
                    }

                    @Override
                    public void onError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        Toast.makeText(PromotionsActivity.this, "Lỗi: " + message, Toast.LENGTH_SHORT).show();
                    }
                });
            }
        }));

        currentDialog.show();
    }

    private void clearDialogState() {
        currentDialog = null;
        activeEditId = null;
        activeEditActive = true;
        activeDiscountType = "PHAN_TRAM";
        activeProductId = "";
    }

    @Override
    public void onEdit(Promotion item) {
        openFormDialog(item, null);
    }

    @Override
    public void onEnd(Promotion item) {
        new AlertDialog.Builder(this)
                .setTitle("Xác nhận kết thúc khuyến mãi")
                .setMessage("Kết thúc sớm \"" + item.getName() + "\"?")
                .setPositiveButton("Kết thúc", (d, w) -> repository.endPromotion(item.getId(), new PromotionCallback<Boolean>() {
                    @Override
                    public void onSuccess(Boolean ok) {
                        if (isFinishing() || isDestroyed()) return;
                        Toast.makeText(PromotionsActivity.this, "Đã kết thúc khuyến mãi", Toast.LENGTH_SHORT).show();
                        loadPromotions();
                    }

                    @Override
                    public void onError(String message) {
                        if (isFinishing() || isDestroyed()) return;
                        Toast.makeText(PromotionsActivity.this, "Lỗi: " + message, Toast.LENGTH_SHORT).show();
                    }
                }))
                .setNegativeButton("Hủy", null)
                .show();
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        boolean isOpen = currentDialog != null && currentDialog.isShowing();
        outState.putBoolean(STATE_DIALOG_OPEN, isOpen);
        if (isOpen && activeEdtName != null) {
            outState.putString(STATE_EDIT_ID, activeEditId);
            outState.putBoolean(STATE_EDIT_ACTIVE, activeEditActive);
            outState.putString(STATE_DISCOUNT_TYPE, activeDiscountType);
            outState.putString(STATE_PRODUCT_ID, activeProductId);
            outState.putString(STATE_NAME, activeEdtName.getText().toString());
            outState.putString(STATE_DISCOUNT, activeEdtDiscount.getText().toString());
            outState.putString(STATE_PRODUCT, activeEdtProduct.getText().toString());
            outState.putString(STATE_BATCH, activeEdtBatch.getText().toString());
            outState.putInt(STATE_REASON_POS, activeSpReason.getSelectedItemPosition());
            outState.putString(STATE_START, activeEdtStart.getText().toString());
            outState.putString(STATE_END, activeEdtEnd.getText().toString());
        }
    }
}
