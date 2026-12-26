package com.nhom404.bachhoa.admin;

import android.animation.ValueAnimator;
import android.view.View;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

/** Smoothly collapses a screen header as its list scrolls. */
final class HeaderScrollBehavior {
    private HeaderScrollBehavior() { }

    static void attach(RecyclerView list, View header) {
        final boolean[] collapsed = {false};
        final int[] expandedHeight = {0};
        header.post(() -> expandedHeight[0] = header.getHeight());
        list.addOnScrollListener(new RecyclerView.OnScrollListener() {
            @Override public void onScrolled(@NonNull RecyclerView recyclerView, int dx, int dy) {
                boolean shouldCollapse = dy > 0 && recyclerView.computeVerticalScrollOffset() > expandedHeight[0];
                if (dy < 0) shouldCollapse = false;
                if (shouldCollapse == collapsed[0]) return;
                collapsed[0] = shouldCollapse;
                int start = header.getHeight();
                int end = shouldCollapse ? 0 : expandedHeight[0];
                ValueAnimator animator = ValueAnimator.ofInt(start, end);
                animator.setDuration(180);
                animator.addUpdateListener(value -> {
                    android.view.ViewGroup.LayoutParams params = header.getLayoutParams();
                    params.height = (int) value.getAnimatedValue();
                    header.setLayoutParams(params);
                });
                animator.start();
            }
        });
    }
}
