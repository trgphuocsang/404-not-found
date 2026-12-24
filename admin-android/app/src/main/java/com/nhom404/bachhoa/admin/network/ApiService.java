package com.nhom404.bachhoa.admin.network;

import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.model.HealthResponse;
import com.nhom404.bachhoa.admin.model.LoginRequest;
import com.nhom404.bachhoa.admin.model.LoginResponse;
import com.nhom404.bachhoa.admin.model.Product;
import java.util.List;
import retrofit2.http.Query;

import retrofit2.Call;
import retrofit2.http.Body;
import retrofit2.http.GET;
import retrofit2.http.POST;
import retrofit2.http.PUT;
import retrofit2.http.DELETE;
import retrofit2.http.Path;
import retrofit2.http.Multipart;
import retrofit2.http.Part;
import okhttp3.MultipartBody;

public interface ApiService {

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

    @GET("health")
    Call<HealthResponse> checkHealth();

    @POST("auth/dang-nhap")
    Call<LoginResponse> login(@Body LoginRequest request);

    @GET("auth/toi")
    Call<JsonObject> getCurrentUser();

    @GET("auth/kiem-tra-admin")
    Call<JsonObject> checkAdmin();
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
}
