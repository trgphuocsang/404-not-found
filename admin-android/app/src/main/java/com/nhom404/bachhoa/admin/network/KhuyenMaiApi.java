package com.nhom404.bachhoa.admin.network;

import com.nhom404.bachhoa.admin.model.KhuyenMai;
import com.nhom404.bachhoa.admin.model.KhuyenMaiRequest;

import java.util.List;

import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.GET;
import retrofit2.http.PATCH;
import retrofit2.http.POST;
import retrofit2.http.Path;
import retrofit2.http.Query;

public interface KhuyenMaiApi {
    @GET("khuyen-mai")
    Call<List<KhuyenMai>> layDanhSach(
            @Query("trangThai") String trangThai,
            @Query("phamVi") String phamVi,
            @Query("dangHieuLuc") Boolean dangHieuLuc,
            @Query("sanPhamId") Integer sanPhamId,
            @Query("tuKhoa") String tuKhoa
    );

    @GET("khuyen-mai/{id}")
    Call<KhuyenMai> layChiTiet(@Path("id") int id);

    @POST("khuyen-mai")
    Call<KhuyenMai> taoMoi(@Body KhuyenMaiRequest body);

    @PATCH("khuyen-mai/{id}")
    Call<KhuyenMai> capNhat(@Path("id") int id, @Body KhuyenMaiRequest body);

    @PATCH("khuyen-mai/{id}/ket-thuc")
    Call<KhuyenMai> ketThucSom(@Path("id") int id);
}