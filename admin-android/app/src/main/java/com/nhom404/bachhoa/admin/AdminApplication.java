package com.nhom404.bachhoa.admin;

import android.app.Application;

import androidx.appcompat.app.AppCompatDelegate;

public class AdminApplication extends Application {
    @Override
    public void onCreate() {
        super.onCreate();
        int mode = getSharedPreferences("app_settings", MODE_PRIVATE)
                .getInt("night_mode", AppCompatDelegate.MODE_NIGHT_FOLLOW_SYSTEM);
        AppCompatDelegate.setDefaultNightMode(mode);
    }
}
