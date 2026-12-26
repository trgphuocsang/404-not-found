package com.nhom404.bachhoa.admin;

import android.content.Intent;
import android.os.Bundle;
import android.widget.RadioGroup;
import android.widget.TextView;

import androidx.appcompat.app.AlertDialog;
import androidx.appcompat.app.AppCompatDelegate;

import com.google.android.material.button.MaterialButton;
import com.nhom404.bachhoa.admin.session.SessionManager;

public class ProfileActivity extends NavigationActivity {
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setPageContent(R.layout.activity_profile);
        findViewById(R.id.profileBack).setOnClickListener(view -> finish());
        TextView role = findViewById(R.id.profileRole);
        SessionManager session = new SessionManager(this);
        String displayName = session.getDisplayName();
        String roleName = roleName(session.getRole());
        role.setText(displayName == null || displayName.trim().isEmpty()
                ? roleName
                : getString(R.string.account_name_and_role, displayName.trim(), roleName));

        RadioGroup themeOptions = findViewById(R.id.profileThemeOptions);
        int mode = getSharedPreferences("app_settings", MODE_PRIVATE)
                .getInt("night_mode", AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM);
        themeOptions.check(mode == AppCompatDelegate.MODE_NIGHT_YES ? R.id.themeDark
                : mode == AppCompatDelegate.MODE_NIGHT_NO ? R.id.themeLight : R.id.themeSystem);
        themeOptions.setOnCheckedChangeListener((group, checkedId) -> {
            int selected = checkedId == R.id.themeDark ? AppCompatDelegate.MODE_NIGHT_YES
                    : checkedId == R.id.themeLight ? AppCompatDelegate.MODE_NIGHT_NO
                    : AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM;
            getSharedPreferences("app_settings", MODE_PRIVATE).edit()
                    .putInt("night_mode", selected).apply();
            AppCompatDelegate.setDefaultNightMode(selected);
        });

        MaterialButton logout = findViewById(R.id.profileLogout);
        logout.setOnClickListener(view -> new AlertDialog.Builder(this)
                .setTitle(R.string.logout_button)
                .setMessage(R.string.profile_logout_confirm)
                .setNegativeButton(R.string.cancel, null)
                .setPositiveButton(R.string.logout_button, (dialog, which) -> {
                    new SessionManager(this).clearSession();
                    Intent intent = new Intent(this, LoginActivity.class);
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                    startActivity(intent);
                    finish();
                }).show());
    }

    private String roleName(String role) {
        if ("CHU_CUA_HANG".equals(role)) return getString(R.string.home_owner);
        if ("NHAN_VIEN_BAN_HANG".equals(role)) return getString(R.string.home_sales_staff);
        if ("NHAN_VIEN_GIAO_HANG".equals(role)) return getString(R.string.home_delivery_staff);
        return getString(R.string.profile_unknown_role);
    }
}
