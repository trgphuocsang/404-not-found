package com.nhom404.bachhoa.admin.network;

import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.model.HealthResponse;
import com.nhom404.bachhoa.admin.model.KhuyenMai;
import com.nhom404.bachhoa.admin.model.KhuyenMaiRequest;
import com.nhom404.bachhoa.admin.model.LoginRequest;
import com.nhom404.bachhoa.admin.model.LoginResponse;
import com.nhom404.bachhoa.admin.model.OrderDetailResponse;
import com.nhom404.bachhoa.admin.model.OrderStatusRequest;
import com.nhom404.bachhoa.admin.model.PosOrderRequest;
import com.nhom404.bachhoa.admin.model.Product;
import com.nhom404.bachhoa.admin.model.ReportOverviewResponse;

import java.util.List;

import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.GET;
import retrofit2.http.PATCH;
import retrofit2.http.POST;
import retrofit2.http.PUT;
import retrofit2.http.DELETE;
import retrofit2.http.Multipart;
import retrofit2.http.Part;
import retrofit2.http.Path;
import retrofit2.http.Query;
import okhttp3.MultipartBody;

public interface ApiService {

    @GET("health")
    Call<HealthResponse> checkHealth();

    @POST("auth/dang-nhap")
    Call<LoginResponse> login(@Body LoginRequest request);

    @GET("auth/toi")
    Call<JsonObject> getCurrentUser();

    @GET("auth/kiem-tra-admin")
    Call<JsonObject> checkAdmin();

    @POST("ban-tai-quay")
    Call<OrderDetailResponse> createPosOrder(@Body PosOrderRequest request);

    // Giữ nguyên cho ProductListActivity (origin/main)
    @GET("san-pham")
    Call<List<Product>> getProducts(
            @Query("tuKhoa") String keyword,
            @Query("limit") Integer limit,
            @Query("offset") Integer offset
    );

    @POST("san-pham")
    Call<JsonObject> createProduct(@Body JsonObject body);

    @PUT("san-pham/{id}")
    Call<JsonObject> updateProduct(@Path("id") int id, @Body JsonObject body);

    @DELETE("san-pham/{id}")
    Call<JsonObject> deleteProduct(@Path("id") int id);

    @Multipart
    @POST("upload")
    Call<JsonObject> uploadProductImage(@Part MultipartBody.Part file);

    @GET("canh-bao/ton-thap")
    Call<JsonObject> getLowStockAlerts();

    @GET("canh-bao/can-han")
    Call<JsonObject> getExpiryAlerts(@Query("ngay") int days);

    @GET("danh-muc")
    Call<List<JsonObject>> getCategories();

    @POST("danh-muc")
    Call<JsonObject> createCategory(@Body JsonObject body);

    @PUT("danh-muc/{id}")
    Call<JsonObject> updateCategory(@Path("id") int id, @Body JsonObject body);

    @DELETE("danh-muc/{id}")
    Call<JsonObject> deleteCategory(@Path("id") int id);

    @GET("nha-cung-cap")
    Call<List<JsonObject>> getSuppliers();

    @POST("nha-cung-cap")
    Call<JsonObject> createSupplier(@Body JsonObject body);

    @PUT("nha-cung-cap/{id}")
    Call<JsonObject> updateSupplier(@Path("id") int id, @Body JsonObject body);

    @DELETE("nha-cung-cap/{id}")
    Call<JsonObject> deleteSupplier(@Path("id") int id);

    @GET("lo-hang")
    Call<List<JsonObject>> getLots();

    @POST("lo-hang")
    Call<JsonObject> createLot(@Body JsonObject body);

    @POST("lo-hang/{id}/huy")
    Call<JsonObject> cancelLot(@Path("id") int id, @Body JsonObject body);

    @GET("kiem-ke")
    Call<List<JsonObject>> getStocktakes();

    @POST("kiem-ke")
    Call<JsonObject> createStocktake(@Body JsonObject body);

    // Đổi tên cho luồng POS (TV5)
    @GET("san-pham")
    Call<List<JsonObject>> getPosProducts(
            @Query("search") String search,
            @Query("danhMucId") Integer danhMucId
    );

    @GET("san-pham/ma-vach/{ma}")
    Call<JsonObject> getProductByBarcode(@Path("ma") String barcode);

    // đơn hàng / giao hàng
    @GET("don-hang/nhan-vien-giao")
    Call<List<JsonObject>> getActiveShippers();

    @GET("don-hang")
    Call<List<JsonObject>> getOrders(@Query("trangThai") String trangThai);

    @GET("don-hang/{id}")
    Call<OrderDetailResponse> getOrderDetail(@Path("id") int id);

    @PATCH("don-hang/{id}/trang-thai")
    Call<JsonObject> updateOrderStatus(
            @Path("id") int id,
            @Body OrderStatusRequest body
    );

    // khuyến mãi
    @GET("khuyen-mai")
    Call<List<KhuyenMai>> layDanhSachKhuyenMai(
            @Query("trangThai") String trangThai,
            @Query("phamVi") String phamVi,
            @Query("dangHieuLuc") Boolean dangHieuLuc,
            @Query("sanPhamId") Integer sanPhamId,
            @Query("tuKhoa") String tuKhoa
    );

    @POST("khuyen-mai")
    Call<KhuyenMai> taoKhuyenMai(@Body KhuyenMaiRequest body);

    @PATCH("khuyen-mai/{id}")
    Call<KhuyenMai> capNhatKhuyenMai(@Path("id") int id, @Body KhuyenMaiRequest body);

    @PATCH("khuyen-mai/{id}/ket-thuc")
    Call<KhuyenMai> ketThucKhuyenMai(@Path("id") int id);

    // báo cáo thống kê
    @GET("bao-cao-thong-ke/tong-quan")
    Call<ReportOverviewResponse> getReportOverview(
            @Query("tuNgay") String fromDate,
            @Query("denNgay") String toDate
    );
}
