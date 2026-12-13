const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const TRANG_THAI_HOP_LE = new Set(["DANG_BAN", "NGUNG_BAN"]);

const SELECT_SAN_PHAM = `
    SELECT sp.id, sp.ma_san_pham, sp.ma_vach, sp.danh_muc_id,
           dm.ma_danh_muc, dm.ten_danh_muc,
           sp.ten_san_pham, sp.don_vi_tinh, sp.gia_ban, sp.ton_toi_thieu,
           sp.hinh_anh, sp.mo_ta, sp.trang_thai, sp.ngay_tao, sp.ngay_cap_nhat,
           COALESCE(SUM(lh.so_luong_con) FILTER (
               WHERE lh.trang_thai = 'CON_HANG' AND lh.han_su_dung >= CURRENT_DATE
           ), 0)::int AS ton_kho,
           CASE
               WHEN COALESCE(SUM(lh.so_luong_con) FILTER (
                   WHERE lh.trang_thai = 'CON_HANG' AND lh.han_su_dung >= CURRENT_DATE
               ), 0) = 0 THEN 'HET_HANG'
               WHEN COALESCE(SUM(lh.so_luong_con) FILTER (
                   WHERE lh.trang_thai = 'CON_HANG' AND lh.han_su_dung >= CURRENT_DATE
               ), 0) <= sp.ton_toi_thieu THEN 'SAP_HET'
               ELSE 'CON_HANG'
           END AS tinh_trang_ton
    FROM san_pham sp
    JOIN danh_muc dm ON dm.id = sp.danh_muc_id
    LEFT JOIN lo_hang lh ON lh.san_pham_id = sp.id
`;

