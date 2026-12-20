const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const TRANG_THAI_HOP_LE = new Set(["HOAT_DONG", "NGUNG_HOAT_DONG"]);

function docIdHopLe(rawId) {
    const id = Number(rawId);
    if (!Number.isInteger(id) || id <= 0) {
        throw httpError(400, "ID danh mục không hợp lệ");
    }
    return id;
}

function docChuoiTuyChon(val) {
    if (val === undefined) return undefined;
    if (val === null) return null;
    const trimmed = String(val).trim();
    return trimmed === "" ? null : trimmed;
}

// ---------- LẤY DANH SÁCH DANH MỤC: GET /danh-muc ----------
// Hỗ trợ lọc theo trangThai (HOAT_DONG | NGUNG_HOAT_DONG) và tuKhoa (tìm theo mã/tên).
router.get("/", async (req, res, next) => {
    try {
        const trangThai = docChuoiTuyChon(req.query.trangThai);
        const tuKhoa = docChuoiTuyChon(req.query.tuKhoa);

        if (trangThai && !TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai phải là HOAT_DONG hoặc NGUNG_HOAT_DONG");
        }

        const dieuKien = [];
        const thamSo = [];

        if (trangThai) {
            thamSo.push(trangThai);
            dieuKien.push(`dm.trang_thai = $${thamSo.length}`);
        }

        if (tuKhoa) {
            thamSo.push(`%${tuKhoa}%`);
            dieuKien.push(`(dm.ten_danh_muc ILIKE $${thamSo.length} OR dm.ma_danh_muc ILIKE $${thamSo.length})`);
        }

        const whereClause = dieuKien.length > 0 ? `WHERE ${dieuKien.join(" AND ")}` : "";

        const ketQua = await pool.query(
            `SELECT dm.id, dm.ma_danh_muc, dm.ten_danh_muc, dm.mo_ta, dm.hinh_anh,
                    dm.trang_thai, dm.ngay_tao,
                    COUNT(sp.id)::int AS so_san_pham
             FROM danh_muc dm
             LEFT JOIN san_pham sp ON sp.danh_muc_id = dm.id
             ${whereClause}
             GROUP BY dm.id
             ORDER BY dm.id ASC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- XEM CHI TIẾT DANH MỤC: GET /danh-muc/:id ----------
router.get("/:id", async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `SELECT dm.id, dm.ma_danh_muc, dm.ten_danh_muc, dm.mo_ta, dm.hinh_anh,
                    dm.trang_thai, dm.ngay_tao,
                    COUNT(sp.id)::int AS so_san_pham
             FROM danh_muc dm
             LEFT JOIN san_pham sp ON sp.danh_muc_id = dm.id
             WHERE dm.id = $1
             GROUP BY dm.id`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy danh mục");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- TẠO DANH MỤC MỚI: POST /danh-muc ----------
router.post("/", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const maDanhMuc = docChuoiTuyChon(req.body.maDanhMuc ?? req.body.ma_danh_muc);
        const tenDanhMuc = docChuoiTuyChon(req.body.tenDanhMuc ?? req.body.ten_danh_muc);
        const moTa = docChuoiTuyChon(req.body.moTa ?? req.body.mo_ta) ?? null;
        const hinhAnh = docChuoiTuyChon(req.body.hinhAnh ?? req.body.hinh_anh) ?? null;
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai) ?? "HOAT_DONG";

        if (!tenDanhMuc) {
            throw httpError(400, "Cần nhập tên danh mục (tenDanhMuc)");
        }
        if (tenDanhMuc.length > 100) {
            throw httpError(400, "Tên danh mục tối đa 100 ký tự");
        }
        if (maDanhMuc && maDanhMuc.length > 30) {
            throw httpError(400, "Mã danh mục tối đa 30 ký tự");
        }
        if (!TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai phải là HOAT_DONG hoặc NGUNG_HOAT_DONG");
        }

        const ketQua = await pool.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('danh_muc', 'id')) AS id
             )
             INSERT INTO danh_muc (id, ma_danh_muc, ten_danh_muc, mo_ta, hinh_anh, trang_thai)
             SELECT id,
                    COALESCE($1, 'DM' || LPAD(id::text, 2, '0')),
                    $2, $3, $4, $5
             FROM moi
             RETURNING id, ma_danh_muc, ten_danh_muc, mo_ta, hinh_anh, trang_thai, ngay_tao`,
            [maDanhMuc ?? null, tenDanhMuc, moTa, hinhAnh, trangThai]
        );

        res.status(201).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23505") {
            const trungMa = String(err.constraint || "").includes("ma_danh_muc");
            return next(httpError(409, trungMa ? "Mã danh mục đã tồn tại" : "Tên danh mục đã tồn tại"));
        }
        next(err);
    }
});

