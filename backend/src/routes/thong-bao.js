const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const LOAI_THONG_BAO_HOP_LE = new Set(["KHUYEN_MAI", "DON_HANG", "CANH_BAO_KHO", "HE_THONG"]);

function docIdHopLe(rawId, nhan = "ID thông báo") {
    const id = Number(rawId);
    if (!Number.isInteger(id) || id <= 0) {
        throw httpError(400, `${nhan} không hợp lệ`);
    }
    return id;
}

function docChuoiTuyChon(val) {
    if (val === undefined) return undefined;
    if (val === null) return null;
    const trimmed = String(val).trim();
    return trimmed === "" ? null : trimmed;
}

// ---------- ĐẾM SỐ THÔNG BÁO CHƯA ĐỌC: GET /thong-bao/chua-doc ----------
router.get("/chua-doc", xacThuc, async (req, res, next) => {
    try {
        const ketQua = await pool.query(
            `SELECT COUNT(*)::int AS so_chua_doc
             FROM thong_bao
             WHERE nguoi_nhan_id = $1 AND da_doc = FALSE`,
            [req.nguoiDung.id]
        );
        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- ĐÁNH DẤU TẤT CẢ ĐÃ ĐỌC: PATCH /thong-bao/doc-tat-ca ----------
router.patch("/doc-tat-ca", xacThuc, async (req, res, next) => {
    try {
        const ketQua = await pool.query(
            `UPDATE thong_bao
             SET da_doc = TRUE,
                 ngay_doc = CURRENT_TIMESTAMP
             WHERE nguoi_nhan_id = $1 AND da_doc = FALSE`,
            [req.nguoiDung.id]
        );
        res.status(200).json({
            message: "Đã đánh dấu tất cả thông báo là đã đọc",
            so_da_cap_nhat: ketQua.rowCount
        });
    } catch (err) {
        next(err);
    }
});

// ---------- LẤY DANH SÁCH THÔNG BÁO CỦA TÔI: GET /thong-bao ----------
// Hỗ trợ lọc: ?daDoc=true|false, ?loai=KHUYEN_MAI|DON_HANG|CANH_BAO_KHO|HE_THONG, ?limit=, ?offset=
router.get("/", xacThuc, async (req, res, next) => {
    try {
        const loai = docChuoiTuyChon(req.query.loai);
        const daDocRaw = req.query.daDoc;

        if (loai && !LOAI_THONG_BAO_HOP_LE.has(loai)) {
            throw httpError(400, "loai phải là KHUYEN_MAI, DON_HANG, CANH_BAO_KHO hoặc HE_THONG");
        }

        const dieuKien = ["nguoi_nhan_id = $1"];
        const thamSo = [req.nguoiDung.id];

        if (daDocRaw !== undefined) {
            if (daDocRaw !== "true" && daDocRaw !== "false") {
                throw httpError(400, "daDoc phải là true hoặc false");
            }
            thamSo.push(daDocRaw === "true");
            dieuKien.push(`da_doc = $${thamSo.length}`);
        }

        if (loai) {
            thamSo.push(loai);
            dieuKien.push(`loai_thong_bao = $${thamSo.length}`);
        }

        let limitClause = "";
        if (req.query.limit !== undefined) {
            const limit = Number(req.query.limit);
            if (!Number.isInteger(limit) || limit <= 0 || limit > 200) {
                throw httpError(400, "limit phải là số nguyên từ 1 đến 200");
            }
            thamSo.push(limit);
            limitClause += ` LIMIT $${thamSo.length}`;
        }

        if (req.query.offset !== undefined) {
            const offset = Number(req.query.offset);
            if (!Number.isInteger(offset) || offset < 0) {
                throw httpError(400, "offset phải là số nguyên >= 0");
            }
            thamSo.push(offset);
            limitClause += ` OFFSET $${thamSo.length}`;
        }

        const ketQua = await pool.query(
            `SELECT id, nguoi_nhan_id, loai_thong_bao, tieu_de, noi_dung,
                    don_hang_id, khuyen_mai_id, lo_hang_id,
                    da_doc, ngay_tao, ngay_doc
             FROM thong_bao
             WHERE ${dieuKien.join(" AND ")}
             ORDER BY ngay_tao DESC, id DESC
             ${limitClause}`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- ĐÁNH DẤU 1 THÔNG BÁO ĐÃ ĐỌC: PATCH /thong-bao/:id/da-doc ----------
router.patch("/:id/da-doc", xacThuc, async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const tonTaiRes = await pool.query("SELECT id, nguoi_nhan_id FROM thong_bao WHERE id = $1", [id]);
        if (tonTaiRes.rows.length === 0) {
            throw httpError(404, "Không tìm thấy thông báo");
        }
        if (tonTaiRes.rows[0].nguoi_nhan_id !== req.nguoiDung.id) {
            throw httpError(403, "Bạn không có quyền cập nhật thông báo của người khác");
        }

        const ketQua = await pool.query(
            `UPDATE thong_bao
             SET da_doc = TRUE,
                 ngay_doc = COALESCE(ngay_doc, CURRENT_TIMESTAMP)
             WHERE id = $1
             RETURNING id, nguoi_nhan_id, loai_thong_bao, tieu_de, noi_dung,
                       don_hang_id, khuyen_mai_id, lo_hang_id,
                       da_doc, ngay_tao, ngay_doc`,
            [id]
        );

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- TẠO THÔNG BÁO: POST /thong-bao ----------
// Chủ cửa hàng / nhân viên gửi thông báo cho 1 người nhận hoặc toàn bộ khách hàng (guiTatCaKhachHang: true).
router.post("/", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const guiTatCaKhachHang = req.body.guiTatCaKhachHang === true;
        const nguoiNhanIdRaw = req.body.nguoiNhanId ?? req.body.nguoi_nhan_id;
        const loaiThongBao = docChuoiTuyChon(req.body.loaiThongBao ?? req.body.loai_thong_bao) ?? "HE_THONG";
        const tieuDe = docChuoiTuyChon(req.body.tieuDe ?? req.body.tieu_de);
        const noiDung = docChuoiTuyChon(req.body.noiDung ?? req.body.noi_dung);
        const donHangIdRaw = req.body.donHangId ?? req.body.don_hang_id;
        const khuyenMaiIdRaw = req.body.khuyenMaiId ?? req.body.khuyen_mai_id;
        const loHangIdRaw = req.body.loHangId ?? req.body.lo_hang_id;

        if (!tieuDe || !noiDung) {
            throw httpError(400, "Cần nhập đủ tieuDe và noiDung");
        }
        if (tieuDe.length > 200) {
            throw httpError(400, "Tiêu đề tối đa 200 ký tự");
        }
        if (!LOAI_THONG_BAO_HOP_LE.has(loaiThongBao)) {
            throw httpError(400, "loaiThongBao phải là KHUYEN_MAI, DON_HANG, CANH_BAO_KHO hoặc HE_THONG");
        }

        const donHangId = donHangIdRaw !== undefined && donHangIdRaw !== null ? docIdHopLe(donHangIdRaw, "donHangId") : null;
        const khuyenMaiId = khuyenMaiIdRaw !== undefined && khuyenMaiIdRaw !== null ? docIdHopLe(khuyenMaiIdRaw, "khuyenMaiId") : null;
        const loHangId = loHangIdRaw !== undefined && loHangIdRaw !== null ? docIdHopLe(loHangIdRaw, "loHangId") : null;

        if (guiTatCaKhachHang) {
            const ketQua = await pool.query(
                `INSERT INTO thong_bao (nguoi_nhan_id, loai_thong_bao, tieu_de, noi_dung, don_hang_id, khuyen_mai_id, lo_hang_id)
                 SELECT id, $1, $2, $3, $4, $5, $6
                 FROM nguoi_dung
                 WHERE vai_tro = 'KHACH_HANG' AND trang_thai = 'HOAT_DONG'`,
                [loaiThongBao, tieuDe, noiDung, donHangId, khuyenMaiId, loHangId]
            );
            return res.status(201).json({
                message: "Đã gửi thông báo tới toàn bộ khách hàng",
                so_nguoi_nhan: ketQua.rowCount
            });
        }

        if (nguoiNhanIdRaw === undefined || nguoiNhanIdRaw === null) {
            throw httpError(400, "Cần nhập nguoiNhanId hoặc bật guiTatCaKhachHang");
        }
        const nguoiNhanId = docIdHopLe(nguoiNhanIdRaw, "nguoiNhanId");

        const ketQua = await pool.query(
            `INSERT INTO thong_bao (nguoi_nhan_id, loai_thong_bao, tieu_de, noi_dung, don_hang_id, khuyen_mai_id, lo_hang_id)
             VALUES ($1, $2, $3, $4, $5, $6, $7)
             RETURNING id, nguoi_nhan_id, loai_thong_bao, tieu_de, noi_dung,
                       don_hang_id, khuyen_mai_id, lo_hang_id, da_doc, ngay_tao, ngay_doc`,
            [nguoiNhanId, loaiThongBao, tieuDe, noiDung, donHangId, khuyenMaiId, loHangId]
        );

        res.status(201).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23503") {
            return next(httpError(400, "Người nhận hoặc đối tượng liên kết không tồn tại"));
        }
        next(err);
    }
});

// ---------- XÓA THÔNG BÁO: DELETE /thong-bao/:id ----------
router.delete("/:id", xacThuc, async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const tonTaiRes = await pool.query("SELECT id, nguoi_nhan_id FROM thong_bao WHERE id = $1", [id]);
        if (tonTaiRes.rows.length === 0) {
            throw httpError(404, "Không tìm thấy thông báo");
        }
        if (
            req.nguoiDung.vaiTro !== "CHU_CUA_HANG" &&
            tonTaiRes.rows[0].nguoi_nhan_id !== req.nguoiDung.id
        ) {
            throw httpError(403, "Bạn không có quyền xóa thông báo của người khác");
        }

        await pool.query("DELETE FROM thong_bao WHERE id = $1", [id]);
        res.status(200).json({ message: "Đã xóa thông báo" });
    } catch (err) {
        next(err);
    }
});

module.exports = router;
