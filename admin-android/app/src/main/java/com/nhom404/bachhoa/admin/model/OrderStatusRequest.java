package com.nhom404.bachhoa.admin.model;

import com.google.gson.annotations.SerializedName;

public class OrderStatusRequest {

    @SerializedName("trangThaiMoi")
    public String trangThaiMoi;

    @SerializedName("nhanVienGiaoId")
    public Integer nhanVienGiaoId;

    @SerializedName("ghiChu")
    public String ghiChu;

    public OrderStatusRequest(String trangThaiMoi, String ghiChu) {
        this.trangThaiMoi = trangThaiMoi;
        this.nhanVienGiaoId = null;
        this.ghiChu = ghiChu;
    }

    public OrderStatusRequest(String trangThaiMoi, Integer nhanVienGiaoId, String ghiChu) {
        this.trangThaiMoi = trangThaiMoi;
        this.nhanVienGiaoId = nhanVienGiaoId;
        this.ghiChu = ghiChu;
    }
}