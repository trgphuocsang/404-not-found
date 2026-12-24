package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.widget.TextView;

import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.session.SessionManager;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class MainActivity extends NavigationActivity {
    private SessionManager sessionManager;
    private Call<JsonObject> sessionCall;
    private HomeAlertsController homeAlerts;

    @Override
    protected int getTabId() { return R.id.navHome; }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        sessionManager = new SessionManager(this);
        if (!sessionManager.hasSession()) {
            openLogin();
            return;
        }
        setPageContent(R.layout.activity_home);
        String role = sessionManager.getRole();
        homeAlerts = new HomeAlertsController(this);
        homeAlerts.setRole(role);
        int label = "CHU_CUA_HANG".equals(role) ? R.string.home_owner
                : "NHAN_VIEN_BAN_HANG".equals(role) ? R.string.home_sales_staff
                : R.string.home_delivery_staff;
        ((TextView) findViewById(R.id.tvHomeRole)).setText(getString(R.string.home_role, getString(label)));
        findViewById(R.id.btnHomeLogout).setOnClickListener(v -> logout());
        findViewById(R.id.btnHomeBatches).setOnClickListener(v -> startActivity(new Intent(this, BatchesActivity.class)));
        findViewById(R.id.btnHomeStocktake).setOnClickListener(v -> startActivity(new Intent(this, StocktakeActivity.class)));
        findViewById(R.id.btnRetrySession).setOnClickListener(v -> checkSession());
        if ("CHU_CUA_HANG".equals(role)) {
            findViewById(R.id.btnHomeCategories).setVisibility(View.VISIBLE);
            findViewById(R.id.btnHomeSuppliers).setVisibility(View.VISIBLE);
            findViewById(R.id.btnHomeCategories).setOnClickListener(v ->
                    startActivity(new Intent(this, CategoryActivity.class)));
            findViewById(R.id.btnHomeSuppliers).setOnClickListener(v ->
                    startActivity(new Intent(this, SupplierActivity.class)));
        }
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (isFinishing()) return;
        if (!sessionManager.hasSession()) {
            openLogin();
            return;
        }
        checkSession();
        if (homeAlerts != null) homeAlerts.refresh();
    }

    void checkSession() {
        if (sessionCall != null) sessionCall.cancel();
        setSessionMessage(getString(R.string.session_checking), false);
        String token = sessionManager.getAccessToken();
        sessionCall = ApiClient.getApiService(this).getCurrentUser();
        sessionCall.enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(Call<JsonObject> call, Response<JsonObject> response) {
                if (shouldIgnore(call, token)) return;
                if (response.code() == 401) {
                    sessionManager.clearSession();
                    openLogin();
                    return;
                }
                if (!response.isSuccessful()) {
                    setSessionMessage(getString(R.string.session_http_error, response.code()), true);
                    return;
                }
                JsonObject body = response.body();
                String role = readString(body, "vai_tro");
                if (!isAdminRole(role) || !"HOAT_DONG".equals(readString(body, "trang_thai"))) {
                    logout();
                    return;
                }
                sessionManager.saveSession(token, role);
                setSessionMessage("", false);
                updateNavigationRole();
                if (homeAlerts != null && homeAlerts.setRole(role)) homeAlerts.refresh();
            }

            @Override
            public void onFailure(Call<JsonObject> call, Throwable throwable) {
                if (!shouldIgnore(call, token)) {
                    setSessionMessage(getString(R.string.session_network_error), true);
                }
            }
        });
    }

    private void setSessionMessage(String message, boolean retry) {
        TextView status = findViewById(R.id.tvHomeSession);
        if (status == null) return;
        status.setText(message);
        findViewById(R.id.btnRetrySession).setVisibility(retry ? View.VISIBLE : View.GONE);
    }

    private boolean shouldIgnore(Call<JsonObject> call, String token) {
        return call.isCanceled() || isFinishing() || isDestroyed()
                || token == null || !token.equals(sessionManager.getAccessToken());
    }

    private String readString(JsonObject body, String key) {
        return body != null && body.has(key) && body.get(key).isJsonPrimitive()
                ? body.get(key).getAsString() : null;
    }

    private boolean isAdminRole(String role) {
        return "CHU_CUA_HANG".equals(role) || "NHAN_VIEN_BAN_HANG".equals(role)
                || "NHAN_VIEN_GIAO_HANG".equals(role);
    }

    void logout() {
        sessionManager.clearSession();
        openLogin();
    }

    private void openLogin() {
        Intent intent = new Intent(this, LoginActivity.class);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
        startActivity(intent);
        finish();
    }

    @Override
    protected void onDestroy() {
        if (sessionCall != null) sessionCall.cancel();
        if (homeAlerts != null) homeAlerts.dispose();
        super.onDestroy();
    }
}
