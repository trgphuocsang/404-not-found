const express = require("express");
const path = require("path");
const multer = require("multer");
const { httpError } = require("../middleware/errorHandler");
const { xacThuc, phanQuyen } = require("../middleware/auth");

const router = express.Router();

const DINH_DANG_ANH_HOP_LE = {
    "image/jpeg": "jpg",
    "image/png": "png",
    "image/webp": "webp",
    "image/gif": "gif"
};

// Lưu tạm file vào RAM (tối đa 5MB) để đẩy thẳng sang Supabase Storage, không lưu ổ cứng Render
const uploadMiddleware = multer({
    storage: multer.memoryStorage(),
    limits: { fileSize: 5 * 1024 * 1024 },
    fileFilter: (req, file, cb) => {
        if (!DINH_DANG_ANH_HOP_LE[file.mimetype]) {
            return cb(httpError(400, "Chỉ hỗ trợ ảnh định dạng JPG, PNG, WEBP hoặc GIF"));
        }
        cb(null, true);
    }
});

// Bọc multer để bắt lỗi kích thước / sai field name và trả mã 400 rõ ràng
function nhanMotFile(req, res, next) {
    uploadMiddleware.single("file")(req, res, (err) => {
        if (!err) return next();
        if (err instanceof multer.MulterError) {
            if (err.code === "LIMIT_FILE_SIZE") {
                return next(httpError(400, "Kích thước ảnh tối đa 5MB"));
            }
            return next(httpError(400, `Lỗi tải file: ${err.message} (dùng field tên 'file')`));
        }
        next(err);
    });
}

// ---------- UPLOAD ẢNH SẢN PHẨM: POST /upload ----------
// Khóa Supabase Storage chỉ giữ ở biến môi trường backend (Render), không để trong app Android/Flutter.
router.post(
    "/",
    xacThuc,
    phanQuyen("CHU_CUA_HANG", "NHAN_VIEN_BAN_HANG"),
    nhanMotFile,
    async (req, res, next) => {
        try {
            if (!req.file) {
                throw httpError(400, "Vui lòng chọn file ảnh (form-data field tên 'file')");
            }

            const supabaseUrl = (process.env.SUPABASE_URL || "").replace(/\/+$/, "");
            const serviceKey = process.env.SUPABASE_SERVICE_ROLE_KEY || "";
            const bucket = process.env.SUPABASE_STORAGE_BUCKET || "san-pham";

            if (!supabaseUrl || !serviceKey) {
                throw new Error("Thiếu cấu hình SUPABASE_URL hoặc SUPABASE_SERVICE_ROLE_KEY");
            }

            const ext =
                DINH_DANG_ANH_HOP_LE[req.file.mimetype] ||
                path.extname(req.file.originalname).replace(".", "") ||
                "jpg";

            const thuMucRaw = String(req.body?.thuMuc || "san-pham").toLowerCase();
            const thuMuc = thuMucRaw.replace(/[^a-z0-9_-]/g, "") || "san-pham";
            const tenFile = `${Date.now()}-${Math.round(Math.random() * 1e6)}.${ext}`;
            const objectPath = `${thuMuc}/${tenFile}`;

            const uploadRes = await fetch(`${supabaseUrl}/storage/v1/object/${bucket}/${objectPath}`, {
                method: "POST",
                headers: {
                    Authorization: `Bearer ${serviceKey}`,
                    apikey: serviceKey,
                    "Content-Type": req.file.mimetype,
                    "x-upsert": "false"
                },
                body: req.file.buffer
            });

            if (!uploadRes.ok) {
                const chiTiet = await uploadRes.text();
                console.error("Supabase Storage upload failed:", uploadRes.status, chiTiet);
                throw httpError(502, "Không thể tải ảnh lên Supabase Storage");
            }

            const publicUrl = `${supabaseUrl}/storage/v1/object/public/${bucket}/${objectPath}`;
            res.status(201).json({
                url: publicUrl,
                path: objectPath,
                bucket
            });
        } catch (err) {
            next(err);
        }
    }
);

module.exports = router;
