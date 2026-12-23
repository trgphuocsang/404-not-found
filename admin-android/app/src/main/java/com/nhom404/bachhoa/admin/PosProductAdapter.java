package com.nhom404.bachhoa.admin;

import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;
import android.widget.TextView;

import androidx.annotation.NonNull;
import androidx.recyclerview.widget.RecyclerView;

import com.bumptech.glide.Glide;
import com.google.android.material.button.MaterialButton;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

public class PosProductAdapter extends RecyclerView.Adapter<PosProductAdapter.ViewHolder> {

    private static final String TAG = "Nhom404_PosImg";
    private static final String SUPABASE_BASE_URL = "https://feigopbyoinarxpnvk.supabase.co/";
    private static final String SUPABASE_PUBLIC_PREFIX =
            SUPABASE_BASE_URL + "storage/v1/object/public/san-pham/";

    public interface ProductActionListener {
        void onAdd(PosProduct product);

        void onMinus(PosProduct product);
    }

    private final ProductActionListener listener;
    private final List<PosProduct> items = new ArrayList<>();
    private final Map<String, Integer> cartQuantities = new HashMap<>();

    public PosProductAdapter(ProductActionListener listener) {
        this.listener = listener;
    }

    public void setItems(List<PosProduct> newItems) {
        items.clear();
        if (newItems != null) {
            items.addAll(newItems);
        }
        notifyDataSetChanged();
    }

    public void setCartQuantities(Map<String, Integer> quantities) {
        cartQuantities.clear();
        if (quantities != null) {
            cartQuantities.putAll(quantities);
        }
        notifyDataSetChanged();
    }

    @NonNull
    @Override
    public ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
        View view = LayoutInflater.from(parent.getContext())
                .inflate(R.layout.item_pos_product, parent, false);
        return new ViewHolder(view);
    }

    @Override
    public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
        PosProduct product = items.get(position);
        String name = product.getName() == null ? "" : product.getName();
        int qty = cartQuantities.getOrDefault(name.toLowerCase(Locale.ROOT), 0);

        String rawUrl = product.getImageUrl();
        String resolvedUrl = normalizeImageUrl(rawUrl);
        if (resolvedUrl != null) {
            Log.d(TAG, "product=" + name + " | raw=" + rawUrl + " -> url=" + resolvedUrl);
            Glide.with(holder.itemView.getContext())
                    .load(resolvedUrl)
                    .placeholder(android.R.drawable.ic_menu_gallery)
                    .error(android.R.drawable.ic_menu_gallery)
                    .centerCrop()
                    .into(holder.imgProduct);
        } else {
            Log.w(TAG, "product=" + name + " -> imageUrl rỗng");
            holder.imgProduct.setImageResource(android.R.drawable.ic_menu_gallery);
        }

        holder.tvName.setText(name);
        holder.tvProductPrice.setText(formatPrice(product.getPrice()));

        String barcode = product.getBarcode();
        String lot = product.getLotCode();
        String exp = product.getExpiryDate();

        StringBuilder meta = new StringBuilder();
        if (barcode != null && !barcode.isEmpty()) {
            meta.append("Mã: ").append(barcode);
        }
        if (lot != null && !lot.isEmpty()) {
            if (meta.length() > 0) meta.append(" • ");
            meta.append("Lô: ").append(lot);
        }
        if (exp != null && !exp.isEmpty()) {
            if (meta.length() > 0) meta.append(" • ");
            meta.append("HSD: ").append(exp);
        }
        holder.tvMeta.setText(meta.toString());

        if (qty > 0) {
            holder.btnMinus.setVisibility(View.VISIBLE);
            holder.tvQty.setVisibility(View.VISIBLE);
            holder.tvQty.setText(String.valueOf(qty));
        } else {
            holder.btnMinus.setVisibility(View.GONE);
            holder.tvQty.setVisibility(View.GONE);
        }

        holder.btnPlus.setOnClickListener(v -> {
            if (listener != null) {
                listener.onAdd(product);
            }
        });

        holder.btnMinus.setOnClickListener(v -> {
            if (listener != null) {
                listener.onMinus(product);
            }
        });
    }

    @Override
    public int getItemCount() {
        return items.size();
    }

    private String normalizeImageUrl(String rawUrl) {
        if (rawUrl == null) return null;
        String trimmed = rawUrl.trim();
        if (trimmed.isEmpty()) return null;

        if (trimmed.startsWith("http://") || trimmed.startsWith("https://")) {
            return trimmed;
        }

        String clean = trimmed.replaceFirst("^/+", "");
        if (clean.startsWith("storage/v1/object/public/")) {
            return SUPABASE_BASE_URL + clean;
        }
        if (clean.startsWith("san-pham/")) {
            return SUPABASE_BASE_URL + "storage/v1/object/public/" + clean;
        }
        return SUPABASE_PUBLIC_PREFIX + clean;
    }

    private String formatPrice(long price) {
        return String.format(Locale.US, "%,d đ", price).replace(',', '.');
    }

    static class ViewHolder extends RecyclerView.ViewHolder {
        ImageView imgProduct;
        TextView tvName;
        TextView tvProductPrice;
        TextView tvMeta;
        MaterialButton btnMinus;
        TextView tvQty;
        MaterialButton btnPlus;

        ViewHolder(@NonNull View itemView) {
            super(itemView);
            imgProduct = itemView.findViewById(R.id.imgProduct);
            tvName = itemView.findViewById(R.id.tvProductName);
            tvProductPrice = itemView.findViewById(R.id.tvProductPrice);
            tvMeta = itemView.findViewById(R.id.tvProductMeta);
            btnMinus = itemView.findViewById(R.id.btnMinus);
            tvQty = itemView.findViewById(R.id.tvQty);
            btnPlus = itemView.findViewById(R.id.btnPlus);
        }
    }
}