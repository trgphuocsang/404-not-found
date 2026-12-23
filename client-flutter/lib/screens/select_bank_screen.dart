import 'package:flutter/material.dart';

class BankOption {
  final String code;
  final String name;
  final String fullName;
  final Color badgeColor;

  const BankOption({
    required this.code,
    required this.name,
    required this.fullName,
    required this.badgeColor,
  });
}

const availableBanks = <BankOption>[
  BankOption(
    code: 'VCB',
    name: 'Vietcombank',
    fullName: 'NH TMCP Ngoại Thương Việt Nam',
    badgeColor: Color(0xFF00897B),
  ),
  BankOption(
    code: 'MB',
    name: 'MB',
    fullName: 'NH TMCP Quân Đội',
    badgeColor: Color(0xFF1565C0),
  ),
  BankOption(
    code: 'BIDV',
    name: 'BIDV',
    fullName: 'NH TMCP Đầu Tư và Phát Triển Việt Nam',
    badgeColor: Color(0xFF1976D2),
  ),
  BankOption(
    code: 'CTG',
    name: 'Vietinbank',
    fullName: 'NH TMCP Công Thương Việt Nam',
    badgeColor: Color(0xFF3949AB),
  ),
  BankOption(
    code: 'TCB',
    name: 'Techcombank',
    fullName: 'NH TMCP Kỹ Thương Việt Nam',
    badgeColor: Color(0xFFD84315),
  ),
  BankOption(
    code: 'AGR',
    name: 'Agribank',
    fullName: 'NH Nông Nghiệp và Phát Triển Nông Thôn',
    badgeColor: Color(0xFF2E7D32),
  ),
  BankOption(
    code: 'STB',
    name: 'Sacombank',
    fullName: 'NH TMCP Sài Gòn Thương Tín',
    badgeColor: Color(0xFFEF6C00),
  ),
  BankOption(
    code: 'ACB',
    name: 'ACB',
    fullName: 'NH TMCP Á Châu',
    badgeColor: Color(0xFF0277BD),
  ),
  BankOption(
    code: 'VPB',
    name: 'VPBank',
    fullName: 'NH TMCP Việt Nam Thịnh Vượng',
    badgeColor: Color(0xFF43A047),
  ),
  BankOption(
    code: 'TPB',
    name: 'TPBank',
    fullName: 'NH TMCP Tiên Phong',
    badgeColor: Color(0xFF7B1FA2),
  ),
  BankOption(
    code: 'ABB',
    name: 'ABBank',
    fullName: 'NH TMCP An Bình',
    badgeColor: Color(0xFF00838F),
  ),
];

class SelectBankScreen extends StatefulWidget {
  final BankOption? selectedBank;

  const SelectBankScreen({super.key, this.selectedBank});

  @override
  State<SelectBankScreen> createState() => _SelectBankScreenState();
}

class _SelectBankScreenState extends State<SelectBankScreen> {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);

  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalizedQuery = _query.trim().toLowerCase();
    final banks = availableBanks.where((bank) {
      return bank.name.toLowerCase().contains(normalizedQuery) ||
          bank.code.toLowerCase().contains(normalizedQuery) ||
          bank.fullName.toLowerCase().contains(normalizedQuery);
    }).toList();

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Chọn ngân hàng'),
        backgroundColor: _background,
        foregroundColor: Colors.black87,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Tìm kiếm ngân hàng',
                prefixIcon: const Icon(Icons.search, color: _accent),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: banks.isEmpty
                ? const Center(child: Text('Không tìm thấy ngân hàng phù hợp.'))
                : ListView.separated(
                    itemCount: banks.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 76),
                    itemBuilder: (context, index) {
                      final bank = banks[index];
                      final isSelected = widget.selectedBank?.code == bank.code;
                      return Material(
                        color: Colors.white,
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: bank.badgeColor,
                            child: Text(
                              bank.code.length > 3
                                  ? bank.code.substring(0, 3)
                                  : bank.code,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          title: Text(bank.name),
                          subtitle: Text('${bank.code} · ${bank.fullName}'),
                          trailing: isSelected
                              ? const Icon(Icons.check_circle, color: _accent)
                              : const Icon(Icons.chevron_right),
                          onTap: () => Navigator.pop(context, bank),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
