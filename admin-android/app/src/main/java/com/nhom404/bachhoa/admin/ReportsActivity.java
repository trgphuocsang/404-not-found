package com.nhom404.bachhoa.admin;

import android.content.res.ColorStateList;
import android.animation.ValueAnimator;
import android.graphics.Color;
import android.os.Bundle;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

import androidx.activity.EdgeToEdge;
import androidx.annotation.NonNull;
import androidx.appcompat.app.AppCompatActivity;
import androidx.core.graphics.Insets;
import androidx.core.view.ViewCompat;
import androidx.core.view.WindowInsetsCompat;
import androidx.core.widget.NestedScrollView;
import androidx.recyclerview.widget.LinearLayoutManager;
import androidx.recyclerview.widget.RecyclerView;

import com.github.mikephil.charting.charts.BarChart;
import com.github.mikephil.charting.components.Description;
import com.github.mikephil.charting.components.XAxis;
import com.github.mikephil.charting.data.BarData;
import com.github.mikephil.charting.data.BarDataSet;
import com.github.mikephil.charting.data.BarEntry;
import com.github.mikephil.charting.formatter.IndexAxisValueFormatter;
import com.google.android.material.snackbar.Snackbar;
import com.google.gson.JsonArray;
import com.google.gson.JsonElement;
import com.google.gson.JsonObject;
import com.nhom404.bachhoa.admin.model.ReportOverviewResponse;
import com.nhom404.bachhoa.admin.network.ApiClient;

import java.math.BigDecimal;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Calendar;
import java.util.List;
import java.util.Locale;

import retrofit2.Call;
import retrofit2.Callback;
import retrofit2.Response;

public class ReportsActivity extends AppCompatActivity {

    private static final String RANGE_TODAY = "TODAY";
    private static final String RANGE_7D = "7D";
    private static final String RANGE_30D = "30D";

    private String currentRange = RANGE_TODAY;
    private Call<ReportOverviewResponse> reportCall;

    private LinearLayout layoutLoading, layoutError;
    private NestedScrollView layoutContent;
    private TextView tvErrorMessage;
    private TextView tvKpiRevenue, tvKpiOrders, tvKpiNearExpiry, tvKpiPromotions, tvChartCaption;
    private TextView tvExpiredCount, tvExpiredValue;
    private Button btnRangeToday, btnRange7Days, btnRange30Days;
    private BarChart barChartReport;

    private ReportMetricAdapter categoryProfitAdapter;
    private ReportMetricAdapter longestStockAdapter;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        EdgeToEdge.enable(this);
        setContentView(R.layout.activity_reports);

        ViewCompat.setOnApplyWindowInsetsListener(findViewById(R.id.reportsRoot), (v, insets) -> {
            Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
            v.setPadding(bars.left, bars.top, bars.right, bars.bottom);
            return insets;
        });

        layoutLoading = findViewById(R.id.layoutReportLoading);
        layoutError = findViewById(R.id.layoutReportError);
        layoutContent = findViewById(R.id.layoutReportContent);
        View reportHeader = findViewById(R.id.layoutHeader);
        final int[] reportHeaderHeight = {0};
        final boolean[] reportHeaderCollapsed = {false};
        reportHeader.post(() -> reportHeaderHeight[0] = reportHeader.getHeight());
        layoutContent.setOnScrollChangeListener((NestedScrollView.OnScrollChangeListener)
                (view, scrollX, scrollY, oldScrollX, oldScrollY) -> {
                    boolean collapse = scrollY > oldScrollY && scrollY > reportHeaderHeight[0];
                    if (scrollY < oldScrollY) collapse = false;
                    if (collapse == reportHeaderCollapsed[0]) return;
                    reportHeaderCollapsed[0] = collapse;
                    ValueAnimator animator = ValueAnimator.ofInt(reportHeader.getHeight(),
                            collapse ? 0 : reportHeaderHeight[0]);
                    animator.setDuration(180);
                    animator.addUpdateListener(value -> {
                        ViewGroup.LayoutParams params = reportHeader.getLayoutParams();
                        params.height = (int) value.getAnimatedValue();
                        reportHeader.setLayoutParams(params);
                    });
                    animator.start();
                });
        tvErrorMessage = findViewById(R.id.tvReportErrorMessage);

