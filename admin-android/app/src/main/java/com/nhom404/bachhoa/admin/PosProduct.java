package com.nhom404.bachhoa.admin;

public class PosProduct {
    private final String barcode;
    private final String name;
    private final long price;
    private final String lotCode;
    private final String expiryDate;
    private final String imageUrl;

    public PosProduct(String barcode, String name, long price, String lotCode, String expiryDate) {
        this(barcode, name, price, lotCode, expiryDate, "");
    }

    public PosProduct(String barcode, String name, long price, String lotCode, String expiryDate, String imageUrl) {
        this.barcode = barcode;
        this.name = name;
        this.price = price;
        this.lotCode = lotCode;
        this.expiryDate = expiryDate;
        this.imageUrl = imageUrl;
    }

    public String getBarcode() { return barcode; }
    public String getName() { return name; }
    public long getPrice() { return price; }
    public String getLotCode() { return lotCode; }
    public String getExpiryDate() { return expiryDate; }
    public String getImageUrl() { return imageUrl; }
}