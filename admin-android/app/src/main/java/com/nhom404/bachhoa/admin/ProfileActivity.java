package com.nhom404.bachhoa.admin;

import android.os.Bundle;

public class ProfileActivity extends NavigationActivity {
    @Override
    protected int getTabId() { return R.id.navProfile; }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        setPageContent(R.layout.activity_profile);
    }
}
