import '../../../core/utils/extensions.dart';

/// Model for class data returned by multiple APIs (shared 23-field schema + extras)
class ClassModel {
  // Shared 23-field schema
  final int classId;
  final String drName;
  final String subject;
  final num budget;
  final int countStudent;
  final String educationalSystem;
  final String date;
  final String time;
  final String drMobile;
  final String nameSubject;
  final num perValue;
  final num centerShare;
  final num instractorShare;
  final String addedBy;
  final String paymentType;
  final int noGroups;
  final String instructorName;
  final int instructorId;
  final String details;
  final int disappear;
  final String code;
  final int appear;
  final String? requestStatus;
  final String? reason;

  // API 11 (RegisteredClasses) & API 12 (AttendanceClasses) extra fields
  final String displayName;
  final int studentId;
  final String classGroup;
  final int attendanceCount;
  final int classFees;
  final int totalPaid;
  final int remaining;
  final int refundAmount;
  final String appointmentDate;
  final String appointmentTime;
  final String startTime;
  final String endTime;
  final String appointmentStart;
  final String appointmentEnd;
  final String appointmentRoom;
  final String appointmentClassGroup;
  final int appointmentGroupId;
  final int? tempSessionPrice;
  final int appointmentId;
  final String attendanceStatus;
  final String? todayRequestStatus;

  // API 14 (OpenedRegistration) extra fields
  final String extraDetails;
  final int minClassFees;

  // API 15 (RequestStatus) extra fields
  final int pendingRegisterationId;
  final num transactionAmount;
  final String requestDate;
  final String approvedDate;

  const ClassModel({
    required this.classId,
    required this.drName,
    required this.subject,
    required this.budget,
    required this.countStudent,
    required this.educationalSystem,
    required this.date,
    required this.time,
    required this.drMobile,
    required this.nameSubject,
    required this.perValue,
    required this.centerShare,
    required this.instractorShare,
    required this.addedBy,
    required this.paymentType,
    required this.noGroups,
    required this.instructorName,
    required this.instructorId,
    required this.details,
    required this.disappear,
    required this.code,
    required this.appear,
    this.requestStatus,
    this.reason,
    this.displayName = '',
    this.studentId = 0,
    this.classGroup = '',
    this.attendanceCount = 0,
    this.classFees = 0,
    this.totalPaid = 0,
    this.remaining = 0,
    this.refundAmount = 0,
    this.appointmentDate = '',
    this.appointmentTime = '',
    this.startTime = '',
    this.endTime = '',
    this.appointmentStart = '',
    this.appointmentEnd = '',
    this.appointmentRoom = '',
    this.appointmentClassGroup = '',
    this.appointmentGroupId = 0,
    this.tempSessionPrice,
    this.appointmentId = 0,
    this.attendanceStatus = '',
    this.todayRequestStatus,
    this.extraDetails = '',
    this.minClassFees = 0,
    this.pendingRegisterationId = 0,
    this.transactionAmount = 0,
    this.requestDate = '',
    this.approvedDate = '',
  });

