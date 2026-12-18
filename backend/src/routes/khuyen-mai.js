const express = require("express");
const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const LOAI_KM_HOP_LE = new Set(["PHAN_TRAM", "SO_TIEN"]);
const PHAM_VI_HOP_LE = new Set(["SAN_PHAM", "LO_CAN_HAN", "DON_HANG"]);
const TRANG_THAI_HOP_LE = new Set(["CHUA_BAT_DAU", "DANG_AP_DUNG", "KET_THUC", "TAM_DUNG"]);

const SELECT_KHUYEN_MAI = `
    SELECT km.id, km.ma_khuyen_mai, km.ten_khuyen_mai, km.mo_ta,
           km.loai_khuyen_mai, km.pham_vi_ap_dung,
           km.san_pham_id, sp.ma_san_pham, sp.ten_san_pham, sp.gia_ban, sp.hinh_anh AS hinh_anh_san_pham,
           km.lo_hang_id, lh.ma_lo, lh.han_su_dung, lh.so_luong_con,
           km.gia_tri_giam, km.giam_toi_da, km.don_hang_toi_thieu,
           km.ngay_bat_dau, km.ngay_ket_thuc,
           km.so_luong_gioi_han, km.so_luong_da_dung,
           km.trang_thai, km.nguoi_tao_id
    FROM khuyen_mai km
    LEFT JOIN san_pham sp ON sp.id = km.san_pham_id
    LEFT JOIN lo_hang lh ON lh.id = km.lo_hang_id
`;

