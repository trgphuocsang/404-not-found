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

const DON_VI_VAN_CHUYEN_HOP_LE = new Set([
    "PICKUP",
    "NOI_BO",
    "GHN",
    "GHTK",
    "J_AND_T",
    "GRAB_EXPRESS"
]);

function laNgayGiaoHopLe(value) {
    if (typeof value !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(value)) {
        return false;
    }
    const parsed = new Date(`${value}T00:00:00.000Z`);
    return !Number.isNaN(parsed.getTime()) &&
        parsed.toISOString().slice(0, 10) === value &&
        value >= new Date().toISOString().slice(0, 10);
}

// ---------- KHÁCH ĐẶT ĐƠN GIAO HÀNG: POST /don-hang ----------
router.post("/", xacThuc, phanQuyen("KHACH_HANG"), async (req, res, next) => {
    try {
        const {
            nguoiNhan,
            soDienThoaiNhan,
            diaChiGiao,
            ngayGiaoDuKien,
            khungGioGiao = "Giao tiêu chuẩn",
            donViVanChuyen = "NOI_BO",
            phuongThucThanhToan = "TIEN_MAT",
            khuyenMaiId = null,
            maVoucher = null,
            maVoucherPhiShip = null,
            ghiChu = null,
            items
        } = req.body;

        if (!nguoiNhan || !soDienThoaiNhan || !diaChiGiao) {
            throw httpError(400, "Cần nhập đủ nguoiNhan, soDienThoaiNhan và diaChiGiao");
        }
        if (!REGEX_SDT.test(soDienThoaiNhan)) {
            throw httpError(400, "soDienThoaiNhan phải gồm 10-11 chữ số");
        }
        if (!laNgayGiaoHopLe(ngayGiaoDuKien)) {
            throw httpError(400, "ngayGiaoDuKien không hợp lệ hoặc đã qua");
        }
        if (!DON_VI_VAN_CHUYEN_HOP_LE.has(donViVanChuyen)) {
            throw httpError(400, "donViVanChuyen không hợp lệ");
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
            ngayGiaoDuKien,
            khungGioGiao,
            donViVanChuyen,
            khuyenMaiId,
            maVoucher,
            maVoucherPhiShip,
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
                    nvg.ho_ten AS ten_nhan_vien_giao,
                    nvg.so_dien_thoai AS so_dien_thoai_shipper,
                    COALESCE(
                        (
                            SELECT json_agg(
                                json_build_object(
                                    'id', ctd.id,
                                    'san_pham_id', ctd.san_pham_id,
                                    'ten_san_pham', sp.ten_san_pham,
                                    'hinh_anh', sp.hinh_anh,
                                    'so_luong', ctd.so_luong,
                                    'don_gia_ban', ctd.don_gia_ban,
                                    'thanh_tien', ctd.thanh_tien,
                                    'trang_thai', ctd.trang_thai,
                                    'ly_do_huy', ctd.ly_do_huy
                                )
                                ORDER BY ctd.id
                            )
                            FROM chi_tiet_don ctd
                            JOIN san_pham sp ON sp.id = ctd.san_pham_id
                            WHERE ctd.don_hang_id = dh.id
                        ),
                        '[]'::json
                    ) AS chi_tiet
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

// ---------- DANH SÁCH NHÂN VIÊN GIAO HÀNG ĐANG HOẠT ĐỘNG: GET /don-hang/nhan-vien-giao ----------
// Đặt trước route /:id để Express không hiểu nhầm "nhan-vien-giao" là ID đơn hàng.
router.get(
    "/nhan-vien-giao",
    xacThuc,
    phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"),
    async (req, res, next) => {
        try {
            const ketQua = await pool.query(
                `SELECT id, ma_nguoi_dung, ho_ten, so_dien_thoai
                 FROM nguoi_dung
                 WHERE vai_tro = 'NHAN_VIEN_GIAO_HANG'
                   AND trang_thai = 'HOAT_DONG'
                 ORDER BY id ASC`
            );
            res.status(200).json(ketQua.rows);
        } catch (err) {
            next(err);
        }
    }
);

// ---------- CHI TIẾT ĐƠN HÀNG: GET /don-hang/:id ----------
router.get("/:id", xacThuc, async (req, res, next) => {
    try {
        const donId = parsePositiveInt(req.params.id);
        if (!donId) throw httpError(400, "ID đơn hàng không hợp lệ");

        const donRes = await pool.query(
            `SELECT dh.*,
                    kh.ho_ten AS ten_khach_hang,
                    nvb.ho_ten AS ten_nhan_vien_ban,
                    nvg.ho_ten AS ten_nhan_vien_giao,
                    nvg.so_dien_thoai AS so_dien_thoai_shipper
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
        const lichSuRes = await pool.query(
            `SELECT id, trang_thai, ghi_chu, thoi_diem
             FROM lich_su_don_hang
             WHERE don_hang_id = $1
             ORDER BY thoi_diem ASC, id ASC`,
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
            chiTietLo,
            lichSu: lichSuRes.rows
        });
    } catch (err) {
        next(err);
    }
});

// ---------- CẬP NHẬT TRẠNG THÁI & GÁN GIAO HÀNG: PATCH /don-hang/:id/trang-thai ----------
router.patch("/:id/trang-thai", xacThuc, async (req, res, next) => {
    const client = await pool.connect();
    let transactionStarted = false;
    try {
        const donId = parsePositiveInt(req.params.id);
        if (!donId) throw httpError(400, "ID đơn hàng không hợp lệ");

        const {
            trangThaiMoi,
            nhanVienGiaoId = null,
            ghiChu = null,
            lyDoHuy = null
        } = req.body;
        if (!trangThaiMoi) {
            throw httpError(400, "Cần truyền trangThaiMoi");
        }

        await client.query("BEGIN");
        transactionStarted = true;

        const donRes = await client.query(`SELECT * FROM don_hang WHERE id = $1 FOR UPDATE`, [donId]);
        const don = donRes.rows[0];
        if (!don) {
            throw httpError(404, "Không tìm thấy đơn hàng");
        }
        if (don.loai_don === "TAI_QUAY") {
            throw httpError(400, "Đơn bán tại quầy đã hoàn tất, không thể đổi trạng thái");
        }

        const { id: userId, vaiTro } = req.nguoiDung;
        const lyDoHuyDon = String(lyDoHuy || ghiChu || "").trim();

        // Phân quyền theo từng vai trò
        if (vaiTro === "KHACH_HANG") {
            if (don.khach_hang_id !== userId) {
                throw httpError(403, "Bạn không có quyền thao tác đơn hàng này");
            }
            if (trangThaiMoi !== "DA_HUY" || don.trang_thai !== "CHO_XAC_NHAN") {
                throw httpError(403, "Khách hàng chỉ được hủy đơn khi đang ở trạng thái CHO_XAC_NHAN");
            }
            if (!lyDoHuyDon) {
                throw httpError(400, "Vui lòng cung cấp lý do hủy đơn");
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

        const dangGanShipper =
            nhanVienGiaoId !== null &&
            nhanVienGiaoId !== undefined &&
            ["CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"].includes(vaiTro);
        const giuTrangThaiDeGanShipper =
            dangGanShipper &&
            don.trang_thai === "DA_XAC_NHAN" &&
            trangThaiMoi === "DA_XAC_NHAN";

        const choPhep = CHUYEN_TRANG_THAI_HOP_LE[don.trang_thai] || [];
        if (!giuTrangThaiDeGanShipper && !choPhep.includes(trangThaiMoi)) {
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
            if (!["CHO_XAC_NHAN", "DA_XAC_NHAN"].includes(don.trang_thai)) {
                throw httpError(
                    400,
                    "Chỉ được gán hoặc đổi nhân viên giao khi đơn ở trạng thái CHO_XAC_NHAN hoặc DA_XAC_NHAN"
                );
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
                   AND ctd.trang_thai <> 'DA_HUY'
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
            await client.query(
                `UPDATE chi_tiet_don
                 SET trang_thai = 'DA_HUY', ly_do_huy = $1
                 WHERE don_hang_id = $2 AND trang_thai <> 'DA_HUY'`,
                [lyDoHuyDon || null, donId]
            );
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
                 ly_do_huy = CASE
                     WHEN $1 = 'DA_HUY' THEN COALESCE($4, ly_do_huy)
                     ELSE ly_do_huy
                 END,
                 ngay_cap_nhat = CURRENT_TIMESTAMP
             WHERE id = $5
             RETURNING *`,
            [trangThaiMoi, nvGiaoIdMoi, ghiChu, lyDoHuyDon || null, donId]
        );

        await client.query(
            `INSERT INTO lich_su_don_hang (don_hang_id, trang_thai, ghi_chu)
             VALUES ($1, $2, $3)`,
            [
                donId,
                trangThaiMoi,
                trangThaiMoi === "DA_HUY"
                    ? `Đơn hàng đã hủy: ${lyDoHuyDon || "Không có lý do"}`
                    : ghiChu
            ]
        );

        await client.query("COMMIT");
        transactionStarted = false;
        res.status(200).json(capNhatRes.rows[0]);
    } catch (err) {
        if (transactionStarted) await client.query("ROLLBACK");
        next(err);
    } finally {
        client.release();
    }
});

// ---------- KHÁCH HỦY MỘT MÓN: PATCH /don-hang/:id/chi-tiet/:chiTietId/huy ----------
router.patch("/:id/chi-tiet/:chiTietId/huy", xacThuc, async (req, res, next) => {
    const client = await pool.connect();
    let transactionStarted = false;
    try {
        await client.query("BEGIN");
        transactionStarted = true;
        const donId = parsePositiveInt(req.params.id);
        const chiTietId = parsePositiveInt(req.params.chiTietId);
        const lyDoHuy = String(req.body.lyDoHuy || "").trim();
        if (!donId || !chiTietId) throw httpError(400, "ID đơn hàng hoặc món hàng không hợp lệ");
        if (!lyDoHuy) throw httpError(400, "Vui lòng cung cấp lý do hủy món");
        if (req.nguoiDung.vaiTro !== "KHACH_HANG") {
            throw httpError(403, "Chỉ khách hàng được hủy món trong đơn của mình");
        }

        const donRes = await client.query(
            `SELECT * FROM don_hang WHERE id = $1 FOR UPDATE`,
            [donId]
        );
        const don = donRes.rows[0];
        if (!don) throw httpError(404, "Không tìm thấy đơn hàng");
        if (don.khach_hang_id !== req.nguoiDung.id) {
            throw httpError(403, "Bạn không có quyền thao tác đơn hàng này");
        }
        if (don.trang_thai !== "CHO_XAC_NHAN") {
            throw httpError(403, "Chỉ được hủy món khi đơn đang chờ xác nhận");
        }

        const itemRes = await client.query(
            `SELECT ctd.*, sp.ten_san_pham
             FROM chi_tiet_don ctd
             JOIN san_pham sp ON sp.id = ctd.san_pham_id
             WHERE ctd.id = $1 AND ctd.don_hang_id = $2
             FOR UPDATE OF ctd`,
            [chiTietId, donId]
        );
        const item = itemRes.rows[0];
        if (!item) throw httpError(404, "Không tìm thấy món trong đơn hàng");
        if (item.trang_thai === "DA_HUY") {
            throw httpError(400, "Món hàng này đã được hủy");
        }

        const loRes = await client.query(
            `SELECT ctdl.lo_hang_id, ctdl.so_luong_xuat
             FROM chi_tiet_don_lo ctdl
             WHERE ctdl.chi_tiet_don_id = $1
             ORDER BY ctdl.lo_hang_id ASC`,
            [chiTietId]
        );
        for (const row of loRes.rows) {
            const loRes = await client.query(
                `SELECT id, so_luong_con, trang_thai
                 FROM lo_hang WHERE id = $1 FOR UPDATE`,
                [row.lo_hang_id]
            );
            const lo = loRes.rows[0];
            if (lo && lo.trang_thai !== "DA_HUY") {
                const soLuongMoi = lo.so_luong_con + row.so_luong_xuat;
                const trangThaiMoi =
                    lo.trang_thai === "HET_HANG" && soLuongMoi > 0
                        ? "CON_HANG"
                        : lo.trang_thai;
                await client.query(
                    `UPDATE lo_hang SET so_luong_con = $1, trang_thai = $2 WHERE id = $3`,
                    [soLuongMoi, trangThaiMoi, lo.id]
                );
            }
        }

        await client.query(
            `UPDATE chi_tiet_don
             SET trang_thai = 'DA_HUY', ly_do_huy = $1
             WHERE id = $2`,
            [lyDoHuy, chiTietId]
        );

        const tongRes = await client.query(
            `SELECT COALESCE(SUM(thanh_tien), 0) AS tong_tien_hang,
                    COUNT(*) FILTER (WHERE trang_thai <> 'DA_HUY') AS so_mon_con_lai
             FROM chi_tiet_don
             WHERE don_hang_id = $1`,
            [donId]
        );
        const tongTienHangConLai = Number(tongRes.rows[0].tong_tien_hang);
        const soMonConLai = Number(tongRes.rows[0].so_mon_con_lai);
        const giamGiaCu = Number(don.tien_giam_gia) || 0;
        const tongTienCu = Number(don.tong_tien_hang) || 0;
        const tongTienHang = soMonConLai === 0
            ? tongTienCu
            : tongTienHangConLai;
        const tienGiamGia = soMonConLai === 0
            ? giamGiaCu
            : tongTienCu === 0
                ? 0
                : Math.min(
                    Math.round(giamGiaCu * (tongTienHang / tongTienCu) * 100) / 100,
                    tongTienHang
                );
        const trangThaiMoi = soMonConLai === 0 ? "DA_HUY" : don.trang_thai;
        const tongThanhToan = Math.max(
            0,
            tongTienHang - tienGiamGia + Number(don.phi_giao_hang || 0)
        );

        const capNhatRes = await client.query(
            `UPDATE don_hang
             SET trang_thai = $1,
                 tong_tien_hang = $2,
                 tien_giam_gia = $3,
                 tong_thanh_toan = $4,
                 ly_do_huy = CASE WHEN $1 = 'DA_HUY' THEN $5 ELSE ly_do_huy END,
                 ngay_cap_nhat = CURRENT_TIMESTAMP
             WHERE id = $6
             RETURNING *`,
            [
                trangThaiMoi,
                tongTienHang,
                tienGiamGia,
                tongThanhToan,
                soMonConLai === 0 ? lyDoHuy : null,
                donId
            ]
        );
        await client.query(
            `INSERT INTO lich_su_don_hang (don_hang_id, trang_thai, ghi_chu)
             VALUES ($1, $2, $3)`,
            [donId, trangThaiMoi, `Hủy món "${item.ten_san_pham}": ${lyDoHuy}`]
        );

        await client.query("COMMIT");
        transactionStarted = false;
        res.status(200).json({
            donHang: capNhatRes.rows[0],
            chiTietId,
            trangThaiMon: "DA_HUY"
        });
    } catch (err) {
        if (transactionStarted) await client.query("ROLLBACK");
        next(err);
    } finally {
        client.release();
    }
});

// ---------- KHÁCH ĐỔI LỊCH GIAO: PATCH /don-hang/:id/doi-lich ----------
router.patch("/:id/doi-lich", xacThuc, async (req, res, next) => {
    const client = await pool.connect();
    let transactionStarted = false;
    try {
        await client.query("BEGIN");
        transactionStarted = true;
        const donId = parsePositiveInt(req.params.id);
        const { ngayGiaoDuKien, khungGioGiao, ghiChu = "Khách yêu cầu đổi lịch giao" } = req.body;
        if (!donId) throw httpError(400, "ID đơn hàng không hợp lệ");
        if (!laNgayGiaoHopLe(ngayGiaoDuKien) || !String(khungGioGiao || "").trim()) {
            throw httpError(400, "Ngày giao hoặc khung giờ giao không hợp lệ");
        }
        if (req.nguoiDung.vaiTro !== "KHACH_HANG") {
            throw httpError(403, "Chỉ khách hàng được đổi lịch giao đơn");
        }

        const donRes = await client.query(
            `SELECT * FROM don_hang WHERE id = $1 FOR UPDATE`,
            [donId]
        );
        const don = donRes.rows[0];
        if (!don) throw httpError(404, "Không tìm thấy đơn hàng");
        if (don.khach_hang_id !== req.nguoiDung.id) {
            throw httpError(403, "Bạn không có quyền thao tác đơn hàng này");
        }
        if (!["DA_XAC_NHAN", "DANG_GIAO"].includes(don.trang_thai)) {
            throw httpError(403, "Chỉ được đổi lịch khi đơn đã xác nhận hoặc đang giao");
        }

        const capNhatRes = await client.query(
            `UPDATE don_hang
             SET ngay_giao_du_kien = $1,
                 khung_gio_giao = $2,
                 ngay_cap_nhat = CURRENT_TIMESTAMP
             WHERE id = $3
             RETURNING *`,
            [ngayGiaoDuKien, String(khungGioGiao).trim(), donId]
        );
        await client.query(
            `INSERT INTO lich_su_don_hang (don_hang_id, trang_thai, ghi_chu)
             VALUES ($1, $2, $3)`,
            [donId, don.trang_thai, String(ghiChu).trim()]
        );
        await client.query("COMMIT");
        transactionStarted = false;
        res.status(200).json(capNhatRes.rows[0]);
    } catch (err) {
        if (transactionStarted) await client.query("ROLLBACK");
        next(err);
    } finally {
        client.release();
    }
});

module.exports = router;
