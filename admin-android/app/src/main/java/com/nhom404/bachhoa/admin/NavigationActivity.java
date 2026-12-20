package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.widget.FrameLayout;

import androidx.activity.EdgeToEdge;
import androidx.annotation.LayoutRes;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;

import com.google.android.material.bottomnavigation.BottomNavigationView;
import com.nhom404.bachhoa.admin.session.SessionManager;

public abstract class NavigationActivity extends AppCompatActivity {
    private BottomNavigationView navigation;
    private int currentTab;

    protected abstract int getTabId();

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        EdgeToEdge.enable(this);
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            getWindow().setNavigationBarContrastEnforced(false);
        }
        setContentView(R.layout.activity_navigation_shell);
        View root = findViewById(R.id.mainRoot);
        ViewCompat.setOnApplyWindowInsetsListener(root, (view, insets) -> {
            Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars()
                    | WindowInsetsCompat.Type.displayCutout());
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return insets;
        });
        navigation = findViewById(R.id.bottomNavigation);
        ViewCompat.setOnApplyWindowInsetsListener(navigation, (view, insets) -> insets);
        currentTab = getTabId();
        updateNavigationRole();
        navigation.getMenu().findItem(currentTab).setChecked(true);
        navigation.setOnItemSelectedListener(item -> {
            int id = item.getItemId();
            if (id == currentTab) return true;
            Class<?> destination;
            if (id == R.id.navHome) destination = MainActivity.class;
            else if (id == R.id.navOrders) destination = OrdersActivity.class;
            else if (id == R.id.navProducts) destination = ProductListActivity.class;
            else if (id == R.id.navProfile) destination = ProfileActivity.class;
            else if (id == R.id.navSales) {
                startActivity(new Intent(this, PosActivity.class));
                return false;
            } else return false;
            Intent intent = new Intent(this, destination);
            intent.addFlags(Intent.FLAG_ACTIVITY_REORDER_TO_FRONT);
            startActivity(intent);
            overridePendingTransition(0, 0);
            return false;
        });
    }

    protected void setPageContent(@LayoutRes int layout) {
        FrameLayout container = findViewById(R.id.pageContainer);
        container.removeAllViews();
        getLayoutInflater().inflate(layout, container, true);
    }

    protected void updateNavigationRole() {
        String role = new SessionManager(this).getRole();
        boolean employee = "NHAN_VIEN_BAN_HANG".equals(role)
                || "NHAN_VIEN_GIAO_HANG".equals(role) || "CHU_CUA_HANG".equals(role);
        navigation.getMenu().findItem(R.id.navSales).setVisible(employee);
    }

    @Override
    protected void onResume() {
        super.onResume();
        if (navigation != null) {
            updateNavigationRole();
            navigation.getMenu().findItem(currentTab).setChecked(true);
        }
    }
}
