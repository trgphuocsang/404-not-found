package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.os.Parcelable;
import android.content.Intent;
import android.content.ContentResolver;
import android.database.Cursor;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;
import android.net.Uri;
import android.widget.ArrayAdapter;
import android.widget.AutoCompleteTextView;
import android.widget.Button;
import android.widget.CheckBox;
import android.widget.Spinner;
import android.widget.Toast;
import android.widget.TextView;
import androidx.activity.result.ActivityResultLauncher;
import androidx.activity.result.contract.ActivityResultContracts;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AlertDialog;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;
import com.google.android.material.dialog.MaterialAlertDialogBuilder;
import com.google.gson.JsonObject;
import com.google.gson.Gson;
import java.util.ArrayList;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.io.IOException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import com.nhom404.bachhoa.admin.ui.ContentStateView;
import android.view.View;
import android.view.ViewGroup;
import com.nhom404.bachhoa.admin.model.Product;
import com.nhom404.bachhoa.admin.network.ApiClient;
import android.view.LayoutInflater;
import android.util.Log;
import android.widget.EditText;
import android.view.inputmethod.EditorInfo;
import android.widget.ImageView;
import com.bumptech.glide.Glide;

import java.text.NumberFormat;
import java.util.Locale;

import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;
import okhttp3.MediaType;
import okhttp3.MultipartBody;
import okhttp3.RequestBody;

public class ProductListActivity extends NavigationActivity {
    private ContentStateView contentState;
    private RecyclerView productList;
    private ProductAdapter productAdapter;
    private Call<List<Product>> productCall;
    private Call<List<JsonObject>> categoriesCall;
    private Call<JsonObject> mutationCall;
    private Call<JsonObject> uploadCall;
    private final ExecutorService imageReader = Executors.newSingleThreadExecutor();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private String lastKeyword;
    private AlertDialog productFormDialog;
    private View activeProductForm;
    private Product activeFormProduct;
    private Bundle pendingFormRestore;
    private Uri selectedImageUri;
    private ImageView formImagePreview;
    private TextView formImageNote;
    private final ActivityResultLauncher<Intent> imagePicker =
            registerForActivityResult(new ActivityResultContracts.StartActivityForResult(), result -> {
                if (result.getResultCode() != RESULT_OK || result.getData() == null
                        || result.getData().getData() == null) return;
                Uri uri = result.getData().getData();
                int grantFlags = result.getData().getFlags()
                        & (Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
                try {
                    getContentResolver().takePersistableUriPermission(uri, grantFlags);
                } catch (SecurityException ignored) {
                    // Preview remains available for the current screen session.
                }
                selectedImageUri = uri;
                if (formImagePreview != null) {
                    Glide.with(this).load(uri).centerCrop()
                            .placeholder(android.R.drawable.ic_menu_gallery)
                            .into(formImagePreview);
                }
                if (formImageNote != null) {
                    formImageNote.setText(R.string.product_image_upload_pending);
                }
            });
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setPageContent(R.layout.activity_product_list);
        findViewById(R.id.productBack).setOnClickListener(v -> finish());

        contentState = new ContentStateView(
                findViewById(R.id.stateContainer)
        );

        productList = findViewById(R.id.productList);
        productList.setLayoutManager(new LinearLayoutManager(this));
        HeaderScrollBehavior.attach(productList, findViewById(R.id.productHeader));
        productAdapter = new ProductAdapter();
        productList.setAdapter(productAdapter);

        findViewById(R.id.btnAddProduct).setOnClickListener(v -> openProductForm(null));

        loadProducts(null);

        EditText search = findViewById(
                R.id.etSearchProduct
        );
//        Khi nhấn nút search trên phím
        search.setOnEditorActionListener(
                (view, actionId, event) -> {

                    if (actionId == EditorInfo.IME_ACTION_SEARCH) {

                        String keyword = search
                                .getText()
                                .toString()
                                .trim();

                        loadProducts(
                                keyword.isEmpty() ? null : keyword
                        );

                        return true;
                    }

                    return false;
                }
        );

        if (savedInstanceState != null && savedInstanceState.getBoolean("product_form_open")) {
            pendingFormRestore = savedInstanceState;
            String productJson = savedInstanceState.getString("product_form_product");
            Product product = productJson == null ? null : new Gson().fromJson(productJson, Product.class);
            openProductForm(product);
        }
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        if (activeProductForm == null) return;
        outState.putBoolean("product_form_open", true);
        if (activeFormProduct != null) {
            outState.putString("product_form_product", new Gson().toJson(activeFormProduct));
        }
        saveFormText(outState, activeProductForm, R.id.productCode, "product_code");
        saveFormText(outState, activeProductForm, R.id.productBarcode, "product_barcode");
        saveFormText(outState, activeProductForm, R.id.productName, "product_name");
        saveFormText(outState, activeProductForm, R.id.productUnit, "product_unit");
        saveFormText(outState, activeProductForm, R.id.productPrice, "product_price");
        saveFormText(outState, activeProductForm, R.id.productMinimumStock, "product_minimum");
        saveFormText(outState, activeProductForm, R.id.productDescription, "product_description");
        saveFormText(outState, activeProductForm, R.id.productImageUrl, "product_image_url");
        outState.putInt("product_category_position",
                ((Spinner) activeProductForm.findViewById(R.id.productCategory)).getSelectedItemPosition());
        outState.putBoolean("product_active",
                ((CheckBox) activeProductForm.findViewById(R.id.productActive)).isChecked());
        if (selectedImageUri != null) outState.putString("product_selected_image", selectedImageUri.toString());
    }

