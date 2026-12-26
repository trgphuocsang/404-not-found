package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;
import android.view.Gravity;
import android.view.ViewGroup;
import android.widget.ImageView;
import com.google.android.material.card.MaterialCardView;
import com.google.android.material.color.MaterialColors;

import androidx.annotation.StringRes;

import com.google.android.material.card.MaterialCardView;
import com.google.android.material.color.MaterialColors;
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
    private LinearLayout shortcutRow;
    private int shortcutCount;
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
        if (!sessionValidated) {
            checkSession();
        }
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

                String displayName = readString(body, "ho_ten");
                sessionManager.saveSession(requestToken, role, displayName);
                setupRoleMenu(role, displayName);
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

    private void setupRoleMenu(String role, String displayName) {
        menuContainer.removeAllViews();
        shortcutRow = null;
        shortcutCount = 0;

        int roleLabel;
        boolean isOwner = "CHU_CUA_HANG".equals(role);
        boolean isSalesStaff = "NHAN_VIEN_BAN_HANG".equals(role);

        if (isOwner) {
            roleLabel = R.string.home_owner;
            addSaleFeature();
            addFeature(R.string.home_categories, CategoryActivity.class);
            addFeature(R.string.home_products, ProductListActivity.class);
            addFeature(R.string.home_suppliers, SupplierActivity.class);
            addFeature(R.string.home_batches, BatchesActivity.class);
            addFeature(R.string.home_stocktaking, StocktakeActivity.class);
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
        String name = displayName == null || displayName.trim().isEmpty()
                ? null : displayName.trim();
        String roleDescription = getString(roleLabel);
        String accountLabel = name == null
                ? roleDescription
                : getString(R.string.account_name_and_role, name, roleDescription);
        tvRole.setText(getString(R.string.home_role, accountLabel));
        if (homeAlerts != null) {
            homeAlerts.setRole(role);
            homeAlerts.refresh();
        }
    }

    private void addFeature(@StringRes int titleRes, Class<?> activityClass) {
        addFeatureButton(titleRes, () -> startActivity(new Intent(this, activityClass)));
    }

    private void addSaleFeature() {
        MaterialCardView card = new MaterialCardView(this);
        card.setRadius(dp(18));
        card.setCardElevation(0);
        card.setCardBackgroundColor(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorPrimaryContainer, 0));
        card.setStrokeColor(MaterialColors.getColor(this,
                androidx.appcompat.R.attr.colorPrimary, 0));
        card.setStrokeWidth(dp(1));
        card.setClickable(true);
        card.setFocusable(true);
        LinearLayout content = new LinearLayout(this);
        content.setGravity(Gravity.CENTER_VERTICAL);
        content.setOrientation(LinearLayout.HORIZONTAL);
        content.setPadding(dp(18), dp(12), dp(18), dp(12));
        ImageView icon = new ImageView(this);
        icon.setImageResource(R.drawable.ic_nav_sales);
        icon.setColorFilter(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorOnPrimaryContainer, 0));
        content.addView(icon, new LinearLayout.LayoutParams(dp(40), dp(40)));
        LinearLayout labels = new LinearLayout(this);
        labels.setOrientation(LinearLayout.VERTICAL);
        labels.setPadding(dp(14), 0, 0, 0);
        TextView title = new TextView(this);
        title.setText(R.string.home_sales);
        title.setTextColor(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorOnPrimaryContainer, 0));
        title.setTextSize(18);
        title.setTypeface(null, android.graphics.Typeface.BOLD);
        TextView subtitle = new TextView(this);
        subtitle.setText(R.string.home_sales_caption);
        subtitle.setTextColor(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorOnPrimaryContainer, 0));
        subtitle.setTextSize(13);
        labels.addView(title);
        labels.addView(subtitle);
        content.addView(labels, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1));
        card.addView(content);
        card.setContentDescription(getString(R.string.home_sales));
        card.setOnClickListener(view -> startActivity(new Intent(this, PosActivity.class)));
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(84));
        params.setMargins(dp(6), 0, dp(6), dp(12));
        menuContainer.addView(card, params);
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

    private void addFeatureButton(@StringRes int titleRes, Runnable action) {
        if (shortcutRow == null) {
            shortcutRow = new LinearLayout(this);
            shortcutRow.setOrientation(LinearLayout.HORIZONTAL);
            LinearLayout.LayoutParams rowParams = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
            menuContainer.addView(shortcutRow, rowParams);
            shortcutCount = 0;
        }

        MaterialCardView card = new MaterialCardView(this);
        card.setRadius(dp(16));
        card.setCardElevation(0);
        card.setCardBackgroundColor(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorSurfaceContainerLow, 0));
        card.setStrokeColor(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorOutlineVariant, 0));
        card.setStrokeWidth(dp(1));
        card.setClickable(true);
        card.setFocusable(true);
        LinearLayout content = new LinearLayout(this);
        content.setGravity(Gravity.CENTER);
        content.setOrientation(LinearLayout.VERTICAL);
        content.setPadding(dp(10), dp(12), dp(10), dp(12));
        ImageView icon = new ImageView(this);
        icon.setImageResource(iconFor(titleRes));
        icon.setColorFilter(MaterialColors.getColor(this,
                androidx.appcompat.R.attr.colorPrimary, 0));
        content.addView(icon, new LinearLayout.LayoutParams(dp(36), dp(36)));
        TextView title = new TextView(this);
        title.setGravity(Gravity.CENTER);
        title.setMaxLines(2);
        title.setText(titleRes);
        title.setTextColor(MaterialColors.getColor(this,
                com.google.android.material.R.attr.colorOnSurface, 0));
        title.setTextSize(14);
        title.setTypeface(null, android.graphics.Typeface.BOLD);
        LinearLayout.LayoutParams titleParams = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT);
        titleParams.topMargin = dp(8);
        content.addView(title, titleParams);
        card.addView(content);
        card.setContentDescription(getString(titleRes));
        card.setOnClickListener(view -> action.run());
        LinearLayout.LayoutParams cardParams = new LinearLayout.LayoutParams(0, dp(132), 1);
        cardParams.setMargins(dp(6), 0, dp(6), dp(12));
        shortcutRow.addView(card, cardParams);
        shortcutCount++;
        if (shortcutCount == 2) {
            shortcutRow = null;
        }
    }

    private int iconFor(int titleRes) {
        if (titleRes == R.string.home_products) {
            return R.drawable.ic_nav_products;
        }
        if (titleRes == R.string.home_categories) return R.drawable.ic_nav_categories;
        if (titleRes == R.string.home_suppliers) return R.drawable.ic_nav_suppliers;
        if (titleRes == R.string.home_batches) return R.drawable.ic_nav_batches;
        if (titleRes == R.string.home_stocktaking) return R.drawable.ic_nav_stocktake;
        if (titleRes == R.string.home_reports) return R.drawable.ic_nav_reports;
        if (titleRes == R.string.home_promotions) return R.drawable.ic_nav_promotions;
        if (titleRes == R.string.home_orders) {
            return R.drawable.ic_nav_orders;
        }
        if (titleRes == R.string.home_sales) {
            return R.drawable.ic_nav_sales;
        }
        if (titleRes == R.string.profile_title) {
            return R.drawable.ic_nav_profile;
        }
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
        if (homeAlerts != null) {
            homeAlerts.dispose();
        }
        super.onDestroy();
    }
}
