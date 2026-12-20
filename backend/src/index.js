require("dotenv").config();

const express = require("express");
const app = express();

app.use(express.json());

const healthRoutes = require("./routes/health");
const errorHandler = require("./middleware/errorHandler");

const authRoutes = require("./routes/auth");
const loHangRoutes = require("./routes/lo-hang");
const canhBaoRoutes = require("./routes/canh-bao");
const banTaiQuayRoutes = require("./routes/ban-tai-quay");
const donHangRoutes = require("./routes/don-hang");
const kiemKeRoutes = require("./routes/kiem-ke");
const baoCaoLaiGopRoutes = require("./routes/bao-cao-lai-gop");
const uploadRoutes = require("./routes/upload");

app.use("/health", healthRoutes);
app.use("/auth", authRoutes);
app.use("/lo-hang", loHangRoutes);
app.use("/canh-bao", canhBaoRoutes);
app.use("/ban-tai-quay", banTaiQuayRoutes);
app.use("/don-hang", donHangRoutes);
app.use("/kiem-ke", kiemKeRoutes);
app.use("/bao-cao", baoCaoLaiGopRoutes);
app.use("/upload", uploadRoutes);
app.use("/danh-muc", require("./routes/danh-muc"));
app.use("/san-pham", require("./routes/san-pham"));
app.use("/nha-cung-cap", require("./routes/nha-cung-cap"));
app.use("/khuyen-mai", require("./routes/khuyen-mai"));
app.use("/mua-thuong-xuyen", require("./routes/mua-thuong-xuyen"));
app.use("/thong-bao", require("./routes/thong-bao"));
app.use("/bao-cao-thong-ke", require("./routes/bao-cao-thong-ke"));

app.use(errorHandler);

const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
