/// Where a registration stands. Only [approved] may sign in.
enum RegistrationStatus {
  pending('Waiting for approval'),
  approved('Active'),
  rejected('Rejected'),
  suspended('Suspended');

  const RegistrationStatus(this.label);

  final String label;
}

/// What a new user, or the admin on their behalf, fills in.
class ShopApplication {
  ShopApplication({
    required String ownerName,
    required String email,
    required String phone,
    required String shopName,
    String registrationNo = '',
    String address = '',
  })  : ownerName = ownerName.trim(),
        email = email.trim().toLowerCase(),
        phone = phone.trim(),
        shopName = shopName.trim(),
        registrationNo = registrationNo.trim(),
        address = address.trim();

  final String ownerName;
  final String email;
  final String phone;
  final String shopName;

  /// SSM number; optional.
  final String registrationNo;
  final String address;

  static final _email = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static final _phone = RegExp(r'^\+?[0-9][0-9 \-]{6,18}$');

  /// Problems by field, empty when it can be sent.
  Map<String, String> validate() => {
        if (ownerName.isEmpty || ownerName.length > 120) 'ownerName': 'Enter a name.',
        if (!_email.hasMatch(email)) 'email': 'Enter an email address, such as name@shop.com.',
        if (!_phone.hasMatch(phone)) 'phone': 'Enter a phone number, such as 012-345 6789.',
        if (shopName.isEmpty || shopName.length > 120) 'shopName': 'Enter the shop name.',
      };
}

/// A person and the shop they own, from request to approval.
class ShopRegistration {
  const ShopRegistration({
    required this.id,
    required this.application,
    required this.status,
    required this.requestedAt,
    required this.userId,
    this.shopId,
    this.decidedAt,
    this.reason = '',
  });

  final String id;
  final ShopApplication application;
  final RegistrationStatus status;
  final DateTime requestedAt;
  final String userId;

  /// Set once the shop has been created, which is on approval.
  final String? shopId;
  final DateTime? decidedAt;

  /// Why it was rejected or suspended. The applicant sees it.
  final String reason;
}

class RegistrationException implements Exception {
  const RegistrationException(this.message);

  final String message;

  @override
  String toString() => message;
}
