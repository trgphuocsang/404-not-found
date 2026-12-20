const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

function docKhoangThoiGian(tuRaw, denRaw, soNgayMacDinh = 30) {
    const den = denRaw ? new Date(`${String(denRaw).trim()}T23:59:59.999Z`) : new Date();
    const tu = tuRaw
        ? new Date(`${String(tuRaw).trim()}T00:00:00.000Z`)
        : new Date(den.getTime() - soNgayMacDinh * 86400000);

    if (Number.isNaN(tu.getTime()) || Number.isNaN(den.getTime())) {
        throw httpError(400, "Định dạng ngày tu/den không hợp lệ (dùng YYYY-MM-DD)");
    }
    if (tu > den) {
        throw httpError(400, "Ngày bắt đầu (tu) phải nhỏ hơn hoặc bằng ngày kết thúc (den)");
    }
    return { tu: tu.toISOString(), den: den.toISOString() };
}

// ---------- BÁO CÁO LÃI GỘP THEO LÔ: GET /bao-cao/lai-gop?tu=YYYY-MM-DD&den=YYYY-MM-DD ----------
// Lãi gộp = Doanh thu − Giá vốn theo từng lô đã xuất (từ bảng chi_tiet_don_lo).
// Gom giá vốn theo chi_tiet_don_id trước để tránh cộng trùng doanh thu khi 1 món xuất từ nhiều lô.
router.get(
    "/lai-gop",
    xacThuc,
    phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"),
    async (req, res, next) => {
        try {
            const { tu, den } = docKhoangThoiGian(req.query.tu, req.query.den);

            const [tongDonRes, tongChiTietRes, theoDanhMucRes, theoSanPhamRes] = await Promise.all([
                pool.query(
                    `SELECT COUNT(*)::int AS so_don_hoan_thanh,
                            COALESCE(SUM(tien_giam_gia), 0)::numeric(12, 2) AS giam_gia_toan_don
                     FROM don_hang
                     WHERE trang_thai = 'HOAN_THANH'
                       AND ngay_dat >= $1 AND ngay_dat <= $2`,
                    [tu, den]
                ),
                pool.query(
                    `WITH gia_von_ctd AS (
                         SELECT chi_tiet_don_id,
                                COALESCE(SUM(thanh_tien_gia_von), 0) AS gia_von
                         FROM chi_tiet_don_lo
                         GROUP BY chi_tiet_don_id
                     )
                     SELECT COALESCE(SUM(ctd.thanh_tien), 0)::numeric(12, 2) AS doanh_thu_hang,
                            COALESCE(SUM(gv.gia_von), 0)::numeric(12, 2) AS tong_gia_von
                     FROM chi_tiet_don ctd
                     JOIN don_hang dh ON dh.id = ctd.don_hang_id
                     LEFT JOIN gia_von_ctd gv ON gv.chi_tiet_don_id = ctd.id
                     WHERE dh.trang_thai = 'HOAN_THANH'
                       AND dh.ngay_dat >= $1 AND dh.ngay_dat <= $2`,
                    [tu, den]
                ),
                pool.query(
                    `WITH gia_von_ctd AS (
                         SELECT chi_tiet_don_id,
                                COALESCE(SUM(thanh_tien_gia_von), 0) AS gia_von
                         FROM chi_tiet_don_lo
                         GROUP BY chi_tiet_don_id
                     )
                     SELECT dm.id AS danh_muc_id,
                            dm.ten_danh_muc,
                            COALESCE(SUM(ctd.thanh_tien), 0)::numeric(12, 2) AS doanh_thu,
                            COALESCE(SUM(gv.gia_von), 0)::numeric(12, 2) AS gia_von,
                            COALESCE(SUM(ctd.thanh_tien) - SUM(gv.gia_von), 0)::numeric(12, 2) AS lai_gop
                     FROM chi_tiet_don ctd
                     JOIN don_hang dh ON dh.id = ctd.don_hang_id
                     JOIN san_pham sp ON sp.id = ctd.san_pham_id
                     JOIN danh_muc dm ON dm.id = sp.danh_muc_id
                     LEFT JOIN gia_von_ctd gv ON gv.chi_tiet_don_id = ctd.id
                     WHERE dh.trang_thai = 'HOAN_THANH'
                       AND dh.ngay_dat >= $1 AND dh.ngay_dat <= $2
                     GROUP BY dm.id, dm.ten_danh_muc
                     ORDER BY lai_gop DESC, dm.id ASC`,
                    [tu, den]
                ),
                pool.query(
                    `WITH gia_von_ctd AS (
                         SELECT chi_tiet_don_id,
                                COALESCE(SUM(thanh_tien_gia_von), 0) AS gia_von
                         FROM chi_tiet_don_lo
                         GROUP BY chi_tiet_don_id
                     )
                     SELECT sp.id AS san_pham_id,
                            sp.ma_san_pham,
                            sp.ten_san_pham,
                            COALESCE(SUM(ctd.so_luong), 0)::int AS so_luong_ban,
                            COALESCE(SUM(ctd.thanh_tien), 0)::numeric(12, 2) AS doanh_thu,
                            COALESCE(SUM(gv.gia_von), 0)::numeric(12, 2) AS gia_von,
                            COALESCE(SUM(ctd.thanh_tien) - SUM(gv.gia_von), 0)::numeric(12, 2) AS lai_gop
                     FROM chi_tiet_don ctd
                     JOIN don_hang dh ON dh.id = ctd.don_hang_id
                     JOIN san_pham sp ON sp.id = ctd.san_pham_id
                     LEFT JOIN gia_von_ctd gv ON gv.chi_tiet_don_id = ctd.id
                     WHERE dh.trang_thai = 'HOAN_THANH'
                       AND dh.ngay_dat >= $1 AND dh.ngay_dat <= $2
                     GROUP BY sp.id, sp.ma_san_pham, sp.ten_san_pham
                     ORDER BY lai_gop DESC, sp.id ASC`,
                    [tu, den]
                )
            ]);

            const doanhThuHang = Number(tongChiTietRes.rows[0].doanh_thu_hang);
            const giamGiaToanDon = Number(tongDonRes.rows[0].giam_gia_toan_don);
            const tongDoanhThu = Number((doanhThuHang - giamGiaToanDon).toFixed(2));
            const tongGiaVon = Number(tongChiTietRes.rows[0].tong_gia_von);
            const laiGop = Number((tongDoanhThu - tongGiaVon).toFixed(2));

            res.status(200).json({
                tu,
                den,
                tong_quan: {
                    so_don_hoan_thanh: tongDonRes.rows[0].so_don_hoan_thanh,
                    doanh_thu_hang: doanhThuHang.toFixed(2),
                    giam_gia_toan_don: giamGiaToanDon.toFixed(2),
                    tong_doanh_thu: tongDoanhThu.toFixed(2),
                    tong_gia_von: tongGiaVon.toFixed(2),
                    lai_gop: laiGop.toFixed(2)
                },
                theo_danh_muc: theoDanhMucRes.rows,
                theo_san_pham: theoSanPhamRes.rows
            });
        } catch (err) {
            next(err);
        }
    }
);

module.exports = router;
