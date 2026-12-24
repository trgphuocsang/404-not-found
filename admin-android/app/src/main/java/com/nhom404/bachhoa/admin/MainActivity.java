package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.graphics.RenderEffect;
import android.graphics.Shader;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.ImageButton;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.EdgeToEdge;
import androidx.annotation.StringRes;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.GravityCompat;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.drawerlayout.widget.DrawerLayout;

import com.google.android.material.navigation.NavigationView;
import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.network.ApiClient;
import com.nhom404.bachhoa.admin.session.SessionManager;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class MainActivity extends AppCompatActivity {

    private SessionManager sessionManager;
    private ProgressBar progressSession;
    private TextView tvSessionStatus;
    private Button btnRetrySession;
    private LinearLayout menuContainer;
    private DrawerLayout drawerLayout;
    private NavigationView navigationView;
    private HomeAlertsController homeAlerts;

    private Call<JsonObject> sessionCall;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);

        sessionManager = new SessionManager(this);

        if (!sessionManager.hasSession()) {
            openLogin();
            return;
        }

        EdgeToEdge.enable(this);
        setContentView(R.layout.activity_main);

        // Mở menu
        drawerLayout = findViewById(R.id.main);
        navigationView = findViewById(R.id.navigationView);

        findViewById(R.id.btnOpenDrawer).setOnClickListener(view ->
                drawerLayout.openDrawer(GravityCompat.START)
        );

        // Gắn sự kiện cho sidebar
        navigationView.setNavigationItemSelectedListener(item -> {
            int id = item.getItemId();

            drawerLayout.closeDrawer(GravityCompat.START);

            if (id == R.id.navHome) {
                // Đang ở trang chính, đóng sidebar là đủ.
            } else if (id == R.id.navProducts) {
                startActivity(new Intent(
                        MainActivity.this,
                        ProductListActivity.class
                ));
            } else if (id == R.id.navSales) {
                startActivity(new Intent(
                        MainActivity.this,
                        PosActivity.class
                ));
            }

            return true;
        });

        // Xử lý giao diện, tránh bị tràn
        View content = findViewById(R.id.mainContent);

        int left = content.getPaddingLeft();
        int top = content.getPaddingTop();
        int right = content.getPaddingRight();
        int bottom = content.getPaddingBottom();

        ViewCompat.setOnApplyWindowInsetsListener(content, (view, insets) -> {
            Insets bars = insets.getInsets(
                    WindowInsetsCompat.Type.statusBars()
                            | WindowInsetsCompat.Type.displayCutout()
            );

            view.setPadding(
                    left,
                    top + bars.top,
                    right,
                    bottom
            );

            return insets;
        });

        ViewCompat.requestApplyInsets(content);

        progressSession = findViewById(R.id.progressSession);
        tvSessionStatus = findViewById(R.id.tvSessionStatus);
        btnRetrySession = findViewById(R.id.btnRetrySession);
        menuContainer = findViewById(R.id.menuContainer);
        homeAlerts = new HomeAlertsController(this);

        btnRetrySession.setOnClickListener(view -> checkSession());

        // Thực hiện chức năng btnLogout
        View header = navigationView.getHeaderView(0);
        ImageButton btnLogout = header.findViewById(R.id.btnLogout);

        btnLogout.setOnClickListener(view -> {
            sessionManager.clearSession();
            openLogin();
        });

        // Blur background cho sidebar
        View pageContent = drawerLayout.getChildAt(0);
        drawerLayout.addDrawerListener(
                new DrawerLayout.SimpleDrawerListener() {
                    @Override
                    public void onDrawerSlide(View drawerView, float slideOffset) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            float radius = 15f * slideOffset;

                            pageContent.setRenderEffect(
                                    RenderEffect.createBlurEffect(
                                            radius,
                                            radius,
                                            Shader.TileMode.CLAMP
                                    )
                            );
                        }
                    }

                    @Override
                    public void onDrawerClosed(View drawerView) {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            pageContent.setRenderEffect(null);
                        }
                    }
                }
        );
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
        checkSession();
        if (homeAlerts != null) homeAlerts.refresh();
    }

    private void checkSession() {
        if (sessionCall != null) {
            sessionCall.cancel();
        }

        menuContainer.setVisibility(View.GONE);
        progressSession.setVisibility(View.VISIBLE);
        btnRetrySession.setVisibility(View.GONE);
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
                updateDrawerHeader(body, role);
                setupRoleMenu(role);
                tvSessionStatus.setText(R.string.session_valid);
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

        if (navigationView.getMenu().findItem(R.id.navProducts) != null) {
            navigationView.getMenu()
                    .findItem(R.id.navProducts)
                    .setVisible(isOwner);
        }
        if (navigationView.getMenu().findItem(R.id.navSales) != null) {
            navigationView.getMenu()
                    .findItem(R.id.navSales)
                    .setVisible(isSalesStaff);
        }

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

        } else if (isSalesStaff) {
            roleLabel = R.string.home_sales_staff;

            addSaleFeature();
            addOrdersFeature();

        } else {
            roleLabel = R.string.home_delivery_staff;

            addOrdersFeature();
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
        Button button = new Button(this);
        button.setText(titleRes);
        button.setOnClickListener(view ->
                startActivity(new Intent(MainActivity.this, activityClass))
        );
        menuContainer.addView(button);
    }

    private void addSaleFeature() {
        Button button = new Button(this);
        button.setText(R.string.home_sales);
        button.setOnClickListener(view ->
                startActivity(new Intent(MainActivity.this, PosActivity.class))
        );
        menuContainer.addView(button);
    }

    private void addOrdersFeature() {
        Button button = new Button(this);
        button.setText(R.string.home_orders);
        button.setOnClickListener(view ->
                startActivity(new Intent(MainActivity.this, OrdersActivity.class))
        );
        menuContainer.addView(button);
    }

    private void addPromotionsFeature() {
        Button button = new Button(this);
        button.setText(R.string.home_promotions);
        button.setOnClickListener(view ->
                startActivity(new Intent(MainActivity.this, PromotionsActivity.class))
        );
        menuContainer.addView(button);
    }

    private void addReportsFeature() {
        Button button = new Button(this);
        button.setText(R.string.home_reports);
        button.setOnClickListener(view ->
                startActivity(new Intent(MainActivity.this, ReportsActivity.class))
        );
        menuContainer.addView(button);
    }

    private void addPendingFeature(@StringRes int titleRes) {
        Button button = new Button(this);
        button.setText(titleRes);
        button.setOnClickListener(view ->
                Toast.makeText(
                        this,
                        R.string.feature_pending,
                        Toast.LENGTH_SHORT
                ).show()
        );
        menuContainer.addView(button);
    }

    private void updateDrawerHeader(JsonObject body, String role) {
        View header = navigationView.getHeaderView(0);

        TextView tvDrawerUser = header.findViewById(R.id.tvDrawerUser);
        TextView tvDrawerRole = header.findViewById(R.id.tvDrawerRole);

        tvDrawerUser.setText(readString(body, "ho_ten"));
        tvDrawerRole.setText(role);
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
