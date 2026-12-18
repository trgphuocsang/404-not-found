const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc } = require("../middleware/auth");

const router = express.Router();

const VAI_TRO_QUAN_LY = new Set(["CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"]);

function docIdHopLe(rawId, nhan = "ID") {
    const id = Number(rawId);
    if (!Number.isInteger(id) || id <= 0) {
        throw httpError(400, `${nhan} không hợp lệ`);
    }
    return id;
}

// ---------- LẤY DANH SÁCH MUA THƯỜNG XUYÊN: GET /mua-thuong-xuyen ----------
// Khách hàng xem danh sách của chính mình; chủ/nhân viên có thể lọc ?khachHangId=.
router.get("/", xacThuc, async (req, res, next) => {
    try {
        let khachHangId = req.nguoiDung.id;
        let locTheoKhach = true;

        if (VAI_TRO_QUAN_LY.has(req.nguoiDung.vaiTro)) {
            if (req.query.khachHangId !== undefined) {
                khachHangId = docIdHopLe(req.query.khachHangId, "khachHangId");
            } else {
                locTheoKhach = false;
            }
        }

        const thamSo = [];
        let whereClause = "";
        if (locTheoKhach) {
            thamSo.push(khachHangId);
            whereClause = "WHERE mtx.khach_hang_id = $1";
        }

        const ketQua = await pool.query(
            `SELECT mtx.id, mtx.khach_hang_id, mtx.san_pham_id,
                    mtx.so_luong_mac_dinh, mtx.so_lan_mua, mtx.lan_mua_cuoi,
                    mtx.nhan_thong_bao_km, mtx.ngay_tao,
                    sp.ma_san_pham, sp.ma_vach, sp.ten_san_pham, sp.don_vi_tinh,
                    sp.gia_ban, sp.hinh_anh, sp.trang_thai AS trang_thai_san_pham,
                    CASE
                        WHEN COALESCE(tk.tong_ton, 0) = 0 THEN 'HET_HANG'
                        WHEN COALESCE(tk.tong_ton, 0) <= sp.ton_toi_thieu THEN 'SAP_HET'
                        ELSE 'CON_HANG'
                    END AS tinh_trang_ton,
                    km.id AS khuyen_mai_id,
                    km.ten_khuyen_mai,
                    km.loai_khuyen_mai,
                    km.gia_tri_giam,
                    (km.id IS NOT NULL) AS co_khuyen_mai
             FROM mua_thuong_xuyen mtx
             JOIN san_pham sp ON sp.id = mtx.san_pham_id
             LEFT JOIN LATERAL (
                 SELECT SUM(lh.so_luong_con)::int AS tong_ton
                 FROM lo_hang lh
                 WHERE lh.san_pham_id = sp.id
                   AND lh.trang_thai = 'CON_HANG'
                   AND lh.han_su_dung >= CURRENT_DATE
             ) tk ON TRUE
             LEFT JOIN LATERAL (
                 SELECT km1.id, km1.ten_khuyen_mai, km1.loai_khuyen_mai, km1.gia_tri_giam
                 FROM khuyen_mai km1
                 WHERE km1.san_pham_id = sp.id
                   AND km1.trang_thai = 'DANG_AP_DUNG'
                   AND km1.ngay_bat_dau <= CURRENT_TIMESTAMP
                   AND km1.ngay_ket_thuc >= CURRENT_TIMESTAMP
                   AND (km1.so_luong_gioi_han IS NULL OR km1.so_luong_da_dung < km1.so_luong_gioi_han)
                 ORDER BY km1.id DESC
                 LIMIT 1
             ) km ON TRUE
             ${whereClause}
             ORDER BY mtx.so_lan_mua DESC, mtx.lan_mua_cuoi DESC, mtx.id DESC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- THÊM HOẶC CẬP NHẬT SẢN PHẨM MUA THƯỜNG XUYÊN: POST /mua-thuong-xuyen ----------
router.post("/", xacThuc, async (req, res, next) => {
    try {
        const sanPhamIdRaw = req.body.sanPhamId ?? req.body.san_pham_id;
        const soLuongMacDinhRaw = req.body.soLuongMacDinh ?? req.body.so_luong_mac_dinh;
        const nhanThongBaoKmRaw = req.body.nhanThongBaoKm ?? req.body.nhan_thong_bao_km;

        if (sanPhamIdRaw === undefined) {
            throw httpError(400, "Cần nhập sanPhamId");
        }
        const sanPhamId = docIdHopLe(sanPhamIdRaw, "sanPhamId");

        const soLuongMacDinh = soLuongMacDinhRaw === undefined ? 1 : Number(soLuongMacDinhRaw);
        if (!Number.isInteger(soLuongMacDinh) || soLuongMacDinh <= 0) {
            throw httpError(400, "soLuongMacDinh phải là số nguyên > 0");
        }

        const nhanThongBaoKm = nhanThongBaoKmRaw === undefined ? true : Boolean(nhanThongBaoKmRaw);

        const spRes = await pool.query("SELECT id FROM san_pham WHERE id = $1", [sanPhamId]);
        if (spRes.rows.length === 0) {
            throw httpError(404, "Không tìm thấy sản phẩm");
        }

        const ketQua = await pool.query(
            `INSERT INTO mua_thuong_xuyen (
                 khach_hang_id, san_pham_id, so_luong_mac_dinh, nhan_thong_bao_km
             )
             VALUES ($1, $2, $3, $4)
             ON CONFLICT (khach_hang_id, san_pham_id)
             DO UPDATE SET
                 so_luong_mac_dinh = EXCLUDED.so_luong_mac_dinh,
                 nhan_thong_bao_km = EXCLUDED.nhan_thong_bao_km
             RETURNING id, khach_hang_id, san_pham_id, so_luong_mac_dinh, so_lan_mua,
                       lan_mua_cuoi, nhan_thong_bao_km, ngay_tao`,
            [req.nguoiDung.id, sanPhamId, soLuongMacDinh, nhanThongBaoKm]
        );

        res.status(201).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- CẬP NHẬT MỤC MUA THƯỜNG XUYÊN: PUT/PATCH /mua-thuong-xuyen/:id ----------
async function capNhatMuaThuongXuyen(req, res, next) {
    try {
        const id = docIdHopLe(req.params.id);

        const tonTaiRes = await pool.query("SELECT id, khach_hang_id FROM mua_thuong_xuyen WHERE id = $1", [id]);
        if (tonTaiRes.rows.length === 0) {
            throw httpError(404, "Không tìm thấy mục mua thường xuyên");
        }

        if (!VAI_TRO_QUAN_LY.has(req.nguoiDung.vaiTro) && tonTaiRes.rows[0].khach_hang_id !== req.nguoiDung.id) {
            throw httpError(403, "Bạn không có quyền sửa mục của khách hàng khác");
        }

        const soLuongMacDinhRaw = req.body.soLuongMacDinh ?? req.body.so_luong_mac_dinh;
        const nhanThongBaoKmRaw = req.body.nhanThongBaoKm ?? req.body.nhan_thong_bao_km;

        const capNhat = [];
        const thamSo = [];

        if (soLuongMacDinhRaw !== undefined) {
            const soLuongMacDinh = Number(soLuongMacDinhRaw);
            if (!Number.isInteger(soLuongMacDinh) || soLuongMacDinh <= 0) {
                throw httpError(400, "soLuongMacDinh phải là số nguyên > 0");
            }
            thamSo.push(soLuongMacDinh);
            capNhat.push(`so_luong_mac_dinh = $${thamSo.length}`);
        }

        if (nhanThongBaoKmRaw !== undefined) {
            if (typeof nhanThongBaoKmRaw !== "boolean") {
                throw httpError(400, "nhanThongBaoKm phải là boolean (true/false)");
            }
            thamSo.push(nhanThongBaoKmRaw);
            capNhat.push(`nhan_thong_bao_km = $${thamSo.length}`);
        }

        if (capNhat.length === 0) {
            throw httpError(400, "Cần gửi ít nhất một trường để cập nhật");
        }

        thamSo.push(id);
        const ketQua = await pool.query(
            `UPDATE mua_thuong_xuyen
             SET ${capNhat.join(", ")}
             WHERE id = $${thamSo.length}
             RETURNING id, khach_hang_id, san_pham_id, so_luong_mac_dinh, so_lan_mua,
                       lan_mua_cuoi, nhan_thong_bao_km, ngay_tao`,
            thamSo
        );

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
}

router.put("/:id", xacThuc, capNhatMuaThuongXuyen);
router.patch("/:id", xacThuc, capNhatMuaThuongXuyen);

// ---------- XÓA KHỎI MUA THƯỜNG XUYÊN: DELETE /mua-thuong-xuyen/:id ----------
router.delete("/:id", xacThuc, async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const tonTaiRes = await pool.query("SELECT id, khach_hang_id FROM mua_thuong_xuyen WHERE id = $1", [id]);
        if (tonTaiRes.rows.length === 0) {
            throw httpError(404, "Không tìm thấy mục mua thường xuyên");
        }

        if (!VAI_TRO_QUAN_LY.has(req.nguoiDung.vaiTro) && tonTaiRes.rows[0].khach_hang_id !== req.nguoiDung.id) {
            throw httpError(403, "Bạn không có quyền xóa mục của khách hàng khác");
        }

        const ketQua = await pool.query(
            `DELETE FROM mua_thuong_xuyen
             WHERE id = $1
             RETURNING id, khach_hang_id, san_pham_id`,
            [id]
        );

        res.status(200).json({
            message: "Đã xóa khỏi danh sách mua thường xuyên",
            muc: ketQua.rows[0]
        });
    } catch (err) {
        next(err);
    }
});

module.exports = router;
