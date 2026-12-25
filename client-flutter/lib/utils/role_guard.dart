class StaffAccountNotAllowedException implements Exception {
  final String message;

  const StaffAccountNotAllowedException([
    this.message = 'Ứng dụng này chỉ dành cho khách hàng.',
  ]);

  @override
  String toString() => message;
}
 
class ClientRoleGuard {
  ClientRoleGuard._();

  static const Set<String> _blockedRoles = {
    'ADMIN',
    'SUPER_ADMIN',
    'QUAN_TRI',
    'QUAN_TRI_VIEN',
    'STAFF',
    'EMPLOYEE',
    'NHAN_VIEN',
    'MANAGER',
    'QUAN_LY',
    'OWNER',
    'SHOP_OWNER',
    'CHU_CUA_HANG',
    'ROLE_ADMIN',
    'ROLE_STAFF',
    'ROLE_MANAGER',
    'ROLE_OWNER',
  };

  static bool isBlockedStaffRole(dynamic rawRole) {
    final tokens = _extractRoleTokens(rawRole);
    for (final role in tokens) {
      if (_blockedRoles.contains(role)) return true;
      if (role.contains('ADMIN') ||
          role.contains('STAFF') ||
          role.contains('QUAN_TRI') ||
          role.contains('NHAN_VIEN') ||
          role.contains('MANAGER') ||
          role.contains('QUAN_LY')) {
        return true;
      }
    }
    return false;
  }

  static dynamic extractRoleFromPayload(dynamic payload) {
    if (payload is! Map) return null;
    final map = Map<String, dynamic>.from(payload);

    final directRole =
        map['vai_tro'] ??
        map['vaiTro'] ??
        map['role'] ??
        map['roles'] ??
        map['quyen'] ??
        map['authorities'];

    if (directRole != null) return directRole;

    final nested =
        map['user'] ?? map['nguoi_dung'] ?? map['nguoiDung'] ?? map['data'];
    if (nested is Map) return extractRoleFromPayload(nested);
    return null;
  }

  static List<String> _extractRoleTokens(dynamic raw) {
    if (raw == null) return const [];
    if (raw is String) {
      return raw
          .split(RegExp(r'[,;\s]+'))
          .map((e) => e.trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (raw is Iterable) {
      final out = <String>[];
      for (final item in raw) {
        out.addAll(_extractRoleTokens(item));
      }
      return out;
    }
    if (raw is Map) {
      final value =
          raw['code'] ??
          raw['name'] ??
          raw['role'] ??
          raw['authority'] ??
          raw['ten'];
      return _extractRoleTokens(value);
    }
    return [raw.toString().trim().toUpperCase()];
  }
}