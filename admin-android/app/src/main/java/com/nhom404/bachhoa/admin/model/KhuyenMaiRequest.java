package com.nhom404.bachhoa.admin.model;

import com.google.gson.annotations.SerializedName;

public class KhuyenMaiRequest {
    @SerializedName("ma_khuyen_mai")
    public String maKhuyenMai;

    @SerializedName("ten_khuyen_mai")
    public String tenKhuyenMai;

    @SerializedName("mo_ta")
    public String moTa;

    @SerializedName("loai_khuyen_mai")
    public String loaiKhuyenMai;

    @SerializedName("pham_vi_ap_dung")
    public String phamViApDung;

    @SerializedName("san_pham_id")
    public Integer sanPhamId;

    @SerializedName("lo_hang_id")
    public Integer loHangId;

    @SerializedName("gia_tri_giam")
    public double giaTriGiam;

    @SerializedName("giam_toi_da")
    public Double giamToiDa;

    @SerializedName("don_hang_toi_thieu")
    public Double donHangToiThieu;

    @SerializedName("ngay_bat_dau")
    public String ngayBatDau;

    @SerializedName("ngay_ket_thuc")
    public String ngayKetThuc;

    @SerializedName("so_luong_gioi_han")
    public Integer soLuongGioiHan;

    @SerializedName("trang_thai")
    public String trangThai;
}