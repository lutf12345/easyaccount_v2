/// How a customer pays (`payment_kind` in Postgres).
enum PaymentKind {
  cash('cash'),
  duitnowQr('duitnow_qr'),
  card('card'),
  bankTransfer('bank_transfer'),
  ewallet('ewallet');

  const PaymentKind(this.json);

  final String json;

  static PaymentKind? tryFromJson(Object? value) {
    for (final k in values) {
      if (k.json == value) return k;
    }
    return null;
  }

  String toJson() => json;
}

/// A row of `payment_methods`: a way customers pay and the account the money
/// lands in (cash drawer, bank, card settlement).
class PaymentMethodModel {
  const PaymentMethodModel({
    required this.id,
    required this.name,
    required this.kind,
    required this.accountId,
    this.isActive = true,
    this.sort = 0,
  });

  final String id;
  final String name;
  final PaymentKind kind;
  final String accountId;
  final bool isActive;
  final int sort;

  PaymentMethodModel copyWith({String? accountId, bool? isActive}) => PaymentMethodModel(
        id: id,
        name: name,
        kind: kind,
        accountId: accountId ?? this.accountId,
        isActive: isActive ?? this.isActive,
        sort: sort,
      );

  static PaymentMethodModel? fromJson(Map<String, dynamic> json) {
    final kind = PaymentKind.tryFromJson(json['kind']);
    final accountId = json['account_id'];
    if (kind == null || accountId is! String) return null;
    final sort = json['sort'];
    return PaymentMethodModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] is String ? json['name'] as String : '',
      kind: kind,
      accountId: accountId,
      isActive: json['is_active'] != false,
      sort: sort is int ? sort : 0,
    );
  }
}
