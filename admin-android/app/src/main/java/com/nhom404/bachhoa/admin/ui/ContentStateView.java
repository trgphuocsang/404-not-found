package com.nhom404.bachhoa.admin.ui;

import android.view.View;
import android.widget.Button;
import android.widget.ProgressBar;
import android.widget.TextView;

import com.nhom404.bachhoa.admin.R;

public class ContentStateView {

    private final View container;
    private final ProgressBar progress;
    private final TextView message;
    private final Button retry;

    public ContentStateView(View root) {
        container = root.findViewById(R.id.stateContainer);
        progress = root.findViewById(R.id.stateProgress);
        message = root.findViewById(R.id.stateMessage);
        retry = root.findViewById(R.id.stateRetry);
    }

    public void showLoading() {
        container.setVisibility(View.VISIBLE);
        progress.setVisibility(View.VISIBLE);
        retry.setVisibility(View.GONE);
        message.setText(R.string.state_loading);
    }

    public void showEmpty() {
        container.setVisibility(View.VISIBLE);
        progress.setVisibility(View.GONE);
        retry.setVisibility(View.GONE);
        message.setText(R.string.state_empty);
    }

    public void showError(Runnable onRetry) {
        container.setVisibility(View.VISIBLE);
        progress.setVisibility(View.GONE);
        retry.setVisibility(View.VISIBLE);
        message.setText(R.string.state_error);

        retry.setOnClickListener(view -> onRetry.run());
    }

    public void hide() {
        container.setVisibility(View.GONE);
    }
}