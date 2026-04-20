import '../../../core/utils/extensions.dart';

/// Model for InstaPay accounts from OgsGetInstaPayAccountsCall
class InstaPayAccountModel {
  final String accountName;
  final String number;
  final String? url;

  const InstaPayAccountModel({
    required this.accountName,
    required this.number,
    this.url,
  });

  factory InstaPayAccountModel.fromJson(Map<String, dynamic> json) {
    return InstaPayAccountModel(
      accountName: json.safeGetString('account_name'),
      number: json.safeGetString('number'),
      url: json['url']?.toString(),
    );
  }

  /// Display string
  String get displayText => '$accountName - $number';
}
