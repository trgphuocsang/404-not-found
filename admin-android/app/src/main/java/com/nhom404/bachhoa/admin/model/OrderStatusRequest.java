package com.nhom404.bachhoa.admin.model;

import com.google.gson.annotations.SerializedName;

public class OrderStatusRequest {

    @SerializedName("trangThaiMoi")
    public String trangThaiMoi;

    @SerializedName("nhanVienGiaoId")
    public Integer nhanVienGiaoId;

    @SerializedName("ghiChu")
    public String ghiChu;

    @SerializedName("lyDoHuy")
    public String lyDoHuy;

    public OrderStatusRequest(String trangThaiMoi, String ghiChu) {
        this(trangThaiMoi, null, ghiChu, null);
    }

    public OrderStatusRequest(String trangThaiMoi, Integer nhanVienGiaoId, String ghiChu) {
        this(trangThaiMoi, nhanVienGiaoId, ghiChu, null);
    }

    public OrderStatusRequest(String trangThaiMoi, Integer nhanVienGiaoId, String ghiChu, String lyDoHuy) {
        this.trangThaiMoi = trangThaiMoi;
        this.nhanVienGiaoId = nhanVienGiaoId;
        this.ghiChu = ghiChu;
        this.lyDoHuy = lyDoHuy;
    }
}