    private void saveFormText(Bundle state, View form, int viewId, String key) {
        state.putString(key, ((EditText) form.findViewById(viewId)).getText().toString());
    }

    private void loadProducts(String keyword) {
        lastKeyword = keyword;
        if (productCall != null) {
            productCall.cancel();
        }

        // 1. Hiển thị trạng thái đang tải
        productList.setVisibility(View.GONE);
        contentState.showLoading();

        // 2. Tạo yêu cầu lấy sản phẩm
        productCall = ApiClient
                .getApiService(this)
                .getProducts(keyword, 50, 0);

        // 3. Nhận kết quả bất đồng bộ
        productCall.enqueue(new Callback<List<Product>>() {

            @Override
            public void onResponse(
                    Call<List<Product>> call,
                    Response<List<Product>> response
            ) {

                if (call.isCanceled()
                        || isFinishing()
                        || isDestroyed()) {
                    return;
                }

                // 4. Backend trả về HTTP không thành công
                if (!response.isSuccessful()) {
                    Log.e("NHOM404_ProductList", "HTTP status: " + response.code());
                    contentState.showError(
                            () -> loadProducts(keyword)
                    );
                    return;
                }

                // 5. Đọc danh sách
                List<Product> products = response.body();

                // 6. Danh sách rỗng
                if (products == null) {
                    contentState.showError(
                            () -> loadProducts(keyword)
                    );
                    return;
                }

                if (products.isEmpty()) {
                    contentState.showEmpty();
                    return;
                }

                // 7. Có dữ liệu
                contentState.hide();

                productList.setVisibility(
                        View.VISIBLE
                );

                renderProducts(products);
            }

            @Override
            public void onFailure(
                    Call<List<Product>> call,
                    Throwable throwable
            ) {

                if (call.isCanceled()
                        || isFinishing()
                        || isDestroyed()) {
                    return;
                }

                contentState.showError(
                        () -> loadProducts(keyword)
                );
            }
        });
    }

    private void openProductForm(Product product) {
        if (categoriesCall != null) categoriesCall.cancel();
        categoriesCall = ApiClient.getApiService(this).getCategories();
        categoriesCall.enqueue(new Callback<List<JsonObject>>() {
            @Override
            public void onResponse(Call<List<JsonObject>> call, Response<List<JsonObject>> response) {
                if (call.isCanceled() || isFinishing() || isDestroyed()) return;
                if (!response.isSuccessful() || response.body() == null || response.body().isEmpty()) {
                    Toast.makeText(ProductListActivity.this,
                            "Không tải được danh mục để lập sản phẩm.", Toast.LENGTH_LONG).show();
                    return;
                }
                showProductForm(product, response.body(), pendingFormRestore);
                pendingFormRestore = null;
            }

            @Override
            public void onFailure(Call<List<JsonObject>> call, Throwable error) {
                if (!call.isCanceled() && !isFinishing() && !isDestroyed()) {
                    Toast.makeText(ProductListActivity.this,
                            "Không tải được danh mục. Hãy thử lại.", Toast.LENGTH_LONG).show();
                }
            }
        });
    }

