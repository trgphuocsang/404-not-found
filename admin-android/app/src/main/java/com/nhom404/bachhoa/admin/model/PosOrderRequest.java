package com.nhom404.bachhoa.admin.model;

import java.util.List;

public class PosOrderRequest {
    public Integer khachHangId;
    public String phuongThucThanhToan;
    public Integer khuyenMaiId;
    public String ghiChu;
    public List<PosOrderItemRequest> items;
}