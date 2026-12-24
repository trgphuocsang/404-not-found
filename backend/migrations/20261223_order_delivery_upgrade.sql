ALTER TABLE don_hang
    ADD COLUMN IF NOT EXISTS ngay_giao_du_kien DATE,
    ADD COLUMN IF NOT EXISTS don_vi_van_chuyen TEXT NOT NULL DEFAULT 'NOI_BO',
    ADD COLUMN IF NOT EXISTS ly_do_huy TEXT;

ALTER TABLE chi_tiet_don
    ADD COLUMN IF NOT EXISTS trang_thai TEXT NOT NULL DEFAULT 'HOAT_DONG',
    ADD COLUMN IF NOT EXISTS ly_do_huy TEXT;

CREATE TABLE IF NOT EXISTS lich_su_don_hang (
    id BIGSERIAL PRIMARY KEY,
    don_hang_id INTEGER NOT NULL REFERENCES don_hang(id) ON DELETE CASCADE,
    trang_thai TEXT NOT NULL,
    ghi_chu TEXT,
    thoi_diem TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_lich_su_don_hang_order_time
    ON lich_su_don_hang (don_hang_id, thoi_diem);

INSERT INTO lich_su_don_hang (don_hang_id, trang_thai, ghi_chu, thoi_diem)
SELECT dh.id, dh.trang_thai, 'Trạng thái hiện tại khi khởi tạo lịch sử',
       COALESCE(dh.ngay_cap_nhat, dh.ngay_dat, CURRENT_TIMESTAMP)
FROM don_hang dh
WHERE NOT EXISTS (
    SELECT 1
    FROM lich_su_don_hang ls
    WHERE ls.don_hang_id = dh.id
);
