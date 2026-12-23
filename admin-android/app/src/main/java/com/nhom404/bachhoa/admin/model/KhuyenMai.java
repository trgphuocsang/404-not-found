package com.nhom404.bachhoa.admin.model;

import com.google.gson.annotations.SerializedName;

public class KhuyenMai {
    public int id;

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

    @SerializedName("ma_san_pham")
    public String maSanPham;

    @SerializedName("ten_san_pham")
    public String tenSanPham;

    @SerializedName("gia_ban")
    public Double giaBan;

    @SerializedName("hinh_anh_san_pham")
    public String hinhAnhSanPham;

    @SerializedName("lo_hang_id")
    public Integer loHangId;

    @SerializedName("ma_lo")
    public String maLo;

    @SerializedName("han_su_dung")
    public String hanSuDung;

    @SerializedName("so_luong_con")
    public Integer soLuongCon;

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

    @SerializedName("so_luong_da_dung")
    public Integer soLuongDaDung;

    @SerializedName("trang_thai")
    public String trangThai;

    @SerializedName("nguoi_tao_id")
    public Integer nguoiTaoId;

    @SerializedName("so_thong_bao_da_gui")
    public Integer soThongBaoDaGui;
}