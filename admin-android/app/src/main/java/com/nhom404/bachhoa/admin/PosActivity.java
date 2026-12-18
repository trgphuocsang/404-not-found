package com.nhom404.bachhoa.admin;

import android.graphics.Color;
import android.os.Bundle;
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

import com.google.android.material.snackbar.Snackbar;
import com.journeyapps.barcodescanner.ScanContract;
import com.journeyapps.barcodescanner.ScanOptions;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class PosActivity extends AppCompatActivity {

    private static final String TAG = "Nhom404_Pos";
    private static final String STATE_BARCODE = "state_pos_barcode";
    private static final String STATE_SUMMARY_VISIBLE = "state_pos_summary_visible";
    private static final String STATE_STATUS_TEXT = "state_pos_status_text";
    private static final String STATE_STATUS_TYPE = "state_pos_status_type";

    private static final String STATE_LOADING = "LOADING";
    private static final String STATE_SUCCESS = "SUCCESS";
    private static final String STATE_ERROR = "ERROR";
    private static final int RECEIPT_WIDTH = 36;

    // Khi có API thật của backend, đổi sang repository dùng ApiClient chung của TV4
    private final PosRepository posRepository = new MockPosRepository();

    private RecyclerView rvProducts;
    private RecyclerView rvCartItems;
    private CartAdapter cartAdapter;
    private List<CartItem> cartList;

    private Button btnBackPos, btnCart, btnCheckout, btnScan;
    private EditText edtBarcode;
    private CardView cardSummary;
    private TextView tvTotalPrice;
    private TextView tvProductEmpty;
    private TextView tvPosStatus;
    private ProgressBar progressPos;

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
        EdgeToEdge.enable(this);
        setContentView(R.layout.activity_pos);

        View root = findViewById(R.id.posRoot);
        btnBackPos = findViewById(R.id.btnBackPos);
        btnCart = findViewById(R.id.btnCart);
        btnCheckout = findViewById(R.id.btnCheckout);
        btnScan = findViewById(R.id.btnScan);
        edtBarcode = findViewById(R.id.edtBarcode);
        cardSummary = findViewById(R.id.cardSummary);
        tvTotalPrice = findViewById(R.id.tvTotalPrice);
        tvProductEmpty = findViewById(R.id.tvProductEmpty);
        rvProducts = findViewById(R.id.rvProducts);
        rvCartItems = findViewById(R.id.rvCartItems);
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
        rvCartItems.setLayoutManager(new LinearLayoutManager(this));

        cartList = new ArrayList<>();
        // Dữ liệu mẫu kiểm tra giỏ hàng
        cartList.add(new CartItem("SP01", "Mì Hảo Hảo chua cay", 4500, 2));
        cartList.add(new CartItem("SP02", "Nước ngọt Coca Cola", 10000, 3));
        cartList.add(new CartItem("SP03", "Bánh snack Oishi", 6000, 1));

        cartAdapter = new CartAdapter(cartList, this::onCartChanged);
        rvCartItems.setAdapter(cartAdapter);

        syncProductListState();
        calculateTotalPrice();

        if (savedInstanceState != null) {
            if (edtBarcode != null) {
                edtBarcode.setText(savedInstanceState.getString(STATE_BARCODE, ""));
            }
            boolean showSummary = savedInstanceState.getBoolean(STATE_SUMMARY_VISIBLE, false);
            cardSummary.setVisibility(showSummary ? View.VISIBLE : View.GONE);
            String savedType = savedInstanceState.getString(STATE_STATUS_TYPE, STATE_SUCCESS);
            String savedMsg = savedInstanceState.getString(STATE_STATUS_TEXT, "Sẵn sàng quét mã / lập hóa đơn");
            setPosState(STATE_LOADING.equals(savedType) ? STATE_SUCCESS : savedType, savedMsg);
        } else {
            setPosState(STATE_SUCCESS, "Sẵn sàng quét mã / lập hóa đơn");
        }

        if (edtBarcode != null) {
            edtBarcode.setOnEditorActionListener((v, actionId, event) -> {
                if (actionId == EditorInfo.IME_ACTION_SEARCH
                        || actionId == EditorInfo.IME_ACTION_DONE
                        || actionId == EditorInfo.IME_ACTION_GO
                        || actionId == EditorInfo.IME_NULL) {
                    String code = edtBarcode.getText().toString().trim();
                    if (code.isEmpty()) {
                        setPosState(STATE_ERROR, "Vui lòng nhập mã vạch sản phẩm");
                        Snackbar.make(rvCartItems, "Vui lòng nhập mã vạch sản phẩm", Snackbar.LENGTH_SHORT).show();
                    } else {
                        handleScannedBarcode(code);
                    }
                    return true;
                }
                return false;
            });
        }

        if (btnScan != null) {
            btnScan.setOnClickListener(v -> startBarcodeScan());
        }

        btnCart.setOnClickListener(v -> {
            if (cardSummary.getVisibility() == View.GONE) {
                cardSummary.setVisibility(View.VISIBLE);
            } else {
                cardSummary.setVisibility(View.GONE);
            }
        });

        btnCheckout.setOnClickListener(v -> {
            if (isBusy) {
                return;
            }
            if (cartList.isEmpty()) {
                setPosState(STATE_ERROR, "Giỏ hàng đang trống, không thể thanh toán");
                Snackbar.make(rvCartItems, "Giỏ hàng đang trống!", Snackbar.LENGTH_SHORT).show();
                return;
            }

            double totalAmount = 0;
            for (CartItem item : cartList) {
                totalAmount += item.getPrice() * item.getQuantity();
            }

            new AlertDialog.Builder(this)
                    .setTitle("Xác nhận thanh toán")
                    .setMessage("Tổng tiền: " + String.format(Locale.getDefault(), "%,.0f đ", totalAmount) + "\n\nTiến hành hoàn tất đơn hàng?")
                    .setPositiveButton("Xác nhận", (dialog, which) -> performCheckout())
                    .setNegativeButton("Hủy", null)
                    .show();
        });
    }

    private void onCartChanged() {
        calculateTotalPrice();
        syncProductListState();
    }

    private void syncProductListState() {
        boolean hasProductAdapter = rvProducts != null && rvProducts.getAdapter() != null && rvProducts.getAdapter().getItemCount() > 0;
        if (rvProducts != null) {
            rvProducts.setVisibility(hasProductAdapter ? View.VISIBLE : View.GONE);
        }
        if (tvProductEmpty != null) {
            tvProductEmpty.setVisibility(hasProductAdapter ? View.GONE : View.VISIBLE);
        }
    }

    private void setPosState(String stateType, String message) {
        currentStateType = stateType;
        boolean loading = STATE_LOADING.equals(stateType);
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
        if (tvPosStatus != null && message != null) {
            tvPosStatus.setVisibility(View.VISIBLE);
            tvPosStatus.setText(message);
            if (STATE_ERROR.equals(stateType)) {
                tvPosStatus.setTextColor(Color.parseColor("#DC2626"));
            } else if (loading) {
                tvPosStatus.setTextColor(Color.parseColor("#2563EB"));
            } else {
                tvPosStatus.setTextColor(Color.parseColor("#15803D"));
            }
        }
    }

    private void performCheckout() {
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

        posRepository.checkoutCart(invoiceItems, new PosCallback<InvoiceResult>() {
            @Override
            public void onSuccess(InvoiceResult invoice) {
                if (isFinishing() || isDestroyed()) return;
                setPosState(STATE_SUCCESS, "Thanh toán thành công #" + invoice.getInvoiceCode());
                Snackbar.make(rvCartItems, "Thanh toán thành công #" + invoice.getInvoiceCode(), Snackbar.LENGTH_SHORT).show();
                showInvoiceDialog(invoice, () -> {
                    cartList.clear();
                    cartAdapter.notifyDataSetChanged();
                    onCartChanged();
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
        });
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
        for (int i = 0; i < cartList.size(); i++) {
            CartItem item = cartList.get(i);
            if (code.equalsIgnoreCase(item.getId())) {
                item.setQuantity(item.getQuantity() + 1);
                cartAdapter.notifyItemChanged(i);
                onCartChanged();
                cardSummary.setVisibility(View.VISIBLE);
                setPosState(STATE_SUCCESS, "Đã tăng số lượng: " + item.getName());
                Snackbar.make(rvCartItems, "Đã tăng số lượng: " + item.getName(), Snackbar.LENGTH_SHORT).show();
                return;
            }
        }

        // thêm tạm để test luồng
        cartList.add(new CartItem(code, "SP mã " + code, 10000, 1));
        cartAdapter.notifyItemInserted(cartList.size() - 1);
        onCartChanged();
        cardSummary.setVisibility(View.VISIBLE);
        setPosState(STATE_SUCCESS, "Đã thêm sản phẩm mã: " + code);
        Snackbar.make(rvCartItems, "Đã quét mã: " + code, Snackbar.LENGTH_SHORT).show();
    }

    private void calculateTotalPrice() {
        double total = 0;
        for (CartItem item : cartList) {
            total += item.getPrice() * item.getQuantity();
        }
        tvTotalPrice.setText(String.format(Locale.getDefault(), "%,.0f đ", total));
        btnCart.setText("Giỏ hàng (" + cartList.size() + ")");
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        outState.putString(STATE_BARCODE, edtBarcode != null ? edtBarcode.getText().toString() : "");
        outState.putBoolean(STATE_SUMMARY_VISIBLE, cardSummary != null && cardSummary.getVisibility() == View.VISIBLE);
        outState.putString(STATE_STATUS_TYPE, currentStateType);
        outState.putString(STATE_STATUS_TEXT, tvPosStatus != null ? tvPosStatus.getText().toString() : "");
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

    private String buildInvoiceText(InvoiceResult invoice) {
        String divider = "====================================";
        String subDivider = "------------------------------------";
        StringBuilder sb = new StringBuilder();
        sb.append(divider).append("\n");
        sb.append(centerLine("CUA HANG BACH HOA", RECEIPT_WIDTH)).append("\n");
        sb.append(centerLine("HOA DON BAN HANG", RECEIPT_WIDTH)).append("\n");
        sb.append(centerLine("DA THANH TOAN", RECEIPT_WIDTH)).append("\n");
        sb.append(divider).append("\n");
        sb.append("Ma hoa don      : ").append(invoice.getInvoiceCode()).append("\n");
        sb.append("Ngay lap        : ").append(invoice.getCreatedDate()).append("\n");
        sb.append("Gio thanh toan  : ").append(invoice.getCreatedTime()).append("\n");
        sb.append(subDivider).append("\n");
        sb.append("CHI TIET DON HANG\n");
        sb.append(String.format(Locale.US, "%-20s %2s %10s\n", "San pham", "SL", "Thanh tien"));
        sb.append(subDivider).append("\n");

        if (invoice.getItems() != null) {
            for (InvoiceResult.LineItem item : invoice.getItems()) {
                String name = item.getProductName();
                if (name == null) {
                    name = "";
                }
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

    private java.io.File exportInvoiceToTxt(InvoiceResult invoice) {
        java.io.File dir = getExternalFilesDir(android.os.Environment.DIRECTORY_DOCUMENTS);
        if (dir != null && !dir.exists()) {
            //noinspection ResultOfMethodCallIgnored
            dir.mkdirs();
        }
        String fileName = "HoaDon_" + invoice.getInvoiceCode() + ".txt";
        java.io.File file = new java.io.File(dir, fileName);
        String content = buildInvoiceText(invoice);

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
        shareIntent.putExtra(android.content.Intent.EXTRA_TEXT, buildInvoiceText(invoice));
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
        tvInvoice.setText(buildInvoiceText(invoice));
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