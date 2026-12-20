const express = require("express");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");
const { taoDonHangFEFO, parsePositiveInt } = require("../services/fefoOrderService");

const router = express.Router();

const PHUONG_THUC_HOP_LE = ["TIEN_MAT", "CHUYEN_KHOAN", "VI_DIEN_TU"];

// ---------- BÁN TẠI QUẦY (POS): POST /ban-tai-quay ----------
// Chỉ Chủ cửa hàng và Nhân viên bán hàng được lập hóa đơn tại quầy.
// Trừ tồn kho theo nguyên tắc FEFO trong Transaction.
router.post(
    "/",
    xacThuc,
    phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"),
    async (req, res, next) => {
        try {
            const {
                khachHangId = null,
                phuongThucThanhToan = "TIEN_MAT",
                khuyenMaiId = null,
                ghiChu = null,
                items
            } = req.body;

            if (!PHUONG_THUC_HOP_LE.includes(phuongThucThanhToan)) {
                throw httpError(
                    400,
                    `phuongThucThanhToan phải thuộc: ${PHUONG_THUC_HOP_LE.join(", ")}`
                );
            }

            let khId = null;
            if (khachHangId !== null && khachHangId !== undefined) {
                khId = parsePositiveInt(khachHangId);
                if (!khId) throw httpError(400, "khachHangId không hợp lệ");
            }

            const ketQua = await taoDonHangFEFO({
                loaiDon: "TAI_QUAY",
                khachHangId: khId,
                nhanVienBanId: req.nguoiDung.id,
                phuongThucThanhToan,
                khuyenMaiId,
                ghiChu,
                items
            });

            res.status(201).json(ketQua);
        } catch (err) {
            if (err.code === "23503") {
                return next(httpError(404, "Không tìm thấy khách hàng"));
            }
            next(err);
        }
    }
);

module.exports = router;
