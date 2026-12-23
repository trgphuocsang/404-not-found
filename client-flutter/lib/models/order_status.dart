enum OrderStatusStage {
  pending,
  preparing,
  delivering,
  delivered,
  cancelled,
  unknown,
}

OrderStatusStage orderStatusStage(Object? value) {
  final status = (value ?? '')
      .toString()
      .trim()
      .toUpperCase()
      .replaceAll(RegExp(r'[\s-]+'), '_');

  switch (status) {
    case 'CHO_XAC_NHAN':
    case 'DA_DAT':
    case 'PENDING':
    case 'NEW':
    case 'WAITING_CONFIRMATION':
    case 'CHỜ_XÁC_NHẬN':
    case 'ĐÃ_ĐẶT':
      return OrderStatusStage.pending;
    case 'DA_XAC_NHAN':
    case 'CHO_LAY_HANG':
    case 'DANG_CHUAN_BI':
    case 'CONFIRMED':
    case 'PREPARING':
    case 'PROCESSING':
    case 'WAITING_FOR_PICKUP':
    case 'READY_FOR_PICKUP':
    case 'CHO_DON_VI_VAN_CHUYEN_LAY_HANG':
    case 'CHỜ_LẤY_HÀNG':
    case 'CHỜ_ĐƠN_VỊ_VẬN_CHUYỂN_LẤY_HÀNG':
    case 'ĐÃ_XÁC_NHẬN':
    case 'ĐANG_CHUẨN_BỊ':
      return OrderStatusStage.preparing;
    case 'DANG_GIAO':
    case 'SHIPPING':
    case 'IN_TRANSIT':
    case 'OUT_FOR_DELIVERY':
    case 'ĐANG_GIAO':
      return OrderStatusStage.delivering;
    case 'HOAN_THANH':
    case 'HOAN_TAT':
    case 'DA_GIAO':
    case 'DELIVERED':
    case 'COMPLETED':
    case 'ĐÃ_GIAO':
    case 'HOÀN_TẤT':
      return OrderStatusStage.delivered;
    case 'DA_HUY':
    case 'CANCELLED':
    case 'CANCELED':
    case 'ĐÃ_HỦY':
      return OrderStatusStage.cancelled;
    default:
      return OrderStatusStage.unknown;
  }
}

String orderStatusLabel(Object? value) {
  switch (orderStatusStage(value)) {
    case OrderStatusStage.pending:
      return 'Đã đặt';
    case OrderStatusStage.preparing:
      return 'Đang chuẩn bị';
    case OrderStatusStage.delivering:
      return 'Đang giao';
    case OrderStatusStage.delivered:
      return 'Đã giao';
    case OrderStatusStage.cancelled:
      return 'Đã hủy';
    case OrderStatusStage.unknown:
      final status = (value ?? '').toString().trim();
      return status.isEmpty ? 'Không rõ' : status;
  }
}

String orderStatusMessage(Object? value) {
  switch (orderStatusStage(value)) {
    case OrderStatusStage.pending:
      return 'Đơn hàng đã được đặt';
    case OrderStatusStage.preparing:
      return 'Shop đã xác nhận đơn · Đang chuẩn bị hàng / Chờ đơn vị vận chuyển lấy hàng';
    case OrderStatusStage.delivering:
      return 'Đơn hàng đang được giao';
    case OrderStatusStage.delivered:
      return 'Đơn hàng đã giao';
    case OrderStatusStage.cancelled:
      return 'Đơn hàng đã hủy';
    case OrderStatusStage.unknown:
      return 'Đang cập nhật trạng thái đơn hàng';
  }
}

int orderStatusProgressIndex(Object? value) {
  switch (orderStatusStage(value)) {
    case OrderStatusStage.pending:
      return 0;
    case OrderStatusStage.preparing:
      return 1;
    case OrderStatusStage.delivering:
      return 2;
    case OrderStatusStage.delivered:
      return 3;
    case OrderStatusStage.cancelled:
    case OrderStatusStage.unknown:
      return -1;
  }
}
