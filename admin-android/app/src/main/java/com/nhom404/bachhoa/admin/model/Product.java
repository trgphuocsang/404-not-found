package com.nhom404.bachhoa.admin.model;

import com.google.gson.annotations.SerializedName;

public class Product {

    private int id;

    @SerializedName("ma_san_pham")
    private String code;

    @SerializedName("ten_san_pham")
    private String name;

    @SerializedName("ma_vach")
    private String barcode;

    @SerializedName("danh_muc_id")
    private int categoryId;

    @SerializedName("mo_ta")
    private String description;

    @SerializedName("ton_toi_thieu")
    private int minimumStock;

    @SerializedName("trang_thai")
    private String status;

    @SerializedName("ten_danh_muc")
    private String categoryName;

    @SerializedName("don_vi_tinh")
    private String unit;

    @SerializedName("gia_ban")
    private String price;

    @SerializedName("ton_kho")
    private int stock;

    @SerializedName("tinh_trang_ton")
    private String stockStatus;

    @SerializedName("hinh_anh")
    private String imageUrl;

    public int getId() {
        return id;
    }

    public String getCode() {
        return code;
    }

    public String getName() {
        return name;
    }

    public String getBarcode() { return barcode; }

    public int getCategoryId() { return categoryId; }

    public String getDescription() { return description; }

    public int getMinimumStock() { return minimumStock; }

    public String getStatus() { return status; }

    public String getCategoryName() {
        return categoryName;
    }

    public String getUnit() {
        return unit;
    }

    public String getPrice() {
        return price;
    }

    public int getStock() {
        return stock;
    }

    public String getStockStatus() {
        return stockStatus;
    }

    public String getImageUrl() {
        return imageUrl;
    }
}
