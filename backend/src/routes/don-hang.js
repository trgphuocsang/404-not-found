const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");
const { taoDonHangFEFO, parsePositiveInt } = require("../services/fefoOrderService");

const router = express.Router();

const PHUONG_THUC_HOP_LE = ["TIEN_MAT", "CHUYEN_KHOAN", "VI_DIEN_TU"];
const REGEX_SDT = /^[0-9]{10,11}$/;

// Quy tắc chuyển trạng thái hợp lệ cho đơn giao hàng
const CHUYEN_TRANG_THAI_HOP_LE = {
    CHO_XAC_NHAN: ["DA_XAC_NHAN", "DA_HUY"],
    DA_XAC_NHAN: ["DANG_GIAO", "DA_HUY"],
    DANG_GIAO: ["HOAN_THANH", "DA_HUY"],
    HOAN_THANH: [],
    DA_HUY: []
};

// ---------- KHÁCH ĐẶT ĐƠN GIAO HÀNG: POST /don-hang ----------
router.post("/", xacThuc, phanQuyen("KHACH_HANG"), async (req, res, next) => {
    try {
        const {
            nguoiNhan,
            soDienThoaiNhan,
            diaChiGiao,
            khungGioGiao = "Giao tiêu chuẩn",
            phuongThucThanhToan = "TIEN_MAT",
            phiGiaoHang = 0,
            khuyenMaiId = null,
            ghiChu = null,
            items
        } = req.body;

        if (!nguoiNhan || !soDienThoaiNhan || !diaChiGiao) {
            throw httpError(400, "Cần nhập đủ nguoiNhan, soDienThoaiNhan và diaChiGiao");
        }
        if (!REGEX_SDT.test(soDienThoaiNhan)) {
            throw httpError(400, "soDienThoaiNhan phải gồm 10-11 chữ số");
        }
        if (!PHUONG_THUC_HOP_LE.includes(phuongThucThanhToan)) {
            throw httpError(
                400,
                `phuongThucThanhToan phải thuộc: ${PHUONG_THUC_HOP_LE.join(", ")}`
            );
        }

        const ketQua = await taoDonHangFEFO({
            loaiDon: "GIAO_HANG",
            khachHangId: req.nguoiDung.id,
            phuongThucThanhToan,
            nguoiNhan: String(nguoiNhan).trim(),
            soDienThoaiNhan,
            diaChiGiao: String(diaChiGiao).trim(),
            khungGioGiao,
            phiGiaoHang,
            khuyenMaiId,
            ghiChu,
            items
        });

        res.status(201).json(ketQua);
    } catch (err) {
        next(err);
    }
});

