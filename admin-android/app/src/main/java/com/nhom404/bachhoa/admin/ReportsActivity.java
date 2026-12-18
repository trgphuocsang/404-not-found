package com.nhom404.bachhoa.admin;

import android.graphics.Color;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.view.LayoutInflater;
import android.view.View;
import android.view.ViewGroup;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;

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

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public class ReportsActivity extends AppCompatActivity {

    private static final String TAG = "Nhom404_Reports";
    private static final String STATE_RANGE = "state_report_range";

    private static final String RANGE_TODAY = "TODAY";
    private static final String RANGE_7D = "7D";
    private static final String RANGE_30D = "30D";

    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private Runnable pendingLoadRunnable;

    private String currentRange = RANGE_TODAY;

    private LinearLayout layoutLoading;
    private LinearLayout layoutError;
    private NestedScrollView layoutContent;
    private TextView tvErrorMessage;

    private TextView tvKpiRevenue;
    private TextView tvKpiOrders;
    private TextView tvKpiNearExpiry;
    private TextView tvKpiPromotions;
    private TextView tvChartCaption;

    private TextView tvExpiredCount;
    private TextView tvExpiredValue;

    private Button btnRangeToday;
    private Button btnRange7Days;
    private Button btnRange30Days;

    private BarChart barChartReport;
    private ReportMetricAdapter categoryProfitAdapter;
    private ReportMetricAdapter longestStockAdapter;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        EdgeToEdge.enable(this);
        setContentView(R.layout.activity_reports);

        ViewCompat.setOnApplyWindowInsetsListener(
                findViewById(R.id.reportsRoot),
                (view, insets) -> {
                    Insets bars = insets.getInsets(WindowInsetsCompat.Type.systemBars());
                    view.setPadding(bars.left, bars.top, bars.right, bars.bottom);
                    return insets;
                }
        );

        if (savedInstanceState != null) {
            String savedRange = savedInstanceState.getString(STATE_RANGE);
            if (RANGE_TODAY.equals(savedRange) || RANGE_7D.equals(savedRange) || RANGE_30D.equals(savedRange)) {
                currentRange = savedRange;
            }
        }

        layoutLoading = findViewById(R.id.layoutReportLoading);
        layoutError = findViewById(R.id.layoutReportError);
        layoutContent = findViewById(R.id.layoutReportContent);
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

        Button btnBack = findViewById(R.id.btnBackReport);
        Button btnRefresh = findViewById(R.id.btnRefreshReport);
        Button btnRetry = findViewById(R.id.btnRetryReport);

        barChartReport = findViewById(R.id.barChartReport);

        RecyclerView rvCategoryGrossProfit = findViewById(R.id.rvCategoryGrossProfit);
        rvCategoryGrossProfit.setLayoutManager(new LinearLayoutManager(this));
        categoryProfitAdapter = new ReportMetricAdapter();
        rvCategoryGrossProfit.setAdapter(categoryProfitAdapter);

        RecyclerView rvLongestStock = findViewById(R.id.rvLongestStock);
        rvLongestStock.setLayoutManager(new LinearLayoutManager(this));
        longestStockAdapter = new ReportMetricAdapter();
        rvLongestStock.setAdapter(longestStockAdapter);

        btnBack.setOnClickListener(v -> finish());
        btnRefresh.setOnClickListener(v -> loadReportData(currentRange, true));
        btnRetry.setOnClickListener(v -> loadReportData(currentRange, true));

        btnRangeToday.setOnClickListener(v -> selectRange(RANGE_TODAY));
        btnRange7Days.setOnClickListener(v -> selectRange(RANGE_7D));
        btnRange30Days.setOnClickListener(v -> selectRange(RANGE_30D));

        updateRangeButtons(currentRange);
        loadReportData(currentRange, false);
    }

    @Override
    protected void onSaveInstanceState(@NonNull Bundle outState) {
        super.onSaveInstanceState(outState);
        outState.putString(STATE_RANGE, currentRange);
    }

    private void selectRange(String range) {
        currentRange = range;
        updateRangeButtons(range);
        loadReportData(range, true);
    }

    private void updateRangeButtons(String activeRange) {
        setFilterStyle(btnRangeToday, RANGE_TODAY.equals(activeRange));
        setFilterStyle(btnRange7Days, RANGE_7D.equals(activeRange));
        setFilterStyle(btnRange30Days, RANGE_30D.equals(activeRange));
    }

    private void setFilterStyle(Button btn, boolean active) {
        if (active) {
            btn.setBackgroundTintList(android.content.res.ColorStateList.valueOf(Color.parseColor("#2563EB")));
            btn.setTextColor(Color.WHITE);
        } else {
            btn.setBackgroundTintList(android.content.res.ColorStateList.valueOf(Color.parseColor("#CBD5E1")));
            btn.setTextColor(Color.parseColor("#1E293B"));
        }
    }

    private void showLoadingState() {
        layoutLoading.setVisibility(View.VISIBLE);
        layoutError.setVisibility(View.GONE);
        layoutContent.setVisibility(View.GONE);
    }

    private void showErrorState(String message) {
        Log.e(TAG, message);
        layoutLoading.setVisibility(View.GONE);
        layoutError.setVisibility(View.VISIBLE);
        layoutContent.setVisibility(View.GONE);
        tvErrorMessage.setText(message);
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show();
    }

    private void showSuccessState(ReportSnapshot snapshot, boolean showFeedback) {
        layoutLoading.setVisibility(View.GONE);
        layoutError.setVisibility(View.GONE);
        layoutContent.setVisibility(View.VISIBLE);

        tvKpiRevenue.setText(formatMoney(snapshot.revenue));
        tvKpiOrders.setText(String.valueOf(snapshot.orderCount));
        tvKpiNearExpiry.setText(snapshot.nearExpiryCount + " lô");
        tvKpiPromotions.setText(snapshot.activePromoCount + " CT");
        tvChartCaption.setText("Biểu đồ doanh thu (" + snapshot.rangeLabel + ")");

        tvExpiredCount.setText(snapshot.expiredCancelCount + " lô / " + snapshot.expiredCancelUnits + " SP");
        tvExpiredValue.setText("Giá trị hủy: " + formatMoney(snapshot.expiredCancelValue));

        bindChart(snapshot.labels, snapshot.values);
        categoryProfitAdapter.setItems(snapshot.categoryProfits);
        longestStockAdapter.setItems(snapshot.longestStocks);

        if (showFeedback) {
            Snackbar.make(layoutContent, "Đã cập nhật báo cáo • " + snapshot.rangeLabel, Snackbar.LENGTH_SHORT).show();
        }
    }

    private void bindChart(List<String> labels, List<Float> values) {
        List<BarEntry> entries = new ArrayList<>();
        for (int i = 0; i < values.size(); i++) {
            entries.add(new BarEntry(i, values.get(i)));
        }

        BarDataSet dataSet = new BarDataSet(entries, "Doanh thu (nghìn đ)");
        dataSet.setColor(Color.parseColor("#2563EB"));
        dataSet.setValueTextColor(Color.parseColor("#1E293B"));
        dataSet.setValueTextSize(10f);

        BarData barData = new BarData(dataSet);
        barData.setBarWidth(0.55f);

        barChartReport.setData(barData);
        barChartReport.setFitBars(true);
        barChartReport.getAxisLeft().setAxisMinimum(0f);
        barChartReport.getAxisRight().setEnabled(false);

        Description desc = new Description();
        desc.setText("");
        barChartReport.setDescription(desc);

        XAxis xAxis = barChartReport.getXAxis();
        xAxis.setPosition(XAxis.XAxisPosition.BOTTOM);
        xAxis.setGranularity(1f);
        xAxis.setDrawGridLines(false);
        xAxis.setValueFormatter(new IndexAxisValueFormatter(labels));

        barChartReport.animateY(450);
        barChartReport.invalidate();
    }

    // Khi có API thật của backend, đổi phần tạo mock này sang repository dùng ApiClient chung của TV4
    private void loadReportData(String range, boolean showFeedback) {
        if (pendingLoadRunnable != null) {
            mainHandler.removeCallbacks(pendingLoadRunnable);
        }
        showLoadingState();

        pendingLoadRunnable = () -> {
            if (isFinishing() || isDestroyed()) return;
            ReportSnapshot mock = buildMockSnapshot(range);
            showSuccessState(mock, showFeedback);
        };
        mainHandler.postDelayed(pendingLoadRunnable, 350L);
    }

    private ReportSnapshot buildMockSnapshot(String range) {
        List<String> labels = new ArrayList<>();
        List<Float> values = new ArrayList<>();
        List<ReportMetricItem> categoryProfits = new ArrayList<>();
        List<ReportMetricItem> longestStocks = new ArrayList<>();

        if (RANGE_7D.equals(range)) {
            labels.add("T2"); labels.add("T3"); labels.add("T4"); labels.add("T5"); labels.add("T6"); labels.add("T7"); labels.add("CN");
            values.add(1850f); values.add(2100f); values.add(1920f); values.add(2450f); values.add(2890f); values.add(3600f); values.add(3420f);

            categoryProfits.add(new ReportMetricItem("Mì & Đồ khô", "Doanh thu: 6.900.000 đ", "1.520.000 đ"));
            categoryProfits.add(new ReportMetricItem("Nước giải khát", "Doanh thu: 5.850.000 đ", "1.340.000 đ"));
            categoryProfits.add(new ReportMetricItem("Bánh kẹo & Gia vị", "Doanh thu: 5.500.000 đ", "1.180.000 đ"));

            longestStocks.add(new ReportMetricItem("Dầu ăn Tường An 1L (Lô L04)", "Nhập 18/10 • Tồn 46 ngày", "46 ngày"));
            longestStocks.add(new ReportMetricItem("Nước mắm Nam Ngư (Lô L07)", "Nhập 25/10 • Tồn 39 ngày", "39 ngày"));
            longestStocks.add(new ReportMetricItem("Sữa đặc Ngôi Sao (Lô L09)", "Nhập 02/11 • Tồn 31 ngày", "31 ngày"));

            return new ReportSnapshot(
                    "7 ngày qua", 18250000L, 148, 5, 3,
                    2, 14, 185000L,
                    labels, values, categoryProfits, longestStocks
            );
        } else if (RANGE_30D.equals(range)) {
            labels.add("Tuần 1"); labels.add("Tuần 2"); labels.add("Tuần 3"); labels.add("Tuần 4");
            values.add(16400f); values.add(18200f); values.add(17900f); values.add(21300f);

            categoryProfits.add(new ReportMetricItem("Mì & Đồ khô", "Doanh thu: 28.400.000 đ", "6.250.000 đ"));
            categoryProfits.add(new ReportMetricItem("Nước giải khát", "Doanh thu: 23.900.000 đ", "5.420.000 đ"));
            categoryProfits.add(new ReportMetricItem("Bánh kẹo & Gia vị", "Doanh thu: 21.500.000 đ", "4.780.000 đ"));

            longestStocks.add(new ReportMetricItem("Dầu ăn Tường An 1L (Lô L04)", "Nhập 18/10 • Tồn 46 ngày", "46 ngày"));
            longestStocks.add(new ReportMetricItem("Nước mắm Nam Ngư (Lô L07)", "Nhập 25/10 • Tồn 39 ngày", "39 ngày"));
            longestStocks.add(new ReportMetricItem("Sữa đặc Ngôi Sao (Lô L09)", "Nhập 02/11 • Tồn 31 ngày", "31 ngày"));

            return new ReportSnapshot(
                    "30 ngày qua", 73800000L, 612, 8, 4,
                    5, 36, 490000L,
                    labels, values, categoryProfits, longestStocks
            );
        } else {
            labels.add("8h"); labels.add("11h"); labels.add("14h"); labels.add("17h"); labels.add("20h");
            values.add(420f); values.add(890f); values.add(640f); values.add(1120f); values.add(780f);

            categoryProfits.add(new ReportMetricItem("Mì & Đồ khô", "Doanh thu: 1.520.000 đ", "340.000 đ"));
            categoryProfits.add(new ReportMetricItem("Nước giải khát", "Doanh thu: 1.280.000 đ", "295.000 đ"));
            categoryProfits.add(new ReportMetricItem("Bánh kẹo & Gia vị", "Doanh thu: 1.050.000 đ", "225.000 đ"));

            longestStocks.add(new ReportMetricItem("Dầu ăn Tường An 1L (Lô L04)", "Nhập 18/10 • Tồn 46 ngày", "46 ngày"));
            longestStocks.add(new ReportMetricItem("Nước mắm Nam Ngư (Lô L07)", "Nhập 25/10 • Tồn 39 ngày", "39 ngày"));
            longestStocks.add(new ReportMetricItem("Sữa đặc Ngôi Sao (Lô L09)", "Nhập 02/11 • Tồn 31 ngày", "31 ngày"));

            return new ReportSnapshot(
                    "Hôm nay", 3850000L, 29, 3, 2,
                    1, 6, 72000L,
                    labels, values, categoryProfits, longestStocks
            );
        }
    }

    private String formatMoney(long amount) {
        return String.format(Locale.getDefault(), "%,d đ", amount).replace(',', '.');
    }

    @Override
    protected void onDestroy() {
        if (pendingLoadRunnable != null) {
            mainHandler.removeCallbacks(pendingLoadRunnable);
        }
        super.onDestroy();
    }

    private static class ReportSnapshot {
        final String rangeLabel;
        final long revenue;
        final int orderCount;
        final int nearExpiryCount;
        final int activePromoCount;
        final int expiredCancelCount;
        final int expiredCancelUnits;
        final long expiredCancelValue;
        final List<String> labels;
        final List<Float> values;
        final List<ReportMetricItem> categoryProfits;
        final List<ReportMetricItem> longestStocks;

        ReportSnapshot(String rangeLabel,
                       long revenue,
                       int orderCount,
                       int nearExpiryCount,
                       int activePromoCount,
                       int expiredCancelCount,
                       int expiredCancelUnits,
                       long expiredCancelValue,
                       List<String> labels,
                       List<Float> values,
                       List<ReportMetricItem> categoryProfits,
                       List<ReportMetricItem> longestStocks) {
            this.rangeLabel = rangeLabel;
            this.revenue = revenue;
            this.orderCount = orderCount;
            this.nearExpiryCount = nearExpiryCount;
            this.activePromoCount = activePromoCount;
            this.expiredCancelCount = expiredCancelCount;
            this.expiredCancelUnits = expiredCancelUnits;
            this.expiredCancelValue = expiredCancelValue;
            this.labels = labels;
            this.values = values;
            this.categoryProfits = categoryProfits;
            this.longestStocks = longestStocks;
        }
    }

    private static class ReportMetricItem {
        final String title;
        final String subtitle;
        final String trailingValue;

        ReportMetricItem(String title, String subtitle, String trailingValue) {
            this.title = title;
            this.subtitle = subtitle;
            this.trailingValue = trailingValue;
        }
    }

    private static class ReportMetricAdapter extends RecyclerView.Adapter<ReportMetricAdapter.ViewHolder> {
        private final List<ReportMetricItem> items = new ArrayList<>();

        void setItems(List<ReportMetricItem> newItems) {
            items.clear();
            if (newItems != null) {
                items.addAll(newItems);
            }
            notifyDataSetChanged();
        }

        @NonNull
        @Override
        public ViewHolder onCreateViewHolder(@NonNull ViewGroup parent, int viewType) {
            View v = LayoutInflater.from(parent.getContext())
                    .inflate(R.layout.item_report_metric, parent, false);
            return new ViewHolder(v);
        }

        @Override
        public void onBindViewHolder(@NonNull ViewHolder holder, int position) {
            ReportMetricItem item = items.get(position);
            holder.tvTitle.setText(item.title);
            holder.tvSubtitle.setText(item.subtitle);
            holder.tvTrailingValue.setText(item.trailingValue);
        }

        @Override
        public int getItemCount() {
            return items.size();
        }

        static class ViewHolder extends RecyclerView.ViewHolder {
            final TextView tvTitle;
            final TextView tvSubtitle;
            final TextView tvTrailingValue;

            ViewHolder(@NonNull View itemView) {
                super(itemView);
                tvTitle = itemView.findViewById(R.id.tvMetricTitle);
                tvSubtitle = itemView.findViewById(R.id.tvMetricSubtitle);
                tvTrailingValue = itemView.findViewById(R.id.tvMetricValue);
            }
        }
    }
}