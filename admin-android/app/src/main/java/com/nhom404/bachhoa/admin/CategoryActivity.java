package com.nhom404.bachhoa.admin;

import android.text.InputType;

import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.network.ApiService;

import java.util.List;
import retrofit2.Call;

public class CategoryActivity extends CatalogActivity {
    private ApiService api() { return ApiClient.getApiService(this); }

    @Override protected String screenTitle() { return "Danh mục"; }
    @Override protected String inactiveStatus() { return "NGUNG_HOAT_DONG"; }

    @Override protected Field[] fields() {
        return new Field[] {
                new Field("ma_danh_muc", "Mã danh mục", false, 30, InputType.TYPE_CLASS_TEXT),
                new Field("ten_danh_muc", "Tên danh mục", true, 100, InputType.TYPE_CLASS_TEXT),
                new Field("mo_ta", "Mô tả", false, 0, InputType.TYPE_CLASS_TEXT),
                new Field("hinh_anh", "URL hình ảnh", false, 0, InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_URI)
        };
    }

    @Override protected String rowTitle(JsonObject item) { return value(item, "ten_danh_muc"); }
    @Override protected String rowDetails(JsonObject item) {
        return value(item, "ma_danh_muc") + " · " + value(item, "so_san_pham") + " sản phẩm";
    }
    @Override protected Call<List<JsonObject>> fetch() { return api().getCategories(); }
    @Override protected Call<JsonObject> create(JsonObject body) { return api().createCategory(body); }
    @Override protected Call<JsonObject> update(int id, JsonObject body) { return api().updateCategory(id, body); }
    @Override protected Call<JsonObject> remove(int id) { return api().deleteCategory(id); }
}

