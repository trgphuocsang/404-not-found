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
        void onViewDetail(DeliveryOrder order);
        void onAssignShipper(DeliveryOrder order, int position);
        void onCancelOrder(DeliveryOrder order, int position);
        void onAdvanceStatus(DeliveryOrder order, int position);
    }

    private final List<DeliveryOrder> orders = new ArrayList<>();
    private final OnOrderActionListener listener;
    private boolean shipperMode;

    public OrdersAdapter(OnOrderActionListener listener) {
        this.listener = listener;
    }

    public void setShipperMode(boolean shipperMode) {
        this.shipperMode = shipperMode;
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

        String paymentSummary = formatPaymentSummary(order.getPaymentMethod(), order.getPaymentStatus());
        if (paymentSummary.isEmpty()) {
            holder.tvPaymentInfo.setVisibility(View.GONE);
        } else {
            holder.tvPaymentInfo.setVisibility(View.VISIBLE);
            holder.tvPaymentInfo.setText("Thanh toán: " + paymentSummary);
        }

        String cancelReason = order.getCancelReason();
        if (DeliveryOrder.STATUS_CANCELLED.equals(status)
                && cancelReason != null
                && !cancelReason.trim().isEmpty()) {
            holder.tvCancelReason.setVisibility(View.VISIBLE);
            holder.tvCancelReason.setText("Lý do hủy: " + cancelReason.trim());
        } else {
            holder.tvCancelReason.setVisibility(View.GONE);
        }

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

        boolean canAssign = !shipperMode
                && (DeliveryOrder.STATUS_PENDING.equals(status)
                || DeliveryOrder.STATUS_CONFIRMED.equals(status));
        holder.btnAssignShipper.setVisibility(canAssign ? View.VISIBLE : View.GONE);
        holder.btnAssignShipper.setEnabled(canAssign);
        holder.btnAssignShipper.setOnClickListener(v -> {
            if (listener != null) {
                int adapterPos = holder.getBindingAdapterPosition();
                listener.onAssignShipper(order, adapterPos != RecyclerView.NO_POSITION ? adapterPos : position);
            }
        });

        boolean canCancel = !isCompleted
                && (!shipperMode || !DeliveryOrder.STATUS_PENDING.equals(status));
        holder.btnCancelOrder.setVisibility(canCancel ? View.VISIBLE : View.GONE);
        holder.btnCancelOrder.setEnabled(canCancel);
        holder.btnCancelOrder.setText(shipperMode ? "Thất bại" : "Hủy đơn");
        holder.btnCancelOrder.setOnClickListener(v -> {
            if (listener != null) {
                int adapterPos = holder.getBindingAdapterPosition();
                listener.onCancelOrder(order, adapterPos != RecyclerView.NO_POSITION ? adapterPos : position);
            }
        });

        String nextStatus = isCompleted ? null : order.getNextWorkflowStatus();
        if (shipperMode && DeliveryOrder.STATUS_PENDING.equals(status)) {
            nextStatus = null;
        }
        boolean canAdvance = nextStatus != null;
        holder.btnAdvanceStatus.setVisibility(canAdvance ? View.VISIBLE : View.GONE);
        holder.btnAdvanceStatus.setText(canAdvance ? order.getNextActionLabel() : "Hoàn tất");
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

    public static String formatPaymentSummary(String method, String payStatus) {
        String methodLabel = formatPaymentMethod(method);
        String statusLabel = formatPaymentStatus(payStatus);
        if (methodLabel.isEmpty()) {
            return statusLabel;
        }
        if (statusLabel.isEmpty()) {
            return methodLabel;
        }
        return methodLabel + " • " + statusLabel;
    }

    public static String formatPaymentMethod(String method) {
        if (method == null || method.trim().isEmpty()) {
            return "";
        }
        switch (method.trim()) {
            case "TIEN_MAT":
                return "Tiền mặt (COD)";
            case "CHUYEN_KHOAN":
                return "Chuyển khoản";
            case "VI_DIEN_TU":
                return "Ví điện tử";
            default:
                return method.replace('_', ' ');
        }
    }

    public static String formatPaymentStatus(String payStatus) {
        if (payStatus == null || payStatus.trim().isEmpty()) {
            return "";
        }
        switch (payStatus.trim()) {
            case "DA_THANH_TOAN":
                return "Đã thanh toán";
            case "CHUA_THANH_TOAN":
                return "Chưa thu tiền";
            default:
                return payStatus.replace('_', ' ');
        }
    }

    static class OrderViewHolder extends RecyclerView.ViewHolder {
        final TextView tvOrderCode;
        final TextView tvOrderStatus;
        final TextView tvCustomerInfo;
        final TextView tvDeliveryAddress;
        final TextView tvAssignedShipper;
        final TextView tvPaymentInfo;
        final TextView tvCancelReason;
        final TextView tvOrderTotal;
        final Button btnOrderDetail;
        final Button btnAssignShipper;
        final Button btnCancelOrder;
        final Button btnAdvanceStatus;

        OrderViewHolder(@NonNull View itemView) {
            super(itemView);
            tvOrderCode = itemView.findViewById(R.id.tvOrderCode);
            tvOrderStatus = itemView.findViewById(R.id.tvOrderStatus);
            tvCustomerInfo = itemView.findViewById(R.id.tvCustomerInfo);
            tvDeliveryAddress = itemView.findViewById(R.id.tvDeliveryAddress);
            tvAssignedShipper = itemView.findViewById(R.id.tvAssignedShipper);
            tvPaymentInfo = itemView.findViewById(R.id.tvPaymentInfo);
            tvCancelReason = itemView.findViewById(R.id.tvCancelReason);
            tvOrderTotal = itemView.findViewById(R.id.tvOrderTotal);
            btnOrderDetail = itemView.findViewById(R.id.btnOrderDetail);
            btnAssignShipper = itemView.findViewById(R.id.btnAssignShipper);
            btnCancelOrder = itemView.findViewById(R.id.btnCancelOrder);
            btnAdvanceStatus = itemView.findViewById(R.id.btnAdvanceStatus);
        }
    }
}