package com.nhom404.bachhoa.admin;

import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import java.util.ArrayList;
import java.util.List;

public class PromotionsAdapter extends RecyclerView.Adapter<PromotionsAdapter.ViewHolder> {

    public interface OnPromotionAction {
        void onEdit(Promotion item);
        void onEnd(Promotion item);
    }

    private final List<Promotion> items = new ArrayList<>();
    private final OnPromotionAction listener;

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
        holder.tvName.setText(p.getName() + " (-" + p.getDiscountPercent() + "%)");

        String batchInfo = (p.getBatchId() != null && !p.getBatchId().isEmpty())
                ? " | Lô: " + p.getBatchId()
                : "";
        holder.tvTarget.setText("SP: " + p.getProductName() + batchInfo + " | Lý do: " + p.getReason());

        String status = p.isActive() ? "Đang áp dụng" : "Đã kết thúc";
        holder.tvDate.setText(p.getStartDate() + " -> " + p.getEndDate() + " | " + status);

        holder.btnEdit.setEnabled(p.isActive());
        holder.btnEnd.setEnabled(p.isActive());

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