package com.nhom404.bachhoa.admin;

import com.nhom404.bachhoa.admin.model.KhuyenMai;
import android.graphics.Color;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.View;
import android.view.inputmethod.EditorInfo;
import android.widget.Button;
import android.widget.EditText;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.EdgeToEdge;
import androidx.activity.result.ActivityResultLauncher;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatActivity;
import androidx.cardview.widget.CardView;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;
import android.widget.ImageButton;

import com.google.android.material.chip.Chip;
import com.google.android.material.chip.ChipGroup;
import com.google.android.material.snackbar.Snackbar;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.google.gson.JsonPrimitive;
import com.journeyapps.barcodescanner.ScanContract;
import com.journeyapps.barcodescanner.ScanOptions;
import com.nhom404.bachhoa.admin.network.ApiClient;

import java.math.BigDecimal;
import java.text.Normalizer;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

import android.widget.HorizontalScrollView;

public class PosActivity extends AppCompatActivity {
    private String lastPaymentMethod;

    private static final String TAG = "Nhom404_Pos";
    private static final String STATE_BARCODE = "state_pos_barcode";
    private static final String STATE_SUMMARY_VISIBLE = "state_pos_summary_visible";
    private static final String STATE_STATUS_TEXT = "state_pos_status_text";
    private static final String STATE_STATUS_TYPE = "state_pos_status_type";
    private static final String STATE_CATEGORY = "state_pos_category";

    private static final String STATE_LOADING = "LOADING";
    private static final String STATE_SUCCESS = "SUCCESS";
    private static final String STATE_ERROR = "ERROR";
    private static final String CATEGORY_ALL = "__ALL__";
    private static final int RECEIPT_WIDTH = 36;

    private PosRepository posRepository;
    private RecyclerView rvProducts;
    private RecyclerView rvCartItems;
    private CartAdapter cartAdapter;
    private List<CartItem> cartList;
    private PosProductAdapter productAdapter;

    private final List<PosProduct> allProducts = new ArrayList<>();
    private final Map<String, String> categoryByProductKey = new HashMap<>();
    private String selectedCategory = CATEGORY_ALL;
    private String currentSearchQuery = "";
    private boolean isUpdatingChips = false;

    private Button btnBackPos, btnCart, btnCheckout, btnScan;
    private EditText edtBarcode;
    private ChipGroup chipGroupCategories;
    private CardView cardSummary;
    private TextView tvTotalPrice;
    private TextView tvProductEmpty;
    private TextView tvPosStatus;
    private View layoutPosState;
    private ProgressBar progressPos;
    private Button btnCloseSummary, btnApplyPromo;
    private EditText edtPromoCode;
    private TextView tvSubtotalPrice, tvDiscountPrice, tvPromoStatus;

    private String appliedPromoCode = "";
    private long discountAmount = 0L;
    private KhuyenMai activePromotion = null;
    private String selectedPromoCode = "";
    private ImageButton btnClearPromo;
    private String saleMode = "TAI_QUAY";
    private String selectedPaymentMethod = "TIEN_MAT";
    private TextView tvSuggestedPromoLabel;
    private HorizontalScrollView hsvSuggestedPromos;
    private ChipGroup chipGroupSuggestedPromos;
    private final List<KhuyenMai> availablePromotions = new ArrayList<>();
    private boolean isLoadingPromotions = false;

    private String currentStateType = STATE_SUCCESS;
    private boolean isBusy = false;

    private final ActivityResultLauncher<ScanOptions> barcodeLauncher =
            registerForActivityResult(new ScanContract(), result -> {
                if (result.getContents() != null) {
                    String scannedCode = result.getContents().trim();
                    if (edtBarcode != null) {
                        edtBarcode.setText(scannedCode);
                        edtBarcode.setSelection(scannedCode.length());
                    }
                    handleScannedBarcode(scannedCode);
                } else {
                    setPosState(STATE_ERROR, "Đã hủy quét mã vạch");
                    Toast.makeText(this, "Đã hủy quét mã", Toast.LENGTH_SHORT).show();
                }
            });

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        posRepository = new ApiPosRepository(this);
        EdgeToEdge.enable(this);
        setContentView(R.layout.activity_pos);

        View root = findViewById(R.id.posRoot);
        btnBackPos = findViewById(R.id.btnBackPos);
        btnCart = findViewById(R.id.btnCart);
        btnCheckout = findViewById(R.id.btnCheckout);
        btnScan = findViewById(R.id.btnScan);
        edtBarcode = findViewById(R.id.edtBarcode);
        chipGroupCategories = findViewById(R.id.chipGroupCategories);
        cardSummary = findViewById(R.id.cardSummary);
        tvTotalPrice = findViewById(R.id.tvTotalPrice);
        btnCloseSummary = findViewById(R.id.btnCloseSummary);
        btnApplyPromo = findViewById(R.id.btnApplyPromo);
        edtPromoCode = findViewById(R.id.edtPromoCode);
        tvSubtotalPrice = findViewById(R.id.tvSubtotalPrice);
        tvDiscountPrice = findViewById(R.id.tvDiscountPrice);
        tvPromoStatus = findViewById(R.id.tvPromoStatus);
        tvSuggestedPromoLabel = findViewById(R.id.tvSuggestedPromoLabel);
        hsvSuggestedPromos = findViewById(R.id.hsvSuggestedPromos);
        chipGroupSuggestedPromos = findViewById(R.id.chipGroupSuggestedPromos);

