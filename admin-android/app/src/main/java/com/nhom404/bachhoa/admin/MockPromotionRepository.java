package com.nhom404.bachhoa.admin;

import android.os.Handler;
import android.os.Looper;

import java.util.ArrayList;
import java.util.List;

public class MockPromotionRepository implements PromotionRepository {

    private final Handler handler = new Handler(Looper.getMainLooper());
    private final List<Promotion> store = new ArrayList<>();
    private final List<Promotion.NearExpiryBatch> nearExpiryStore = new ArrayList<>();

    public MockPromotionRepository() {
        nearExpiryStore.add(new Promotion.NearExpiryBatch("LO001", "SP001", "Sữa tươi Vinamilk 1L", "2026-12-03", 3, 18));
        nearExpiryStore.add(new Promotion.NearExpiryBatch("LO004", "SP004", "Bánh mì sandwich Kinh Đô", "2026-12-04", 4, 12));
        nearExpiryStore.add(new Promotion.NearExpiryBatch("LO007", "SP007", "Sữa chua uống Yakult lốc 5", "2026-12-05", 5, 25));

        store.add(new Promotion(
                "KM001",
                "Giảm giá sữa cận hạn",
                25,
                "SP001",
                "Sữa tươi Vinamilk 1L",
                "LO001",
                Promotion.REASON_CAN_HAN,
                "2026-11-30",
                "2026-12-03",
                true
        ));
        store.add(new Promotion(
                "KM002",
                "Xả kho nước ngọt cuối tháng",
                15,
                "SP010",
                "Coca-Cola lon 330ml",
                null,
                Promotion.REASON_XA_KHO,
                "2026-11-25",
                "2026-12-05",
                true
        ));
    }

    @Override
    public void getPromotions(PromotionCallback<List<Promotion>> callback) {
        handler.postDelayed(() -> callback.onSuccess(new ArrayList<>(store)), 250L);
    }

    @Override
    public void getNearExpiryBatchesFromTv4(PromotionCallback<List<Promotion.NearExpiryBatch>> callback) {
        handler.postDelayed(() -> callback.onSuccess(new ArrayList<>(nearExpiryStore)), 150L);
    }

    @Override
    public void createPromotion(Promotion promotion, PromotionCallback<Promotion> callback) {
        handler.postDelayed(() -> {
            promotion.setId("KM" + String.format("%03d", store.size() + 1));
            promotion.setActive(true);
            store.add(0, promotion);
            callback.onSuccess(promotion);
        }, 200L);
    }

    @Override
    public void updatePromotion(Promotion promotion, PromotionCallback<Promotion> callback) {
        handler.postDelayed(() -> {
            for (int i = 0; i < store.size(); i++) {
                if (store.get(i).getId().equals(promotion.getId())) {
                    store.set(i, promotion);
                    break;
                }
            }
            callback.onSuccess(promotion);
        }, 200L);
    }

    @Override
    public void endPromotion(String promotionId, PromotionCallback<Boolean> callback) {
        handler.postDelayed(() -> {
            for (Promotion p : store) {
                if (p.getId().equals(promotionId)) {
                    p.setActive(false);
                    break;
                }
            }
            callback.onSuccess(true);
        }, 200L);
    }
}