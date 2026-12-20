const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const TRANG_THAI_HOP_LE = new Set(["HOAT_DONG", "NGUNG_HOP_TAC"]);
const REGEX_SDT = /^[0-9]{10,11}$/;
const REGEX_EMAIL = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

function docIdHopLe(rawId) {
    const id = Number(rawId);
    if (!Number.isInteger(id) || id <= 0) {
        throw httpError(400, "ID nhà cung cấp không hợp lệ");
    }
    return id;
}

function docChuoiTuyChon(val) {
    if (val === undefined) return undefined;
    if (val === null) return null;
    const trimmed = String(val).trim();
    return trimmed === "" ? null : trimmed;
}

// ---------- LẤY DANH SÁCH NHÀ CUNG CẤP: GET /nha-cung-cap ----------
router.get("/", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const trangThai = docChuoiTuyChon(req.query.trangThai);
        const tuKhoa = docChuoiTuyChon(req.query.tuKhoa);

        if (trangThai && !TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai phải là HOAT_DONG hoặc NGUNG_HOP_TAC");
        }

        const dieuKien = [];
        const thamSo = [];

        if (trangThai) {
            thamSo.push(trangThai);
            dieuKien.push(`ncc.trang_thai = $${thamSo.length}`);
        }

        if (tuKhoa) {
            thamSo.push(`%${tuKhoa}%`);
            dieuKien.push(
                `(ncc.ten_ncc ILIKE $${thamSo.length} OR ncc.ma_ncc ILIKE $${thamSo.length} OR ncc.so_dien_thoai ILIKE $${thamSo.length} OR COALESCE(ncc.nguoi_lien_he, '') ILIKE $${thamSo.length})`
            );
        }

        const whereClause = dieuKien.length > 0 ? `WHERE ${dieuKien.join(" AND ")}` : "";

        const ketQua = await pool.query(
            `SELECT ncc.id, ncc.ma_ncc, ncc.ten_ncc, ncc.nguoi_lien_he, ncc.so_dien_thoai,
                    ncc.email, ncc.dia_chi, ncc.trang_thai, ncc.ngay_tao,
                    COUNT(lh.id)::int AS so_lo_hang
             FROM nha_cung_cap ncc
             LEFT JOIN lo_hang lh ON lh.nha_cung_cap_id = ncc.id
             ${whereClause}
             GROUP BY ncc.id
             ORDER BY ncc.id ASC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- XEM CHI TIẾT NHÀ CUNG CẤP: GET /nha-cung-cap/:id ----------
router.get("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `SELECT ncc.id, ncc.ma_ncc, ncc.ten_ncc, ncc.nguoi_lien_he, ncc.so_dien_thoai,
                    ncc.email, ncc.dia_chi, ncc.trang_thai, ncc.ngay_tao,
                    COUNT(lh.id)::int AS so_lo_hang
             FROM nha_cung_cap ncc
             LEFT JOIN lo_hang lh ON lh.nha_cung_cap_id = ncc.id
             WHERE ncc.id = $1
             GROUP BY ncc.id`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy nhà cung cấp");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- TẠO NHÀ CUNG CẤP MỚI: POST /nha-cung-cap ----------
router.post("/", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const maNcc = docChuoiTuyChon(req.body.maNcc ?? req.body.ma_ncc);
        const tenNcc = docChuoiTuyChon(req.body.tenNcc ?? req.body.ten_ncc);
        const nguoiLienHe = docChuoiTuyChon(req.body.nguoiLienHe ?? req.body.nguoi_lien_he) ?? null;
        const soDienThoai = docChuoiTuyChon(req.body.soDienThoai ?? req.body.so_dien_thoai);
        const email = docChuoiTuyChon(req.body.email) ?? null;
        const diaChi = docChuoiTuyChon(req.body.diaChi ?? req.body.dia_chi);
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai) ?? "HOAT_DONG";

        if (!tenNcc || !soDienThoai || !diaChi) {
            throw httpError(400, "Cần nhập đủ tenNcc, soDienThoai, diaChi");
        }
        if (maNcc && maNcc.length > 30) throw httpError(400, "Mã nhà cung cấp tối đa 30 ký tự");
        if (tenNcc.length > 150) throw httpError(400, "Tên nhà cung cấp tối đa 150 ký tự");
        if (nguoiLienHe && nguoiLienHe.length > 100) throw httpError(400, "Tên người liên hệ tối đa 100 ký tự");
        if (!REGEX_SDT.test(soDienThoai)) {
            throw httpError(400, "Số điện thoại phải gồm 10-11 chữ số");
        }
        if (email && (!REGEX_EMAIL.test(email) || email.length > 120)) {
            throw httpError(400, "Email không hợp lệ");
        }
        if (!TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai phải là HOAT_DONG hoặc NGUNG_HOP_TAC");
        }

        const ketQua = await pool.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('nha_cung_cap', 'id')) AS id
             )
             INSERT INTO nha_cung_cap (
                 id, ma_ncc, ten_ncc, nguoi_lien_he, so_dien_thoai, email, dia_chi, trang_thai
             )
             SELECT id,
                    COALESCE($1, 'NCC' || LPAD(id::text, 2, '0')),
                    $2, $3, $4, $5, $6, $7
             FROM moi
             RETURNING id, ma_ncc, ten_ncc, nguoi_lien_he, so_dien_thoai, email, dia_chi, trang_thai, ngay_tao`,
            [maNcc ?? null, tenNcc, nguoiLienHe, soDienThoai, email, diaChi, trangThai]
        );

        res.status(201).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23505") {
            const trungMa = String(err.constraint || "").includes("ma_ncc");
            return next(
                httpError(409, trungMa ? "Mã nhà cung cấp đã tồn tại" : "Số điện thoại nhà cung cấp đã tồn tại")
            );
        }
        next(err);
    }
});

