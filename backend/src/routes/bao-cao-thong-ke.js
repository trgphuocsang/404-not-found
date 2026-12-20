const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const NGUYEN_NHAN_HUY_HOP_LE = new Set(["HET_HAN", "HU_HONG", "KHAC"]);
const QUYEN_BAO_CAO = phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG");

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
        const { tu, den } = docKhoangThoiGian(req.query.tu, req.query.den);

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
        const { tu, den } = docKhoangThoiGian(req.query.tu, req.query.den, 60);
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

// ---------- TỔNG QUAN THỐNG KÊ: GET /bao-cao-thong-ke/tong-quan?tu=&den= ----------
router.get("/tong-quan", xacThuc, QUYEN_BAO_CAO, async (req, res, next) => {
    try {
        const { tu, den } = docKhoangThoiGian(req.query.tu, req.query.den);

        const [doanhThuRes, tonKhoRes, huyHangRes, topSanPhamRes] = await Promise.all([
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
            )
        ]);

        res.status(200).json({
            tu,
            den,
            doanh_thu: doanhThuRes.rows[0],
            ton_kho: tonKhoRes.rows[0],
            huy_hang: huyHangRes.rows[0],
            top_san_pham_ban_chay: topSanPhamRes.rows
        });
    } catch (err) {
        next(err);
    }
});

module.exports = router;
