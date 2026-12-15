const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

// Chỉ Chủ cửa hàng và Nhân viên bán hàng được thao tác với lô hàng
const quyenKho = [xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG")];
const NGUYEN_NHAN_HUY = ["HET_HAN", "HU_HONG", "KHAC"];

function parsePositiveInt(val) {
    const n = Number(val);
    return Number.isInteger(n) && n > 0 ? n : null;
}

// ---------- DANH SÁCH LÔ HÀNG: GET /lo-hang ----------
// Hỗ trợ lọc theo ?sanPhamId=&trangThai=&nhaCungCapId=
router.get("/", ...quyenKho, async (req, res, next) => {
    try {
        const dieuKien = [];
        const thamSo = [];

        if (req.query.sanPhamId !== undefined) {
            const spId = parsePositiveInt(req.query.sanPhamId);
            if (!spId) throw httpError(400, "sanPhamId không hợp lệ");
            thamSo.push(spId);
            dieuKien.push(`lh.san_pham_id = $${thamSo.length}`);
        }
        if (req.query.nhaCungCapId !== undefined) {
            const nccId = parsePositiveInt(req.query.nhaCungCapId);
            if (!nccId) throw httpError(400, "nhaCungCapId không hợp lệ");
            thamSo.push(nccId);
            dieuKien.push(`lh.nha_cung_cap_id = $${thamSo.length}`);
        }
        if (req.query.trangThai) {
            thamSo.push(req.query.trangThai);
            dieuKien.push(`lh.trang_thai = $${thamSo.length}`);
        }

        const whereClause = dieuKien.length ? `WHERE ${dieuKien.join(" AND ")}` : "";

        const ketQua = await pool.query(
            `SELECT lh.id, lh.ma_lo, lh.san_pham_id, sp.ma_san_pham, sp.ten_san_pham,
                    sp.don_vi_tinh, lh.nha_cung_cap_id, ncc.ten_ncc,
                    lh.nguoi_nhap_id, nd.ho_ten AS ten_nguoi_nhap,
                    lh.so_luong_nhap, lh.so_luong_con, lh.gia_nhap,
                    lh.ngay_san_xuat, lh.ngay_nhap, lh.han_su_dung,
                    lh.trang_thai, lh.ghi_chu
             FROM lo_hang lh
             JOIN san_pham sp ON sp.id = lh.san_pham_id
             JOIN nha_cung_cap ncc ON ncc.id = lh.nha_cung_cap_id
             LEFT JOIN nguoi_dung nd ON nd.id = lh.nguoi_nhap_id
             ${whereClause}
             ORDER BY lh.han_su_dung ASC, lh.id ASC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- CHI TIẾT LÔ HÀNG: GET /lo-hang/:id ----------
router.get("/:id", ...quyenKho, async (req, res, next) => {
    try {
        const loId = parsePositiveInt(req.params.id);
        if (!loId) throw httpError(400, "ID lô hàng không hợp lệ");

        const ketQua = await pool.query(
            `SELECT lh.id, lh.ma_lo, lh.san_pham_id, sp.ma_san_pham, sp.ten_san_pham,
                    sp.ma_vach, sp.don_vi_tinh, lh.nha_cung_cap_id, ncc.ten_ncc,
                    lh.nguoi_nhap_id, nd.ho_ten AS ten_nguoi_nhap,
                    lh.so_luong_nhap, lh.so_luong_con, lh.gia_nhap,
                    lh.ngay_san_xuat, lh.ngay_nhap, lh.han_su_dung,
                    lh.trang_thai, lh.ghi_chu
             FROM lo_hang lh
             JOIN san_pham sp ON sp.id = lh.san_pham_id
             JOIN nha_cung_cap ncc ON ncc.id = lh.nha_cung_cap_id
             LEFT JOIN nguoi_dung nd ON nd.id = lh.nguoi_nhap_id
             WHERE lh.id = $1`,
            [loId]
        );

        if (!ketQua.rows[0]) {
            throw httpError(404, "Không tìm thấy lô hàng");
        }
        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- NHẬP LÔ HÀNG MỚI: POST /lo-hang ----------
router.post("/", ...quyenKho, async (req, res, next) => {
    try {
        const {
            sanPhamId,
            nhaCungCapId,
            soLuongNhap,
            giaNhap,
            ngaySanXuat = null,
            hanSuDung,
            ghiChu = null
        } = req.body;

        const spId = parsePositiveInt(sanPhamId);
        const nccId = parsePositiveInt(nhaCungCapId);
        const slNhap = parsePositiveInt(soLuongNhap);
        const gia = Number(giaNhap);

        if (!spId || !nccId || !slNhap || giaNhap === undefined || giaNhap === null || !hanSuDung) {
            throw httpError(
                400,
                "Cần nhập đủ sanPhamId, nhaCungCapId, soLuongNhap (> 0), giaNhap (>= 0) và hanSuDung"
            );
        }
        if (Number.isNaN(gia) || gia < 0) {
            throw httpError(400, "giaNhap phải là số lớn hơn hoặc bằng 0");
        }

        const hsdDate = new Date(hanSuDung);
        if (Number.isNaN(hsdDate.getTime())) {
            throw httpError(400, "hanSuDung không hợp lệ (dùng định dạng YYYY-MM-DD)");
        }
        if (ngaySanXuat) {
            const nsxDate = new Date(ngaySanXuat);
            if (Number.isNaN(nsxDate.getTime())) {
                throw httpError(400, "ngaySanXuat không hợp lệ (dùng định dạng YYYY-MM-DD)");
            }
            if (nsxDate > hsdDate) {
                throw httpError(400, "Ngày sản xuất không được lớn hơn hạn sử dụng");
            }
        }

        // Khi mới nhập lô, so_luong_con luôn bằng so_luong_nhap và trạng thái là CON_HANG
        const ketQua = await pool.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('lo_hang', 'id')) AS id
             )
             INSERT INTO lo_hang (
                 id, ma_lo, san_pham_id, nha_cung_cap_id, nguoi_nhap_id,
                 so_luong_nhap, so_luong_con, gia_nhap, ngay_san_xuat, han_su_dung, ghi_chu
             )
             SELECT id, 'LO' || LPAD(id::text, 4, '0'), $1, $2, $3, $4, $4, $5, $6, $7, $8
             FROM moi
             RETURNING *`,
            [spId, nccId, req.nguoiDung.id, slNhap, gia, ngaySanXuat, hanSuDung, ghiChu]
        );

        res.status(201).json(ketQua.rows[0]);
    } catch (err) {
        // 23503 = vi phạm khóa ngoại (sanPhamId hoặc nhaCungCapId không tồn tại)
        if (err.code === "23503") {
            const laNcc = String(err.constraint || "").includes("nha_cung_cap");
            return next(
                httpError(404, laNcc ? "Không tìm thấy nhà cung cấp" : "Không tìm thấy sản phẩm")
            );
        }
        next(err);
    }
});

// ---------- HỦY LÔ HẾT HẠN / HƯ HỎNG: POST /lo-hang/:id/huy ----------
// Dùng TRANSACTION để khóa lô, đưa so_luong_con về 0, đổi trang_thai = DA_HUY và ghi phiếu huy_hang
router.post("/:id/huy", ...quyenKho, async (req, res, next) => {
    const client = await pool.connect();
    try {
        const loId = parsePositiveInt(req.params.id);
        if (!loId) throw httpError(400, "ID lô hàng không hợp lệ");

        const nguyenNhan = req.body.nguyenNhan || "HET_HAN";
        const ghiChu = req.body.ghiChu || null;

        if (!NGUYEN_NHAN_HUY.includes(nguyenNhan)) {
            throw httpError(400, `nguyenNhan phải thuộc: ${NGUYEN_NHAN_HUY.join(", ")}`);
        }

        await client.query("BEGIN");

        // Khóa dòng lô hàng để tránh hai người hủy hoặc vừa bán vừa hủy cùng lúc
        const loResult = await client.query(
            `SELECT id, ma_lo, so_luong_con, gia_nhap, trang_thai
             FROM lo_hang WHERE id = $1 FOR UPDATE`,
            [loId]
        );
        const lo = loResult.rows[0];
        if (!lo) {
            throw httpError(404, "Không tìm thấy lô hàng");
        }
        if (lo.trang_thai === "DA_HUY" || lo.so_luong_con <= 0) {
            throw httpError(400, "Lô hàng đã hủy hoặc không còn tồn kho để hủy");
        }

        const soLuongHuy = lo.so_luong_con;
        const donGiaVon = Number(lo.gia_nhap);
        const tongGiaTriHuy = Number((soLuongHuy * donGiaVon).toFixed(2));

        // Cập nhật lô: bắt buộc so_luong_con = 0 cùng lúc với DA_HUY để thỏa chk_lo_hang_logic_ton_kho
        const loCapNhat = await client.query(
            `UPDATE lo_hang
             SET so_luong_con = 0, trang_thai = 'DA_HUY'
             WHERE id = $1
             RETURNING *`,
            [loId]
        );

        const phieuHuy = await client.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('huy_hang', 'id')) AS id
             )
             INSERT INTO huy_hang (
                 id, ma_phieu_huy, lo_hang_id, nguoi_huy_id,
                 so_luong_huy, don_gia_von, tong_gia_tri_huy, nguyen_nhan, ghi_chu
             )
             SELECT id, 'PH' || LPAD(id::text, 3, '0'), $1, $2, $3, $4, $5, $6, $7
             FROM moi
             RETURNING *`,
            [loId, req.nguoiDung.id, soLuongHuy, donGiaVon, tongGiaTriHuy, nguyenNhan, ghiChu]
        );

        await client.query("COMMIT");
        res.status(201).json({
            loHang: loCapNhat.rows[0],
            phieuHuy: phieuHuy.rows[0]
        });
    } catch (err) {
        await client.query("ROLLBACK");
        next(err);
    } finally {
        client.release();
    }
});

module.exports = router;
