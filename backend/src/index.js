require("dotenv").config();

const express = require("express");
const app = express();

app.use(express.json());

const healthRoutes = require("./routes/health");
const errorHandler = require("./middleware/errorHandler");

const authRoutes = require("./routes/auth");
const loHangRoutes = require("./routes/lo-hang");
const canhBaoRoutes = require("./routes/canh-bao");

app.use("/health", healthRoutes);
app.use("/auth", authRoutes);
app.use("/lo-hang", loHangRoutes);
app.use("/canh-bao", canhBaoRoutes);

app.use(errorHandler);

const PORT = process.env.PORT || 3000;

app.listen(PORT, () => {
    console.log(`Server running on port ${PORT}`);
});
