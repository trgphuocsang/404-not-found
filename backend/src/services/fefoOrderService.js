const pool = require("../db");
const { httpError } = require("../middleware/errorHandler");

const PHI_GIAO_HANG_THEO_DON_VI = {
    PICKUP: 0,
    NOI_BO: 20000,
    GHN: 20000,
    GHTK: 20000,
    J_AND_T: 20000,
    GRAB_EXPRESS: 20000
};

const VOUCHER_RULES = {
    NEW5: { tyLe: 5 },
    LOYALTY_MONTH_5: { tyLe: 5 },
    LOYALTY_SILVER_8: { tyLe: 8 },
    LOYALTY_GOLD_10: { tyLe: 10 }
};

const VOUCHER_PHI_SHIP_RULES = {
    FREESHIP15: { tienToiThieu: 300000, giamToiDa: 15000 },
    FREESHIP20: { tienToiThieu: 500000, giamToiDa: 20000 }
};

function roundMoney(val) {
    return Math.round(Number(val) * 100) / 100;
}

function parsePositiveInt(val) {
    const n = Number(val);
    return Number.isInteger(n) && n > 0 ? n : null;
}

// Gộp các dòng trùng sanPhamId để thỏa ràng buộc UNIQUE (don_hang_id, san_pham_id)
// và sắp xếp tăng dần theo sanPhamId để tránh deadlock khi 2 giao dịch khóa nhiều sản phẩm
function chuanHoaDanhSachHang(rawItems) {
    if (!Array.isArray(rawItems) || rawItems.length === 0) {
        throw httpError(400, "Danh sách sản phẩm (items) không được rỗng");
    }

    const gop = new Map();
    for (const item of rawItems) {
        const spId = parsePositiveInt(item?.sanPhamId);
        const sl = parsePositiveInt(item?.soLuong);
        if (!spId || !sl) {
            throw httpError(400, "Mỗi sản phẩm phải có sanPhamId và soLuong là số nguyên dương");
        }
        gop.set(spId, (gop.get(spId) || 0) + sl);
    }

    return Array.from(gop.entries())
        .map(([sanPhamId, soLuong]) => ({ sanPhamId, soLuong }))
        .sort((a, b) => a.sanPhamId - b.sanPhamId);
}

function tinhTienGiam(km, tienGoc) {
    let giam = 0;
    if (km.loai_khuyen_mai === "PHAN_TRAM") {
        giam = (tienGoc * Number(km.gia_tri_giam)) / 100;
        if (km.giam_toi_da !== null) {
            giam = Math.min(giam, Number(km.giam_toi_da));
        }
    } else {
        giam = Number(km.gia_tri_giam);
    }
    return roundMoney(Math.min(Math.max(giam, 0), tienGoc));
}

async function timKhuyenMaiHopLe(client, whereSql, params) {
    const res = await client.query(
        `SELECT id, loai_khuyen_mai, pham_vi_ap_dung, gia_tri_giam, giam_toi_da,
                don_hang_toi_thieu, so_luong_gioi_han, so_luong_da_dung
         FROM khuyen_mai
         WHERE ${whereSql}
           AND trang_thai = 'DANG_AP_DUNG'
           AND ngay_bat_dau <= CURRENT_TIMESTAMP
           AND ngay_ket_thuc >= CURRENT_TIMESTAMP
           AND (so_luong_gioi_han IS NULL OR so_luong_da_dung < so_luong_gioi_han)
         FOR UPDATE`,
        params
    );
    return res.rows;
}

/**
 * Tạo đơn hàng (bán tại quầy hoặc đặt giao hàng) và trừ tồn kho theo nguyên tắc FEFO
 * trong một TRANSACTION an toàn đồng thời (SELECT ... FOR UPDATE).
 */