    private void showProductForm(Product product, List<JsonObject> categories, Bundle restore) {
        selectedImageUri = null;
        View form = getLayoutInflater().inflate(R.layout.dialog_product, null);
        EditText code = form.findViewById(R.id.productCode);
        EditText barcode = form.findViewById(R.id.productBarcode);
        EditText name = form.findViewById(R.id.productName);
        Spinner categorySpinner = form.findViewById(R.id.productCategory);
        AutoCompleteTextView unit = form.findViewById(R.id.productUnit);
        unit.setAdapter(new ArrayAdapter<>(this, android.R.layout.simple_dropdown_item_1line,
                new String[] {"cái", "chai", "lọ", "gói", "hộp", "thùng", "kg", "g", "lít", "ml", "bịch", "vỉ"}));
        EditText price = form.findViewById(R.id.productPrice);
        EditText minimum = form.findViewById(R.id.productMinimumStock);
        EditText description = form.findViewById(R.id.productDescription);
        EditText imageUrl = form.findViewById(R.id.productImageUrl);
        CheckBox active = form.findViewById(R.id.productActive);
        formImagePreview = form.findViewById(R.id.productImagePreview);
        formImageNote = form.findViewById(R.id.productImageNote);
        activeProductForm = form;
        activeFormProduct = product;

        List<Integer> categoryIds = new ArrayList<>();
        List<String> categoryNames = new ArrayList<>();
        categoryNames.add(getString(R.string.product_select_category));
        categoryIds.add(-1);
        for (JsonObject category : categories) {
            categoryIds.add(category.get("id").getAsInt());
            categoryNames.add(category.get("ten_danh_muc").getAsString());
        }
        categorySpinner.setAdapter(new ArrayAdapter<>(this,
                android.R.layout.simple_spinner_dropdown_item, categoryNames));

        if (product != null) {
            code.setText(product.getCode());
            barcode.setText(product.getBarcode());
            name.setText(product.getName());
            unit.setText(product.getUnit());
            price.setText(product.getPrice());
            minimum.setText(String.valueOf(product.getMinimumStock()));
            description.setText(product.getDescription());
            imageUrl.setText(product.getImageUrl());
            active.setChecked("DANG_BAN".equals(product.getStatus()));
            for (int i = 1; i < categoryIds.size(); i++) {
                if (categoryIds.get(i) == product.getCategoryId()) {
                    categorySpinner.setSelection(i);
                    break;
                }
            }
            if (product.getImageUrl() != null && !product.getImageUrl().isEmpty()) {
                Glide.with(this).load(product.getImageUrl())
                        .placeholder(android.R.drawable.ic_menu_gallery).centerCrop()
                        .into(formImagePreview);
            }
        } else {
            active.setChecked(true);
        }
        if (restore != null) {
            restoreFormText(restore, code, "product_code");
            restoreFormText(restore, barcode, "product_barcode");
            restoreFormText(restore, name, "product_name");
            restoreFormText(restore, unit, "product_unit");
            restoreFormText(restore, price, "product_price");
            restoreFormText(restore, minimum, "product_minimum");
            restoreFormText(restore, description, "product_description");
            restoreFormText(restore, imageUrl, "product_image_url");
            int categoryPosition = restore.getInt("product_category_position", 0);
            if (categoryPosition >= 0 && categoryPosition < categorySpinner.getCount()) {
                categorySpinner.setSelection(categoryPosition);
            }
            active.setChecked(restore.getBoolean("product_active", true));
            String selectedImage = restore.getString("product_selected_image");
            if (selectedImage != null) {
                selectedImageUri = Uri.parse(selectedImage);
                Glide.with(this).load(selectedImageUri).centerCrop()
                        .placeholder(android.R.drawable.ic_menu_gallery).into(formImagePreview);
                formImageNote.setText(R.string.product_image_upload_pending);
            }
        }
        form.findViewById(R.id.btnChooseProductImage).setOnClickListener(v -> {
            Intent pick = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            pick.setType("image/*");
            pick.addCategory(Intent.CATEGORY_OPENABLE);
            pick.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION);
            imagePicker.launch(pick);
        });

