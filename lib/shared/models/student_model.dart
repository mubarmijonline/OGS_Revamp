import '../../../core/utils/extensions.dart';

/// Model for student data returned from login and choose_student APIs
class StudentModel {
  final int studentId;
  final String name;
  final String mobile;
  final String email;
  final String educationalSystem;
  final String parentMobile;
  final int walletBalance;
  final String firstLetter;
  final String lastLetter;
  final String accountType;
  final String? prParentMobile;

  const StudentModel({
    required this.studentId,
    required this.name,
    required this.mobile,
    required this.email,
    required this.educationalSystem,
    required this.parentMobile,
    required this.walletBalance,
    required this.firstLetter,
    required this.lastLetter,
    required this.accountType,
    this.prParentMobile,
  });

  factory StudentModel.fromJson(Map<String, dynamic> json) {
    final name = json.safeGetString('name', json.safeGetString('student_name'));
    return StudentModel(
      studentId: json.safeGetInt('student_id', json.safeGetInt('id')),
      name: name,
      mobile: json.safeGetString('mobile', json.safeGetString('student_mobile')),
      email: json.safeGetString('email'),
      educationalSystem: json.safeGetString('educational_system'),
      parentMobile: json.safeGetString('parent_mobile'),
      walletBalance: json.safeGetInt('wallet_balance', json.safeGetInt('wallet')),
      firstLetter: name.isNotEmpty ? name[0].toUpperCase() : '?',
      lastLetter: name.split(' ').length > 1
          ? name.split(' ').last[0].toUpperCase()
          : '',
      accountType: json.safeGetString('account_type', 'student'),
      prParentMobile: json['pr_parent_mobile']?.toString(),
    );
  }

  /// Initials for avatar
  String get initials => '$firstLetter$lastLetter';

  /// Is parent account
  bool get isParent => accountType == 'parent';
}
