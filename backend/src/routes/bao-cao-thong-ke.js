const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");
const { docKhoangThoiGian } = require("../utils/dateRange");

const router = express.Router();

const NGUYEN_NHAN_HUY_HOP_LE = new Set(["HET_HAN", "HU_HONG", "KHAC"]);
const QUYEN_BAO_CAO = phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG");

function docSoNguyenKhongAm(val, macDinh, nhan, toiDa = 1000) {
    if (val === undefined) return macDinh;
    const so = Number(val);
    if (!Number.isInteger(so) || so < 0 || so > toiDa) {
        throw httpError(400, `${nhan} phải là số nguyên từ 0 đến ${toiDa}`);
    }
    return so;
}

// ---------- BÁO CÁO DOANH THU: GET /bao-cao-thong-ke/doanh-thu?tu=YYYY-MM-DD&den=YYYY-MM-DD ----------
router.get("/doanh-thu", xacThuc, QUYEN_BAO_CAO, async (req, res, next) => {
    try {
        const { tu, den } = docKhoangThoiGian(req.query);

        const [tongQuanRes, theoNgayRes, theoLoaiRes] = await Promise.all([
            pool.query(
                `SELECT COUNT(*)::int AS so_don_hoan_thanh,
                        COALESCE(SUM(tong_tien_hang), 0)::numeric(12,2) AS tong_tien_hang,
                        COALESCE(SUM(tien_giam_gia), 0)::numeric(12,2) AS tong_giam_gia,
                        COALESCE(SUM(phi_giao_hang), 0)::numeric(12,2) AS tong_phi_giao_hang,
                        COALESCE(SUM(tong_thanh_toan), 0)::numeric(12,2) AS tong_doanh_thu
                 FROM don_hang
                 WHERE trang_thai = 'HOAN_THANH'
                   AND ngay_dat >= $1 AND ngay_dat <= $2`,
                [tu, den]
            ),
            pool.query(
                `SELECT TO_CHAR(ngay_dat AT TIME ZONE 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD') AS ngay,
                        COUNT(*)::int AS so_don,
                        COALESCE(SUM(tong_thanh_toan), 0)::numeric(12,2) AS doanh_thu
                 FROM don_hang
                 WHERE trang_thai = 'HOAN_THANH'
                   AND ngay_dat >= $1 AND ngay_dat <= $2
                 GROUP BY 1
                 ORDER BY 1 ASC`,
                [tu, den]
            ),
            pool.query(
                `SELECT loai_don,
                        COUNT(*)::int AS so_don,
                        COALESCE(SUM(tong_thanh_toan), 0)::numeric(12,2) AS doanh_thu
                 FROM don_hang
                 WHERE trang_thai = 'HOAN_THANH'
                   AND ngay_dat >= $1 AND ngay_dat <= $2
                 GROUP BY loai_don
                 ORDER BY loai_don ASC`,
                [tu, den]
            )
        ]);

        res.status(200).json({
            tu,
            den,
            tong_quan: tongQuanRes.rows[0],
            theo_ngay: theoNgayRes.rows,
            theo_loai_don: theoLoaiRes.rows
        });
    } catch (err) {
        next(err);
    }
});