        AlertDialog dialog = new MaterialAlertDialogBuilder(this)
                .setTitle(product == null ? R.string.product_add : R.string.product_edit)
                .setView(form)
                .setNegativeButton("Hủy", null)
                .setPositiveButton("Lưu", null)
                .create();
        productFormDialog = dialog;
        dialog.setOnDismissListener(ignored -> {
            if (productFormDialog == dialog) {
                productFormDialog = null;
                activeProductForm = null;
                activeFormProduct = null;
                formImagePreview = null;
                formImageNote = null;
                selectedImageUri = null;
            }
        });
        dialog.setOnShowListener(ignored -> dialog.getButton(AlertDialog.BUTTON_POSITIVE)
                .setOnClickListener(v -> {
                    String productCode = code.getText().toString().trim();
                    String productBarcode = barcode.getText().toString().trim();
                    String productName = name.getText().toString().trim();
                    String productUnit = unit.getText().toString().trim();
                    String priceText = price.getText().toString().trim();
                    String minimumText = minimum.getText().toString().trim();
                    if (productBarcode.isEmpty() || productName.isEmpty()
                            || productUnit.isEmpty() || priceText.isEmpty()
                            || categorySpinner.getSelectedItemPosition() == 0) {
                        Toast.makeText(this, R.string.product_required_error, Toast.LENGTH_SHORT).show();
                        return;
                    }
                    if (productCode.length() > 30 || productBarcode.length() > 50
                            || productName.length() > 180 || productUnit.length() > 30) {
                        Toast.makeText(this, "Kiểm tra độ dài mã, mã vạch, tên và đơn vị tính.", Toast.LENGTH_LONG).show();
                        return;
                    }
                    double salePrice;
                    int minimumStock;
                    try {
                        salePrice = Double.parseDouble(priceText);
                        minimumStock = minimumText.isEmpty() ? 10 : Integer.parseInt(minimumText);
                    if (!Double.isFinite(salePrice) || salePrice < 0 || minimumStock < 0) {
                        throw new NumberFormatException();
                    }
                    } catch (NumberFormatException invalid) {
                        Toast.makeText(this, "Giá bán và tồn tối thiểu phải là số không âm.", Toast.LENGTH_LONG).show();
                        return;
                    }
                    JsonObject body = new JsonObject();
                    if (!productCode.isEmpty()) body.addProperty("maSanPham", productCode);
                    body.addProperty("maVach", productBarcode);
                    body.addProperty("danhMucId", categoryIds.get(categorySpinner.getSelectedItemPosition()));
                    body.addProperty("tenSanPham", productName);
                    body.addProperty("donViTinh", productUnit);
                    body.addProperty("giaBan", salePrice);
                    body.addProperty("tonToiThieu", minimumStock);
                    body.addProperty("moTa", description.getText().toString().trim());
                    String savedImageUrl = imageUrl.getText().toString().trim();
                    body.addProperty("trangThai", active.isChecked() ? "DANG_BAN" : "NGUNG_BAN");
                    if (selectedImageUri != null) {
                        uploadSelectedImage(selectedImageUri, body, dialog, product);
                    } else {
                        body.addProperty("hinhAnh", savedImageUrl);
                        saveProduct(dialog, body, product);
                    }
                }));
        dialog.show();
    }

    private void restoreFormText(Bundle state, EditText field, String key) {
        if (state.containsKey(key)) field.setText(state.getString(key));
    }

    private void uploadSelectedImage(Uri uri, JsonObject productBody, AlertDialog dialog, Product product) {
        Button save = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
        save.setEnabled(false);
        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(false);
        dialog.setCancelable(false);

        imageReader.execute(() -> {
            byte[] bytes;
            String mime;
            String filename;
            try {
                ContentResolver resolver = getContentResolver();
                mime = resolver.getType(uri);
                if (mime == null || !(mime.equals("image/jpeg") || mime.equals("image/png")
                        || mime.equals("image/webp") || mime.equals("image/gif"))) {
                    throw new IOException("Chỉ hỗ trợ JPG, PNG, WEBP hoặc GIF.");
                }
                filename = displayName(resolver, uri);
                try (InputStream input = resolver.openInputStream(uri);
                     ByteArrayOutputStream output = new ByteArrayOutputStream()) {
                    if (input == null) throw new IOException("Không đọc được ảnh đã chọn.");
                    byte[] buffer = new byte[8192];
                    int total = 0;
                    int read;
                    while ((read = input.read(buffer)) != -1) {
                        total += read;
                        if (total > 5 * 1024 * 1024) {
                            throw new IOException("Ảnh phải nhỏ hơn hoặc bằng 5 MB.");
                        }
                        output.write(buffer, 0, read);
                    }
                    bytes = output.toByteArray();
                }
            } catch (IOException | SecurityException error) {
                mainHandler.post(() -> {
                    if (isFinishing() || isDestroyed()) return;
                    save.setEnabled(true);
                    dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(true);
                    dialog.setCancelable(true);
                    Toast.makeText(this, error.getMessage(), Toast.LENGTH_LONG).show();
                });
                return;
            }

            MediaType mediaType = MediaType.parse(mime);
            RequestBody requestBody = RequestBody.create(mediaType, bytes);
            MultipartBody.Part part = MultipartBody.Part.createFormData("file", filename, requestBody);
            uploadCall = ApiClient.getApiService(this).uploadProductImage(part);
            uploadCall.enqueue(new Callback<JsonObject>() {
                @Override
                public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                    if (call.isCanceled() || isFinishing() || isDestroyed()) return;
                    if (!response.isSuccessful() || response.body() == null
                            || !response.body().has("url") || response.body().get("url").isJsonNull()) {
                        save.setEnabled(true);
                        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(true);
                        dialog.setCancelable(true);
                        Toast.makeText(ProductListActivity.this,
                                "Tải ảnh lên chưa thành công (HTTP " + response.code() + ").",
                                Toast.LENGTH_LONG).show();
                        return;
                    }
                    productBody.addProperty("hinhAnh", response.body().get("url").getAsString());
                    saveProduct(dialog, productBody, product);
                }

                @Override
                public void onFailure(Call<JsonObject> call, Throwable error) {
                    if (call.isCanceled() || isFinishing() || isDestroyed()) return;
                    save.setEnabled(true);
                    dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(true);
                    dialog.setCancelable(true);
                    Toast.makeText(ProductListActivity.this,
                            "Không tải được ảnh lên. Bạn có thể thử lại.",
                            Toast.LENGTH_LONG).show();
                }
            });
        });
    }

    private String displayName(ContentResolver resolver, Uri uri) {
        try (Cursor cursor = resolver.query(uri, null, null, null, null)) {
            if (cursor != null && cursor.moveToFirst()) {
                int index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME);
                if (index >= 0) {
                    String name = cursor.getString(index);
                    if (name != null && !name.trim().isEmpty()) return name;
                }
            }
        } catch (RuntimeException ignored) {
            // Use the generic image name when the provider has no display name.
        }
        return "product-image";
    }

    private void saveProduct(AlertDialog dialog, JsonObject body, Product product) {
        Button save = dialog.getButton(AlertDialog.BUTTON_POSITIVE);
        save.setEnabled(false);
        dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(false);
        dialog.setCancelable(false);
        mutationCall = product == null
                ? ApiClient.getApiService(this).createProduct(body)
                : ApiClient.getApiService(this).updateProduct(product.getId(), body);
        mutationCall.enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                if (call.isCanceled() || isFinishing() || isDestroyed()) return;
                save.setEnabled(true);
                if (!response.isSuccessful()) {
                    dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(true);
                    dialog.setCancelable(true);
                    Toast.makeText(ProductListActivity.this,
                            response.code() == 409 ? "Mã sản phẩm hoặc mã vạch đã tồn tại."
                                    : "Không lưu được sản phẩm (HTTP " + response.code() + ").",
                            Toast.LENGTH_LONG).show();
                    return;
                }
                dialog.dismiss();
                Toast.makeText(ProductListActivity.this, R.string.product_save_success, Toast.LENGTH_SHORT).show();
                loadProducts(lastKeyword);
            }

            @Override
            public void onFailure(Call<JsonObject> call, Throwable error) {
                if (call.isCanceled() || isFinishing() || isDestroyed()) return;
                save.setEnabled(true);
                dialog.getButton(AlertDialog.BUTTON_NEGATIVE).setEnabled(true);
                dialog.setCancelable(true);
                Toast.makeText(ProductListActivity.this,
                        "Chưa nhận được kết quả lưu. Tải lại danh sách để kiểm tra.",
                        Toast.LENGTH_LONG).show();
                loadProducts(lastKeyword);
            }
        });
    }

    private void confirmDelete(Product product) {
        new MaterialAlertDialogBuilder(this)
                .setTitle(R.string.product_delete)
                .setMessage(getString(R.string.product_confirm_delete, product.getName()))
                .setNegativeButton("Hủy", null)
                .setPositiveButton(R.string.product_delete, (dialog, which) -> {
                    mutationCall = ApiClient.getApiService(this).deleteProduct(product.getId());
                    mutationCall.enqueue(new Callback<JsonObject>() {
                        @Override
                        public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                            if (call.isCanceled() || isFinishing() || isDestroyed()) return;
                            if (!response.isSuccessful()) {
                                Toast.makeText(ProductListActivity.this,
                                        response.code() == 409 ? R.string.product_delete_blocked
                                                : R.string.state_error, Toast.LENGTH_LONG).show();
                                return;
                            }
                            Toast.makeText(ProductListActivity.this, R.string.product_delete_success,
                                    Toast.LENGTH_SHORT).show();
                            loadProducts(lastKeyword);
                        }

                        @Override
                        public void onFailure(Call<JsonObject> call, Throwable error) {
                            if (!call.isCanceled() && !isFinishing() && !isDestroyed()) {
                                Toast.makeText(ProductListActivity.this, R.string.state_error,
                                        Toast.LENGTH_LONG).show();
                            }
                        }
                    });
                })
                .show();
    }

    private void renderProducts(List<Product> products) {
        productAdapter.replace(products);
    }

    private final class ProductAdapter extends RecyclerView.Adapter<ProductAdapter.Holder> {
        private final List<Product> items = new ArrayList<>();

        void replace(List<Product> products) {
            items.clear();
            items.addAll(products);
            notifyDataSetChanged();
        }

        final class Holder extends RecyclerView.ViewHolder {
            final ImageView image;
            final TextView name;
            final TextView code;
            final TextView price;
            final TextView stock;

            Holder(View item) {
                super(item);
                image = item.findViewById(R.id.ivProductImage);
                name = item.findViewById(R.id.tvProductName);
                code = item.findViewById(R.id.tvProductCode);
                price = item.findViewById(R.id.tvProductPrice);
                stock = item.findViewById(R.id.tvProductStock);
            }
        }

        @NonNull
        @Override
        public Holder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
            View item = LayoutInflater.from(parent.getContext())
                    .inflate(R.layout.item_product, parent, false);
            return new Holder(item);
        }

        @Override
        public void onBindViewHolder(@NonNull Holder holder, int position) {
            Product product = items.get(position);
            holder.name.setText(product.getName());
            holder.code.setText(product.getCode());
            holder.price.setText(formatPrice(product.getPrice()));
            holder.stock.setText(getString(R.string.product_stock_format, product.getStock()));
            Glide.with(holder.image)
                    .load(product.getImageUrl())
                    .placeholder(android.R.drawable.ic_menu_gallery)
                    .error(android.R.drawable.ic_menu_gallery)
                    .centerCrop()
                    .into(holder.image);
            holder.itemView.findViewById(R.id.btnEditProduct)
                    .setOnClickListener(v -> openProductForm(product));
            holder.itemView.findViewById(R.id.btnDeleteProduct)
                    .setOnClickListener(v -> confirmDelete(product));
        }

        @Override
        public int getItemCount() { return items.size(); }
    }

    private String formatPrice(String rawPrice) {

        if (rawPrice == null) {
            return getString(
                    R.string.product_price_unknown
            );
        }

        try {
            double value = Double.parseDouble(rawPrice);

            NumberFormat formatter =
                    NumberFormat.getNumberInstance(
                            new Locale("vi", "VN")
                    );

            return formatter.format(value) + " ₫";

        } catch (NumberFormatException e) {
            return getString(
                    R.string.product_price_unknown
            );
        }
    }

    @Override
    protected void onDestroy() {

        if (productCall != null) {
            productCall.cancel();
        }
        if (categoriesCall != null) categoriesCall.cancel();
        if (mutationCall != null) mutationCall.cancel();
        if (uploadCall != null) uploadCall.cancel();
        imageReader.shutdownNow();

        super.onDestroy();
    }
}
