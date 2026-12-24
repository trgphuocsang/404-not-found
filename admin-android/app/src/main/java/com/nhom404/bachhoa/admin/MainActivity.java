package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;
import android.view.Gravity;
import android.view.ViewGroup;
import com.google.android.material.button.MaterialButton;

import androidx.annotation.StringRes;

import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.session.SessionManager;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class MainActivity extends NavigationActivity {

    private SessionManager sessionManager;
    private ProgressBar progressSession;
    private TextView tvSessionStatus;
    private Button btnRetrySession;
    private LinearLayout menuContainer;
    private HomeAlertsController homeAlerts;
    private boolean sessionValidated;

    private Call<JsonObject> sessionCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        sessionManager = new SessionManager(this);

        if (!sessionManager.hasSession()) {
            openLogin();
            return;
        }

        setPageContent(R.layout.activity_main);

        progressSession = findViewById(R.id.progressSession);
        tvSessionStatus = findViewById(R.id.tvSessionStatus);
        btnRetrySession = findViewById(R.id.btnRetrySession);
        menuContainer = findViewById(R.id.menuContainer);
        homeAlerts = new HomeAlertsController(this);

        btnRetrySession.setOnClickListener(view -> checkSession());

    }

    @Override
    protected void onResume() {
        super.onResume();

        if (isFinishing()) {
            return;
        }
        if (!sessionManager.hasSession()) {
            openLogin();
            return;
        }
        if (!sessionValidated) checkSession();
    }

    private void checkSession() {
        if (sessionCall != null) {
            sessionCall.cancel();
        }

        menuContainer.setVisibility(View.GONE);
        progressSession.setVisibility(View.VISIBLE);
        btnRetrySession.setVisibility(View.GONE);
        tvSessionStatus.setVisibility(View.VISIBLE);
        tvSessionStatus.setText(R.string.session_checking);

        // Ghi nhớ token để bỏ qua phản hồi thuộc phiên cũ
        String requestToken = sessionManager.getAccessToken();
        sessionCall = ApiClient.getApiService(this).getCurrentUser();
        sessionCall.enqueue(new Callback<JsonObject>() {
            @Override
            public void onResponse(
                    Call<JsonObject> call,
                    Response<JsonObject> response
            ) {
                if (shouldIgnore(call, requestToken)) {
                    return;
                }

                progressSession.setVisibility(View.GONE);

                if (response.code() == 401) {
                    // AuthInterceptor đảm nhiệm xóa phiên và điều hướng
                    return;
                }
                if (!response.isSuccessful()) {
                    tvSessionStatus.setText(getString(
                            R.string.session_http_error,
                            response.code()
                    ));
                    btnRetrySession.setVisibility(View.VISIBLE);
                    return;
                }

                JsonObject body = response.body();

                // /auth/toi trả vai_tro và trang_thai dạng snake_case
                String role = readString(body, "vai_tro");
                String status = readString(body, "trang_thai");
                if (!isAdminRole(role) || !"HOAT_DONG".equals(status)) {
                    sessionManager.clearSession();
                    Toast.makeText(
                            MainActivity.this,
                            R.string.login_admin_only,
                            Toast.LENGTH_LONG
                    ).show();
                    openLogin();
                    return;
                }

                sessionManager.saveSession(requestToken, role);
                setupRoleMenu(role);
                sessionValidated = true;
                tvSessionStatus.setVisibility(View.GONE);
                menuContainer.setVisibility(View.VISIBLE);
            }

            @Override
            public void onFailure(
                    Call<JsonObject> call,
                    Throwable throwable
            ) {
                if (shouldIgnore(call, requestToken)) {
                    return;
                }

                progressSession.setVisibility(View.GONE);
                tvSessionStatus.setText(R.string.session_network_error);
                btnRetrySession.setVisibility(View.VISIBLE);
            }
        });
    }

    private boolean shouldIgnore(Call<JsonObject> call, String requestToken) {
        return call.isCanceled()
                || isFinishing()
                || isDestroyed()
                || requestToken == null
                || !requestToken.equals(sessionManager.getAccessToken());
    }

    private String readString(JsonObject body, String key) {
        if (body == null
                || !body.has(key)
                || !body.get(key).isJsonPrimitive()) {
            return null;
        }
        return body.get(key).getAsString();
    }

    private boolean isAdminRole(String role) {
        return "CHU_CUA_HANG".equals(role)
                || "NHAN_VIEN_BAN_HANG".equals(role)
                || "NHAN_VIEN_GIAO_HANG".equals(role);
    }

    private void setupRoleMenu(String role) {
        menuContainer.removeAllViews();

        int roleLabel;

        boolean isOwner = "CHU_CUA_HANG".equals(role);
        boolean isSalesStaff = "NHAN_VIEN_BAN_HANG".equals(role);

        if (isOwner) {
            roleLabel = R.string.home_owner;

            addFeature(R.string.home_categories, CategoryActivity.class);
            addFeature(R.string.home_products, ProductListActivity.class);
            addFeature(R.string.home_suppliers, SupplierActivity.class);
            addFeature(R.string.home_batches, BatchesActivity.class);
            addFeature(R.string.home_stocktaking, StocktakeActivity.class);
            addSaleFeature();
            addOrdersFeature();
            addReportsFeature();
            addPromotionsFeature();
            addProfileFeature();

        } else if (isSalesStaff) {
            roleLabel = R.string.home_sales_staff;

            addSaleFeature();
            addOrdersFeature();
            addProfileFeature();

        } else {
            roleLabel = R.string.home_delivery_staff;

            addOrdersFeature();
            addProfileFeature();
        }

        TextView tvRole = findViewById(R.id.tvRole);
        tvRole.setText(
                getString(R.string.home_role, getString(roleLabel))
        );
        if (homeAlerts != null) {
            homeAlerts.setRole(role);
            homeAlerts.refresh();
        }
    }

    private void addFeature(@StringRes int titleRes, Class<?> activityClass) {
        addFeatureButton(titleRes, () -> startActivity(new Intent(this, activityClass)));
    }

    private void addSaleFeature() {
        addFeatureButton(R.string.home_sales, () -> startActivity(new Intent(this, PosActivity.class)));
    }

    private void addOrdersFeature() {
        addFeatureButton(R.string.home_orders, () -> startActivity(new Intent(this, OrdersActivity.class)));
    }

    private void addPromotionsFeature() {
        addFeatureButton(R.string.home_promotions, () -> startActivity(new Intent(this, PromotionsActivity.class)));
    }

    private void addReportsFeature() {
        addFeatureButton(R.string.home_reports, () -> startActivity(new Intent(this, ReportsActivity.class)));
    }

    private void addProfileFeature() {
        addFeatureButton(R.string.profile_title, () -> startActivity(new Intent(this, ProfileActivity.class)));
    }

    private void addPendingFeature(@StringRes int titleRes) {
        addFeatureButton(titleRes, () -> Toast.makeText(this, R.string.feature_pending, Toast.LENGTH_SHORT).show());
    }

    private void addFeatureButton(@StringRes int titleRes, Runnable action) {
        MaterialButton button = new MaterialButton(this, null,
                com.google.android.material.R.attr.materialButtonOutlinedStyle);
        button.setText(titleRes);
        button.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
        button.setMinHeight(dp(52));
        button.setIconResource(iconFor(titleRes));
        button.setIconPadding(dp(14));
        button.setOnClickListener(view -> action.run());
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        params.bottomMargin = dp(10);
        menuContainer.addView(button, params);
    }

    private int iconFor(int titleRes) {
        if (titleRes == R.string.home_products) return R.drawable.ic_nav_products;
        if (titleRes == R.string.home_orders) return R.drawable.ic_nav_orders;
        if (titleRes == R.string.home_sales) return R.drawable.ic_nav_sales;
        if (titleRes == R.string.profile_title) return R.drawable.ic_nav_profile;
        return R.drawable.ic_nav_home;
    }

    private int dp(int value) {
        return Math.round(value * getResources().getDisplayMetrics().density);
    }

    private void openLogin() {
        Intent intent = new Intent(this, LoginActivity.class);
        intent.addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK
                        | Intent.FLAG_ACTIVITY_CLEAR_TASK
        );
        startActivity(intent);
        finish();
    }

    @Override
    protected void onDestroy() {
        if (sessionCall != null) {
            sessionCall.cancel();
        }
        if (homeAlerts != null) homeAlerts.dispose();
        super.onDestroy();
    }
}