// ---------- CẬP NHẬT NHÀ CUNG CẤP: PUT/PATCH /nha-cung-cap/:id ----------
async function capNhatNhaCungCap(req, res, next) {
    try {
        const id = docIdHopLe(req.params.id);

        const maNcc = docChuoiTuyChon(req.body.maNcc ?? req.body.ma_ncc);
        const tenNcc = docChuoiTuyChon(req.body.tenNcc ?? req.body.ten_ncc);
        const nguoiLienHe = docChuoiTuyChon(req.body.nguoiLienHe ?? req.body.nguoi_lien_he);
        const soDienThoai = docChuoiTuyChon(req.body.soDienThoai ?? req.body.so_dien_thoai);
        const email = docChuoiTuyChon(req.body.email);
        const diaChi = docChuoiTuyChon(req.body.diaChi ?? req.body.dia_chi);
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai);

        const capNhat = [];
        const thamSo = [];

        if (maNcc !== undefined) {
            if (!maNcc) throw httpError(400, "Mã nhà cung cấp không được rỗng");
            if (maNcc.length > 30) throw httpError(400, "Mã nhà cung cấp tối đa 30 ký tự");
            thamSo.push(maNcc);
            capNhat.push(`ma_ncc = $${thamSo.length}`);
        }

        if (tenNcc !== undefined) {
            if (!tenNcc) throw httpError(400, "Tên nhà cung cấp không được rỗng");
            if (tenNcc.length > 150) throw httpError(400, "Tên nhà cung cấp tối đa 150 ký tự");
            thamSo.push(tenNcc);
            capNhat.push(`ten_ncc = $${thamSo.length}`);
        }

        if (nguoiLienHe !== undefined) {
            if (nguoiLienHe && nguoiLienHe.length > 100) {
                throw httpError(400, "Tên người liên hệ tối đa 100 ký tự");
            }
            thamSo.push(nguoiLienHe);
            capNhat.push(`nguoi_lien_he = $${thamSo.length}`);
        }

        if (soDienThoai !== undefined) {
            if (!soDienThoai || !REGEX_SDT.test(soDienThoai)) {
                throw httpError(400, "Số điện thoại phải gồm 10-11 chữ số");
            }
            thamSo.push(soDienThoai);
            capNhat.push(`so_dien_thoai = $${thamSo.length}`);
        }

        if (email !== undefined) {
            if (email && (!REGEX_EMAIL.test(email) || email.length > 120)) {
                throw httpError(400, "Email không hợp lệ");
            }
            thamSo.push(email);
            capNhat.push(`email = $${thamSo.length}`);
        }

        if (diaChi !== undefined) {
            if (!diaChi) throw httpError(400, "Địa chỉ không được rỗng");
            thamSo.push(diaChi);
            capNhat.push(`dia_chi = $${thamSo.length}`);
        }

        if (trangThai !== undefined) {
            if (!TRANG_THAI_HOP_LE.has(trangThai)) {
                throw httpError(400, "trangThai phải là HOAT_DONG hoặc NGUNG_HOP_TAC");
            }
            thamSo.push(trangThai);
            capNhat.push(`trang_thai = $${thamSo.length}`);
        }

        if (capNhat.length === 0) {
            throw httpError(400, "Cần gửi ít nhất một trường để cập nhật");
        }

        thamSo.push(id);
        const ketQua = await pool.query(
            `UPDATE nha_cung_cap
             SET ${capNhat.join(", ")}
             WHERE id = $${thamSo.length}
             RETURNING id, ma_ncc, ten_ncc, nguoi_lien_he, so_dien_thoai, email, dia_chi, trang_thai, ngay_tao`,
            thamSo
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy nhà cung cấp");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23505") {
            const trungMa = String(err.constraint || "").includes("ma_ncc");
            return next(
                httpError(409, trungMa ? "Mã nhà cung cấp đã tồn tại" : "Số điện thoại nhà cung cấp đã tồn tại")
            );
        }
        next(err);
    }
}

router.put("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatNhaCungCap);
router.patch("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatNhaCungCap);

// ---------- XÓA NHÀ CUNG CẤP: DELETE /nha-cung-cap/:id ----------
router.delete("/:id", xacThuc, phanQuyen("CHU_CUA_HANG"), async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `DELETE FROM nha_cung_cap
             WHERE id = $1
             RETURNING id, ma_ncc, ten_ncc`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy nhà cung cấp");
        }

        res.status(200).json({
            message: "Đã xóa nhà cung cấp",
            nhaCungCap: ketQua.rows[0]
        });
    } catch (err) {
        if (err.code === "23503" || err.code === "23001") {
            return next(
                httpError(409, "Không thể xóa nhà cung cấp đã có lô hàng nhập; hãy chuyển sang NGUNG_HOP_TAC")
            );
        }
        next(err);
    }
});

module.exports = router;