function docIdHopLe(rawId, nhan = "ID khuyến mãi") {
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

function docNgayHopLe(val, nhan) {
    const d = new Date(val);
    if (Number.isNaN(d.getTime())) {
        throw httpError(400, `${nhan} không đúng định dạng thời gian`);
    }
    return d;
}

// ---------- LẤY DANH SÁCH KHUYẾN MÃI: GET /khuyen-mai ----------
// Hỗ trợ: ?trangThai=, ?phamVi=, ?dangHieuLuc=true, ?sanPhamId=, ?tuKhoa=
router.get("/", async (req, res, next) => {
    try {
        const trangThai = docChuoiTuyChon(req.query.trangThai);
        const phamVi = docChuoiTuyChon(req.query.phamVi);
        const tuKhoa = docChuoiTuyChon(req.query.tuKhoa);
        const dangHieuLuc = req.query.dangHieuLuc === "true";

        if (trangThai && !TRANG_THAI_HOP_LE.has(trangThai)) {
            throw httpError(400, "trangThai không hợp lệ");
        }
        if (phamVi && !PHAM_VI_HOP_LE.has(phamVi)) {
            throw httpError(400, "phamVi phải là SAN_PHAM, LO_CAN_HAN hoặc DON_HANG");
        }

        const dieuKien = [];
        const thamSo = [];

        if (trangThai) {
            thamSo.push(trangThai);
            dieuKien.push(`km.trang_thai = $${thamSo.length}`);
        }

        if (phamVi) {
            thamSo.push(phamVi);
            dieuKien.push(`km.pham_vi_ap_dung = $${thamSo.length}`);
        }

        if (dangHieuLuc) {
            dieuKien.push(
                `km.trang_thai = 'DANG_AP_DUNG' AND km.ngay_bat_dau <= CURRENT_TIMESTAMP AND km.ngay_ket_thuc >= CURRENT_TIMESTAMP AND (km.so_luong_gioi_han IS NULL OR km.so_luong_da_dung < km.so_luong_gioi_han)`
            );
        }

        if (req.query.sanPhamId !== undefined) {
            const sanPhamId = docIdHopLe(req.query.sanPhamId, "sanPhamId");
            thamSo.push(sanPhamId);
            dieuKien.push(`km.san_pham_id = $${thamSo.length}`);
        }

        if (tuKhoa) {
            thamSo.push(`%${tuKhoa}%`);
            dieuKien.push(
                `(km.ten_khuyen_mai ILIKE $${thamSo.length} OR km.ma_khuyen_mai ILIKE $${thamSo.length} OR COALESCE(sp.ten_san_pham, '') ILIKE $${thamSo.length})`
            );
        }

        const whereClause = dieuKien.length > 0 ? `WHERE ${dieuKien.join(" AND ")}` : "";

        const ketQua = await pool.query(
            `${SELECT_KHUYEN_MAI}
             ${whereClause}
             ORDER BY km.id DESC`,
            thamSo
        );

        res.status(200).json(ketQua.rows);
    } catch (err) {
        next(err);
    }
});

// ---------- XEM CHI TIẾT KHUYẾN MÃI: GET /khuyen-mai/:id ----------
router.get("/:id", async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `${SELECT_KHUYEN_MAI}
             WHERE km.id = $1`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy khuyến mãi");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- TẠO KHUYẾN MÃI MỚI: POST /khuyen-mai ----------
// Nếu gắn sản phẩm và trạng thái DANG_AP_DUNG -> tự tạo thông báo cho khách ở bảng mua_thuong_xuyen.
router.post("/", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    const client = await pool.connect();
    try {
        const maKhuyenMai = docChuoiTuyChon(req.body.maKhuyenMai ?? req.body.ma_khuyen_mai);
        const tenKhuyenMai = docChuoiTuyChon(req.body.tenKhuyenMai ?? req.body.ten_khuyen_mai);
        const moTa = docChuoiTuyChon(req.body.moTa ?? req.body.mo_ta) ?? null;
        const loaiKhuyenMai = docChuoiTuyChon(req.body.loaiKhuyenMai ?? req.body.loai_khuyen_mai);
        const phamViApDung = docChuoiTuyChon(req.body.phamViApDung ?? req.body.pham_vi_ap_dung) ?? "LO_CAN_HAN";
        let sanPhamId = req.body.sanPhamId ?? req.body.san_pham_id;
        let loHangId = req.body.loHangId ?? req.body.lo_hang_id;
        const giaTriGiamRaw = req.body.giaTriGiam ?? req.body.gia_tri_giam;
        const giamToiDaRaw = req.body.giamToiDa ?? req.body.giam_toi_da;
        const donHangToiThieuRaw = req.body.donHangToiThieu ?? req.body.don_hang_toi_thieu;
        const ngayBatDauRaw = req.body.ngayBatDau ?? req.body.ngay_bat_dau;
        const ngayKetThucRaw = req.body.ngayKetThuc ?? req.body.ngay_ket_thuc;
        const soLuongGioiHanRaw = req.body.soLuongGioiHan ?? req.body.so_luong_gioi_han;
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai) ?? "DANG_AP_DUNG";

        if (!tenKhuyenMai || !loaiKhuyenMai || giaTriGiamRaw === undefined || !ngayBatDauRaw || !ngayKetThucRaw) {
            throw httpError(400, "Cần nhập đủ tenKhuyenMai, loaiKhuyenMai, giaTriGiam, ngayBatDau, ngayKetThuc");
        }
        if (maKhuyenMai && maKhuyenMai.length > 40) throw httpError(400, "Mã khuyến mãi tối đa 40 ký tự");
        if (tenKhuyenMai.length > 150) throw httpError(400, "Tên khuyến mãi tối đa 150 ký tự");
        if (!LOAI_KM_HOP_LE.has(loaiKhuyenMai)) throw httpError(400, "loaiKhuyenMai phải là PHAN_TRAM hoặc SO_TIEN");
        if (!PHAM_VI_HOP_LE.has(phamViApDung)) throw httpError(400, "phamViApDung phải là SAN_PHAM, LO_CAN_HAN hoặc DON_HANG");
        if (!TRANG_THAI_HOP_LE.has(trangThai)) throw httpError(400, "trangThai không hợp lệ");

        const giaTriGiam = Number(giaTriGiamRaw);
        if (!Number.isFinite(giaTriGiam) || giaTriGiam <= 0) {
            throw httpError(400, "giaTriGiam phải > 0");
        }
        if (loaiKhuyenMai === "PHAN_TRAM" && giaTriGiam > 100) {
            throw httpError(400, "Khuyến mãi PHAN_TRAM không được vượt quá 100%");
        }

        const giamToiDa = giamToiDaRaw === undefined || giamToiDaRaw === null ? null : Number(giamToiDaRaw);
        if (giamToiDa !== null && (!Number.isFinite(giamToiDa) || giamToiDa < 0)) {
            throw httpError(400, "giamToiDa phải >= 0");
        }

        const donHangToiThieu = donHangToiThieuRaw === undefined || donHangToiThieuRaw === null ? 0 : Number(donHangToiThieuRaw);
        if (!Number.isFinite(donHangToiThieu) || donHangToiThieu < 0) {
            throw httpError(400, "donHangToiThieu phải >= 0");
        }

        const soLuongGioiHan = soLuongGioiHanRaw === undefined || soLuongGioiHanRaw === null ? null : Number(soLuongGioiHanRaw);
        if (soLuongGioiHan !== null && (!Number.isInteger(soLuongGioiHan) || soLuongGioiHan <= 0)) {
            throw httpError(400, "soLuongGioiHan phải là số nguyên > 0");
        }

        const ngayBatDau = docNgayHopLe(ngayBatDauRaw, "ngayBatDau");
        const ngayKetThuc = docNgayHopLe(ngayKetThucRaw, "ngayKetThuc");
        if (ngayKetThuc < ngayBatDau) {
            throw httpError(400, "ngayKetThuc phải lớn hơn hoặc bằng ngayBatDau");
        }

        sanPhamId = sanPhamId !== undefined && sanPhamId !== null ? docIdHopLe(sanPhamId, "sanPhamId") : null;
        loHangId = loHangId !== undefined && loHangId !== null ? docIdHopLe(loHangId, "loHangId") : null;

        await client.query("BEGIN");

        if (phamViApDung === "LO_CAN_HAN") {
            if (!loHangId) {
                throw httpError(400, "Khuyến mãi LO_CAN_HAN cần chọn loHangId");
            }
            const loRes = await client.query("SELECT san_pham_id FROM lo_hang WHERE id = $1", [loHangId]);
            if (loRes.rows.length === 0) {
                throw httpError(400, "Lô hàng không tồn tại");
            }
            if (sanPhamId === null) {
                sanPhamId = loRes.rows[0].san_pham_id;
            } else if (sanPhamId !== loRes.rows[0].san_pham_id) {
                throw httpError(400, "loHangId không thuộc sanPhamId đã chọn");
            }
        } else if (phamViApDung === "SAN_PHAM") {
            if (!sanPhamId || loHangId !== null) {
                throw httpError(400, "Khuyến mãi SAN_PHAM cần sanPhamId và không gắn loHangId");
            }
        } else {
            if (sanPhamId !== null || loHangId !== null) {
                throw httpError(400, "Khuyến mãi DON_HANG không gắn sanPhamId hoặc loHangId");
            }
        }

        const ketQua = await client.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('khuyen_mai', 'id')) AS id
             )
             INSERT INTO khuyen_mai (
                 id, ma_khuyen_mai, ten_khuyen_mai, mo_ta, loai_khuyen_mai, pham_vi_ap_dung,
                 san_pham_id, lo_hang_id, gia_tri_giam, giam_toi_da, don_hang_toi_thieu,
                 ngay_bat_dau, ngay_ket_thuc, so_luong_gioi_han, trang_thai, nguoi_tao_id
             )
             SELECT id,
                    COALESCE($1, 'KM' || LPAD(id::text, 3, '0')),
                    $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15
             FROM moi
             RETURNING *`,
            [
                maKhuyenMai ?? null,
                tenKhuyenMai,
                moTa,
                loaiKhuyenMai,
                phamViApDung,
                sanPhamId,
                loHangId,
                giaTriGiam,
                giamToiDa,
                donHangToiThieu,
                ngayBatDau.toISOString(),
                ngayKetThuc.toISOString(),
                soLuongGioiHan,
                trangThai,
                req.nguoiDung.id
            ]
        );

        const khuyenMaiMoi = ketQua.rows[0];
        let soThongBaoDaGui = 0;

        if (khuyenMaiMoi.san_pham_id && khuyenMaiMoi.trang_thai === "DANG_AP_DUNG") {
            const noiDungGiam =
                khuyenMaiMoi.loai_khuyen_mai === "PHAN_TRAM"
                    ? `Giảm ${Number(khuyenMaiMoi.gia_tri_giam)}%`
                    : `Giảm ${Number(khuyenMaiMoi.gia_tri_giam).toLocaleString("vi-VN")}đ`;

            const tbRes = await client.query(
                `INSERT INTO thong_bao (nguoi_nhan_id, loai_thong_bao, tieu_de, noi_dung, khuyen_mai_id, lo_hang_id)
                 SELECT mtx.khach_hang_id,
                        'KHUYEN_MAI',
                        $1,
                        $2,
                        $3,
                        $4
                 FROM mua_thuong_xuyen mtx
                 JOIN san_pham sp ON sp.id = mtx.san_pham_id
                 WHERE mtx.san_pham_id = $5
                   AND mtx.nhan_thong_bao_km = TRUE`,
                [
                    `Ưu đãi mới: ${khuyenMaiMoi.ten_khuyen_mai}`,
                    `${noiDungGiam} — áp dụng từ ${ngayBatDau.toLocaleDateString("vi-VN")} đến ${ngayKetThuc.toLocaleDateString("vi-VN")}.`,
                    khuyenMaiMoi.id,
                    khuyenMaiMoi.lo_hang_id,
                    khuyenMaiMoi.san_pham_id
                ]
            );
            soThongBaoDaGui = tbRes.rowCount;
        }

        await client.query("COMMIT");

        res.status(201).json({
            ...khuyenMaiMoi,
            so_thong_bao_da_gui: soThongBaoDaGui
        });
    } catch (err) {
        await client.query("ROLLBACK").catch(() => {});
        if (err.code === "23505") {
            return next(httpError(409, "Mã khuyến mãi đã tồn tại"));
        }
        if (err.code === "23503") {
            return next(httpError(400, "Sản phẩm hoặc lô hàng không tồn tại"));
        }
        next(err);
    } finally {
        client.release();
    }
});

// ---------- CẬP NHẬT KHUYẾN MÃI: PUT/PATCH /khuyen-mai/:id ----------
async function capNhatKhuyenMai(req, res, next) {
    try {
        const id = docIdHopLe(req.params.id);

        const hienTaiRes = await pool.query("SELECT * FROM khuyen_mai WHERE id = $1", [id]);
        if (hienTaiRes.rows.length === 0) {
            throw httpError(404, "Không tìm thấy khuyến mãi");
        }
        const hienTai = hienTaiRes.rows[0];

        const tenKhuyenMai = docChuoiTuyChon(req.body.tenKhuyenMai ?? req.body.ten_khuyen_mai);
        const moTa = docChuoiTuyChon(req.body.moTa ?? req.body.mo_ta);
        const loaiKhuyenMai = docChuoiTuyChon(req.body.loaiKhuyenMai ?? req.body.loai_khuyen_mai);
        const giaTriGiamRaw = req.body.giaTriGiam ?? req.body.gia_tri_giam;
        const giamToiDaRaw = req.body.giamToiDa ?? req.body.giam_toi_da;
        const donHangToiThieuRaw = req.body.donHangToiThieu ?? req.body.don_hang_toi_thieu;
        const ngayBatDauRaw = req.body.ngayBatDau ?? req.body.ngay_bat_dau;
        const ngayKetThucRaw = req.body.ngayKetThuc ?? req.body.ngay_ket_thuc;
        const soLuongGioiHanRaw = req.body.soLuongGioiHan ?? req.body.so_luong_gioi_han;
        const trangThai = docChuoiTuyChon(req.body.trangThai ?? req.body.trang_thai);

        const capNhat = [];
        const thamSo = [];

        const loaiSauCapNhat = loaiKhuyenMai ?? hienTai.loai_khuyen_mai;
        const giaTriSauCapNhat = giaTriGiamRaw !== undefined ? Number(giaTriGiamRaw) : Number(hienTai.gia_tri_giam);
        const ngayBatDauSau = ngayBatDauRaw !== undefined ? docNgayHopLe(ngayBatDauRaw, "ngayBatDau") : new Date(hienTai.ngay_bat_dau);
        const ngayKetThucSau = ngayKetThucRaw !== undefined ? docNgayHopLe(ngayKetThucRaw, "ngayKetThuc") : new Date(hienTai.ngay_ket_thuc);

        if (tenKhuyenMai !== undefined) {
            if (!tenKhuyenMai) throw httpError(400, "Tên khuyến mãi không được rỗng");
            if (tenKhuyenMai.length > 150) throw httpError(400, "Tên khuyến mãi tối đa 150 ký tự");
            thamSo.push(tenKhuyenMai);
            capNhat.push(`ten_khuyen_mai = $${thamSo.length}`);
        }

        if (moTa !== undefined) {
            thamSo.push(moTa);
            capNhat.push(`mo_ta = $${thamSo.length}`);
        }

        if (loaiKhuyenMai !== undefined) {
            if (!LOAI_KM_HOP_LE.has(loaiKhuyenMai)) {
                throw httpError(400, "loaiKhuyenMai phải là PHAN_TRAM hoặc SO_TIEN");
            }
            thamSo.push(loaiKhuyenMai);
            capNhat.push(`loai_khuyen_mai = $${thamSo.length}`);
        }

        if (giaTriGiamRaw !== undefined) {
            if (!Number.isFinite(giaTriSauCapNhat) || giaTriSauCapNhat <= 0) {
                throw httpError(400, "giaTriGiam phải > 0");
            }
            thamSo.push(giaTriSauCapNhat);
            capNhat.push(`gia_tri_giam = $${thamSo.length}`);
        }

        if (loaiSauCapNhat === "PHAN_TRAM" && giaTriSauCapNhat > 100) {
            throw httpError(400, "Khuyến mãi PHAN_TRAM không được vượt quá 100%");
        }

        if (giamToiDaRaw !== undefined) {
            const giamToiDa = giamToiDaRaw === null ? null : Number(giamToiDaRaw);
            if (giamToiDa !== null && (!Number.isFinite(giamToiDa) || giamToiDa < 0)) {
                throw httpError(400, "giamToiDa phải >= 0");
            }
            thamSo.push(giamToiDa);
            capNhat.push(`giam_toi_da = $${thamSo.length}`);
        }

        if (donHangToiThieuRaw !== undefined) {
            const donHangToiThieu = Number(donHangToiThieuRaw);
            if (!Number.isFinite(donHangToiThieu) || donHangToiThieu < 0) {
                throw httpError(400, "donHangToiThieu phải >= 0");
            }
            thamSo.push(donHangToiThieu);
            capNhat.push(`don_hang_toi_thieu = $${thamSo.length}`);
        }

        if (ngayBatDauRaw !== undefined) {
            thamSo.push(ngayBatDauSau.toISOString());
            capNhat.push(`ngay_bat_dau = $${thamSo.length}`);
        }

        if (ngayKetThucRaw !== undefined) {
            thamSo.push(ngayKetThucSau.toISOString());
            capNhat.push(`ngay_ket_thuc = $${thamSo.length}`);
        }

        if (ngayKetThucSau < ngayBatDauSau) {
            throw httpError(400, "ngayKetThuc phải lớn hơn hoặc bằng ngayBatDau");
        }

        if (soLuongGioiHanRaw !== undefined) {
            const soLuongGioiHan = soLuongGioiHanRaw === null ? null : Number(soLuongGioiHanRaw);
            if (soLuongGioiHan !== null && (!Number.isInteger(soLuongGioiHan) || soLuongGioiHan < hienTai.so_luong_da_dung)) {
                throw httpError(400, "soLuongGioiHan phải >= số lượng đã dùng");
            }
            thamSo.push(soLuongGioiHan);
            capNhat.push(`so_luong_gioi_han = $${thamSo.length}`);
        }

        if (trangThai !== undefined) {
            if (!TRANG_THAI_HOP_LE.has(trangThai)) {
                throw httpError(400, "trangThai không hợp lệ");
            }
            thamSo.push(trangThai);
            capNhat.push(`trang_thai = $${thamSo.length}`);
        }

        if (capNhat.length === 0) {
            throw httpError(400, "Cần gửi ít nhất một trường để cập nhật");
        }

        thamSo.push(id);
        const ketQua = await pool.query(
            `UPDATE khuyen_mai
             SET ${capNhat.join(", ")}
             WHERE id = $${thamSo.length}
             RETURNING *`,
            thamSo
        );

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
}

router.put("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatKhuyenMai);
router.patch("/:id", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), capNhatKhuyenMai);

// ---------- KẾT THÚC NHANH KHUYẾN MÃI: PATCH /khuyen-mai/:id/ket-thuc ----------
router.patch("/:id/ket-thuc", xacThuc, phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"), async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `UPDATE khuyen_mai
             SET trang_thai = 'KET_THUC',
                 ngay_ket_thuc = GREATEST(ngay_bat_dau, LEAST(ngay_ket_thuc, CURRENT_TIMESTAMP))
             WHERE id = $1
             RETURNING *`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy khuyến mãi");
        }

        res.status(200).json(ketQua.rows[0]);
    } catch (err) {
        next(err);
    }
});

// ---------- XÓA KHUYẾN MÃI: DELETE /khuyen-mai/:id ----------
router.delete("/:id", xacThuc, phanQuyen("CHU_CUA_HANG"), async (req, res, next) => {
    try {
        const id = docIdHopLe(req.params.id);

        const ketQua = await pool.query(
            `DELETE FROM khuyen_mai
             WHERE id = $1
             RETURNING id, ma_khuyen_mai, ten_khuyen_mai`,
            [id]
        );

        if (ketQua.rows.length === 0) {
            throw httpError(404, "Không tìm thấy khuyến mãi");
        }

        res.status(200).json({
            message: "Đã xóa khuyến mãi",
            khuyenMai: ketQua.rows[0]
        });
    } catch (err) {
        if (err.code === "23503" || err.code === "23001") {
            return next(
                httpError(409, "Không thể xóa khuyến mãi đã áp dụng cho đơn hàng; hãy kết thúc khuyến mãi")
            );
        }
        next(err);
    }
});

module.exports = router;
