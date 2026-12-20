const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const quyenKho = [xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG")];

// ---------- CẢNH BÁO TỒN THẤP: GET /canh-bao/ton-thap ----------
// Lọc các sản phẩm đang bán có tổng tồn kho khả dụng (lô CON_HANG và chưa hết hạn) < ton_toi_thieu
router.get("/ton-thap", ...quyenKho, async (req, res, next) => {
    try {
        const ketQua = await pool.query(
            `SELECT sp.id AS san_pham_id,
                    sp.ma_san_pham,
                    sp.ten_san_pham,
                    sp.don_vi_tinh,
                    sp.ton_toi_thieu,
                    COALESCE(SUM(
                        CASE
                            WHEN lh.trang_thai = 'CON_HANG' AND lh.han_su_dung >= CURRENT_DATE
                            THEN lh.so_luong_con
                            ELSE 0
                        END
                    ), 0)::int AS tong_ton_kha_dung
             FROM san_pham sp
             LEFT JOIN lo_hang lh ON lh.san_pham_id = sp.id
             WHERE sp.trang_thai = 'DANG_BAN'
             GROUP BY sp.id
             HAVING COALESCE(SUM(
                 CASE
                     WHEN lh.trang_thai = 'CON_HANG' AND lh.han_su_dung >= CURRENT_DATE
                     THEN lh.so_luong_con
                     ELSE 0
                 END
             ), 0) < sp.ton_toi_thieu
             ORDER BY (sp.ton_toi_thieu - COALESCE(SUM(
                 CASE
                     WHEN lh.trang_thai = 'CON_HANG' AND lh.han_su_dung >= CURRENT_DATE
                     THEN lh.so_luong_con
                     ELSE 0
                 END
             ), 0)) DESC, sp.id ASC`
        );

        res.status(200).json({
            tongSo: ketQua.rows.length,
            danhSach: ketQua.rows
        });
    } catch (err) {
        next(err);
    }
});

// ---------- CẢNH BÁO CẬN HẠN: GET /canh-bao/can-han?ngay=7 ----------
// Lọc các lô còn hàng (so_luong_con > 0) có hạn sử dụng <= hôm nay + ngay (mặc định 7 ngày)
router.get("/can-han", ...quyenKho, async (req, res, next) => {
    try {
        const ngayParam = req.query.ngay !== undefined ? Number(req.query.ngay) : 7;
        if (!Number.isInteger(ngayParam) || ngayParam < 0) {
            throw httpError(400, "Tham số ngay phải là số nguyên >= 0");
        }

        const ketQua = await pool.query(
            `SELECT lh.id AS lo_hang_id,
                    lh.ma_lo,
                    lh.san_pham_id,
                    sp.ma_san_pham,
                    sp.ten_san_pham,
                    sp.don_vi_tinh,
                    lh.nha_cung_cap_id,
                    ncc.ten_ncc,
                    lh.so_luong_con,
                    lh.gia_nhap,
                    lh.han_su_dung,
                    lh.trang_thai,
                    (lh.han_su_dung - CURRENT_DATE)::int AS so_ngay_con_lai
             FROM lo_hang lh
             JOIN san_pham sp ON sp.id = lh.san_pham_id
             JOIN nha_cung_cap ncc ON ncc.id = lh.nha_cung_cap_id
             WHERE lh.so_luong_con > 0
               AND lh.trang_thai IN ('CON_HANG', 'HET_HAN')
               AND lh.han_su_dung <= CURRENT_DATE + ($1 * INTERVAL '1 day')
             ORDER BY lh.han_su_dung ASC, lh.id ASC`,
            [ngayParam]
        );

        res.status(200).json({
            soNgayCanhBao: ngayParam,
            tongSo: ketQua.rows.length,
            danhSach: ketQua.rows
        });
    } catch (err) {
        next(err);
    }
});

module.exports = router;