// ---------- CẬP NHẬT DANH MỤC: PUT/PATCH /danh-muc/:id ----------
async function capNhatDanhMuc(req, res, next) {
    try {
        const id = docIdHopLe(req.params.id);

        const maDanhMuc = docChuoiTuyChon(req.body.maDanhMuc ?? req.body.ma_danh_muc);
        const tenDanhMuc = docChuoiTuyChon(req.body.tenDanhMuc ?? req.body.ten_danh_muc);
        const moTa = docChuoiTuyChon(req.body.moTa ?? req.body.mo_ta);
        const hinhAnh = docChuoiTuyChon(req.body.hinhAnh ?? req.body.hinh_anh);
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai);

        const capNhat = [];
        const thamSo = [];

        if (maDanhMuc !== undefined) {
            if (!maDanhMuc) throw httpError(400, "Mã danh mục không được rỗng");
            if (maDanhMuc.length > 30) throw httpError(400, "Mã danh mục tối đa 30 ký tự");
            thamSo.push(maDanhMuc);
            capNhat.push(`ma_danh_muc = $${thamSo.length}`);
        }

        if (tenDanhMuc !== undefined) {
            if (!tenDanhMuc) throw httpError(400, "Tên danh mục không được rỗng");
            if (tenDanhMuc.length > 100) throw httpError(400, "Tên danh mục tối đa 100 ký tự");
            thamSo.push(tenDanhMuc);
            capNhat.push(`ten_danh_muc = $${thamSo.length}`);
        }

        if (moTa !== undefined) {
            thamSo.push(moTa);
            capNhat.push(`mo_ta = $${thamSo.length}`);
        }

        if (hinhAnh !== undefined) {
            thamSo.push(hinhAnh);
            capNhat.push(`hinh_anh = $${thamSo.length}`);
        }

        if (trangThai !== undefined) {
            if (!TRANG_THAI_HOP_LE.has(trangThai)) {
                throw httpError(400, "trangThai phải là HOAT_DONG hoặc NGUNG_HOAT_DONG");
            }
            thamSo.push(trangThai);
            capNhat.push(`trang_thai = $${thamSo.length}`);
        }

        if (capNhat.length === 0) {
            throw httpError(400, "Cần gửi ít nhất một trường để cập nhật");
        }

        thamSo.push(id);
        const ketQua = await pool.query(
            `UPDATE danh_muc
             SET ${capNhat.join(", ")}
             WHERE id = $${thamSo.length}
             RETURNING id, ma_danh_muc, ten_danh_muc, mo_ta, hinh_anh, trang_thai, ngay_tao`,
            thamSo
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy danh mục");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23505") {
            const trungMa = String(err.constraint || "").includes("ma_danh_muc");
            return next(httpError(409, trungMa ? "Mã danh mục đã tồn tại" : "Tên danh mục đã tồn tại"));
        }
        next(err);
    }
}

router.put("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatDanhMuc);
router.patch("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatDanhMuc);

// ---------- XÓA DANH MỤC: DELETE /danh-muc/:id ----------
router.delete("/:id", xacThuc, phanQuyen("CHU_CUA_HANG"), async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `DELETE FROM danh_muc
             WHERE id = $1
             RETURNING id, ma_danh_muc, ten_danh_muc`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy danh mục");
        }

        res.status(200).json({
            message: "Đã xóa danh mục",
            danhMuc: ketQua.rows[0]
        });
    } catch (err) {
        if (err.code === "23503" || err.code === "23001") {
            return next(
                httpError(409, "Không thể xóa danh mục đang có sản phẩm; hãy chuyển sang NGUNG_HOAT_DONG")
            );
        }
        next(err);
    }
});

module.exports = router;
