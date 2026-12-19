package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.widget.TextView;
import com.nhom404.bachhoa.admin.ui.ContentStateView;
import android.view.View;
import android.widget.LinearLayout;
import com.nhom404.bachhoa.admin.model.Product;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.ui.ContentStateView;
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

import androidx.appcompat.app.AppCompatActivity;

public class ProductListActivity extends AppCompatActivity {
    private ContentStateView contentState;
    private LinearLayout productContainer;
    private Call<List<Product>> productCall;
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_product_list);

        TextView btnBack = findViewById(R.id.btnBack);
        btnBack.setOnClickListener(view -> finish());

        contentState = new ContentStateView(
                findViewById(R.id.stateContainer)
        );

        productContainer = findViewById(
                R.id.productContainer
        );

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
    }

    private void loadProducts(String keyword) {
        if (productCall != null) {
            productCall.cancel();
        }

        // 1. Hiển thị trạng thái đang tải
        productContainer.setVisibility(View.GONE);
        contentState.showLoading();

        // 2. Tạo yêu cầu lấy sản phẩm
        productCall = ApiClient
                .getApiService(this)
                .getProducts(null, 50, 0);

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
                    Log.e("ProductList", "HTTP status: " + response.code());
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

                productContainer.setVisibility(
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

                // 8. Không nhận được kết quả hợp lệ
                contentState.showError(
                        () -> loadProducts(keyword)
                );
            }
        });
    }

    private void renderProducts(List<Product> products) {

        productContainer.removeAllViews();

        LayoutInflater inflater =
                LayoutInflater.from(this);

        for (Product product : products) {

            View item = inflater.inflate(
                    R.layout.item_product,
                    productContainer,
                    false
            );

            ImageView image = item.findViewById(
                    R.id.ivProductImage
            );

            Glide.with(this)
                    .load(product.getImageUrl())
                    .placeholder(android.R.drawable.ic_menu_gallery)
                    .error(android.R.drawable.ic_menu_gallery)
                    .centerCrop()
                    .into(image);

            // Giữ nguyên phần hiển thị tên, mã, giá và tồn kho
            // đang có bên dưới.


            TextView name = item.findViewById(
                    R.id.tvProductName
            );

            TextView code = item.findViewById(
                    R.id.tvProductCode
            );

            TextView price = item.findViewById(
                    R.id.tvProductPrice
            );

            TextView stock = item.findViewById(
                    R.id.tvProductStock
            );

            name.setText(product.getName());

            code.setText(
                    getString(
                            R.string.product_code_format,
                            product.getCode()
                    )
            );

            price.setText(
                    formatPrice(product.getPrice())
            );

            stock.setText(
                    getString(
                            R.string.product_stock_format,
                            product.getStock()
                    )
            );

            productContainer.addView(item);
        }
    }

//    Hàm định dạng lại giá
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

        super.onDestroy();
    }
}
