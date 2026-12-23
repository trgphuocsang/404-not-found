const { httpError } = require("../middleware/errorHandler");

const REGEX_NGAY = /^\d{4}-\d{2}-\d{2}$/;
const VN_OFFSET_MS = 7 * 60 * 60 * 1000;

function formatVnIso(date) {
    const shifted = new Date(date.getTime() + VN_OFFSET_MS);
    return shifted.toISOString().replace("Z", "+07:00");
}

function parseVnDate(raw, endOfDay) {
    const str = String(raw).trim();
    if (!REGEX_NGAY.test(str)) {
        throw httpError(400, "Định dạng ngày tu/den không hợp lệ (dùng YYYY-MM-DD)");
    }
    const iso = `${str}T${endOfDay ? "23:59:59.999" : "00:00:00.000"}+07:00`;
    const parsed = new Date(iso);
    if (Number.isNaN(parsed.getTime())) {
        throw httpError(400, "Định dạng ngày tu/den không hợp lệ (dùng YYYY-MM-DD)");
    }
    return { date: parsed, iso };
}

/**
 * Đọc khoảng thời gian từ query (?tu=&den= hoặc ?tuNgay=&denNgay=) theo giờ Việt Nam (+07:00).
 * Trả về chuỗi ISO kèm +07:00 để PostgreSQL lọc chính xác và app Android cắt 10 ký tự đầu đúng ngày.
 */
function docKhoangThoiGian(query = {}, soNgayMacDinh = 30) {
    const tuRaw = query.tu ?? query.tuNgay;
    const denRaw = query.den ?? query.denNgay;

    const coTu = tuRaw !== undefined && String(tuRaw).trim() !== "";
    const coDen = denRaw !== undefined && String(denRaw).trim() !== "";

    const denObj = coDen
        ? parseVnDate(denRaw, true)
        : (() => {
              const now = new Date();
              return { date: now, iso: formatVnIso(now) };
          })();

    const tuObj = coTu
        ? parseVnDate(tuRaw, false)
        : (() => {
              const start = new Date(denObj.date.getTime() - soNgayMacDinh * 86400000);
              return { date: start, iso: formatVnIso(start) };
          })();

    if (tuObj.date > denObj.date) {
        throw httpError(400, "Ngày bắt đầu (tu) phải nhỏ hơn hoặc bằng ngày kết thúc (den)");
    }

    return { tu: tuObj.iso, den: denObj.iso };
}

module.exports = { docKhoangThoiGian };
