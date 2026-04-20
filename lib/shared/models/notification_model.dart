import 'package:cloud_firestore/cloud_firestore.dart';

/// Model for Firestore notification documents
class NotificationModel {
  final String? docId;
  final String title;
  final String content;
  final String? image;
  final DateTime time;
  final int studentId;
  final int? classId;
  final String? subject;
  final String? drName;
  final String? source;
  final bool read;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final String? uid;

  const NotificationModel({
    this.docId,
    required this.title,
    required this.content,
    this.image,
    required this.time,
    required this.studentId,
    this.classId,
    this.subject,
    this.drName,
    this.source,
    this.read = false,
    this.email,
    this.displayName,
    this.photoUrl,
    this.uid,
  });

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return NotificationModel(
      docId: doc.id,
      title: data['title']?.toString() ?? '',
      content: data['content']?.toString() ?? '',
      image: data['image']?.toString(),
      time: (data['time'] as Timestamp?)?.toDate() ?? DateTime.now(),
      studentId: int.tryParse(data['student_id']?.toString() ?? '') ?? 0,
      classId: int.tryParse(data['class_id']?.toString() ?? ''),
      subject: data['subject']?.toString(),
      drName: data['dr_name']?.toString(),
      source: data['source']?.toString(),
      read: data['read'] as bool? ?? false,
      email: data['email']?.toString(),
      displayName: data['display_name']?.toString(),
      photoUrl: data['photo_url']?.toString(),
      uid: data['uid']?.toString(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'title': title,
      'content': content,
      'image': image,
      'time': Timestamp.fromDate(time),
      'student_id': studentId,
      'class_id': classId,
      'subject': subject,
      'dr_name': drName,
      'source': source,
      'read': read,
      'email': email,
      'display_name': displayName,
      'photo_url': photoUrl,
      'uid': uid,
    };
  }

  /// Whether notification has an image
  bool get hasImage => image != null && image!.isNotEmpty;

  /// Whether notification is unread
  bool get isUnread => !read;
}
