package com.nhom404.bachhoa.admin;

import android.text.InputType;

import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.network.ApiService;

import java.util.List;
import retrofit2.Call;

public class SupplierActivity extends CatalogActivity {
    private ApiService api() { return ApiClient.getApiService(this); }

    @Override protected String screenTitle() { return "Nhà cung cấp"; }
    @Override protected String inactiveStatus() { return "NGUNG_HOP_TAC"; }

    @Override protected Field[] fields() {
        return new Field[] {
                new Field("ma_ncc", "Mã nhà cung cấp", false, 30, InputType.TYPE_CLASS_TEXT),
                new Field("ten_ncc", "Tên nhà cung cấp", true, 150, InputType.TYPE_CLASS_TEXT),
                new Field("nguoi_lien_he", "Người liên hệ", false, 100, InputType.TYPE_CLASS_TEXT),
                new Field("so_dien_thoai", "Số điện thoại", true, 11, InputType.TYPE_CLASS_PHONE),
                new Field("email", "Email", false, 120, InputType.TYPE_CLASS_TEXT | InputType.TYPE_TEXT_VARIATION_EMAIL_ADDRESS),
                new Field("dia_chi", "Địa chỉ", true, 0, InputType.TYPE_CLASS_TEXT)
        };
    }

    @Override protected String rowTitle(JsonObject item) { return value(item, "ten_ncc"); }
    @Override protected String rowDetails(JsonObject item) {
        return value(item, "ma_ncc") + " · " + value(item, "so_dien_thoai")
                + "\n" + value(item, "dia_chi");
    }
    @Override protected Call<List<JsonObject>> fetch() { return api().getSuppliers(); }
    @Override protected Call<JsonObject> create(JsonObject body) { return api().createSupplier(body); }
    @Override protected Call<JsonObject> update(int id, JsonObject body) { return api().updateSupplier(id, body); }
    @Override protected Call<JsonObject> remove(int id) { return api().deleteSupplier(id); }
}