        if (btnCloseSummary != null) {
            btnCloseSummary.setOnClickListener(v -> cardSummary.setVisibility(View.GONE));
        }
        if (btnApplyPromo != null) {
            btnApplyPromo.setOnClickListener(v -> applyPromotionCode());
            btnClearPromo = findViewById(R.id.btnClearPromo);
            if (btnClearPromo != null) {
                btnClearPromo.setOnClickListener(v -> clearAppliedPromotion());
            }

            com.google.android.material.button.MaterialButton btnPayCash = findViewById(R.id.btnPayCash);
            com.google.android.material.button.MaterialButton btnPayTransfer = findViewById(R.id.btnPayTransfer);
            com.google.android.material.button.MaterialButton btnPayWallet = findViewById(R.id.btnPayWallet);

            View.OnClickListener payClickListener = v -> {
                int id = v.getId();
                if (id == R.id.btnPayTransfer) {
                    selectedPaymentMethod = "CHUYEN_KHOAN";
                } else if (id == R.id.btnPayWallet) {
                    selectedPaymentMethod = "VI_DIEN_TU";
                } else {
                    selectedPaymentMethod = "TIEN_MAT";
                }
                lastPaymentMethod = selectedPaymentMethod;
                updatePaymentChipStyles();
            };

            if (btnPayCash != null) btnPayCash.setOnClickListener(payClickListener);
            if (btnPayTransfer != null) btnPayTransfer.setOnClickListener(payClickListener);
            if (btnPayWallet != null) btnPayWallet.setOnClickListener(payClickListener);
            updatePaymentChipStyles();
        }
        if (edtPromoCode != null) {
            edtPromoCode.setOnEditorActionListener((v, actionId, event) -> {
                if (actionId == EditorInfo.IME_ACTION_DONE
                        || actionId == EditorInfo.IME_ACTION_GO
                        || actionId == EditorInfo.IME_NULL) {
                    applyPromotionCode();
                    return true;
                }
                return false;
            });
        }
        tvProductEmpty = findViewById(R.id.tvProductEmpty);
        rvProducts = findViewById(R.id.rvProducts);
        rvCartItems = findViewById(R.id.rvCartItems);
        layoutPosState = findViewById(R.id.layoutPosState);
        progressPos = findViewById(R.id.progressPos);
        tvPosStatus = findViewById(R.id.tvPosStatus);

        if (root != null) {
            final int baseLeft = root.getPaddingLeft();
            final int baseTop = root.getPaddingTop();
            final int baseRight = root.getPaddingRight();
            final int baseBottom = root.getPaddingBottom();

            ViewCompat.setOnApplyWindowInsetsListener(root, (view, insets) -> {
                Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
                view.setPadding(
                        baseLeft + bars.left,
                        baseTop + bars.top,
                        baseRight + bars.right,
                        baseBottom + bars.bottom
                );
                return insets;
            });
        }

        if (btnBackPos != null) {
            btnBackPos.setOnClickListener(v -> finish());
        }

        if (cardSummary != null) {
            final int summaryBaseBottom = cardSummary.getPaddingBottom();
            ViewCompat.setOnApplyWindowInsetsListener(cardSummary, (v, insets) -> {
                Insets systemBars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
                v.setPadding(
                        v.getPaddingLeft(),
                        v.getPaddingTop(),
                        v.getPaddingRight(),
                        summaryBaseBottom + systemBars.bottom
                );
                return insets;
            });
        }

        rvProducts.setLayoutManager(new LinearLayoutManager(this));
        productAdapter = new PosProductAdapter(new PosProductAdapter.ProductActionListener() {
            @Override
            public void onAdd(PosProduct product) {
                addProductToCart(product);
            }

            @Override
            public void onMinus(PosProduct product) {
                decrementProductInCart(product);
            }
        });
        rvProducts.setAdapter(productAdapter);

        rvCartItems.setLayoutManager(new LinearLayoutManager(this));

        cartList = new ArrayList<>();
        cartAdapter = new CartAdapter(cartList, this::onCartChanged);
        rvCartItems.setAdapter(cartAdapter);

        setupCategoryChipListener();
        buildCategoryChips(new ArrayList<>());

        syncProductListState();
        calculateTotalPrice();
        syncProductQuantities();

        if (savedInstanceState != null) {
            selectedCategory = savedInstanceState.getString(STATE_CATEGORY, CATEGORY_ALL);
            String savedBarcode = savedInstanceState.getString(STATE_BARCODE, "");
            currentSearchQuery = savedBarcode;
            if (edtBarcode != null) {
                edtBarcode.setText(savedBarcode);
            }
            boolean showSummary = savedInstanceState.getBoolean(STATE_SUMMARY_VISIBLE, false);
            cardSummary.setVisibility(showSummary ? View.VISIBLE : View.GONE);
            String savedType = savedInstanceState.getString(STATE_STATUS_TYPE, STATE_SUCCESS);
            String savedMsg = savedInstanceState.getString(STATE_STATUS_TEXT, "");
            setPosState(STATE_LOADING.equals(savedType) ? STATE_SUCCESS : savedType, savedMsg);
        } else {
            cardSummary.setVisibility(View.GONE);
            setPosState(STATE_SUCCESS, "");
        }

        loadProductsFromApi(null);

        if (edtBarcode != null) {
            edtBarcode.addTextChangedListener(new TextWatcher() {
                @Override
                public void beforeTextChanged(CharSequence s, int start, int count, int after) {
                }

                @Override
                public void onTextChanged(CharSequence s, int start, int before, int count) {
                    currentSearchQuery = s != null ? s.toString() : "";
                    applyFilters();
                }

                @Override
                public void afterTextChanged(Editable s) {
                }
            });

            edtBarcode.setOnEditorActionListener((v, actionId, event) -> {
                if (actionId == EditorInfo.IME_ACTION_SEARCH
                        || actionId == EditorInfo.IME_ACTION_DONE
                        || actionId == EditorInfo.IME_ACTION_GO
                        || actionId == EditorInfo.IME_NULL) {
                    String code = edtBarcode.getText().toString().trim();
                    if (code.isEmpty()) {
                        applyFilters();
                    } else if (code.matches("\\d{6,}")) {
                        handleScannedBarcode(code);
                    } else {
                        applyFilters();
                    }
                    return true;
                }
                return false;
            });
        }

        if (btnScan != null) {
            btnScan.setOnClickListener(v -> startBarcodeScan());
        }

        if (btnCart != null) {
            btnCart.setOnClickListener(v -> {
                if (cardSummary.getVisibility() == View.GONE) {
                    cardSummary.setVisibility(View.VISIBLE);
                    loadSuggestedPromotions(false);
                    updatePaymentChipStyles();
                } else {
                    cardSummary.setVisibility(View.GONE);
                }
            });
        }