        tvKpiRevenue = findViewById(R.id.tvKpiRevenue);
        tvKpiOrders = findViewById(R.id.tvKpiOrders);
        tvKpiNearExpiry = findViewById(R.id.tvKpiNearExpiry);
        tvKpiPromotions = findViewById(R.id.tvKpiPromotions);
        tvChartCaption = findViewById(R.id.tvChartCaption);
        tvExpiredCount = findViewById(R.id.tvExpiredCount);
        tvExpiredValue = findViewById(R.id.tvExpiredValue);

        btnRangeToday = findViewById(R.id.btnRangeToday);
        btnRange7Days = findViewById(R.id.btnRange7Days);
        btnRange30Days = findViewById(R.id.btnRange30Days);
        barChartReport = findViewById(R.id.barChartReport);

        RecyclerView rvCategory = findViewById(R.id.rvCategoryGrossProfit);
        rvCategory.setLayoutManager(new LinearLayoutManager(this));
        categoryProfitAdapter = new ReportMetricAdapter();
        rvCategory.setAdapter(categoryProfitAdapter);

        RecyclerView rvStock = findViewById(R.id.rvLongestStock);
        rvStock.setLayoutManager(new LinearLayoutManager(this));
        longestStockAdapter = new ReportMetricAdapter();
        rvStock.setAdapter(longestStockAdapter);

        findViewById(R.id.btnBackReport).setOnClickListener(v -> finish());
        findViewById(R.id.btnRefreshReport).setOnClickListener(v -> loadReport(currentRange, true));
        findViewById(R.id.btnRetryReport).setOnClickListener(v -> loadReport(currentRange, true));

        btnRangeToday.setOnClickListener(v -> selectRange(RANGE_TODAY));
        btnRange7Days.setOnClickListener(v -> selectRange(RANGE_7D));
        btnRange30Days.setOnClickListener(v -> selectRange(RANGE_30D));