function docIdHopLe(rawId, nhan = "ID sản phẩm") {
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

// ---------- LẤY DANH SÁCH SẢN PHẨM: GET /san-pham ----------
// Hỗ trợ: ?danhMuc= (id hoặc mã DM01), ?tuKhoa= (tên, mã SP, mã vạch), ?trangThai=, ?limit=, ?offset=
router.get("/", async (req, res, next) => {
    try {
        const danhMuc = docChuoiTuyChon(req.query.danhMuc);
        const tuKhoa = docChuoiTuyChon(req.query.tuKhoa);
        const trangThai = docChuoiTuyChon(req.query.trangThai);

        if (trangThai && !TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai phải là DANG_BAN hoặc NGUNG_BAN");
        }

        const dieuKien = [];
        const thamSo = [];

        if (danhMuc) {
            if (/^[0-9]+$/.test(danhMuc)) {
                thamSo.push(Number(danhMuc));
                dieuKien.push(`sp.danh_muc_id = $${thamSo.length}`);
            } else {
                thamSo.push(danhMuc);
                dieuKien.push(`dm.ma_danh_muc = $${thamSo.length}`);
            }
        }

        if (tuKhoa) {
            thamSo.push(`%${tuKhoa}%`);
            dieuKien.push(
                `(sp.ten_san_pham ILIKE $${thamSo.length} OR sp.ma_san_pham ILIKE $${thamSo.length} OR sp.ma_vach ILIKE $${thamSo.length})`
            );
        }

        if (trangThai) {
            thamSo.push(trangThai);
            dieuKien.push(`sp.trang_thai = $${thamSo.length}`);
        }

        const whereClause = dieuKien.length > 0 ? `WHERE ${dieuKien.join(" AND ")}` : "";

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
            `${SELECT_SAN_PHAM}
             ${whereClause}
             GROUP BY sp.id, dm.ma_danh_muc, dm.ten_danh_muc
             ORDER BY sp.id ASC
             ${limitClause}`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- TÌM SẢN PHẨM THEO MÃ VẠCH: GET /san-pham/ma-vach/:ma ----------
router.get("/ma-vach/:ma", async (req, res, next) => {
    try {
        const maVach = docChuoiTuyChon(req.params.ma);
        if (!maVach) {
            throw httpError(400, "Mã vạch không hợp lệ");
        }

        const ketQua = await pool.query(
            `${SELECT_SAN_PHAM}
             WHERE sp.ma_vach = $1
             GROUP BY sp.id, dm.ma_danh_muc, dm.ten_danh_muc`,
            [maVach]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy sản phẩm với mã vạch này");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- XEM CHI TIẾT SẢN PHẨM: GET /san-pham/:id ----------
router.get("/:id", async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `${SELECT_SAN_PHAM}
             WHERE sp.id = $1
             GROUP BY sp.id, dm.ma_danh_muc, dm.ten_danh_muc`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy sản phẩm");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- TẠO SẢN PHẨM MỚI: POST /san-pham ----------
router.post("/", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const maSanPham = docChuoiTuyChon(req.body.maSanPham ?? req.body.ma_san_pham);
        const maVach = docChuoiTuyChon(req.body.maVach ?? req.body.ma_vach);
        const danhMucIdRaw = req.body.danhMucId ?? req.body.danh_muc_id;
        const tenSanPham = docChuoiTuyChon(req.body.tenSanPham ?? req.body.ten_san_pham);
        const donViTinh = docChuoiTuyChon(req.body.donViTinh ?? req.body.don_vi_tinh);
        const giaBanRaw = req.body.giaBan ?? req.body.gia_ban;
        const tonToiThieuRaw = req.body.tonToiThieu ?? req.body.ton_toi_thieu;
        const hinhAnh = docChuoiTuyChon(req.body.hinhAnh ?? req.body.hinh_anh) ?? null;
        const moTa = docChuoiTuyChon(req.body.moTa ?? req.body.mo_ta) ?? null;
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai) ?? "DANG_BAN";

        if (!maVach || danhMucIdRaw === undefined || !tenSanPham || !donViTinh || giaBanRaw === undefined) {
            throw httpError(400, "Cần nhập đủ maVach, danhMucId, tenSanPham, donViTinh, giaBan");
        }

        const danhMucId = docIdHopLe(danhMucIdRaw, "danhMucId");

        const giaBan = Number(giaBanRaw);
        if (!Number.isFinite(giaBan) || giaBan < 0) {
            throw httpError(400, "giaBan phải là số >= 0");
        }

        const tonToiThieu = tonToiThieuRaw === undefined ? 10 : Number(tonToiThieuRaw);
        if (!Number.isInteger(tonToiThieu) || tonToiThieu < 0) {
            throw httpError(400, "tonToiThieu phải là số nguyên >= 0");
        }

        if (maSanPham && maSanPham.length > 30) throw httpError(400, "Mã sản phẩm tối đa 30 ký tự");
        if (maVach.length > 50) throw httpError(400, "Mã vạch tối đa 50 ký tự");
        if (tenSanPham.length > 180) throw httpError(400, "Tên sản phẩm tối đa 180 ký tự");
        if (donViTinh.length > 30) throw httpError(400, "Đơn vị tính tối đa 30 ký tự");
        if (!TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai phải là DANG_BAN hoặc NGUNG_BAN");
        }

        const ketQua = await pool.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('san_pham', 'id')) AS id
             )
             INSERT INTO san_pham (
                 id, ma_san_pham, ma_vach, danh_muc_id, ten_san_pham,
                 don_vi_tinh, gia_ban, ton_toi_thieu, hinh_anh, mo_ta, trang_thai
             )
             SELECT id,
                    COALESCE($1, 'SP' || LPAD(id::text, 3, '0')),
                    $2, $3, $4, $5, $6, $7, $8, $9, $10
             FROM moi
             RETURNING id, ma_san_pham, ma_vach, danh_muc_id, ten_san_pham,
                       don_vi_tinh, gia_ban, ton_toi_thieu, hinh_anh, mo_ta,
                       trang_thai, ngay_tao, ngay_cap_nhat`,
            [maSanPham ?? null, maVach, danhMucId, tenSanPham, donViTinh, giaBan, tonToiThieu, hinhAnh, moTa, trangThai]
        );

        res.status(201).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23505") {
            const trungMaVach = String(err.constraint || "").includes("ma_vach");
            return next(httpError(409, trungMaVach ? "Mã vạch đã tồn tại" : "Mã sản phẩm đã tồn tại"));
        }
        if (err.code === "23503") {
            return next(httpError(400, "Danh mục không tồn tại"));
        }
        next(err);
    }
});

// ---------- CẬP NHẬT SẢN PHẨM: PUT/PATCH /san-pham/:id ----------
async function capNhatSanPham(req, res, next) {
    try {
        const id = docIdHopLe(req.params.id);

        const maSanPham = docChuoiTuyChon(req.body.maSanPham ?? req.body.ma_san_pham);
        const maVach = docChuoiTuyChon(req.body.maVach ?? req.body.ma_vach);
        const danhMucIdRaw = req.body.danhMucId ?? req.body.danh_muc_id;
        const tenSanPham = docChuoiTuyChon(req.body.tenSanPham ?? req.body.ten_san_pham);
        const donViTinh = docChuoiTuyChon(req.body.donViTinh ?? req.body.don_vi_tinh);
        const giaBanRaw = req.body.giaBan ?? req.body.gia_ban;
        const tonToiThieuRaw = req.body.tonToiThieu ?? req.body.ton_toi_thieu;
        const hinhAnh = docChuoiTuyChon(req.body.hinhAnh ?? req.body.hinh_anh);
        const moTa = docChuoiTuyChon(req.body.moTa ?? req.body.mo_ta);
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai);

        const capNhat = [];
        const thamSo = [];

        if (maSanPham !== undefined) {
            if (!maSanPham) throw httpError(400, "Mã sản phẩm không được rỗng");
            if (maSanPham.length > 30) throw httpError(400, "Mã sản phẩm tối đa 30 ký tự");
            thamSo.push(maSanPham);
            capNhat.push(`ma_san_pham = $${thamSo.length}`);
        }

        if (maVach !== undefined) {
            if (!maVach) throw httpError(400, "Mã vạch không được rỗng");
            if (maVach.length > 50) throw httpError(400, "Mã vạch tối đa 50 ký tự");
            thamSo.push(maVach);
            capNhat.push(`ma_vach = $${thamSo.length}`);
        }

        if (danhMucIdRaw !== undefined) {
            const danhMucId = docIdHopLe(danhMucIdRaw, "danhMucId");
            thamSo.push(danhMucId);
            capNhat.push(`danh_muc_id = $${thamSo.length}`);
        }

        if (tenSanPham !== undefined) {
            if (!tenSanPham) throw httpError(400, "Tên sản phẩm không được rỗng");
            if (tenSanPham.length > 180) throw httpError(400, "Tên sản phẩm tối đa 180 ký tự");
            thamSo.push(tenSanPham);
            capNhat.push(`ten_san_pham = $${thamSo.length}`);
        }

        if (donViTinh !== undefined) {
            if (!donViTinh) throw httpError(400, "Đơn vị tính không được rỗng");
            if (donViTinh.length > 30) throw httpError(400, "Đơn vị tính tối đa 30 ký tự");
            thamSo.push(donViTinh);
            capNhat.push(`don_vi_tinh = $${thamSo.length}`);
        }

        if (giaBanRaw !== undefined) {
            const giaBan = Number(giaBanRaw);
            if (!Number.isFinite(giaBan) || giaBan < 0) {
                throw httpError(400, "giaBan phải là số >= 0");
            }
            thamSo.push(giaBan);
            capNhat.push(`gia_ban = $${thamSo.length}`);
        }

        if (tonToiThieuRaw !== undefined) {
            const tonToiThieu = Number(tonToiThieuRaw);
            if (!Number.isInteger(tonToiThieu) || tonToiThieu < 0) {
                throw httpError(400, "tonToiThieu phải là số nguyên >= 0");
            }
            thamSo.push(tonToiThieu);
            capNhat.push(`ton_toi_thieu = $${thamSo.length}`);
        }

        if (hinhAnh !== undefined) {
            thamSo.push(hinhAnh);
            capNhat.push(`hinh_anh = $${thamSo.length}`);
        }

        if (moTa !== undefined) {
            thamSo.push(moTa);
            capNhat.push(`mo_ta = $${thamSo.length}`);
        }

        if (trangThai !== undefined) {
            if (!TRANG_THAI_HOP_LE.has(trangThai)) {
                throw httpError(400, "trangThai phải là DANG_BAN hoặc NGUNG_BAN");
            }
            thamSo.push(trangThai);
            capNhat.push(`trang_thai = $${thamSo.length}`);
        }

        if (capNhat.length === 0) {
            throw httpError(400, "Cần gửi ít nhất một trường để cập nhật");
        }

        capNhat.push("ngay_cap_nhat = CURRENT_TIMESTAMP");
        thamSo.push(id);

        const ketQua = await pool.query(
            `UPDATE san_pham
             SET ${capNhat.join(", ")}
             WHERE id = $${thamSo.length}
             RETURNING id, ma_san_pham, ma_vach, danh_muc_id, ten_san_pham,
                       don_vi_tinh, gia_ban, ton_toi_thieu, hinh_anh, mo_ta,
                       trang_thai, ngay_tao, ngay_cap_nhat`,
            thamSo
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy sản phẩm");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        if (err.code === "23505") {
            const trungMaVach = String(err.constraint || "").includes("ma_vach");
            return next(httpError(409, trungMaVach ? "Mã vạch đã tồn tại" : "Mã sản phẩm đã tồn tại"));
        }
        if (err.code === "23503") {
            return next(httpError(400, "Danh mục không tồn tại"));
        }
        next(err);
    }
}

router.put("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatSanPham);
router.patch("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatSanPham);

// ---------- XÓA SẢN PHẨM: DELETE /san-pham/:id ----------
router.delete("/:id", xacThuc, phanQuyen("CHU_CUA_HANG"), async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `DELETE FROM san_pham
             WHERE id = $1
             RETURNING id, ma_san_pham, ten_san_pham`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy sản phẩm");
        }

        res.status(200).json({
            message: "Đã xóa sản phẩm",
            sanPham: ketQua.rows[0]
        });
    } catch (err) {
        if (err.code === "23503" || err.code === "23001") {
            return next(
                httpError(409, "Không thể xóa sản phẩm đã phát sinh lô hàng hoặc đơn hàng; hãy chuyển sang NGUNG_BAN")
            );
        }
        next(err);
    }
});

module.exports = router;
