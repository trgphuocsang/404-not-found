package com.nhom404.bachhoa.admin;

import java.util.List;

public interface PromotionRepository {
    void getPromotions(PromotionCallback<List<Promotion>> callback);
    void getNearExpiryBatchesFromTv4(PromotionCallback<List<Promotion.NearExpiryBatch>> callback);
    void createPromotion(Promotion promotion, PromotionCallback<Promotion> callback);
    void updatePromotion(Promotion promotion, PromotionCallback<Promotion> callback);
    void endPromotion(String promotionId, PromotionCallback<Boolean> callback);
}