        updateRangeButtons(currentRange);
        loadReport(currentRange, false);
    }

    private void selectRange(String range) {
        currentRange = range;
        updateRangeButtons(range);
        loadReport(range, true);
    }

    private void updateRangeButtons(String active) {
        setBtnActive(btnRangeToday, RANGE_TODAY.equals(active));
        setBtnActive(btnRange7Days, RANGE_7D.equals(active));
        setBtnActive(btnRange30Days, RANGE_30D.equals(active));
    }

    private void setBtnActive(Button btn, boolean active) {
        btn.setBackgroundTintList(ColorStateList.valueOf(
                Color.parseColor(active ? "#5B4B8C" : "#E3DAEE")));
        btn.setTextColor(Color.parseColor(active ? "#FFFFFF" : "#3B2B68"));
    }

    private void loadReport(String range, boolean showToast) {
        showLoading();

        SimpleDateFormat sdf = new SimpleDateFormat("yyyy-MM-dd", Locale.US);
        Calendar end = Calendar.getInstance();
        Calendar start = (Calendar) end.clone();
        if (RANGE_7D.equals(range)) start.add(Calendar.DAY_OF_YEAR, -6);
        if (RANGE_30D.equals(range)) start.add(Calendar.DAY_OF_YEAR, -29);

        if (reportCall != null) reportCall.cancel();
        reportCall = ApiClient.getApiService(this)
                .getReportOverview(sdf.format(start.getTime()), sdf.format(end.getTime()));

        reportCall.enqueue(new Callback<ReportOverviewResponse>() {
            @Override
            public void onResponse(@NonNull Call<ReportOverviewResponse> call,
                                   @NonNull Response<ReportOverviewResponse> response) {
                if (isFinishing() || isDestroyed()) return;
                if (!response.isSuccessful() || response.body() == null) {
                    showError("Không tải được báo cáo (HTTP " + response.code() + ")");
                    return;
                }
                bindOverview(response.body(), range);
                showContent();
                if (showToast) {
                    Snackbar.make(layoutContent, "Đã cập nhật báo cáo", Snackbar.LENGTH_SHORT).show();
                }
            }

            @Override
            public void onFailure(@NonNull Call<ReportOverviewResponse> call, @NonNull Throwable t) {
                if (isFinishing() || isDestroyed() || call.isCanceled()) return;
                showError("Lỗi kết nối: " + t.getMessage());
            }
        });
    }

    private void bindOverview(ReportOverviewResponse data, String range) {
        JsonObject revObj = data.doanh_thu != null ? data.doanh_thu : new JsonObject();
        JsonObject summaryObj = revObj.has("tong_quan") && revObj.get("tong_quan").isJsonObject()
                ? revObj.getAsJsonObject("tong_quan")
                : revObj;

        long revenue = getLong(summaryObj, "tong_doanh_thu", "doanh_thu", "tong");
        int orderCount = getInt(summaryObj, "so_don_hoan_thanh", "so_don_hang", "tong_don", "so_don");
        int nearExpiry = getInt(revObj, "hang_can_han", "so_lo_can_han");
        int activePromos = getInt(revObj, "khuyen_mai_dang_chay", "so_khuyen_mai");

        tvKpiRevenue.setText(formatMoney(revenue));
        tvKpiOrders.setText(String.valueOf(orderCount));
        tvKpiNearExpiry.setText(nearExpiry + " lô");
        tvKpiPromotions.setText(activePromos + " CT");

        String fromShort = shortDate(data.tu);
        String toShort = shortDate(data.den);
        String rangeText = (!fromShort.isEmpty() && !toShort.isEmpty())
                ? fromShort + " - " + toShort
                : (RANGE_7D.equals(range) ? "7 ngày qua" : RANGE_30D.equals(range) ? "30 ngày qua" : "Hôm nay");
        tvChartCaption.setText("Biểu đồ doanh thu (" + rangeText + ")");

        int expiredLots = getInt(revObj, "so_lo_huy");
        int expiredUnits = getInt(revObj, "so_san_pham_huy");
        long expiredValue = getLong(revObj, "gia_tri_huy");
        tvExpiredCount.setText(expiredLots + " lô / " + expiredUnits + " SP");
        tvExpiredValue.setText("Giá trị hủy: " + formatMoney(expiredValue));

        List<String> labels = new ArrayList<>();
        List<Float> values = new ArrayList<>();
        JsonArray series = getArray(revObj, "theo_ngay", "chi_tiet", "bieu_do");
        if (series != null) {
            for (int i = 0; i < series.size(); i++) {
                JsonElement el = series.get(i);
                if (!el.isJsonObject()) continue;
                JsonObject item = el.getAsJsonObject();
                String label = getString(item, "ngay", "label", "moc");
                if (label.isEmpty()) label = "#" + (i + 1);
                label = formatAxisDate(label);
                float val = (float) getLong(item, "doanh_thu", "tong", "value");
                labels.add(label);
                values.add(val);
            }
        }
        bindChart(labels, values);

        List<ReportMetricItem> catItems = new ArrayList<>();
        JsonArray categories = getArray(revObj, "lai_gop_theo_danh_muc", "theo_danh_muc");
        if (categories != null) {
            for (JsonElement el : categories) {
                if (!el.isJsonObject()) continue;
                JsonObject item = el.getAsJsonObject();
                String name = getString(item, "ten_danh_muc", "ten", "name");
                long rev = getLong(item, "doanh_thu", "tong");
                long profit = getLong(item, "lai_gop", "loi_nhuan");
                catItems.add(new ReportMetricItem(name, "Doanh thu: " + formatMoney(rev), formatMoney(profit)));
            }
        }
        categoryProfitAdapter.setItems(catItems);

        List<ReportMetricItem> stockItems = new ArrayList<>();
        JsonArray stocks = getArray(revObj, "hang_ton_lau_nhat", "ton_lau_nhat");
        if (stocks != null) {
            for (JsonElement el : stocks) {
                if (!el.isJsonObject()) continue;
                JsonObject item = el.getAsJsonObject();
                String name = getString(item, "ten_san_pham", "ten", "name");
                String info = getString(item, "mo_ta", "ma_lo");
                int days = getInt(item, "so_ngay_ton", "so_ngay");
                stockItems.add(new ReportMetricItem(name, info, days + " ngày"));
            }
        }
        longestStockAdapter.setItems(stockItems);
    }

    private String shortDate(String iso) {
        if (iso == null || iso.length() < 10) return "";
        String ymd = iso.substring(0, 10);
        String[] parts = ymd.split("-");
        if (parts.length == 3) {
            return parts[2] + "/" + parts[1] + "/" + parts[0];
        }
        return ymd;
    }
    private String formatAxisDate(String raw) {
        if (raw == null) return "";
        String t = raw.trim();
        if (t.length() >= 10 && t.charAt(4) == '-' && t.charAt(7) == '-') {
            return t.substring(8, 10) + "/" + t.substring(5, 7);
        }
        return t;
    }

    private void bindChart(List<String> labels, List<Float> values) {
        List<BarEntry> entries = new ArrayList<>();
        for (int i = 0; i < values.size(); i++) {
            entries.add(new BarEntry(i, values.get(i)));
        }

        BarDataSet dataSet = new BarDataSet(entries, "Doanh thu");
        dataSet.setColor(Color.parseColor("#5B4B8C"));
        dataSet.setValueTextSize(9f);

        BarData barData = new BarData(dataSet);
        barData.setBarWidth(0.55f);

        barChartReport.setData(barData);
        barChartReport.setFitBars(true);
        barChartReport.setExtraBottomOffset(14f);
        barChartReport.getAxisRight().setEnabled(false);
        barChartReport.getAxisLeft().setAxisMinimum(0f);

        Description desc = new Description();
        desc.setText("");
        barChartReport.setDescription(desc);

        XAxis xAxis = barChartReport.getXAxis();
        xAxis.setPosition(XAxis.XAxisPosition.BOTTOM);
        xAxis.setGranularity(1f);
        xAxis.setGranularityEnabled(true);
        xAxis.setLabelRotationAngle(-35f);
        xAxis.setTextSize(10f);
        xAxis.setDrawGridLines(false);
        xAxis.setValueFormatter(new IndexAxisValueFormatter(labels));

        barChartReport.notifyDataSetChanged();
        barChartReport.animateY(400);
        barChartReport.invalidate();
    }

    private String getString(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) {
                return obj.get(k).getAsString();
            }
        }
        return "";
    }

    private int getInt(JsonObject obj, String... keys) {
        return (int) getLong(obj, keys);
    }

    private long getLong(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && !obj.get(k).isJsonNull()) {
                try {
                    return new BigDecimal(obj.get(k).getAsString().trim()).longValue();
                } catch (Exception ignored) {
                }
            }
        }
        return 0L;
    }

    private JsonArray getArray(JsonObject obj, String... keys) {
        for (String k : keys) {
            if (obj.has(k) && obj.get(k).isJsonArray()) {
                return obj.getAsJsonArray(k);
            }
        }
        return null;
    }

    private void showLoading() {
        layoutLoading.setVisibility(View.VISIBLE);
        layoutError.setVisibility(View.GONE);
        layoutContent.setVisibility(View.GONE);
    }

    private void showError(String msg) {
        layoutLoading.setVisibility(View.GONE);
        layoutError.setVisibility(View.VISIBLE);
        layoutContent.setVisibility(View.GONE);
        tvErrorMessage.setText(msg);
    }

    private void showContent() {
        layoutLoading.setVisibility(View.GONE);
        layoutError.setVisibility(View.GONE);
        layoutContent.setVisibility(View.VISIBLE);
    }

    private String formatMoney(long amount) {
        return String.format(Locale.US, "%,d đ", amount).replace(',', '.');
    }

    @Override
    protected void onDestroy() {
        if (reportCall != null) reportCall.cancel();
        super.onDestroy();
    }

    private static class ReportMetricItem {
        final String title, subtitle, value;

        ReportMetricItem(String title, String subtitle, String value) {
            this.title = title;
            this.subtitle = subtitle;
            this.value = value;
        }
    }

    private static class ReportMetricAdapter extends RecyclerView.Adapter<ReportMetricAdapter.VH> {
        private final List<ReportMetricItem> items = new ArrayList<>();

        void setItems(List<ReportMetricItem> list) {
            items.clear();
            if (list != null) items.addAll(list);
            notifyDataSetChanged();
        }

        @NonNull
        @Override
        public VH onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
            View v = LayoutInflater.from(parent.getContext())
                    .inflate(R.layout.item_report_metric, parent, false);
            return new VH(v);
        }

        @Override
        public void onBindViewHolder(@NonNull VH h, int pos) {
            ReportMetricItem item = items.get(pos);
            h.tvTitle.setText(item.title);
            h.tvSubtitle.setText(item.subtitle);
            h.tvValue.setText(item.value);
        }

        @Override
        public int getItemCount() {
            return items.size();
        }

        static class VH extends RecyclerView.ViewHolder {
            TextView tvTitle, tvSubtitle, tvValue;

            VH(@NonNull View v) {
                super(v);
                tvTitle = v.findViewById(R.id.tvMetricTitle);
                tvSubtitle = v.findViewById(R.id.tvMetricSubtitle);
                tvValue = v.findViewById(R.id.tvMetricValue);
            }
        }
    }
}