  factory ClassModel.fromJson(Map<String, dynamic> json) {
    return ClassModel(
      classId: json.safeGetInt('class_id'),
      drName: json.safeGetString('dr_name'),
      subject: json.safeGetString('subject'),
      budget: json.safeGetDouble('budget'),
      countStudent: json.safeGetInt('count_student'),
      educationalSystem: json.safeGetString('educational_system'),
      date: json.safeGetString('date'),
      time: json.safeGetString('time'),
      drMobile: json.safeGetString('dr_mobile'),
      nameSubject: json.safeGetString('name_subject'),
      perValue: json.safeGetDouble('per_value'),
      centerShare: json.safeGetDouble('center_share'),
      instractorShare: json.safeGetDouble('instractor_share'),
      addedBy: json.safeGetString('added_by'),
      paymentType: json.safeGetString('payment_type'),
      noGroups: json.safeGetInt('no_groups'),
      instructorName: json.safeGetString('instructor_name'),
      instructorId: json.safeGetInt('instructor_id'),
      details: json.safeGetString('details'),
      disappear: json.safeGetInt('disappear'),
      code: json.safeGetString('code'),
      appear: json.safeGetInt('appear'),
      requestStatus: json['request_status']?.toString(),
      reason: json['reason']?.toString(),
      displayName: json.safeGetString('display_name'),
      studentId: json.safeGetInt('student_id'),
      classGroup: json.safeGetString('class_group'),
      attendanceCount: json.safeGetInt('attendance_count'),
      classFees: json.safeGetInt('class_fees'),
      totalPaid: json.safeGetInt('total_paid'),
      remaining: json.safeGetInt('remaining'),
      refundAmount: json.safeGetInt('refund_amount'),
      appointmentDate: json.safeGetString('appointment_date'),
      appointmentTime: json.safeGetString('appointment_time'),
      startTime: json.safeGetString('start_time'),
      endTime: json.safeGetString('end_time'),
      appointmentStart: json.safeGetString('appointment_start'),
      appointmentEnd: json.safeGetString('appointment_end'),
      appointmentRoom: json.safeGetString('appointment_room'),
      appointmentClassGroup: json.safeGetString('appointment_class_group'),
      appointmentGroupId: json.safeGetInt('appointment_group_id'),
      tempSessionPrice: json['temp_session_price'] != null
          ? json.safeGetInt('temp_session_price')
          : null,
      appointmentId: json.safeGetInt('appointment_id'),
      attendanceStatus: json.safeGetString('attendance_status'),
      todayRequestStatus: json['today_request_status']?.toString(),
      extraDetails: json.safeGetString('extra_details'),
      minClassFees: json.safeGetInt('min_class_fees'),
      pendingRegisterationId: json.safeGetInt('pending_registeration_id'),
      transactionAmount: json.safeGetDouble('transaction_amount'),
      requestDate: json.safeGetString('request_date'),
      approvedDate: json.safeGetString('approved_date'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'class_id': classId,
      'dr_name': drName,
      'subject': subject,
      'budget': budget,
      'count_student': countStudent,
      'educational_system': educationalSystem,
      'date': date,
      'time': time,
      'dr_mobile': drMobile,
      'name_subject': nameSubject,
      'per_value': perValue,
      'center_share': centerShare,
      'instractor_share': instractorShare,
      'added_by': addedBy,
      'payment_type': paymentType,
      'no_groups': noGroups,
      'instructor_name': instructorName,
      'instructor_id': instructorId,
      'details': details,
      'disappear': disappear,
      'code': code,
      'appear': appear,
      'request_status': requestStatus,
      'reason': reason,
      'display_name': displayName,
      'student_id': studentId,
      'class_group': classGroup,
      'attendance_count': attendanceCount,
      'class_fees': classFees,
      'total_paid': totalPaid,
      'remaining': remaining,
      'refund_amount': refundAmount,
      'appointment_date': appointmentDate,
      'appointment_time': appointmentTime,
      'start_time': startTime,
      'end_time': endTime,
      'appointment_start': appointmentStart,
      'appointment_end': appointmentEnd,
      'appointment_room': appointmentRoom,
      'appointment_class_group': appointmentClassGroup,
      'appointment_group_id': appointmentGroupId,
      'temp_session_price': tempSessionPrice,
      'appointment_id': appointmentId,
      'attendance_status': attendanceStatus,
      'today_request_status': todayRequestStatus,
      'extra_details': extraDetails,
      'min_class_fees': minClassFees,
      'pending_registeration_id': pendingRegisterationId,
      'transaction_amount': transactionAmount,
      'request_date': requestDate,
      'approved_date': approvedDate,
    };
  }

  /// Get formatted fees display — prefer classFees (registered classes API),
  /// fall back to budget (registration/open API)
  String get feesDisplay {
    if (classFees > 0) return 'EGP $classFees';
    if (budget > 0) return 'EGP ${budget.toStringAsFixed(0)}';
    return 'EGP 0';
  }

  /// Get groups display  
  String get groupsDisplay => noGroups > 1 ? '$noGroups Groups' : '1 Group';

  /// Get the effective display name (displayName from API or fall back to subject)
  String get effectiveDisplayName =>
      displayName.isNotEmpty ? displayName : subject;

  /// Get the effective session price — temp_session_price overrides class_fees when present
  int get effectiveSessionPrice => tempSessionPrice ?? classFees;

  /// Copy this model with selected fields overridden
  ClassModel copyWith({
    int? classId,
    String? drName,
    String? subject,
    num? budget,
    int? countStudent,
    String? educationalSystem,
    String? date,
    String? time,
    String? drMobile,
    String? nameSubject,
    num? perValue,
    num? centerShare,
    num? instractorShare,
    String? addedBy,
    String? paymentType,
    int? noGroups,
    String? instructorName,
    int? instructorId,
    String? details,
    int? disappear,
    String? code,
    int? appear,
    String? requestStatus,
    String? reason,
    String? displayName,
    int? studentId,
    String? classGroup,
    int? attendanceCount,
    int? classFees,
    int? totalPaid,
    int? remaining,
    int? refundAmount,
    String? appointmentDate,
    String? appointmentTime,
    String? startTime,
    String? endTime,
    String? appointmentStart,
    String? appointmentEnd,
    String? appointmentRoom,
    String? appointmentClassGroup,
    int? appointmentGroupId,
    int? tempSessionPrice,
    int? appointmentId,
    String? attendanceStatus,
    String? todayRequestStatus,
    String? extraDetails,
    int? minClassFees,
    int? pendingRegisterationId,
    num? transactionAmount,
    String? requestDate,
    String? approvedDate,
  }) {
    return ClassModel(
      classId: classId ?? this.classId,
      drName: drName ?? this.drName,
      subject: subject ?? this.subject,
      budget: budget ?? this.budget,
      countStudent: countStudent ?? this.countStudent,
      educationalSystem: educationalSystem ?? this.educationalSystem,
      date: date ?? this.date,
      time: time ?? this.time,
      drMobile: drMobile ?? this.drMobile,
      nameSubject: nameSubject ?? this.nameSubject,
      perValue: perValue ?? this.perValue,
      centerShare: centerShare ?? this.centerShare,
      instractorShare: instractorShare ?? this.instractorShare,
      addedBy: addedBy ?? this.addedBy,
      paymentType: paymentType ?? this.paymentType,
      noGroups: noGroups ?? this.noGroups,
      instructorName: instructorName ?? this.instructorName,
      instructorId: instructorId ?? this.instructorId,
      details: details ?? this.details,
      disappear: disappear ?? this.disappear,
      code: code ?? this.code,
      appear: appear ?? this.appear,
      requestStatus: requestStatus ?? this.requestStatus,
      reason: reason ?? this.reason,
      displayName: displayName ?? this.displayName,
      studentId: studentId ?? this.studentId,
      classGroup: classGroup ?? this.classGroup,
      attendanceCount: attendanceCount ?? this.attendanceCount,
      classFees: classFees ?? this.classFees,
      totalPaid: totalPaid ?? this.totalPaid,
      remaining: remaining ?? this.remaining,
      refundAmount: refundAmount ?? this.refundAmount,
      appointmentDate: appointmentDate ?? this.appointmentDate,
      appointmentTime: appointmentTime ?? this.appointmentTime,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      appointmentStart: appointmentStart ?? this.appointmentStart,
      appointmentEnd: appointmentEnd ?? this.appointmentEnd,
      appointmentRoom: appointmentRoom ?? this.appointmentRoom,
      appointmentClassGroup: appointmentClassGroup ?? this.appointmentClassGroup,
      appointmentGroupId: appointmentGroupId ?? this.appointmentGroupId,
      tempSessionPrice: tempSessionPrice ?? this.tempSessionPrice,
      appointmentId: appointmentId ?? this.appointmentId,
      attendanceStatus: attendanceStatus ?? this.attendanceStatus,
      todayRequestStatus: todayRequestStatus ?? this.todayRequestStatus,
      extraDetails: extraDetails ?? this.extraDetails,
      minClassFees: minClassFees ?? this.minClassFees,
      pendingRegisterationId: pendingRegisterationId ?? this.pendingRegisterationId,
      transactionAmount: transactionAmount ?? this.transactionAmount,
      requestDate: requestDate ?? this.requestDate,
      approvedDate: approvedDate ?? this.approvedDate,
    );
  }
}
