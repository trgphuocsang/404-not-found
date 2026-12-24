package com.nhom404.bachhoa.admin;

public class Promotion {
    public static final String REASON_CAN_HAN = "CAN_HAN";
    public static final String REASON_XA_KHO = "XA_KHO";
    public static final String REASON_KHAC = "KHAC";

    private String id;
    private String name;
    private int discountPercent;
    private String productId;
    private String productName;
    private String batchId;
    private String reason;
    private String startDate;
    private String endDate;
    private boolean active;
    private String discountType = "PHAN_TRAM";

    public Promotion(
            String id,
            String name,
            int discountPercent,
            String productId,
            String productName,
            String batchId,
            String reason,
            String startDate,
            String endDate,
            boolean active
    ) {
        this(id, name, "PHAN_TRAM", discountPercent, productId, productName, batchId, reason, startDate, endDate, active);
    }

    public Promotion(
            String id,
            String name,
            String discountType,
            int discountPercent,
            String productId,
            String productName,
            String batchId,
            String reason,
            String startDate,
            String endDate,
            boolean active
    ) {
        this.id = id;
        this.name = name;
        this.discountType = (discountType == null || discountType.isEmpty()) ? "PHAN_TRAM" : discountType;
        this.discountPercent = discountPercent;
        this.productId = productId;
        this.productName = productName;
        this.batchId = batchId;
        this.reason = reason;
        this.startDate = startDate;
        this.endDate = endDate;
        this.active = active;
    }

    public String getId() { return id; }
    public void setId(String id) { this.id = id; }

    public String getName() { return name; }
    public void setName(String name) { this.name = name; }

    public int getDiscountPercent() { return discountPercent; }
    public void setDiscountPercent(int discountPercent) { this.discountPercent = discountPercent; }
    public String getDiscountType() { return discountType; }
    public void setDiscountType(String discountType) { this.discountType = discountType; }

    public String getProductId() { return productId; }
    public void setProductId(String productId) { this.productId = productId; }

    public String getProductName() { return productName; }
    public void setProductName(String productName) { this.productName = productName; }

    public String getBatchId() { return batchId; }
    public void setBatchId(String batchId) { this.batchId = batchId; }

    public String getReason() { return reason; }
    public void setReason(String reason) { this.reason = reason; }

    public String getStartDate() { return startDate; }
    public void setStartDate(String startDate) { this.startDate = startDate; }

    public String getEndDate() { return endDate; }
    public void setEndDate(String endDate) { this.endDate = endDate; }

    public boolean isActive() { return active; }
    public void setActive(boolean active) { this.active = active; }

    public static class NearExpiryBatch {
        private final String batchId;
        private final String productId;
        private final String productName;
        private final String expiryDate;
        private final int daysLeft;
        private final int remainingQty;

        public NearExpiryBatch(
                String batchId,
                String productId,
                String productName,
                String expiryDate,
                int daysLeft,
                int remainingQty
        ) {
            this.batchId = batchId;
            this.productId = productId;
            this.productName = productName;
            this.expiryDate = expiryDate;
            this.daysLeft = daysLeft;
            this.remainingQty = remainingQty;
        }

        public String getBatchId() { return batchId; }
        public String getProductId() { return productId; }
        public String getProductName() { return productName; }
        public String getExpiryDate() { return expiryDate; }
        public int getDaysLeft() { return daysLeft; }
        public int getRemainingQty() { return remainingQty; }

        public String getLabel() {
            return productName + " | Lô " + batchId + " (HSD: " + expiryDate
                    + ", còn " + daysLeft + " ngày, tồn " + remainingQty + ")";
        }
    }
}