        if (btnCheckout != null) {
            btnCheckout.setOnClickListener(v -> {
                if (isBusy) {
                    return;
                }
                if (cartList.isEmpty()) {
                    setPosState(STATE_ERROR, "Đơn hàng đang trống, không thể thanh toán");
                    Snackbar.make(rvCartItems, "Đơn hàng đang trống!", Snackbar.LENGTH_SHORT).show();
                    return;
                }

                long subtotal = getCartSubtotal();
                if (activePromotion != null) {
                    recalculateDiscount(subtotal, false);
                } else {
                    discountAmount = 0L;
                }

                String currentMethod = (selectedPaymentMethod == null || selectedPaymentMethod.isEmpty())
                        ? "TIEN_MAT"
                        : selectedPaymentMethod;

                selectedPaymentMethod = currentMethod;
                lastPaymentMethod = currentMethod;
                performCheckout(currentMethod);
            });
        }
    }

    private void setupCategoryChipListener() {
        if (chipGroupCategories == null) return;
        chipGroupCategories.setOnCheckedStateChangeListener((group, checkedIds) -> {
            if (isUpdatingChips) return;
            if (checkedIds.isEmpty()) {
                selectedCategory = CATEGORY_ALL;
            } else {
                Chip checkedChip = group.findViewById(checkedIds.get(0));
                Object tag = checkedChip != null ? checkedChip.getTag() : null;
                selectedCategory = tag != null ? tag.toString() : CATEGORY_ALL;
            }
            applyFilters();
        });
    }

    private void buildCategoryChips(List<String> categories) {
        if (chipGroupCategories == null) return;
        isUpdatingChips = true;
        chipGroupCategories.removeAllViews();

        Chip allChip = createCategoryChip("Tất cả", CATEGORY_ALL);
        chipGroupCategories.addView(allChip);

        boolean matchedSaved = CATEGORY_ALL.equals(selectedCategory);
        for (String cat : categories) {
            Chip chip = createCategoryChip(cat, cat);
            chipGroupCategories.addView(chip);
            if (cat.equals(selectedCategory)) {
                chip.setChecked(true);
                matchedSaved = true;
            }
        }

        if (!matchedSaved) {
            selectedCategory = CATEGORY_ALL;
        }
        if (CATEGORY_ALL.equals(selectedCategory)) {
            allChip.setChecked(true);
        }
        isUpdatingChips = false;
    }

    private Chip createCategoryChip(String label, String tagValue) {
        Chip chip = new Chip(this);
        chip.setText(label);
        chip.setTag(tagValue);
        chip.setCheckable(true);
        chip.setClickable(true);
        chip.setChipCornerRadius(20f * getResources().getDisplayMetrics().density);
        chip.setChipStrokeWidth(1f * getResources().getDisplayMetrics().density);
        chip.setEnsureMinTouchTargetSize(false);

        int[][] states = new int[][]{
                new int[]{android.R.attr.state_checked},
                new int[]{}
        };
        int[] bgColors = new int[]{
                Color.parseColor("#E3DAEE"),
                Color.parseColor("#FFFFFF")
        };
        int[] textColors = new int[]{
                Color.parseColor("#3B2B68"),
                Color.parseColor("#2A2238")
        };
        int[] strokeColors = new int[]{
                Color.parseColor("#5B4B8C"),
                Color.parseColor("#C8BBE0")
        };

        chip.setChipBackgroundColor(new android.content.res.ColorStateList(states, bgColors));
        chip.setTextColor(new android.content.res.ColorStateList(states, textColors));
        chip.setChipStrokeColor(new android.content.res.ColorStateList(states, strokeColors));
        return chip;
    }

    private void loadProductsFromApi(String keyword) {
        setPosState(STATE_LOADING, "Đang tải danh sách sản phẩm...");
        ApiClient.getApiService(this)
                .getPosProducts(keyword, null)
                .enqueue(new Callback<List<JsonObject>>() {
                    @Override
                    public void onResponse(@NonNull Call<List<JsonObject>> call,
                                           @NonNull Response<List<JsonObject>> response) {
                        if (isFinishing() || isDestroyed()) return;
                        if (!response.isSuccessful() || response.body() == null) {
                            syncProductListState();
                            setPosState(STATE_ERROR, "Không tải được sản phẩm (HTTP " + response.code() + ")");
                            return;
                        }

                        allProducts.clear();
                        categoryByProductKey.clear();
                        Set<String> uniqueCategories = new LinkedHashSet<>();

                        for (JsonObject obj : response.body()) {
                            int id = getJsonInt(obj, "id", "san_pham_id", "sanPhamId");
                            String name = getJsonString(obj, "ten_san_pham", "tenSanPham", "ten", "name");
                            String barcode = getJsonString(obj, "ma_vach", "maVach", "barcode");
                            long price = getJsonLong(obj, "gia_ban", "giaBan", "don_gia", "price");
                            String lot = getJsonString(obj, "ma_lo_gan_nhat", "nearestLotCode");
                            String exp = getJsonString(obj, "han_su_dung_gan_nhat", "nearestExpiry");
                            String imageUrl = getJsonString(obj, "hinh_anh", "hinhAnh", "image_url", "imageUrl");
                            String category = extractCategoryName(obj);

                            if (posRepository instanceof ApiPosRepository && id > 0) {
                                ((ApiPosRepository) posRepository).registerProductId(name, id);
                            }

                            PosProduct product = new PosProduct(barcode, name, price, lot, exp, imageUrl);
                            allProducts.add(product);

                            String key = buildProductLookupKey(product);
                            if (!category.isEmpty()) {
                                categoryByProductKey.put(key, category);
                                uniqueCategories.add(category);
                            }
                        }

                        buildCategoryChips(new ArrayList<>(uniqueCategories));
                        applyFilters();
                        setPosState(STATE_SUCCESS, "");
                    }

                    @Override
                    public void onFailure(@NonNull Call<List<JsonObject>> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        syncProductListState();
                        setPosState(STATE_ERROR, "Lỗi tải sản phẩm: " + t.getMessage());
                    }
                });
    }

    private void applyFilters() {
        String normalizedQuery = normalizeVietnamese(currentSearchQuery);
        List<PosProduct> filtered = new ArrayList<>();

        for (PosProduct product : allProducts) {
            boolean matchesCategory = CATEGORY_ALL.equals(selectedCategory)
                    || selectedCategory.equals(categoryByProductKey.get(buildProductLookupKey(product)));

            if (!matchesCategory) continue;

            if (normalizedQuery.isEmpty()) {
                filtered.add(product);
                continue;
            }

            String nameNorm = normalizeVietnamese(product.getName());
            String barcodeNorm = normalizeVietnamese(product.getBarcode());

            if (nameNorm.contains(normalizedQuery) || barcodeNorm.contains(normalizedQuery)) {
                filtered.add(product);
            }
        }

        productAdapter.setItems(filtered);
        syncProductListState();
        syncProductQuantities();

        if (!STATE_LOADING.equals(currentStateType) && !STATE_ERROR.equals(currentStateType)) {
            setPosState(STATE_SUCCESS, "");
        }
    }

    private String buildProductLookupKey(PosProduct product) {
        String barcode = product.getBarcode() != null ? product.getBarcode().trim() : "";
        String name = product.getName() != null ? product.getName().trim().toLowerCase(Locale.ROOT) : "";
        return barcode + "|" + name;
    }

    private static String extractCategoryName(JsonObject obj) {
        String direct = getJsonString(
                obj,
                "ten_danh_muc",
                "tenDanhMuc",
                "category_name",
                "categoryName",
                "danh_muc",
                "danhMuc"
        ).trim();
        if (!direct.isEmpty()) {
            return direct;
        }
        String[] nestedKeys = {"danhMuc", "danh_muc", "category"};
        for (String key : nestedKeys) {
            if (obj.has(key) && obj.get(key).isJsonObject()) {
                JsonObject nested = obj.getAsJsonObject(key);
                String nestedName = getJsonString(nested, "ten_danh_muc", "tenDanhMuc", "ten", "name").trim();
                if (!nestedName.isEmpty()) {
                    return nestedName;
                }
            }
        }
        return "";
    }

    private static String normalizeVietnamese(String input) {
        if (input == null || input.trim().isEmpty()) {
            return "";
        }
        String temp = Normalizer.normalize(input.trim(), Normalizer.Form.NFD);
        return temp.replaceAll("\\p{InCombiningDiacriticalMarks}+", "")
                .replace('đ', 'd')
                .replace('Đ', 'd')
                .toLowerCase(Locale.ROOT);
    }

    private String getProductCartKey(PosProduct product) {
        return (product.getBarcode() == null || product.getBarcode().isEmpty())
                ? product.getName()
                : product.getBarcode();
    }

    private void addProductToCart(PosProduct product) {
        String code = getProductCartKey(product);
        int targetIndex = -1;

        for (int i = 0; i < cartList.size(); i++) {
            CartItem item = cartList.get(i);
            if (item.getName().equalsIgnoreCase(product.getName())) {
                item.setQuantity(item.getQuantity() + 1);
                cartAdapter.notifyItemChanged(i);
                targetIndex = i;
                break;
            }
        }

        if (targetIndex == -1) {
            cartList.add(new CartItem(code, product.getName(), product.getPrice(), 1));
            targetIndex = cartList.size() - 1;
            cartAdapter.notifyItemInserted(targetIndex);
        }

        onCartChanged();
        if (cardSummary != null && cardSummary.getVisibility() == View.VISIBLE && rvCartItems != null) {
            final int scrollIndex = targetIndex;
            rvCartItems.post(() -> rvCartItems.smoothScrollToPosition(scrollIndex));
        }
    }

    private void decrementProductInCart(PosProduct product) {
        for (int i = 0; i < cartList.size(); i++) {
            CartItem item = cartList.get(i);
            if (item.getName().equalsIgnoreCase(product.getName())) {
                int nextQty = item.getQuantity() - 1;
                if (nextQty > 0) {
                    item.setQuantity(nextQty);
                    cartAdapter.notifyItemChanged(i);
                    onCartChanged();
                    if (cardSummary != null && cardSummary.getVisibility() == View.VISIBLE && rvCartItems != null) {
                        final int scrollIndex = i;
                        rvCartItems.post(() -> rvCartItems.smoothScrollToPosition(scrollIndex));
                    }
                } else {
                    cartList.remove(i);
                    cartAdapter.notifyItemRemoved(i);
                    onCartChanged();
                }
                return;
            }
        }
    }

    private void syncProductQuantities() {
        if (productAdapter == null) return;
        Map<String, Integer> qtyByName = new HashMap<>();
        for (CartItem item : cartList) {
            qtyByName.put(item.getName().toLowerCase(Locale.ROOT), item.getQuantity());
        }
        productAdapter.setCartQuantities(qtyByName);
    }

    private void onCartChanged() {
        calculateTotalPrice();
        syncProductListState();
        syncProductQuantities();
    }

    private void syncProductListState() {
        boolean hasProductAdapter = rvProducts != null && rvProducts.getAdapter() != null && rvProducts.getAdapter().getItemCount() > 0;
        if (rvProducts != null) {
            rvProducts.setVisibility(hasProductAdapter ? View.VISIBLE : View.GONE);
        }
        if (tvProductEmpty != null) {
            tvProductEmpty.setText(allProducts.isEmpty() ? "Sản phẩm sẽ hiển thị tại đây" : "Không tìm thấy sản phẩm phù hợp");
            tvProductEmpty.setVisibility(hasProductAdapter ? View.GONE : View.VISIBLE);
        }
    }

    private void setPosState(String stateType, String message) {
        currentStateType = stateType;
        boolean loading = STATE_LOADING.equals(stateType);
        boolean isError = STATE_ERROR.equals(stateType);
        isBusy = loading;

        if (btnCheckout != null) {
            btnCheckout.setEnabled(!loading);
        }
        if (btnScan != null) {
            btnScan.setEnabled(!loading);
        }
        if (progressPos != null) {
            progressPos.setVisibility(loading ? View.VISIBLE : View.GONE);
        }
        if (layoutPosState != null) {
            layoutPosState.setVisibility((loading || isError) ? View.VISIBLE : View.GONE);
        }
        if (tvPosStatus != null) {
            tvPosStatus.setText(message != null ? message : "");
            if (isError) {
                tvPosStatus.setTextColor(Color.parseColor("#DC2626"));
            } else {
                tvPosStatus.setTextColor(Color.parseColor("#5B4B8C"));
            }
        }
    }

    private void performCheckout(String phuongThucThanhToan) {
        this.lastPaymentMethod = phuongThucThanhToan;
        setPosState(STATE_LOADING, "Đang xử lý thanh toán và trừ lô FEFO...");

        List<InvoiceResult.LineItem> invoiceItems = new ArrayList<>();
        for (CartItem item : cartList) {
            long unitPrice = (long) item.getPrice();
            int qty = item.getQuantity();
            long lineTotal = unitPrice * qty;
            invoiceItems.add(new InvoiceResult.LineItem(
                    item.getName(),
                    qty,
                    unitPrice,
                    lineTotal
            ));
        }

        String promoToSend = (activePromotion != null && discountAmount > 0L) ? appliedPromoCode : "";
        long discountToSend = (activePromotion != null && !promoToSend.isEmpty()) ? discountAmount : 0L;

        PosCallback<InvoiceResult> checkoutCallback = new PosCallback<InvoiceResult>() {
            @Override
            public void onSuccess(InvoiceResult invoice) {
                if (isFinishing() || isDestroyed()) return;
                setPosState(STATE_SUCCESS, "");
                Snackbar.make(rvCartItems, "Thanh toán thành công #" + invoice.getInvoiceCode(), Snackbar.LENGTH_SHORT).show();
                showInvoiceDialog(invoice, () -> {
                    cartList.clear();
                    activePromotion = null;
                    appliedPromoCode = "";
                    selectedPromoCode = "";
                    discountAmount = 0L;
                    if (edtPromoCode != null) {
                        edtPromoCode.setText("");
                    }
                    if (btnClearPromo != null) {
                        btnClearPromo.setVisibility(View.GONE);
                    }
                    if (tvPromoStatus != null) {
                        tvPromoStatus.setVisibility(View.GONE);
                    }
                    cartAdapter.notifyDataSetChanged();
                    onCartChanged();
                    renderSuggestedPromoChips();
                    cardSummary.setVisibility(View.GONE);
                });
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                String errText = "Lỗi mạng / thanh toán: " + message;
                setPosState(STATE_ERROR, errText);
                Snackbar.make(rvCartItems, errText, Snackbar.LENGTH_LONG).show();
                Toast.makeText(PosActivity.this, errText, Toast.LENGTH_LONG).show();
            }
        };

        if (posRepository instanceof ApiPosRepository) {
            ((ApiPosRepository) posRepository).checkoutCart(
                    invoiceItems,
                    phuongThucThanhToan,
                    promoToSend,
                    discountToSend,
                    checkoutCallback
            );
        } else {
            posRepository.checkoutCart(invoiceItems, phuongThucThanhToan, checkoutCallback);
        }
    }

    private void startBarcodeScan() {
        ScanOptions options = new ScanOptions();
        options.setPrompt("Đưa mã vạch sản phẩm vào khung hình");
        options.setBeepEnabled(true);
        options.setOrientationLocked(true);
        options.setDesiredBarcodeFormats(ScanOptions.ALL_CODE_TYPES);
        barcodeLauncher.launch(options);
    }

    private void handleScannedBarcode(String code) {
        setPosState(STATE_LOADING, "Đang tra cứu mã vạch " + code + "...");
        posRepository.findProductByBarcode(code, new PosCallback<PosProduct>() {
            @Override
            public void onSuccess(PosProduct product) {
                if (isFinishing() || isDestroyed()) return;
                addProductToCart(product);
                setPosState(STATE_SUCCESS, "");
                Snackbar.make(rvCartItems, "Đã thêm: " + product.getName(), Snackbar.LENGTH_SHORT).show();
            }

            @Override
            public void onError(String message) {
                if (isFinishing() || isDestroyed()) return;
                setPosState(STATE_ERROR, message);
                Snackbar.make(rvCartItems, message, Snackbar.LENGTH_LONG).show();
            }
        });
    }

    private long getCartSubtotal() {
        long total = 0L;
        for (CartItem item : cartList) {
            total += (long) (item.getPrice() * item.getQuantity());
        }
        return total;
    }

    private void applyPromotionCode() {
        String rawCode = edtPromoCode != null
                ? edtPromoCode.getText().toString().trim().toUpperCase(Locale.ROOT)
                : "";

        if (rawCode.isEmpty()) {
            clearAppliedPromotion();
            return;
        }

        if (btnApplyPromo != null) {
            btnApplyPromo.setEnabled(false);
        }
        setPromoStatus("Đang kiểm tra mã " + rawCode + "...", false);

        ApiClient.getApiService(this)
                .layDanhSachKhuyenMai(null, null, true, null, rawCode)
                .enqueue(new Callback<List<KhuyenMai>>() {
                    @Override
                    public void onResponse(@NonNull Call<List<KhuyenMai>> call,
                                           @NonNull Response<List<KhuyenMai>> response) {
                        if (isFinishing() || isDestroyed()) return;
                        if (btnApplyPromo != null) {
                            btnApplyPromo.setEnabled(true);
                        }

                        if (!response.isSuccessful() || response.body() == null || response.body().isEmpty()) {
                            activePromotion = null;
                            appliedPromoCode = "";
                            discountAmount = 0L;
                            setPromoStatus("Không tìm thấy hoặc mã hết hiệu lực: " + rawCode, true);
                            calculateTotalPrice();
                            renderSuggestedPromoChips();
                            return;
                        }

                        KhuyenMai matched = null;
                        for (KhuyenMai km : response.body()) {
                            if (km == null) continue;
                            if (km.maKhuyenMai != null && rawCode.equalsIgnoreCase(km.maKhuyenMai.trim())) {
                                matched = km;
                                break;
                            }
                        }
                        if (matched == null) {
                            matched = response.body().get(0);
                        }

                        activePromotion = matched;
                        appliedPromoCode = (matched.maKhuyenMai != null && !matched.maKhuyenMai.trim().isEmpty())
                                ? matched.maKhuyenMai.trim().toUpperCase(Locale.ROOT)
                                : rawCode;
                        selectedPromoCode = appliedPromoCode;
                        recalculateDiscount(getCartSubtotal(), true);
                        calculateTotalPrice();
                        renderSuggestedPromoChips();
                    }

                    @Override
                    public void onFailure(@NonNull Call<List<KhuyenMai>> call, @NonNull Throwable t) {
                        if (isFinishing() || isDestroyed()) return;
                        if (btnApplyPromo != null) {
                            btnApplyPromo.setEnabled(true);
                        }
                        activePromotion = null;
                        appliedPromoCode = "";
                        discountAmount = 0L;
                        setPromoStatus("Lỗi tải khuyến mãi: " + t.getMessage(), true);
                        calculateTotalPrice();
                        renderSuggestedPromoChips();
                    }
                });
    }

    private void recalculateDiscount(long subtotal, boolean showFeedback) {
        if (activePromotion == null || subtotal <= 0L) {
            discountAmount = 0L;
            if (showFeedback && !appliedPromoCode.isEmpty()) {
                setPromoStatus("Giỏ hàng đang trống", true);
            } else if (tvPromoStatus != null && selectedPromoCode.isEmpty()) {
                tvPromoStatus.setVisibility(View.GONE);
            }
            return;
        }

        long minOrder = activePromotion.donHangToiThieu != null
                ? Math.round(activePromotion.donHangToiThieu)
                : 0L;
        if (minOrder > 0L && subtotal < minOrder) {
            discountAmount = 0L;
            setPromoStatus("Cần đơn từ " + formatMoney(minOrder) + " để áp " + appliedPromoCode, true);
            return;
        }

        String type = activePromotion.loaiKhuyenMai != null
                ? activePromotion.loaiKhuyenMai.trim().toUpperCase(Locale.ROOT)
                : "";
        double rawValue = activePromotion.giaTriGiam;
        long maxDiscount = activePromotion.giamToiDa != null
                ? Math.round(activePromotion.giamToiDa)
                : 0L;

        long nextDiscount;
        if (type.contains("PHAN_TRAM") || type.contains("PERCENT") || "%".equals(type)) {
            nextDiscount = Math.round(subtotal * rawValue / 100.0);
            if (maxDiscount > 0L) {
                nextDiscount = Math.min(nextDiscount, maxDiscount);
            }
        } else {
            nextDiscount = Math.round(rawValue);
        }

        discountAmount = Math.max(0L, Math.min(nextDiscount, subtotal));
        if (showFeedback) {
            setPromoStatus("Đã áp " + appliedPromoCode + " (-" + formatMoney(discountAmount) + ")", false);
        }
    }

    private void loadSuggestedPromotions(boolean forceRefresh) {
        if (chipGroupSuggestedPromos == null || isLoadingPromotions) return;
        if (!forceRefresh && !availablePromotions.isEmpty()) {
            renderSuggestedPromoChips();
            return;
        }

        isLoadingPromotions = true;
        ApiClient.getApiService(this)
                .layDanhSachKhuyenMai(null, null, null, null, null)
                .enqueue(new Callback<List<KhuyenMai>>() {
                    @Override
                    public void onResponse(@NonNull Call<List<KhuyenMai>> call,
                                           @NonNull Response<List<KhuyenMai>> response) {
                        isLoadingPromotions = false;
                        if (isFinishing() || isDestroyed()) return;

                        availablePromotions.clear();
                        if (response.isSuccessful() && response.body() != null) {
                            for (KhuyenMai km : response.body()) {
                                if (km == null || km.maKhuyenMai == null || km.maKhuyenMai.trim().isEmpty()) {
                                    continue;
                                }
                                if (km.trangThai != null && !km.trangThai.trim().isEmpty()) {
                                    String st = km.trangThai.trim().toUpperCase(Locale.ROOT);
                                    if ("HET_HAN".equals(st) || "DA_KET_THUC".equals(st) || "TAM_DUNG".equals(st) || "HUY".equals(st)) {
                                        continue;
                                    }
                                }
                                availablePromotions.add(km);
                            }
                            availablePromotions.sort((a, b) -> {
                                boolean aPct = a.loaiKhuyenMai != null && a.loaiKhuyenMai.toUpperCase(Locale.ROOT).contains("PHAN_TRAM");
                                boolean bPct = b.loaiKhuyenMai != null && b.loaiKhuyenMai.toUpperCase(Locale.ROOT).contains("PHAN_TRAM");
                                if (aPct != bPct) return aPct ? -1 : 1;
                                String codeA = a.maKhuyenMai != null ? a.maKhuyenMai : "";
                                String codeB = b.maKhuyenMai != null ? b.maKhuyenMai : "";
                                return codeA.compareToIgnoreCase(codeB);
                            });
                        }
                        renderSuggestedPromoChips();
                    }

                    @Override
                    public void onFailure(@NonNull Call<List<KhuyenMai>> call, @NonNull Throwable t) {
                        isLoadingPromotions = false;
                        if (isFinishing() || isDestroyed()) return;
                        renderSuggestedPromoChips();
                    }
                });
    }

    private void renderSuggestedPromoChips() {
        if (chipGroupSuggestedPromos == null) return;

        chipGroupSuggestedPromos.removeAllViews();
        if (availablePromotions.isEmpty()) {
            if (tvSuggestedPromoLabel != null) tvSuggestedPromoLabel.setVisibility(View.GONE);
            if (hsvSuggestedPromos != null) hsvSuggestedPromos.setVisibility(View.GONE);
            return;
        }

        if (tvSuggestedPromoLabel != null) tvSuggestedPromoLabel.setVisibility(View.VISIBLE);
        if (hsvSuggestedPromos != null) hsvSuggestedPromos.setVisibility(View.VISIBLE);

        long subtotal = getCartSubtotal();

        for (KhuyenMai km : availablePromotions) {
            String code = km.maKhuyenMai.trim().toUpperCase(Locale.ROOT);
            long minOrder = km.donHangToiThieu != null ? Math.round(km.donHangToiThieu) : 0L;
            boolean eligible = subtotal >= minOrder;

            boolean isPercent = km.loaiKhuyenMai != null
                    && (km.loaiKhuyenMai.toUpperCase(Locale.ROOT).contains("PHAN_TRAM")
                    || km.loaiKhuyenMai.toUpperCase(Locale.ROOT).contains("PERCENT")
                    || "%".equals(km.loaiKhuyenMai.trim()));

            String suffix = isPercent
                    ? (" -" + Math.round(km.giaTriGiam) + "%")
                    : (" -" + formatMoney(Math.round(km.giaTriGiam)));

            String statusTag = "";
            if (km.trangThai != null) {
                String st = km.trangThai.trim().toUpperCase(Locale.ROOT);
                if (st.contains("SAP_HET") || st.contains("CAN_HAN")) {
                    statusTag = " · Sắp hết";
                }
            }

            Chip chip = new Chip(this);
            chip.setText(code + suffix + statusTag);
            chip.setCheckable(true);
            chip.setCheckedIconVisible(false);
            chip.setEnabled(eligible);
            chip.setAlpha(eligible ? 1f : 0.45f);
            boolean isSelected = code.equalsIgnoreCase(selectedPromoCode);
            boolean isApplied = code.equalsIgnoreCase(appliedPromoCode) && activePromotion != null;
            chip.setChecked(isSelected || isApplied);
            stylePromoChip(chip, isSelected || isApplied, eligible);

            chip.setOnClickListener(v -> {
                selectedPromoCode = code;
                if (edtPromoCode != null) {
                    edtPromoCode.setText(code);
                    edtPromoCode.setSelection(code.length());
                }
                if (!appliedPromoCode.isEmpty() && !appliedPromoCode.equalsIgnoreCase(code) && activePromotion != null) {
                    setPromoStatus("Đang chọn " + code + " (đang áp " + appliedPromoCode + ") — bấm Áp dụng để đổi", false);
                } else {
                    setPromoStatus("Đã chọn " + code + " — bấm Áp dụng để giảm giá", false);
                }
                renderSuggestedPromoChips();
            });

            chipGroupSuggestedPromos.addView(chip);
        }
    }

    private void stylePromoChip(Chip chip, boolean active, boolean eligible) {
        if (chip == null) return;
        if (!eligible) {
            chip.setChipBackgroundColor(android.content.res.ColorStateList.valueOf(Color.parseColor("#F3F0F7")));
            chip.setTextColor(Color.parseColor("#8E869E"));
            return;
        }
        int bg = Color.parseColor(active ? "#3B2B68" : "#EFE9F7");
        int fg = Color.parseColor(active ? "#FFFFFF" : "#2A2238");
        chip.setChipBackgroundColor(android.content.res.ColorStateList.valueOf(bg));
        chip.setTextColor(fg);
    }

    private void updatePaymentChipStyles() {
        com.google.android.material.button.MaterialButton btnCash = findViewById(R.id.btnPayCash);
        com.google.android.material.button.MaterialButton btnTransfer = findViewById(R.id.btnPayTransfer);
        com.google.android.material.button.MaterialButton btnWallet = findViewById(R.id.btnPayWallet);

        styleSinglePaymentButton(btnCash, "TIEN_MAT".equals(selectedPaymentMethod));
        styleSinglePaymentButton(btnTransfer, "CHUYEN_KHOAN".equals(selectedPaymentMethod));
        styleSinglePaymentButton(btnWallet, "VI_DIEN_TU".equals(selectedPaymentMethod));
    }

    private void styleSinglePaymentButton(com.google.android.material.button.MaterialButton btn, boolean isSelected) {
        if (btn == null) return;
        btn.setChecked(isSelected);
        int bgColor = Color.parseColor(isSelected ? "#3B2B68" : "#FFFFFF");
        int strokeColor = Color.parseColor(isSelected ? "#3B2B68" : "#D5C8E8");
        int textColor = Color.parseColor(isSelected ? "#FFFFFF" : "#2A2238");

        btn.setBackgroundTintList(android.content.res.ColorStateList.valueOf(bgColor));
        btn.setStrokeColor(android.content.res.ColorStateList.valueOf(strokeColor));
        btn.setTextColor(textColor);
    }

    private void clearAppliedPromotion() {
        activePromotion = null;
        appliedPromoCode = "";
        selectedPromoCode = "";
        discountAmount = 0L;
        if (edtPromoCode != null) {
            edtPromoCode.setText("");
        }
        if (btnClearPromo != null) {
            btnClearPromo.setVisibility(View.GONE);
        }
        setPromoStatus("Đã bỏ chọn khuyến mãi", false);
        calculateTotalPrice();
        renderSuggestedPromoChips();
    }

    private void setPromoStatus(String message, boolean isError) {
        if (tvPromoStatus == null) return;
        tvPromoStatus.setVisibility(View.VISIBLE);
        tvPromoStatus.setText(message);
        tvPromoStatus.setTextColor(Color.parseColor(isError ? "#DC2626" : "#5B4B8C"));
    }

    private void calculateTotalPrice() {
        long subtotal = getCartSubtotal();
        if (activePromotion != null) {
            recalculateDiscount(subtotal, false);
        } else {
            discountAmount = 0L;
        }
        long finalTotal = Math.max(0L, subtotal - discountAmount);

        if (tvSubtotalPrice != null) {
            tvSubtotalPrice.setText(formatMoney(subtotal));
        }
        if (tvDiscountPrice != null) {
            tvDiscountPrice.setText("-" + formatMoney(discountAmount));
            tvDiscountPrice.setTextColor(Color.parseColor(discountAmount > 0L ? "#0F766E" : "#6B627D"));
        }
        if (btnClearPromo != null) {
            boolean hasApplied = activePromotion != null && !appliedPromoCode.isEmpty() && discountAmount > 0L;
            btnClearPromo.setVisibility(hasApplied ? View.VISIBLE : View.GONE);
        }
        if (tvTotalPrice != null) {
            tvTotalPrice.setText(formatMoney(finalTotal));
        }
        if (btnCart != null) {
            btnCart.setText("Đơn hàng (" + cartList.size() + ")");
        }
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        outState.putString(STATE_BARCODE, edtBarcode != null ? edtBarcode.getText().toString() : "");
        outState.putString(STATE_CATEGORY, selectedCategory);
        outState.putBoolean(STATE_SUMMARY_VISIBLE, cardSummary != null && cardSummary.getVisibility() == View.VISIBLE);
        outState.putString(STATE_STATUS_TYPE, currentStateType);
        outState.putString(STATE_STATUS_TEXT, tvPosStatus != null ? tvPosStatus.getText().toString() : "");
    }

    private static String getJsonString(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) return obj.get(k).getAsString();
        }
        return "";
    }

    private static int getJsonInt(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) {
                try {
                    return obj.get(k).getAsInt();
                } catch (Exception ignored) {
                }
            }
        }
        return 0;
    }

    private static long getJsonLong(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) {
                try {
                    JsonElement el = obj.get(k);
                    if (el.isJsonPrimitive()) {
                        JsonPrimitive p = el.getAsJsonPrimitive();
                        if (p.isNumber()) {
                            return Math.round(p.getAsBigDecimal().doubleValue());
                        }
                        String raw = p.getAsString().trim().replace(",", ".");
                        if (!raw.isEmpty()) {
                            return Math.round(new BigDecimal(raw).doubleValue());
                        }
                    }
                } catch (Exception ignored) {
                }
            }
        }
        return 0L;
    }

    private String formatMoney(long amount) {
        return String.format(Locale.US, "%,d đ", amount).replace(',', '.');
    }

    private String formatMoneyD(long amount) {
        if (amount == 0L) {
            return "0d";
        }
        return String.format(Locale.US, "%,d", amount).replace(',', '.') + "d";
    }

    private String centerLine(String text, int width) {
        if (text == null) {
            text = "";
        }
        if (text.length() >= width) {
            return text;
        }
        int leftPadding = (width - text.length()) / 2;
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < leftPadding; i++) {
            sb.append(' ');
        }
        sb.append(text);
        return sb.toString();
    }

    private String buildInvoiceText(InvoiceResult invoice, String paymentMethod) {
        String divider = "====================================";
        String subDivider = "------------------------------------";
        StringBuilder sb = new StringBuilder();
        sb.append(divider).append("\n");
        sb.append(centerLine("CUA HANG BACH HOA", RECEIPT_WIDTH)).append("\n");
        sb.append(centerLine("HOA DON BAN HANG", RECEIPT_WIDTH)).append("\n");
        sb.append(centerLine("DA THANH TOAN", RECEIPT_WIDTH)).append("\n");
        sb.append(divider).append("\n");
        sb.append("Ma hoa don      : ").append(safeText(invoice.getInvoiceCode())).append("\n");
        sb.append("Ngay lap        : ").append(safeText(invoice.getCreatedDate())).append("\n");
        sb.append("Gio thanh toan  : ").append(safeText(invoice.getCreatedTime())).append("\n");
        sb.append("Thanh toan      : ").append(paymentText(paymentMethod)).append("\n");
        sb.append(subDivider).append("\n");
        sb.append("CHI TIET DON HANG\n");
        sb.append(String.format(Locale.US, "%-20s %2s %10s\n", "San pham", "SL", "Thanh tien"));
        sb.append(subDivider).append("\n");

        if (invoice.getItems() != null) {
            for (InvoiceResult.LineItem item : invoice.getItems()) {
                String name = safeText(item.getProductName());
                if (name.length() > 20) {
                    name = name.substring(0, 19) + ".";
                }
                sb.append(String.format(Locale.US, "%-20s %2d %10s\n",
                        name,
                        item.getQuantity(),
                        formatMoneyD(item.getLineTotal())));
            }
        }

        sb.append(subDivider).append("\n");
        sb.append(String.format(Locale.US, "%-16s: %17s\n",
                "Tam tinh", formatMoneyD(invoice.getSubtotalAmount())));
        sb.append(String.format(Locale.US, "%-16s: %17s\n",
                "Giam gia", formatMoneyD(invoice.getDiscountAmount())));
        sb.append(String.format(Locale.US, "%-16s: %17s\n",
                "TONG THANH TOAN", formatMoneyD(invoice.getTotalAmount())));
        sb.append(divider).append("\n");
        sb.append(centerLine("CAM ON QUY KHACH!", RECEIPT_WIDTH)).append("\n");
        sb.append(centerLine("Hen gap lai lan sau.", RECEIPT_WIDTH)).append("\n");
        sb.append(divider).append("\n");
        return sb.toString();
    }

    private String paymentText(String method) {
        if (method == null) return "-";
        switch (method) {
            case "TIEN_MAT":
                return "Tien mat";
            case "CHUYEN_KHOAN":
                return "Chuyen khoan";
            case "VI_DIEN_TU":
                return "Vi dien tu";
            default:
                return method;
        }
    }

    private String safeText(String value) {
        return value == null ? "" : value;
    }

    private java.io.File exportInvoiceToTxt(InvoiceResult invoice) {
        java.io.File dir = getExternalFilesDir(android.os.Environment.DIRECTORY_DOCUMENTS);
        if (dir != null && !dir.exists()) {
            dir.mkdirs();
        }
        String fileName = "HoaDon_" + invoice.getInvoiceCode() + ".txt";
        java.io.File file = new java.io.File(dir, fileName);
        String content = buildInvoiceText(invoice, lastPaymentMethod);

        try (java.io.FileOutputStream fos = new java.io.FileOutputStream(file)) {
            fos.write(content.getBytes(java.nio.charset.StandardCharsets.UTF_8));
            fos.flush();
            Toast.makeText(this, "Đã xuất hóa đơn: " + file.getName(), Toast.LENGTH_LONG).show();
            return file;
        } catch (java.io.IOException e) {
            Toast.makeText(this, "Xuất hóa đơn thất bại: " + e.getMessage(), Toast.LENGTH_SHORT).show();
            return null;
        }
    }

    private void shareInvoiceText(InvoiceResult invoice) {
        android.content.Intent shareIntent = new android.content.Intent(android.content.Intent.ACTION_SEND);
        shareIntent.setType("text/plain");
        shareIntent.putExtra(android.content.Intent.EXTRA_SUBJECT, "Hóa đơn " + invoice.getInvoiceCode());
        shareIntent.putExtra(android.content.Intent.EXTRA_TEXT, buildInvoiceText(invoice, lastPaymentMethod));
        startActivity(android.content.Intent.createChooser(shareIntent, "Xuất / Chia sẻ hóa đơn"));
    }

    private void showInvoiceDialog(InvoiceResult invoice, Runnable onCloseResetCart) {
        android.widget.ScrollView scrollView = new android.widget.ScrollView(this);
        android.widget.TextView tvInvoice = new android.widget.TextView(this);
        int pad = (int) (16 * getResources().getDisplayMetrics().density);
        tvInvoice.setPadding(pad, pad, pad, pad);
        tvInvoice.setTextIsSelectable(true);
        tvInvoice.setTextSize(12f);
        tvInvoice.setTypeface(android.graphics.Typeface.MONOSPACE);
        tvInvoice.setText(buildInvoiceText(invoice, lastPaymentMethod));
        scrollView.addView(tvInvoice);

        AlertDialog dialog = new AlertDialog.Builder(this)
                .setTitle("Hóa đơn " + invoice.getInvoiceCode())
                .setView(scrollView)
                .setCancelable(false)
                .setPositiveButton("Xuất file (.txt)", null)
                .setNeutralButton("Chia sẻ", null)
                .setNegativeButton("Đóng", (d, which) -> {
                    if (onCloseResetCart != null) {
                        onCloseResetCart.run();
                    }
                    d.dismiss();
                })
                .create();

        dialog.setOnShowListener(d -> {
            Button btnExport = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
            if (btnExport != null) {
                btnExport.setOnClickListener(v -> exportInvoiceToTxt(invoice));
            }

            Button btnShare = dialog.getButton(AlertDialog.BUTTON_NEUTRAL);
            if (btnShare != null) {
                btnShare.setOnClickListener(v -> shareInvoiceText(invoice));
            }
        });

        dialog.show();
    }
}