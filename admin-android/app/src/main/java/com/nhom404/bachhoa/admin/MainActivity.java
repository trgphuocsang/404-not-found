package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.os.Bundle;
import android.view.View;
import android.widget.Button;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;

import androidx.activity.EdgeToEdge;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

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
    private View bottomNavigation;
    private View navProducts;
    private ScrollView homeContent;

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

        ViewCompat.setOnApplyWindowInsetsListener(
                findViewById(R.id.main),
                (view, insets) -> {
                    Insets bars = insets.getInsets(
                            WindowInsetsCompat.Type.systemBars()
                    );
                    view.setPadding(
                            bars.left,
                            bars.top,
                            bars.right,
                            bars.bottom
                    );
                    return insets;
                }
        );

        progressSession = findViewById(R.id.progressSession);
        tvSessionStatus = findViewById(R.id.tvSessionStatus);
        btnRetrySession = findViewById(R.id.btnRetrySession);
        bottomNavigation = findViewById(R.id.bottomNavigation);
        navProducts = findViewById(R.id.navProducts);
        homeContent = findViewById(R.id.homeContent);

        btnRetrySession.setOnClickListener(view -> checkSession());

        findViewById(R.id.btnLogout).setOnClickListener(view -> {
            sessionManager.clearSession();
            openLogin();
        });

        findViewById(R.id.navHome).setOnClickListener(view ->
                homeContent.smoothScrollTo(0, 0)
        );
        navProducts.setOnClickListener(view ->
                startActivity(new Intent(MainActivity.this, ProductListActivity.class))
        );
        findViewById(R.id.navOrders).setOnClickListener(view ->
                Toast.makeText(
                        MainActivity.this,
                        R.string.feature_pending,
                        Toast.LENGTH_SHORT
                ).show()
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
    }

    private void checkSession() {
        if (sessionCall != null) {
            sessionCall.cancel();
        }

        bottomNavigation.setVisibility(View.GONE);
        progressSession.setVisibility(View.VISIBLE);
        btnRetrySession.setVisibility(View.GONE);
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

                sessionManager.saveSession(requestToken, role);
                setupRoleMenu(role);
                tvSessionStatus.setText(R.string.session_valid);
                bottomNavigation.setVisibility(View.VISIBLE);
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
        navProducts.setVisibility(
                "CHU_CUA_HANG".equals(role) ? View.VISIBLE : View.GONE
        );

        int roleLabel;
        if ("CHU_CUA_HANG".equals(role)) {
            roleLabel = R.string.home_owner;
        } else if ("NHAN_VIEN_BAN_HANG".equals(role)) {
            roleLabel = R.string.home_sales_staff;
        } else {
            roleLabel = R.string.home_delivery_staff;
        }

        TextView tvRole = findViewById(R.id.tvRole);
        tvRole.setText(getString(R.string.home_role, getString(roleLabel)));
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
        super.onDestroy();
    }
}
