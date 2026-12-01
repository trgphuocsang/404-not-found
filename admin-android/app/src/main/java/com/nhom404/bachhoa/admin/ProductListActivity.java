package com.nhom404.bachhoa.admin;

import android.os.Bundle;
import android.widget.TextView;
import android.widget.Toast;

import androidx.appcompat.app.AppCompatActivity;

public class ProductListActivity extends AppCompatActivity {
    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setContentView(R.layout.activity_product_list);

        TextView btnBack = findViewById(R.id.btnBack);
        btnBack.setOnClickListener(view -> finish());

        findViewById(R.id.navHome).setOnClickListener(view -> finish());
        findViewById(R.id.navProducts).setOnClickListener(view -> { });
        findViewById(R.id.navOrders).setOnClickListener(view ->
                Toast.makeText(
                        this,
                        R.string.feature_pending,
                        Toast.LENGTH_SHORT
                ).show()
        );
    }
}
