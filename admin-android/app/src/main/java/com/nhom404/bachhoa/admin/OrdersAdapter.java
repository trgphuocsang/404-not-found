package com.nhom404.bachhoa.admin;

import android.content.res.ColorStateList;
import android.graphics.drawable.Drawable;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class OrdersAdapter extends RecyclerView.Adapter<OrdersAdapter.OrderViewHolder> {

    public interface OnOrderActionListener {
        void onCancelOrder(DeliveryOrder order, int position);
        void onViewDetail(DeliveryOrder order);
        void onAssignShipper(DeliveryOrder order, int position);
        void onAdvanceStatus(DeliveryOrder order, int position);
    }

    private final List<DeliveryOrder> orders = new ArrayList<>();
    private final OnOrderActionListener listener;

    public OrdersAdapter(OnOrderActionListener listener) {
        this.listener = listener;
    }

    public void setOrders(List<DeliveryOrder> newOrders) {
        orders.clear();
        if (newOrders != null) {
            orders.addAll(newOrders);
        }
        notifyDataSetChanged();
    }

    @NonNull
    @Override
    public OrderViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        View view = LayoutInflater.from(parent.getContext())
                .inflate(R.layout.item_order, parent, false);
        return new OrderViewHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull OrderViewHolder holder, int position) {
        DeliveryOrder order = orders.get(position);
        String status = order.getStatus() == null ? "" : order.getStatus().trim();

        holder.tvOrderCode.setText("Đơn #" + order.getOrderCode());
        holder.tvOrderStatus.setText(formatOrderStatus(status));
        applyStatusStyle(holder.tvOrderStatus, status);

        String customerLine = "Khách: " + order.getCustomerName();
        String phone = order.getCustomerPhone();
        if (phone != null && !phone.trim().isEmpty()) {
            customerLine += " • " + phone.trim();
        }
        holder.tvCustomerInfo.setText(customerLine);

        holder.tvDeliveryAddress.setText("Địa chỉ: " + order.getAddress());

        String shipper = (order.getAssignedShipper() == null || order.getAssignedShipper().trim().isEmpty())
                ? "Chưa phân công"
                : order.getAssignedShipper();
        holder.tvAssignedShipper.setText("Nhân viên giao: " + shipper);

        String formattedMoney = String.format(Locale.getDefault(), "%,d đ", order.getTotalAmount())
                .replace(',', '.');
        holder.tvOrderTotal.setText("Tổng tiền: " + formattedMoney);

        holder.btnOrderDetail.setOnClickListener(v -> {
            if (listener != null) {
                listener.onViewDetail(order);
            }
        });

        boolean isCompleted = DeliveryOrder.STATUS_DELIVERED.equals(status)
                || DeliveryOrder.STATUS_CANCELLED.equals(status)
                || "HOAN_THANH".equals(status);

        holder.btnAssignShipper.setEnabled(!isCompleted);
        holder.btnAssignShipper.setOnClickListener(v -> {
            if (listener != null) {
                int adapterPos = holder.getBindingAdapterPosition();
                listener.onAssignShipper(order, adapterPos != RecyclerView.NO_POSITION ? adapterPos : position);
            }
        });
        boolean canCancel = !isCompleted;
        holder.btnCancelOrder.setEnabled(canCancel);
        holder.btnCancelOrder.setAlpha(canCancel ? 1.0f : 0.4f);
        holder.btnCancelOrder.setOnClickListener(v -> {
            if (!canCancel || listener == null) {
                return;
            }
            int adapterPos = holder.getBindingAdapterPosition();
            listener.onCancelOrder(order, adapterPos != RecyclerView.NO_POSITION ? adapterPos : position);
        });

        String nextStatus = isCompleted ? null : order.getNextWorkflowStatus();
        boolean canAdvance = nextStatus != null;
        holder.btnAdvanceStatus.setText(isCompleted ? "Hoàn tất" : order.getNextActionLabel());
        holder.btnAdvanceStatus.setEnabled(canAdvance);
        holder.btnAdvanceStatus.setBackgroundTintList(
                ColorStateList.valueOf(canAdvance ? 0xFF5B4B8C : 0xFFD8D2E2));
        holder.btnAdvanceStatus.setTextColor(canAdvance ? 0xFFFFFFFF : 0xFF6F677D);
        holder.btnAdvanceStatus.setOnClickListener(v -> {
            if (listener != null) {
                int adapterPos = holder.getBindingAdapterPosition();
                listener.onAdvanceStatus(order, adapterPos != RecyclerView.NO_POSITION ? adapterPos : position);
            }
        });
    }

    @Override
    public int getItemCount() {
        return orders.size();
    }

    private static void applyStatusStyle(TextView badge, String status) {
        int bgColor;
        int textColor;
        String normalized = status == null ? "" : status.trim();

        switch (normalized) {
            case DeliveryOrder.STATUS_PENDING:
                bgColor = 0xFFE9E1F5;
                textColor = 0xFF5B4B8C;
                break;
            case DeliveryOrder.STATUS_CONFIRMED:
                bgColor = 0xFFD9CEE9;
                textColor = 0xFF42316E;
                break;
            case DeliveryOrder.STATUS_DELIVERING:
                bgColor = 0xFF5B4B8C;
                textColor = 0xFFFFFFFF;
                break;
            case DeliveryOrder.STATUS_DELIVERED:
            case "HOAN_THANH":
                bgColor = 0xFFE6E1EC;
                textColor = 0xFF4A4458;
                break;
            case DeliveryOrder.STATUS_CANCELLED:
                bgColor = 0xFFF2E6EC;
                textColor = 0xFF6B3A4E;
                break;
            default:
                bgColor = 0xFFE9E1F5;
                textColor = 0xFF4A4458;
                break;
        }

        if (badge.getBackground() != null) {
            Drawable bg = badge.getBackground().mutate();
            bg.setTint(bgColor);
            badge.setBackground(bg);
        }
        badge.setTextColor(textColor);
    }

    public static String formatOrderStatus(String status) {
        if (status == null || status.trim().isEmpty()) {
            return "";
        }

        switch (status.trim()) {
            case DeliveryOrder.STATUS_PENDING:
                return "CHỜ XÁC NHẬN";
            case DeliveryOrder.STATUS_CONFIRMED:
                return "ĐÃ XÁC NHẬN";
            case DeliveryOrder.STATUS_DELIVERING:
                return "ĐANG GIAO";
            case DeliveryOrder.STATUS_DELIVERED:
                return "ĐÃ GIAO";
            case "HOAN_THANH":
                return "HOÀN THÀNH";
            case DeliveryOrder.STATUS_CANCELLED:
                return "ĐÃ HỦY";
            default:
                return status.replace('_', ' ');
        }
    }

    static class OrderViewHolder extends RecyclerView.ViewHolder {
        final TextView tvOrderCode;
        final TextView tvOrderStatus;
        final TextView tvCustomerInfo;
        final TextView tvDeliveryAddress;
        final TextView tvAssignedShipper;
        final TextView tvOrderTotal;
        final Button btnOrderDetail;
        final Button btnAssignShipper;
        final Button btnAdvanceStatus;
        final Button btnCancelOrder;
        OrderViewHolder(@NonNull View itemView) {
            super(itemView);
            tvOrderCode = itemView.findViewById(R.id.tvOrderCode);
            tvOrderStatus = itemView.findViewById(R.id.tvOrderStatus);
            tvCustomerInfo = itemView.findViewById(R.id.tvCustomerInfo);
            tvDeliveryAddress = itemView.findViewById(R.id.tvDeliveryAddress);
            tvAssignedShipper = itemView.findViewById(R.id.tvAssignedShipper);
            tvOrderTotal = itemView.findViewById(R.id.tvOrderTotal);
            btnOrderDetail = itemView.findViewById(R.id.btnOrderDetail);
            btnAssignShipper = itemView.findViewById(R.id.btnAssignShipper);
            btnAdvanceStatus = itemView.findViewById(R.id.btnAdvanceStatus);
            btnCancelOrder = itemView.findViewById(R.id.btnCancelOrder);        }
    }
}