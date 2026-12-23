package com.nhom404.bachhoa.admin;

import android.util.Log;

import com.nhom404.bachhoa.admin.model.KhuyenMai;
import com.nhom404.bachhoa.admin.model.KhuyenMaiRequest;
import com.nhom404.bachhoa.admin.network.ApiService;

import java.util.ArrayList;
import java.util.List;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class ApiPromotionRepository implements PromotionRepository {

    private static final String TAG = "ApiPromoRepo";
    private final ApiService api;

    public ApiPromotionRepository(ApiService api) {
        this.api = api;
    }

    @Override
    public void getPromotions(PromotionCallback<List<Promotion>> callback) {
        api.layDanhSachKhuyenMai(null, null, null, null, null).enqueue(new Callback<List<KhuyenMai>>() {
            @Override
            public void onResponse(Call<List<KhuyenMai>> call, Response<List<KhuyenMai>> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    callback.onError(docLoi("Không tải được khuyến mãi", response));
                    return;
                }
                List<Promotion> result = new ArrayList<>();
                for (KhuyenMai item : response.body()) {
                    result.add(mapToPromotion(item));
                }
                callback.onSuccess(result);
            }

            @Override
            public void onFailure(Call<List<KhuyenMai>> call, Throwable t) {
                callback.onError("Lỗi mạng: " + t.getMessage());
            }
        });
    }

    @Override
    public void getNearExpiryBatchesFromTv4(PromotionCallback<List<Promotion.NearExpiryBatch>> callback) {
        callback.onError("Chưa cấu hình API lô cận hạn từ TV4");
    }

    @Override
    public void createPromotion(Promotion promotion, PromotionCallback<Promotion> callback) {
        KhuyenMaiRequest req = mapToRequest(promotion, true);
        api.taoKhuyenMai(req).enqueue(new Callback<KhuyenMai>() {
            @Override
            public void onResponse(Call<KhuyenMai> call, Response<KhuyenMai> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    callback.onError(docLoi("Tạo khuyến mãi thất bại", response));
                    return;
                }
                callback.onSuccess(mapToPromotion(response.body()));
            }

            @Override
            public void onFailure(Call<KhuyenMai> call, Throwable t) {
                callback.onError("Lỗi mạng: " + t.getMessage());
            }
        });
    }

    @Override
    public void updatePromotion(Promotion promotion, PromotionCallback<Promotion> callback) {
        int id = parseId(promotion.getId());
        if (id <= 0) {
            callback.onError("ID khuyến mãi không hợp lệ");
            return;
        }
        KhuyenMaiRequest req = mapToRequest(promotion, false);
        api.capNhatKhuyenMai(id, req).enqueue(new Callback<KhuyenMai>() {
            @Override
            public void onResponse(Call<KhuyenMai> call, Response<KhuyenMai> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    callback.onError(docLoi("Cập nhật khuyến mãi thất bại", response));
                    return;
                }
                callback.onSuccess(mapToPromotion(response.body()));
            }

            @Override
            public void onFailure(Call<KhuyenMai> call, Throwable t) {
                callback.onError("Lỗi mạng: " + t.getMessage());
            }
        });
    }

    @Override
    public void endPromotion(String promotionId, PromotionCallback<Boolean> callback) {
        int id = parseId(promotionId);
        if (id <= 0) {
            callback.onError("ID khuyến mãi không hợp lệ");
            return;
        }
        api.ketThucKhuyenMai(id).enqueue(new Callback<KhuyenMai>() {
            @Override
            public void onResponse(Call<KhuyenMai> call, Response<KhuyenMai> response) {
                if (!response.isSuccessful() || response.body() == null) {
                    callback.onError(docLoi("Kết thúc khuyến mãi thất bại", response));
                    return;
                }
                callback.onSuccess(true);
            }

            @Override
            public void onFailure(Call<KhuyenMai> call, Throwable t) {
                callback.onError("Lỗi mạng: " + t.getMessage());
            }
        });
    }

    private KhuyenMaiRequest mapToRequest(Promotion p, boolean isCreate) {
        KhuyenMaiRequest req = new KhuyenMaiRequest();
        req.tenKhuyenMai = p.getName();
        String loai = p.getDiscountType();
        req.loaiKhuyenMai = ("SO_TIEN".equals(loai) || "PHAN_TRAM".equals(loai)) ? loai : "PHAN_TRAM";
        req.giaTriGiam = p.getDiscountPercent();
        req.ngayBatDau = toIsoDate(p.getStartDate(), false);
        req.ngayKetThuc = toIsoDate(p.getEndDate(), true);
        req.trangThai = p.isActive() ? "DANG_AP_DUNG" : "KET_THUC";

        Integer productId = parseNullableInt(p.getProductId());
        Integer batchId = parseNullableInt(p.getBatchId());

        if (isCreate) {
            if (batchId != null) {
                req.phamViApDung = "LO_CAN_HAN";
                req.loHangId = batchId;
                req.sanPhamId = productId;
            } else if (productId != null) {
                req.phamViApDung = "SAN_PHAM";
                req.sanPhamId = productId;
            } else {
                req.phamViApDung = "DON_HANG";
            }
        }

        if (p.getReason() != null && !p.getReason().trim().isEmpty()) {
            req.moTa = "Lý do: " + p.getReason().trim();
        }
        return req;
    }

    private Promotion mapToPromotion(KhuyenMai km) {
        String reason = Promotion.REASON_KHAC;
        if ("LO_CAN_HAN".equals(km.phamViApDung)) {
            reason = Promotion.REASON_CAN_HAN;
        } else if (km.moTa != null && km.moTa.contains(Promotion.REASON_XA_KHO)) {
            reason = Promotion.REASON_XA_KHO;
        }

        String loai = "SO_TIEN".equals(km.loaiKhuyenMai) ? "SO_TIEN" : "PHAN_TRAM";
        int discountPercent = (int) Math.round(km.giaTriGiam);

        String productId = km.sanPhamId != null ? String.valueOf(km.sanPhamId) : "";
        String productName;
        if ("DON_HANG".equals(km.phamViApDung)) {
            productName = "Toàn đơn hàng";
        } else {
            productName = km.tenSanPham != null ? km.tenSanPham : "";
        }

        String batchId = km.loHangId != null
                ? String.valueOf(km.loHangId)
                : (km.maLo != null ? km.maLo : "");

        String startDate = formatShortDate(km.ngayBatDau);
        String endDate = formatShortDate(km.ngayKetThuc);

        boolean active = "DANG_AP_DUNG".equals(km.trangThai);

        return new Promotion(
                String.valueOf(km.id),
                km.tenKhuyenMai,
                loai,
                discountPercent,
                productId,
                productName,
                batchId,
                reason,
                startDate,
                endDate,
                active
        );
    }

    private String formatShortDate(String raw) {
        if (raw == null) return "";
        String trimmed = raw.trim();
        return trimmed.length() >= 10 ? trimmed.substring(0, 10) : trimmed;
    }

    private String toIsoDate(String raw, boolean cuoiNgay) {
        if (raw == null) return null;
        String trimmed = raw.trim();
        if (trimmed.isEmpty()) return null;
        if (trimmed.contains("T")) return trimmed;
        return trimmed + (cuoiNgay ? "T23:59:59.000Z" : "T00:00:00.000Z");
    }

    private String docLoi(String moTa, Response<?> response) {
        String msg = moTa + " (" + response.code() + ")";
        try {
            if (response.errorBody() != null) {
                String body = response.errorBody().string().trim();
                if (!body.isEmpty()) {
                    msg += ": " + body;
                }
            }
        } catch (Exception e) {
            Log.w(TAG, "Doc errorBody loi", e);
        }
        return msg;
    }

    private int parseId(String raw) {
        Integer val = parseNullableInt(raw);
        return val != null ? val : -1;
    }

    private Integer parseNullableInt(String raw) {
        if (raw == null) return null;
        String trimmed = raw.trim();
        if (trimmed.isEmpty()) return null;
        try {
            return Integer.parseInt(trimmed);
        } catch (NumberFormatException e) {
            return null;
        }
    }
}