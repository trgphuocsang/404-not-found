const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const quyenKho = [xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG")];

function parsePositiveInt(val) {
    const n = Number(val);
    return Number.isInteger(n) && n > 0 ? n : null;
}

// ---------- LỊCH SỬ KIỂM KÊ: GET /kiem-ke ----------
// Hỗ trợ lọc theo ?loHangId=&sanPhamId=&trangThai=
router.get("/", ...quyenKho, async (req, res, next) => {
    try {
        const dieuKien = [];
        const thamSo = [];

        if (req.query.loHangId !== undefined) {
            const loId = parsePositiveInt(req.query.loHangId);
            if (!loId) throw httpError(400, "loHangId không hợp lệ");
            thamSo.push(loId);
            dieuKien.push(`kk.lo_hang_id = $${thamSo.length}`);
        }
        if (req.query.sanPhamId !== undefined) {
            const spId = parsePositiveInt(req.query.sanPhamId);
            if (!spId) throw httpError(400, "sanPhamId không hợp lệ");
            thamSo.push(spId);
            dieuKien.push(`lh.san_pham_id = $${thamSo.length}`);
        }
        if (req.query.trangThai) {
            if (!["CHO_DUYET", "DA_CAN_BANG"].includes(req.query.trangThai)) {
                throw httpError(400, "trangThai phải là CHO_DUYET hoặc DA_CAN_BANG");
            }
            thamSo.push(req.query.trangThai);
            dieuKien.push(`kk.trang_thai = $${thamSo.length}`);
        }

        const whereClause = dieuKien.length ? `WHERE ${dieuKien.join(" AND ")}` : "";

        const ketQua = await pool.query(
            `SELECT kk.*,
                    lh.ma_lo, lh.san_pham_id, sp.ma_san_pham, sp.ten_san_pham,
                    nd.ho_ten AS ten_nguoi_kiem_ke
             FROM kiem_ke kk
             JOIN lo_hang lh ON lh.id = kk.lo_hang_id
             JOIN san_pham sp ON sp.id = lh.san_pham_id
             JOIN nguoi_dung nd ON nd.id = kk.nguoi_kiem_ke_id
             ${whereClause}
             ORDER BY kk.ngay_kiem_ke DESC, kk.id DESC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- TẠO PHIẾU KIỂM KÊ: POST /kiem-ke ----------
// Nhập số lượng thực tế cho 1 lô hàng, API tự lấy số hệ thống và tính chênh lệch.
// Nếu capNhatTon = true thì đồng thời cân bằng lại so_luong_con của lô hàng.
router.post("/", ...quyenKho, async (req, res, next) => {
    const client = await pool.connect();
    try {
        const { loHangId, soLuongThucTe, lyDo = null, capNhatTon = false } = req.body;

        const loId = parsePositiveInt(loHangId);
        const slThucTe = Number(soLuongThucTe);

        if (!loId || soLuongThucTe === undefined || soLuongThucTe === null) {
            throw httpError(400, "Cần nhập loHangId và soLuongThucTe");
        }
        if (!Number.isInteger(slThucTe) || slThucTe < 0) {
            throw httpError(400, "soLuongThucTe phải là số nguyên >= 0");
        }

        await client.query("BEGIN");

        const loRes = await client.query(
            `SELECT id, ma_lo, so_luong_nhap, so_luong_con, trang_thai
             FROM lo_hang WHERE id = $1 FOR UPDATE`,
            [loId]
        );
        const lo = loRes.rows[0];
        if (!lo) {
            throw httpError(404, "Không tìm thấy lô hàng");
        }
        if (lo.trang_thai === "DA_HUY") {
            throw httpError(400, "Lô hàng đã tiêu hủy, không thể kiểm kê");
        }

        const soLuongHeThong = lo.so_luong_con;
        const chenhLech = slThucTe - soLuongHeThong;
        let trangThaiPhieu = chenhLech === 0 ? "DA_CAN_BANG" : "CHO_DUYET";

        if (capNhatTon === true) {
            if (slThucTe > lo.so_luong_nhap) {
                throw httpError(
                    400,
                    `soLuongThucTe (${slThucTe}) không được vượt quá so_luong_nhap (${lo.so_luong_nhap}) của lô`
                );
            }
            const trangThaiLoMoi = slThucTe === 0 ? "HET_HANG" : "CON_HANG";
            await client.query(
                `UPDATE lo_hang SET so_luong_con = $1, trang_thai = $2 WHERE id = $3`,
                [slThucTe, trangThaiLoMoi, loId]
            );
            trangThaiPhieu = "DA_CAN_BANG";
        }

        const kkRes = await client.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('kiem_ke', 'id')) AS id
             )
             INSERT INTO kiem_ke (
                 id, ma_kiem_ke, lo_hang_id, nguoi_kiem_ke_id,
                 so_luong_he_thong, so_luong_thuc_te, chenh_lech, ly_do, trang_thai
             )
             SELECT id, 'KK' || LPAD(id::text, 3, '0'), $1, $2, $3, $4, $5, $6, $7
             FROM moi
             RETURNING *`,
            [loId, req.nguoiDung.id, soLuongHeThong, slThucTe, chenhLech, lyDo, trangThaiPhieu]
        );

        await client.query("COMMIT");
        res.status(201).json(kkRes.rows[0]);
    } catch (err) {
        await client.query("ROLLBACK");
        next(err);
    } finally {
        client.release();
    }
});

module.exports = router;
