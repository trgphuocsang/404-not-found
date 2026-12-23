package com.nhom404.bachhoa.admin;

import android.graphics.Color;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import java.text.NumberFormat;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class PromotionsAdapter extends RecyclerView.Adapter<PromotionsAdapter.ViewHolder> {

    public interface OnPromotionAction {
        void onEdit(Promotion item);
        void onEnd(Promotion item);
    }

    private final List<Promotion> items = new ArrayList<>();
    private final OnPromotionAction listener;
    private final NumberFormat currency = NumberFormat.getInstance(new Locale("vi", "VN"));

    public PromotionsAdapter(OnPromotionAction listener) {
        this.listener = listener;
    }

    public void setItems(List<Promotion> data) {
        items.clear();
        if (data != null) {
            items.addAll(data);
        }
        notifyDataSetChanged();
    }

    @NonNull
    @Override
    public ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        View view = LayoutInflater.from(parent.getContext())
                .inflate(R.layout.item_promotion, parent, false);
        return new ViewHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
        Promotion p = items.get(position);

        int value = p.getDiscountPercent();
        String type = p.getDiscountType();
        String discountLabel;
        if (value <= 0) {
            discountLabel = "";
        } else if ("SO_TIEN".equals(type)) {
            discountLabel = " (-" + currency.format(value) + "đ)";
        } else if ("PHAN_TRAM".equals(type)) {
            discountLabel = " (-" + value + "%)";
        } else if (value <= 100) {
            discountLabel = " (-" + value + "%)";
        } else {
            discountLabel = " (-" + currency.format(value) + "đ)";
        }
        holder.tvName.setText(p.getName() + discountLabel);

        String sp = (p.getProductName() == null || p.getProductName().isEmpty())
                ? "Toàn đơn hàng"
                : p.getProductName();
        String batch = (p.getBatchId() != null && !p.getBatchId().isEmpty())
                ? " | Lô: " + p.getBatchId()
                : "";
        holder.tvTarget.setText("SP: " + sp + batch + " | Lý do: " + p.getReason());

        String status = p.isActive() ? "Đang áp dụng" : "Đã kết thúc";
        holder.tvDate.setText(p.getStartDate() + " -> " + p.getEndDate() + " | " + status);

        if (p.isActive()) {
            holder.itemView.setBackgroundColor(Color.parseColor("#FFFFFF"));
            holder.tvName.setTextColor(Color.parseColor("#111111"));
            holder.btnEdit.setEnabled(true);
            holder.btnEnd.setEnabled(true);
        } else {
            holder.itemView.setBackgroundColor(Color.parseColor("#F3F4F6"));
            holder.tvName.setTextColor(Color.parseColor("#6B7280"));
            holder.btnEdit.setEnabled(false);
            holder.btnEnd.setEnabled(false);
        }

        holder.btnEdit.setOnClickListener(v -> listener.onEdit(p));
        holder.btnEnd.setOnClickListener(v -> listener.onEnd(p));
    }

    @Override
    public int getItemCount() {
        return items.size();
    }

    static class ViewHolder extends RecyclerView.ViewHolder {
        TextView tvName, tvTarget, tvDate;
        Button btnEdit, btnEnd;

        ViewHolder(@NonNull View itemView) {
            super(itemView);
            tvName = itemView.findViewById(R.id.tvPromoName);
            tvTarget = itemView.findViewById(R.id.tvPromoTarget);
            tvDate = itemView.findViewById(R.id.tvPromoDate);
            btnEdit = itemView.findViewById(R.id.btnEditPromo);
            btnEnd = itemView.findViewById(R.id.btnEndPromo);
        }
    }
}