async function taoDonHangFEFO({
    loaiDon,
    khachHangId = null,
    nhanVienBanId = null,
    phuongThucThanhToan = "TIEN_MAT",
    nguoiNhan = null,
    soDienThoaiNhan = null,
    diaChiGiao = null,
    khungGioGiao = null,
    ngayGiaoDuKien = null,
    donViVanChuyen = "NOI_BO",
    khuyenMaiId = null,
    maVoucher = null,
    maVoucherPhiShip = null,
    ghiChu = null,
    items
}) {
    const danhSachHang = chuanHoaDanhSachHang(items);
    if (loaiDon === "GIAO_HANG") {
        if (!ngayGiaoDuKien || !/^\d{4}-\d{2}-\d{2}$/.test(ngayGiaoDuKien)) {
            throw httpError(400, "ngayGiaoDuKien phải theo định dạng YYYY-MM-DD");
        }
        if (!Object.prototype.hasOwnProperty.call(PHI_GIAO_HANG_THEO_DON_VI, donViVanChuyen)) {
            throw httpError(400, "donViVanChuyen không hợp lệ");
        }
    }

    const phiGiao = loaiDon === "TAI_QUAY"
        ? 0
        : roundMoney(PHI_GIAO_HANG_THEO_DON_VI[donViVanChuyen]);
    if (Number.isNaN(phiGiao) || phiGiao < 0) {
        throw httpError(400, "phiGiaoHang phải >= 0");
    }

    const client = await pool.connect();
    try {
        await client.query("BEGIN");

        const voucherCode = maVoucher == null ? "" : String(maVoucher).trim().toUpperCase();
        if (loaiDon === "GIAO_HANG" && khachHangId) {
            await client.query(
                "SELECT id FROM nguoi_dung WHERE id = $1 FOR UPDATE",
                [khachHangId]
            );
        }
        let voucherInfo = null;
        if (voucherCode) {
            if (!Object.prototype.hasOwnProperty.call(VOUCHER_RULES, voucherCode)) {
                throw httpError(400, "Mã voucher không hợp lệ");
            }
            const voucherRule = VOUCHER_RULES[voucherCode];
            if (loaiDon !== "GIAO_HANG" || !khachHangId) {
                throw httpError(400, "Voucher chỉ áp dụng cho khách đặt giao hàng");
            }
            if (khuyenMaiId !== null && khuyenMaiId !== undefined) {
                throw httpError(400, "Không thể cộng dồn voucher với khuyến mãi đơn hàng");
            }

            const donRes = await client.query(
                `SELECT
                    COUNT(*) FILTER (WHERE trang_thai <> 'DA_HUY')::int AS tong_don_hop_le,
                    COUNT(*) FILTER (
                        WHERE trang_thai <> 'DA_HUY'
                          AND ngay_dat >= date_trunc(
                                'month',
                                CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh'
                              ) AT TIME ZONE 'Asia/Ho_Chi_Minh'
                          AND ngay_dat < (
                                date_trunc(
                                    'month',
                                    CURRENT_TIMESTAMP AT TIME ZONE 'Asia/Ho_Chi_Minh'
                                ) + INTERVAL '1 month'
                              ) AT TIME ZONE 'Asia/Ho_Chi_Minh'
                    )::int AS don_hop_le_trong_thang
                 FROM don_hang
                 WHERE khach_hang_id = $1`,
                [khachHangId]
            );
            const tongDonHopLe = Number(donRes.rows[0].tong_don_hop_le);
            const donTrongThang = Number(donRes.rows[0].don_hop_le_trong_thang);

            let expectedVoucher = null;
            if (tongDonHopLe === 0) {
                expectedVoucher = { code: "NEW5", tyLe: 5 };
            } else if (donTrongThang >= 1 && donTrongThang <= 2) {
                expectedVoucher = { code: "LOYALTY_MONTH_5", tyLe: 5 };
            } else if (donTrongThang >= 3 && donTrongThang <= 5) {
                expectedVoucher = { code: "LOYALTY_SILVER_8", tyLe: 8 };
            } else if (donTrongThang >= 6) {
                expectedVoucher = { code: "LOYALTY_GOLD_10", tyLe: 10 };
            }

            if (!expectedVoucher || expectedVoucher.code !== voucherCode) {
                throw httpError(400, "Voucher không còn đủ điều kiện áp dụng");
            }
            voucherInfo = { code: voucherCode, tyLe: voucherRule.tyLe };
        }

        const chiTietDaXuLy = [];
        let tongTienHang = 0;
        let tongTienHangTruocGiam = 0;

        for (const item of danhSachHang) {
            // 1) Kiểm tra sản phẩm còn bán và lấy giá bán từ máy chủ
            const spRes = await client.query(
                `SELECT id, ten_san_pham, gia_ban, trang_thai
                 FROM san_pham WHERE id = $1`,
                [item.sanPhamId]
            );
            const sp = spRes.rows[0];
            if (!sp) {
                throw httpError(404, `Không tìm thấy sản phẩm ID ${item.sanPhamId}`);
            }
            if (sp.trang_thai !== "DANG_BAN") {
                throw httpError(400, `Sản phẩm "${sp.ten_san_pham}" hiện đã ngừng bán`);
            }

            // 2) Khóa các lô còn hàng, chưa hết hạn theo thứ tự han_su_dung tăng dần (FEFO)
            const loRes = await client.query(
                `SELECT id, ma_lo, so_luong_con, gia_nhap, han_su_dung
                 FROM lo_hang
                 WHERE san_pham_id = $1
                   AND trang_thai = 'CON_HANG'
                   AND so_luong_con > 0
                   AND han_su_dung >= CURRENT_DATE
                 ORDER BY han_su_dung ASC, id ASC
                 FOR UPDATE`,
                [item.sanPhamId]
            );

            const tongTon = loRes.rows.reduce((sum, lo) => sum + lo.so_luong_con, 0);
            if (tongTon < item.soLuong) {
                throw httpError(
                    400,
                    `Sản phẩm "${sp.ten_san_pham}" không đủ tồn kho (cần ${item.soLuong}, còn ${tongTon})`
                );
            }

            // 3) Trừ dần số lượng từ lô hạn gần nhất đến lô hạn xa hơn
            let canXuat = item.soLuong;
            const cacLoDaXuat = [];

            for (const lo of loRes.rows) {
                if (canXuat === 0) break;

                const soLuongXuat = Math.min(canXuat, lo.so_luong_con);
                const soLuongConMoi = lo.so_luong_con - soLuongXuat;
                const trangThaiMoi = soLuongConMoi === 0 ? "HET_HANG" : "CON_HANG";

                await client.query(
                    `UPDATE lo_hang
                     SET so_luong_con = $1, trang_thai = $2
                     WHERE id = $3`,
                    [soLuongConMoi, trangThaiMoi, lo.id]
                );

                const giaNhap = Number(lo.gia_nhap);
                cacLoDaXuat.push({
                    loHangId: lo.id,
                    maLo: lo.ma_lo,
                    hanSuDung: lo.han_su_dung,
                    soLuongXuat,
                    giaNhap,
                    thanhTienGiaVon: roundMoney(soLuongXuat * giaNhap)
                });

                canXuat -= soLuongXuat;
            }

            // 4) Tính tiền giảm giá tự động cho sản phẩm / lô cận hạn (nếu có khuyến mãi)
            const donGiaBan = Number(sp.gia_ban);
            const tienHangGoc = roundMoney(item.soLuong * donGiaBan);
            tongTienHangTruocGiam = roundMoney(
                tongTienHangTruocGiam + tienHangGoc
            );
            let kmApDungId = null;
            let tienGiam = 0;

            for (const loXuat of cacLoDaXuat) {
                const kmLo = await timKhuyenMaiHopLe(
                    client,
                    `pham_vi_ap_dung = 'LO_CAN_HAN' AND lo_hang_id = $1`,
                    [loXuat.loHangId]
                );
                if (kmLo.length > 0) {
                    const giamLo = tinhTienGiam(kmLo[0], roundMoney(loXuat.soLuongXuat * donGiaBan));
                    if (giamLo > 0) {
                        tienGiam = roundMoney(tienGiam + giamLo);
                        kmApDungId = kmLo[0].id;
                        await client.query(
                            `UPDATE khuyen_mai SET so_luong_da_dung = so_luong_da_dung + 1 WHERE id = $1`,
                            [kmLo[0].id]
                        );
                    }
                }
            }

            if (!kmApDungId) {
                const kmSp = await timKhuyenMaiHopLe(
                    client,
                    `pham_vi_ap_dung = 'SAN_PHAM' AND san_pham_id = $1`,
                    [item.sanPhamId]
                );
                if (kmSp.length > 0) {
                    tienGiam = tinhTienGiam(kmSp[0], tienHangGoc);
                    if (tienGiam > 0) {
                        kmApDungId = kmSp[0].id;
                        await client.query(
                            `UPDATE khuyen_mai SET so_luong_da_dung = so_luong_da_dung + 1 WHERE id = $1`,
                            [kmSp[0].id]
                        );
                    }
                }
            }

            tienGiam = Math.min(tienGiam, tienHangGoc);
            const thanhTien = roundMoney(tienHangGoc - tienGiam);
            tongTienHang = roundMoney(tongTienHang + thanhTien);

            chiTietDaXuLy.push({
                sanPhamId: item.sanPhamId,
                tenSanPham: sp.ten_san_pham,
                khuyenMaiId: kmApDungId,
                soLuong: item.soLuong,
                donGiaBan,
                tienGiam,
                thanhTien,
                cacLoDaXuat
            });
        }

        // 5) Áp dụng duy nhất một khuyến mãi toàn đơn hàng.
        let donKmId = null;
        let tienGiamGiaDon = 0;

        if (voucherInfo) {
            tienGiamGiaDon = Math.min(
                tongTienHang,
                Math.round((tongTienHang * voucherInfo.tyLe) / 100)
            );
        } else if (khuyenMaiId !== null && khuyenMaiId !== undefined) {
            const kmIdNum = parsePositiveInt(khuyenMaiId);
            if (!kmIdNum) throw httpError(400, "khuyenMaiId không hợp lệ");

            const kmDonList = await timKhuyenMaiHopLe(
                client,
                `id = $1 AND pham_vi_ap_dung = 'DON_HANG'`,
                [kmIdNum]
            );
            const kmDon = kmDonList[0];
            if (!kmDon) {
                throw httpError(400, "Mã khuyến mãi đơn hàng không tồn tại hoặc đã hết hiệu lực");
            }
            if (tongTienHang < Number(kmDon.don_hang_toi_thieu)) {
                throw httpError(
                    400,
                    `Đơn hàng tối thiểu phải đạt ${kmDon.don_hang_toi_thieu} để áp dụng khuyến mãi`
                );
            }

            tienGiamGiaDon = tinhTienGiam(kmDon, tongTienHang);
            donKmId = kmDon.id;

            await client.query(
                `UPDATE khuyen_mai SET so_luong_da_dung = so_luong_da_dung + 1 WHERE id = $1`,
                [kmDon.id]
            );
        }

        const shippingVoucherCode = maVoucherPhiShip == null
            ? ""
            : String(maVoucherPhiShip).trim().toUpperCase();
        let tienGiamPhiGiao = 0;
        if (shippingVoucherCode) {
            const shippingVoucher =
                VOUCHER_PHI_SHIP_RULES[shippingVoucherCode];
            const expectedVoucher =
                tongTienHangTruocGiam >=
                    VOUCHER_PHI_SHIP_RULES.FREESHIP20.tienToiThieu
                ? "FREESHIP20"
                : tongTienHangTruocGiam >=
                    VOUCHER_PHI_SHIP_RULES.FREESHIP15.tienToiThieu
                ? "FREESHIP15"
                : null;
            if (
                loaiDon !== "GIAO_HANG" ||
                !shippingVoucher ||
                tongTienHangTruocGiam < shippingVoucher.tienToiThieu ||
                shippingVoucherCode !== expectedVoucher
            ) {
                throw httpError(400, "Voucher phí vận chuyển không còn đủ điều kiện");
            }
            tienGiamPhiGiao = Math.min(phiGiao, shippingVoucher.giamToiDa);
        }

        const phiGiaoSauGiam = Math.max(0, phiGiao - tienGiamPhiGiao);
        const tongThanhToan = roundMoney(
            Math.max(0, tongTienHang - tienGiamGiaDon) + phiGiaoSauGiam
        );
        const trangThaiDon = loaiDon === "TAI_QUAY" ? "HOAN_THANH" : "CHO_XAC_NHAN";
        const trangThaiThanhToan = loaiDon === "TAI_QUAY" ? "DA_THANH_TOAN" : "CHUA_THANH_TOAN";
        const noteParts = [];
        const userNote = ghiChu == null
            ? ""
            : String(ghiChu)
                .replace(/\[VOUCHER(?:_RATE|_DISCOUNT)?=[^\]]*\]/gi, "")
                .replace(
                    /\[BH404_(?:SUBTOTAL|DISCOUNT|SHIPPING_FEE|SHIPPING_DISCOUNT|NET_SHIPPING_FEE|SHIPPING_VOUCHER|GRAND_TOTAL)=[^\]]*\]/gi,
                    ""
                )
                .trim();
        if (userNote) noteParts.push(userNote);
        if (voucherInfo) {
            noteParts.push(
                `[VOUCHER=${voucherInfo.code}]`,
                `[VOUCHER_RATE=${voucherInfo.tyLe}]`,
                `[VOUCHER_DISCOUNT=${tienGiamGiaDon}]`
            );
        }
        if (loaiDon === "GIAO_HANG") {
            noteParts.push(
                `[BH404_SUBTOTAL=${tongTienHang}]`,
                `[BH404_DISCOUNT=${tienGiamGiaDon}]`,
                `[BH404_SHIPPING_FEE=${phiGiao}]`,
                `[BH404_SHIPPING_DISCOUNT=${tienGiamPhiGiao}]`,
                `[BH404_NET_SHIPPING_FEE=${phiGiaoSauGiam}]`,
                `[BH404_GRAND_TOTAL=${tongThanhToan}]`
            );
            if (shippingVoucherCode) {
                noteParts.push(`[BH404_SHIPPING_VOUCHER=${shippingVoucherCode}]`);
            }
        }
        const ghiChuDonHang = noteParts.length ? noteParts.join(" · ") : null;

        // 6) Lưu bảng don_hang
        const donHangRes = await client.query(
            `WITH moi AS (
                 SELECT nextval(pg_get_serial_sequence('don_hang', 'id')) AS id
             )
             INSERT INTO don_hang (
                 id, ma_don_hang, khach_hang_id, nhan_vien_ban_id, khuyen_mai_id,
                 loai_don, trang_thai, phuong_thuc_thanh_toan, trang_thai_thanh_toan,
                 nguoi_nhan, so_dien_thoai_nhan, dia_chi_giao, ngay_giao_du_kien,
                 khung_gio_giao, don_vi_van_chuyen,
                 tong_tien_hang, tien_giam_gia, phi_giao_hang, tong_thanh_toan, ghi_chu
             )
             SELECT id, 'DH' || LPAD(id::text, 4, '0'), $1, $2, $3, $4, $5, $6, $7,
                    $8, $9, $10, $11, $12, $13, $14, $15, $16, $17, $18
             FROM moi
             RETURNING *`,
            [
                khachHangId,
                nhanVienBanId,
                donKmId,
                loaiDon,
                trangThaiDon,
                phuongThucThanhToan,
                trangThaiThanhToan,
                nguoiNhan,
                soDienThoaiNhan,
                diaChiGiao,
                loaiDon === "TAI_QUAY" ? null : ngayGiaoDuKien,
                khungGioGiao,
                loaiDon === "TAI_QUAY" ? "NOI_BO" : donViVanChuyen,
                tongTienHang,
                tienGiamGiaDon,
                phiGiaoSauGiam,
                tongThanhToan,
                ghiChuDonHang
            ]
        );
        const donHang = donHangRes.rows[0];

        // 7) Lưu chi_tiet_don và chi_tiet_don_lo (ghi lại giá nhập từng lô đã trừ)
        for (const ct of chiTietDaXuLy) {
            const ctdRes = await client.query(
                `INSERT INTO chi_tiet_don (
                     don_hang_id, san_pham_id, khuyen_mai_id, so_luong, don_gia_ban, tien_giam, thanh_tien
                 )
                 VALUES ($1, $2, $3, $4, $5, $6, $7)
                 RETURNING *`,
                [donHang.id, ct.sanPhamId, ct.khuyenMaiId, ct.soLuong, ct.donGiaBan, ct.tienGiam, ct.thanhTien]
            );
            const ctdId = ctdRes.rows[0].id;
            ct.id = ctdId;

            for (const loXuat of ct.cacLoDaXuat) {
                await client.query(
                    `INSERT INTO chi_tiet_don_lo (
                         chi_tiet_don_id, lo_hang_id, so_luong_xuat,
                         gia_nhap_tai_thoi_diem_ban, thanh_tien_gia_von
                     )
                     VALUES ($1, $2, $3, $4, $5)`,
                    [
                        ctdId,
                        loXuat.loHangId,
                        loXuat.soLuongXuat,
                        loXuat.giaNhap,
                        loXuat.thanhTienGiaVon
                    ]
                );
            }
        }

        await client.query(
            `INSERT INTO lich_su_don_hang (don_hang_id, trang_thai, ghi_chu)
             VALUES ($1, $2, $3)`,
            [donHang.id, trangThaiDon, "Đơn hàng được tạo"]
        );

        await client.query("COMMIT");
        return { donHang, chiTiet: chiTietDaXuLy };
    } catch (err) {
        await client.query("ROLLBACK");
        throw err;
    } finally {
        client.release();
    }
}

module.exports = { taoDonHangFEFO, parsePositiveInt };
