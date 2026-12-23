package com.nhom404.bachhoa.admin.model;

public class PosOrderItemRequest {
    public int sanPhamId;
    public int soLuong;

    public PosOrderItemRequest(int sanPhamId, int soLuong) {
        this.sanPhamId = sanPhamId;
        this.soLuong = soLuong;
    }
}