// ---------- BÁO CÁO HÀNG TỒN LÂU: GET /bao-cao-thong-ke/hang-ton-lau?soNgay=30&limit=20 ----------
router.get("/hang-ton-lau", xacThuc, QUYEN_BAO_CAO, async (req, res, next) => {
    try {
        const soNgay = docSoNguyenKhongAm(req.query.soNgay, 30, "soNgay", 3650);
        const limit = docSoNguyenKhongAm(req.query.limit, 20, "limit", 200);
        if (limit === 0) {
            throw httpError(400, "limit phải >= 1");
        }

        const [tongQuanRes, chiTietRes] = await Promise.all([
            pool.query(
                `SELECT COUNT(*)::int AS so_lo_ton_lau,
                        COALESCE(SUM(lh.so_luong_con), 0)::int AS tong_so_luong_ton,
                        COALESCE(SUM(lh.so_luong_con * lh.gia_nhap), 0)::numeric(14,2) AS tong_gia_tri_ton
                 FROM lo_hang lh
                 WHERE lh.trang_thai = 'CON_HANG'
                   AND lh.so_luong_con > 0
                   AND lh.ngay_nhap <= CURRENT_TIMESTAMP - ($1 * INTERVAL '1 day')`,
                [soNgay]
            ),
            pool.query(
                `SELECT lh.id AS lo_hang_id, lh.ma_lo, lh.san_pham_id,
                        sp.ma_san_pham, sp.ten_san_pham, sp.don_vi_tinh,
                        dm.ten_danh_muc, ncc.ten_ncc,
                        lh.so_luong_nhap, lh.so_luong_con, lh.gia_nhap,
                        (lh.so_luong_con * lh.gia_nhap)::numeric(14,2) AS gia_tri_ton,
                        lh.ngay_nhap, lh.han_su_dung,
                        FLOOR(EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - lh.ngay_nhap)) / 86400)::int AS so_ngay_ton
                 FROM lo_hang lh
                 JOIN san_pham sp ON sp.id = lh.san_pham_id
                 JOIN danh_muc dm ON dm.id = sp.danh_muc_id
                 JOIN nha_cung_cap ncc ON ncc.id = lh.nha_cung_cap_id
                 WHERE lh.trang_thai = 'CON_HANG'
                   AND lh.so_luong_con > 0
                   AND lh.ngay_nhap <= CURRENT_TIMESTAMP - ($1 * INTERVAL '1 day')
                 ORDER BY lh.ngay_nhap ASC, lh.han_su_dung ASC
                 LIMIT $2`,
                [soNgay, limit]
            )
        ]);

        res.status(200).json({
            so_ngay_toi_thieu: soNgay,
            tong_quan: tongQuanRes.rows[0],
            danh_sach: chiTietRes.rows
        });
    } catch (err) {
        next(err);
    }
});

// ---------- BÁO CÁO HÀNG HỦY: GET /bao-cao-thong-ke/hang-huy?tu=&den=&nguyenNhan= ----------
router.get("/hang-huy", xacThuc, QUYEN_BAO_CAO, async (req, res, next) => {
    try {
        const { tu, den } = docKhoangThoiGian(req.query, 60);
        const nguyenNhan = req.query.nguyenNhan ? String(req.query.nguyenNhan).trim() : null;

        if (nguyenNhan && !NGUYEN_NHAN_HUY_HOP_LE.has(nguyenNhan)) {
            throw httpError(400, "nguyenNhan phải là HET_HAN, HU_HONG hoặc KHAC");
        }

        const dieuKien = ["hh.ngay_huy >= $1", "hh.ngay_huy <= $2"];
        const thamSo = [tu, den];
        if (nguyenNhan) {
            thamSo.push(nguyenNhan);
            dieuKien.push(`hh.nguyen_nhan = $${thamSo.length}`);
        }
        const whereClause = `WHERE ${dieuKien.join(" AND ")}`;

        const [tongQuanRes, theoNguyenNhanRes, chiTietRes] = await Promise.all([
            pool.query(
                `SELECT COUNT(*)::int AS so_luot_huy,
                        COALESCE(SUM(hh.so_luong_huy), 0)::int AS tong_so_luong_huy,
                        COALESCE(SUM(hh.tong_gia_tri_huy), 0)::numeric(14,2) AS tong_gia_tri_huy
                 FROM huy_hang hh
                 ${whereClause}`,
                thamSo
            ),
            pool.query(
                `SELECT hh.nguyen_nhan,
                        COUNT(*)::int AS so_luot_huy,
                        COALESCE(SUM(hh.so_luong_huy), 0)::int AS tong_so_luong_huy,
                        COALESCE(SUM(hh.tong_gia_tri_huy), 0)::numeric(14,2) AS tong_gia_tri_huy
                 FROM huy_hang hh
                 ${whereClause}
                 GROUP BY hh.nguyen_nhan
                 ORDER BY tong_gia_tri_huy DESC`,
                thamSo
            ),
            pool.query(
                `SELECT hh.id, hh.lo_hang_id, lh.ma_lo, sp.ma_san_pham, sp.ten_san_pham,
                        hh.so_luong_huy, hh.don_gia_von, hh.tong_gia_tri_huy,
                        hh.nguyen_nhan, hh.ghi_chu, hh.ngay_huy,
                        nd.ho_ten AS nguoi_huy
                 FROM huy_hang hh
                 JOIN lo_hang lh ON lh.id = hh.lo_hang_id
                 JOIN san_pham sp ON sp.id = lh.san_pham_id
                 JOIN nguoi_dung nd ON nd.id = hh.nguoi_huy_id
                 ${whereClause}
                 ORDER BY hh.ngay_huy DESC, hh.id DESC`,
                thamSo
            )
        ]);

        res.status(200).json({
            tu,
            den,
            tong_quan: tongQuanRes.rows[0],
            theo_nguyen_nhan: theoNguyenNhanRes.rows,
            danh_sach: chiTietRes.rows
        });
    } catch (err) {
        next(err);
    }
});