// ---------- DANH SÁCH ĐƠN HÀNG & LỊCH SỬ ĐƠN: GET /don-hang ----------
router.get("/", xacThuc, async (req, res, next) => {
    try {
        const dieuKien = [];
        const thamSo = [];
        const { id, vaiTro } = req.nguoiDung;

        // Khách chỉ xem đơn của chính mình; nhân viên giao xem đơn được gán
        if (vaiTro === "KHACH_HANG") {
            thamSo.push(id);
            dieuKien.push(`dh.khach_hang_id = $${thamSo.length}`);
        } else if (vaiTro === "NHAN_VIEN_GIAO_HANG") {
            thamSo.push(id);
            dieuKien.push(`dh.nhan_vien_giao_id = $${thamSo.length}`);
        }

        if (req.query.loaiDon) {
            thamSo.push(req.query.loaiDon);
            dieuKien.push(`dh.loai_don = $${thamSo.length}`);
        }
        if (req.query.trangThai) {
            thamSo.push(req.query.trangThai);
            dieuKien.push(`dh.trang_thai = $${thamSo.length}`);
        }

        const whereClause = dieuKien.length ? `WHERE ${dieuKien.join(" AND ")}` : "";

        const ketQua = await pool.query(
            `SELECT dh.*,
                    kh.ho_ten AS ten_khach_hang,
                    nvb.ho_ten AS ten_nhan_vien_ban,
                    nvg.ho_ten AS ten_nhan_vien_giao
             FROM don_hang dh
             LEFT JOIN nguoi_dung kh ON kh.id = dh.khach_hang_id
             LEFT JOIN nguoi_dung nvb ON nvb.id = dh.nhan_vien_ban_id
             LEFT JOIN nguoi_dung nvg ON nvg.id = dh.nhan_vien_giao_id
             ${whereClause}
             ORDER BY dh.ngay_dat DESC, dh.id DESC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- CHI TIẾT ĐƠN HÀNG: GET /don-hang/:id ----------
router.get("/:id", xacThuc, async (req, res, next) => {
    try {
        const donId = parsePositiveInt(req.params.id);
        if (!donId) throw httpError(400, "ID đơn hàng không hợp lệ");

        const donRes = await pool.query(
            `SELECT dh.*,
                    kh.ho_ten AS ten_khach_hang,
                    nvb.ho_ten AS ten_nhan_vien_ban,
                    nvg.ho_ten AS ten_nhan_vien_giao
             FROM don_hang dh
             LEFT JOIN nguoi_dung kh ON kh.id = dh.khach_hang_id
             LEFT JOIN nguoi_dung nvb ON nvb.id = dh.nhan_vien_ban_id
             LEFT JOIN nguoi_dung nvg ON nvg.id = dh.nhan_vien_giao_id
             WHERE dh.id = $1`,
            [donId]
        );
        const donHang = donRes.rows[0];
        if (!donHang) {
            throw httpError(404, "Không tìm thấy đơn hàng");
        }

        if (req.nguoiDung.vaiTro === "KHACH_HANG" && donHang.khach_hang_id !== req.nguoiDung.id) {
            throw httpError(403, "Bạn không có quyền xem đơn hàng này");
        }
        if (
            req.nguoiDung.vaiTro === "NHAN_VIEN_GIAO_HANG" &&
            donHang.nhan_vien_giao_id !== req.nguoiDung.id
        ) {
            throw httpError(403, "Bạn không được phân công giao đơn hàng này");
        }

        const chiTietRes = await pool.query(
            `SELECT ctd.*, sp.ma_san_pham, sp.ten_san_pham, sp.don_vi_tinh, sp.hinh_anh
             FROM chi_tiet_don ctd
             JOIN san_pham sp ON sp.id = ctd.san_pham_id
             WHERE ctd.don_hang_id = $1
             ORDER BY ctd.id ASC`,
            [donId]
        );

        let chiTietLo = [];
        if (req.nguoiDung.vaiTro !== "KHACH_HANG") {
            const loRes = await pool.query(
                `SELECT ctdl.*, lh.ma_lo, lh.han_su_dung, ctd.san_pham_id
                 FROM chi_tiet_don_lo ctdl
                 JOIN chi_tiet_don ctd ON ctd.id = ctdl.chi_tiet_don_id
                 JOIN lo_hang lh ON lh.id = ctdl.lo_hang_id
                 WHERE ctd.don_hang_id = $1
                 ORDER BY ctdl.id ASC`,
                [donId]
            );
            chiTietLo = loRes.rows;
        }

        res.status(200).json({
            donHang,
            chiTiet: chiTietRes.rows,
            chiTietLo
        });
    } catch (err) {
        next(err);
    }
});

// ---------- CẬP NHẬT TRẠNG THÁI & GÁN GIAO HÀNG: PATCH /don-hang/:id/trang-thai ----------
router.patch("/:id/trang-thai", xacThuc, async (req, res, next) => {
    const client = await pool.connect();
    try {
        const donId = parsePositiveInt(req.params.id);
        if (!donId) throw httpError(400, "ID đơn hàng không hợp lệ");

        const { trangThaiMoi, nhanVienGiaoId = null, ghiChu = null } = req.body;
        if (!trangThaiMoi) {
            throw httpError(400, "Cần truyền trangThaiMoi");
        }

        await client.query("BEGIN");

        const donRes = await client.query(`SELECT * FROM don_hang WHERE id = $1 FOR UPDATE`, [donId]);
        const don = donRes.rows[0];
        if (!don) {
            throw httpError(404, "Không tìm thấy đơn hàng");
        }
        if (don.loai_don === "TAI_QUAY") {
            throw httpError(400, "Đơn bán tại quầy đã hoàn tất, không thể đổi trạng thái");
        }

        const { id: userId, vaiTro } = req.nguoiDung;

        // Phân quyền theo từng vai trò
        if (vaiTro === "KHACH_HANG") {
            if (don.khach_hang_id !== userId) {
                throw httpError(403, "Bạn không có quyền thao tác đơn hàng này");
            }
            if (trangThaiMoi !== "DA_HUY" || don.trang_thai !== "CHO_XAC_NHAN") {
                throw httpError(403, "Khách hàng chỉ được hủy đơn khi đang ở trạng thái CHO_XAC_NHAN");
            }
        } else if (vaiTro === "NHAN_VIEN_GIAO_HANG") {
            if (don.nhan_vien_giao_id !== userId) {
                throw httpError(403, "Đơn hàng này không được phân công cho bạn");
            }
            if (!["DANG_GIAO", "HOAN_THANH", "DA_HUY"].includes(trangThaiMoi)) {
                throw httpError(403, "Nhân viên giao chỉ được cập nhật DANG_GIAO, HOAN_THANH hoặc DA_HUY");
            }
        } else if (!["CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"].includes(vaiTro)) {
            throw httpError(403, "Bạn không có quyền thực hiện thao tác này");
        }

        const choPhep = CHUYEN_TRANG_THAI_HOP_LE[don.trang_thai] || [];
        if (!choPhep.includes(trangThaiMoi)) {
            throw httpError(
                400,
                `Không thể chuyển trạng thái từ ${don.trang_thai} sang ${trangThaiMoi}`
            );
        }

        // Kiểm tra nhân viên giao hàng (nếu có gán)
        let nvGiaoIdMoi = don.nhan_vien_giao_id;
        if (nhanVienGiaoId !== null && nhanVienGiaoId !== undefined) {
            if (!["CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"].includes(vaiTro)) {
                throw httpError(403, "Chỉ chủ cửa hàng hoặc nhân viên bán mới được gán người giao");
            }
            const parsedNvId = parsePositiveInt(nhanVienGiaoId);
            if (!parsedNvId) throw httpError(400, "nhanVienGiaoId không hợp lệ");

            const nvRes = await client.query(
                `SELECT id, vai_tro, trang_thai FROM nguoi_dung WHERE id = $1`,
                [parsedNvId]
            );
            const nv = nvRes.rows[0];
            if (!nv || nv.vai_tro !== "NHAN_VIEN_GIAO_HANG" || nv.trang_thai !== "HOAT_DONG") {
                throw httpError(400, "Nhân viên giao hàng không hợp lệ hoặc đã bị khóa");
            }
            nvGiaoIdMoi = parsedNvId;
        }

        // Nếu hủy đơn thì hoàn trả lại tồn kho cho đúng các lô đã trừ
        if (trangThaiMoi === "DA_HUY") {
            const loDaTruRes = await client.query(
                `SELECT ctdl.lo_hang_id, ctdl.so_luong_xuat
                 FROM chi_tiet_don_lo ctdl
                 JOIN chi_tiet_don ctd ON ctd.id = ctdl.chi_tiet_don_id
                 WHERE ctd.don_hang_id = $1
                 ORDER BY ctdl.lo_hang_id ASC`,
                [donId]
            );

            for (const row of loDaTruRes.rows) {
                const loLock = await client.query(
                    `SELECT id, so_luong_con, trang_thai FROM lo_hang WHERE id = $1 FOR UPDATE`,
                    [row.lo_hang_id]
                );
                const lo = loLock.rows[0];
                if (lo && lo.trang_thai !== "DA_HUY") {
                    const slMoi = lo.so_luong_con + row.so_luong_xuat;
                    const ttMoi = lo.trang_thai === "HET_HANG" && slMoi > 0 ? "CON_HANG" : lo.trang_thai;
                    await client.query(
                        `UPDATE lo_hang SET so_luong_con = $1, trang_thai = $2 WHERE id = $3`,
                        [slMoi, ttMoi, lo.id]
                    );
                }
            }
        }

        const capNhatRes = await client.query(
            `UPDATE don_hang
             SET trang_thai = $1::text,
                 nhan_vien_giao_id = $2,
                 trang_thai_thanh_toan = CASE
                     WHEN $1::text = 'HOAN_THANH' THEN 'DA_THANH_TOAN'
                     ELSE trang_thai_thanh_toan
                 END,
                 ngay_giao_thanh_cong = CASE
                     WHEN $1::text = 'HOAN_THANH' THEN CURRENT_TIMESTAMP
                     ELSE ngay_giao_thanh_cong
                 END,
                 ghi_chu = COALESCE($3, ghi_chu),
                 ngay_cap_nhat = CURRENT_TIMESTAMP
             WHERE id = $4
             RETURNING *`,
            [trangThaiMoi, nvGiaoIdMoi, ghiChu, donId]
        );

        await client.query("COMMIT");
        res.status(200).json(capNhatRes.rows[0]);
    } catch (err) {
        await client.query("ROLLBACK");
        next(err);
    } finally {
        client.release();
    }
});

module.exports = router;
