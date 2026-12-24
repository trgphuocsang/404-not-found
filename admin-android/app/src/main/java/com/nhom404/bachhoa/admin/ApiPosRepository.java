package com.nhom404.bachhoa.admin;

import android.content.Context;

import com.google.gson.JsonArray;
import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.model.OrderDetailResponse;
import com.nhom404.bachhoa.admin.model.PosOrderItemRequest;
import com.nhom404.bachhoa.admin.model.PosOrderRequest;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.network.ApiService;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class ApiPosRepository implements PosRepository {

    private final ApiService apiService;
    private final Map<String, Integer> productIdByName = new HashMap<>();

    public void registerProductId(String name, int productId) {
        if (name != null && !name.trim().isEmpty() && productId > 0) {
            productIdByName.put(name.trim().toLowerCase(Locale.ROOT), productId);
        }
    }

    public ApiPosRepository(Context context) {
        this.apiService = ApiClient.getApiService(context);
    }

    @Override
    public void findProductByBarcode(String barcode, PosCallback<PosProduct> callback) {
        apiService.getProductByBarcode(barcode).enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    callback.onError("Không tìm thấy sản phẩm (HTTP " + response.code() + ")");
                    return;
                }

                JsonObject obj = response.body();
                int id = getInt(obj, "id", "san_pham_id", "sanPhamId");
                String code = getString(obj, "ma_vach", "maVach", "barcode");
                if (code.isEmpty()) code = barcode;
                String name = getString(obj, "ten_san_pham", "tenSanPham", "ten", "name");
                long price = getLong(obj, "gia_ban", "giaBan", "don_gia", "price");

                String lotCode = "";
                String expiry = "";
                JsonArray lots = getArray(obj, "lo_hang", "loHang", "batches", "lots");
                if (lots != null && lots.size() > 0 && lots.get(0).isJsonObject()) {
                    JsonObject firstLot = lots.get(0).getAsJsonObject();
                    lotCode = getString(firstLot, "ma_lo", "maLo", "lotCode");
                    expiry = getString(firstLot, "han_su_dung", "hanSuDung", "ngay_het_han", "expiry");
                }
                if (lotCode.isEmpty()) lotCode = getString(obj, "ma_lo_gan_nhat", "nearestLotCode");
                if (expiry.isEmpty()) expiry = getString(obj, "han_su_dung_gan_nhat", "nearestExpiry");

                if (id > 0 && !name.isEmpty()) {
                    productIdByName.put(name.trim().toLowerCase(Locale.ROOT), id);
                }

                callback.onSuccess(new PosProduct(code, name, price, lotCode, expiry));
            }

            @Override
            public void onFailure(Call<JsonObject> call, Throwable t) {
                callback.onError("Lỗi mạng khi tra mã vạch: " + t.getMessage());
            }
        });
    }

    @Override
    public void checkoutCart(List<InvoiceResult.LineItem> items,
                             String phuongThucThanhToan,
                             PosCallback<InvoiceResult> callback) {
        checkoutCart(items, phuongThucThanhToan, null, 0L, callback);
    }

    public void checkoutCart(List<InvoiceResult.LineItem> items,
                             String phuongThucThanhToan,
                             String promoCode,
                             long clientDiscountAmount,
                             PosCallback<InvoiceResult> callback) {
        if (items == null || items.isEmpty()) {
            callback.onError("Giỏ hàng trống");
            return;
        }

        List<PosOrderItemRequest> reqItems = new ArrayList<>();
        for (InvoiceResult.LineItem item : items) {
            String key = item.getProductName() == null
                    ? ""
                    : item.getProductName().trim().toLowerCase(Locale.ROOT);
            Integer productId = productIdByName.get(key);
            if (productId == null || productId <= 0) {
                callback.onError("Thiếu ID sản phẩm cho \"" + item.getProductName() + "\". Hãy quét/tìm lại sản phẩm.");
                return;
            }
            reqItems.add(new PosOrderItemRequest(productId, item.getQuantity()));
        }

        PosOrderRequest request = new PosOrderRequest();
        request.phuongThucThanhToan = (phuongThucThanhToan == null || phuongThucThanhToan.trim().isEmpty())
                ? "TIEN_MAT"
                : phuongThucThanhToan.trim();
        request.items = reqItems;

        long safeClientDiscount = Math.max(0L, clientDiscountAmount);

        apiService.createPosOrder(request).enqueue(new Callback<OrderDetailResponse>() {
            @Override
            public void onResponse(Call<OrderDetailResponse> call, Response<OrderDetailResponse> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    callback.onError("Thanh toán FEFO thất bại (HTTP " + response.code() + ")");
                    return;
                }

                OrderDetailResponse body = response.body();
                JsonObject order = body.donHang != null ? body.donHang : new JsonObject();

                String invoiceCode = getString(order, "ma_don_hang", "maDonHang", "code");
                if (invoiceCode.isEmpty()) {
                    int id = getInt(order, "id", "don_hang_id");
                    invoiceCode = id > 0 ? ("DH" + id) : "POS-OK";
                }

                Date now = new Date();
                String createdDate = new SimpleDateFormat("dd/MM/yyyy", Locale.getDefault()).format(now);
                String createdTime = new SimpleDateFormat("HH:mm", Locale.getDefault()).format(now);

                long subtotal = getLong(order, "tam_tinh", "tamTinh", "tong_tien_hang", "tongTien");
                long discount = getLong(order, "giam_gia", "giamGia", "tien_giam", "discount");
                long total = getLong(order, "tong_thanh_toan", "tongThanhToan", "tong_tien", "tongTien");

                List<InvoiceResult.LineItem> resultLines = new ArrayList<>();
                if (body.chiTiet != null && !body.chiTiet.isEmpty()) {
                    for (JsonObject line : body.chiTiet) {
                        String name = getString(line, "ten_san_pham", "tenSanPham", "ten");
                        int qty = getInt(line, "so_luong", "soLuong", "quantity");
                        long unitPrice = getLong(line, "don_gia", "donGia", "gia_ban", "price");
                        long lineTotal = getLong(line, "thanh_tien", "thanhTien", "line_total");
                        if (lineTotal <= 0) {
                            lineTotal = unitPrice * qty;
                        }
                        resultLines.add(new InvoiceResult.LineItem(name, qty, unitPrice, lineTotal));
                    }
                } else {
                    resultLines.addAll(items);
                }

                long computedSubtotal = 0;
                for (InvoiceResult.LineItem li : resultLines) {
                    computedSubtotal += li.getLineTotal();
                }
                if (subtotal <= 0) subtotal = computedSubtotal;

                if (discount <= 0 && safeClientDiscount > 0) {
                    discount = Math.min(safeClientDiscount, subtotal);
                }
                if (total <= 0 || (discount > 0 && total == subtotal)) {
                    total = Math.max(0L, subtotal - discount);
                }

                callback.onSuccess(new InvoiceResult(
                        invoiceCode,
                        createdDate,
                        createdTime,
                        subtotal,
                        discount,
                        total,
                        resultLines
                ));
            }

            @Override
            public void onFailure(Call<OrderDetailResponse> call, Throwable t) {
                callback.onError("Lỗi mạng khi thanh toán: " + t.getMessage());
            }
        });
    }
    private static String getString(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) {
                return obj.get(k).getAsString();
            }
        }
        return "";
    }

    private static int getInt(JsonObject obj, String... keys) {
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

    private static long getLong(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) {
                try {
                    return obj.get(k).getAsLong();
                } catch (Exception ignored) {
                }
            }
        }
        return 0L;
    }

    private static JsonArray getArray(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && obj.get(k).isJsonArray()) {
                return obj.getAsJsonArray(k);
            }
        }
        return null;
    }
}