// ---------- TỔNG QUAN THỐNG KÊ: GET /bao-cao-thong-ke/tong-quan?tu=&den= (hoặc tuNgay=&denNgay=) ----------
router.get("/tong-quan", xacThuc, QUYEN_BAO_CAO, async (req, res, next) => {
    try {
        const { tu, den } = docKhoangThoiGian(req.query);

        const [
            doanhThuRes,
            tonKhoRes,
            huyHangRes,
            topSanPhamRes,
            theoNgayRes,
            canHanRes,
            khuyenMaiRes,
            laiGopDanhMucRes,
            tonLauRes
        ] = await Promise.all([
            pool.query(
                `SELECT COUNT(*)::int AS so_don_hoan_thanh,
                        COALESCE(SUM(tong_thanh_toan), 0)::numeric(14,2) AS tong_doanh_thu
                 FROM don_hang
                 WHERE trang_thai = 'HOAN_THANH'
                   AND ngay_dat >= $1 AND ngay_dat <= $2`,
                [tu, den]
            ),
            pool.query(
                `SELECT COUNT(*)::int AS so_lo_con_hang,
                        COALESCE(SUM(so_luong_con), 0)::int AS tong_so_luong_ton,
                        COALESCE(SUM(so_luong_con * gia_nhap), 0)::numeric(14,2) AS tong_gia_tri_ton
                 FROM lo_hang
                 WHERE trang_thai = 'CON_HANG' AND so_luong_con > 0`
            ),
            pool.query(
                `SELECT COUNT(*)::int AS so_luot_huy,
                        COALESCE(SUM(so_luong_huy), 0)::int AS so_san_pham_huy,
                        COALESCE(SUM(tong_gia_tri_huy), 0)::numeric(14,2) AS tong_gia_tri_huy
                 FROM huy_hang
                 WHERE ngay_huy >= $1 AND ngay_huy <= $2`,
                [tu, den]
            ),
            pool.query(
                `SELECT sp.id AS san_pham_id, sp.ma_san_pham, sp.ten_san_pham,
                        SUM(ct.so_luong)::int AS tong_so_luong_ban,
                        SUM(ct.thanh_tien)::numeric(14,2) AS tong_doanh_thu
                 FROM chi_tiet_don ct
                 JOIN don_hang dh ON dh.id = ct.don_hang_id
                 JOIN san_pham sp ON sp.id = ct.san_pham_id
                 WHERE dh.trang_thai = 'HOAN_THANH'
                   AND dh.ngay_dat >= $1 AND dh.ngay_dat <= $2
                 GROUP BY sp.id, sp.ma_san_pham, sp.ten_san_pham
                 ORDER BY tong_so_luong_ban DESC, tong_doanh_thu DESC
                 LIMIT 5`,
                [tu, den]
            ),
            pool.query(
                `SELECT TO_CHAR(ngay_dat AT TIME ZONE 'Asia/Ho_Chi_Minh', 'YYYY-MM-DD') AS ngay,
                        COUNT(*)::int AS so_don,
                        COALESCE(SUM(tong_thanh_toan), 0)::numeric(14,2) AS doanh_thu
                 FROM don_hang
                 WHERE trang_thai = 'HOAN_THANH'
                   AND ngay_dat >= $1 AND ngay_dat <= $2
                 GROUP BY 1
                 ORDER BY 1 ASC`,
                [tu, den]
            ),
            pool.query(
                `SELECT COUNT(*)::int AS hang_can_han
                 FROM lo_hang
                 WHERE so_luong_con > 0
                   AND trang_thai IN ('CON_HANG', 'HET_HAN')
                   AND han_su_dung <= CURRENT_DATE + INTERVAL '7 days'`
            ),
            pool.query(
                `SELECT COUNT(*)::int AS khuyen_mai_dang_chay
                 FROM khuyen_mai
                 WHERE trang_thai = 'DANG_AP_DUNG'
                   AND ngay_bat_dau <= CURRENT_TIMESTAMP
                   AND ngay_ket_thuc >= CURRENT_TIMESTAMP
                   AND (so_luong_gioi_han IS NULL OR so_luong_da_dung < so_luong_gioi_han)`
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
                        COALESCE(SUM(ctd.thanh_tien), 0)::numeric(14,2) AS doanh_thu,
                        COALESCE(SUM(gv.gia_von), 0)::numeric(14,2) AS gia_von,
                        COALESCE(SUM(ctd.thanh_tien) - SUM(gv.gia_von), 0)::numeric(14,2) AS lai_gop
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
                `SELECT lh.id AS lo_hang_id,
                        lh.ma_lo,
                        sp.ten_san_pham,
                        ('Lô ' || lh.ma_lo || ' • Tồn ' || lh.so_luong_con || ' ' || sp.don_vi_tinh) AS mo_ta,
                        GREATEST(0, FLOOR(EXTRACT(EPOCH FROM (CURRENT_TIMESTAMP - lh.ngay_nhap)) / 86400))::int AS so_ngay_ton
                 FROM lo_hang lh
                 JOIN san_pham sp ON sp.id = lh.san_pham_id
                 WHERE lh.trang_thai = 'CON_HANG'
                   AND lh.so_luong_con > 0
                 ORDER BY lh.ngay_nhap ASC, lh.han_su_dung ASC
                 LIMIT 10`
            )
        ]);

        const huyRow = huyHangRes.rows[0];
        res.status(200).json({
            tu,
            den,
            doanh_thu: {
                ...doanhThuRes.rows[0],
                hang_can_han: canHanRes.rows[0].hang_can_han,
                khuyen_mai_dang_chay: khuyenMaiRes.rows[0].khuyen_mai_dang_chay,
                so_lo_huy: huyRow.so_luot_huy,
                so_san_pham_huy: huyRow.so_san_pham_huy,
                gia_tri_huy: huyRow.tong_gia_tri_huy,
                theo_ngay: theoNgayRes.rows,
                lai_gop_theo_danh_muc: laiGopDanhMucRes.rows,
                hang_ton_lau_nhat: tonLauRes.rows
            },
            ton_kho: tonKhoRes.rows[0],
            huy_hang: huyRow,
            top_san_pham_ban_chay: topSanPhamRes.rows
        });
    } catch (err) {
        next(err);
    }
});

module.exports = router;
