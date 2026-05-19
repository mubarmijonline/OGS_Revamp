import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../constants/route_names.dart';
import '../../shared/models/class_model.dart';
import '../../features/auth/presentation/welcome_screen.dart';
import '../../features/auth/presentation/login_screen.dart';
import '../../features/auth/presentation/whatsapp_otp_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/home/presentation/notifications_screen.dart';
import '../../features/home/presentation/recent_activity_screen.dart';
import '../../features/home/presentation/wallet_activity_screen.dart';
import '../../features/home/presentation/attendance_activity_screen.dart';
import '../../features/home/presentation/track_requests_screen.dart';
import '../../features/home/presentation/subject_activity_detail_screen.dart';
import '../../features/registration/presentation/registration_screen.dart';
import '../../features/registration/presentation/registration_request_screen.dart';
import '../../features/contact/presentation/contact_screen.dart';
import '../../features/contact/presentation/mubarmij_contact_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/profile/presentation/choose_student_screen.dart';
import '../../features/classes/presentation/class_details_screen.dart';
import '../../features/classes/presentation/attendance_transaction_screen.dart';
import '../../features/classes/presentation/universal_receipt_screen.dart';
import '../../features/classes/presentation/wallet_transaction_screen.dart';
import '../../features/classes/presentation/rating_screen.dart';
import '../../features/attendance/presentation/attendance_request_screen.dart';
import '../../features/wallet/presentation/wallet_request_screen.dart';
import '../../features/attendance/presentation/att_success_screen.dart';
import '../../features/wallet/presentation/wallet_success_screen.dart';
import '../../features/shared_results/presentation/success_screen.dart';
import '../../features/shared_results/presentation/failed_response_screen.dart';
import '../../features/home/presentation/force_update_screen.dart';
import '../../features/home/presentation/main_shell.dart';
import '../../features/instructors/presentation/instructor_list_screen.dart';
import '../../features/instructors/presentation/instructor_classes_screen.dart';
import '../../features/instructors/presentation/payment_request_screen.dart';
import '../../features/instructors/presentation/payment_request_list_screen.dart';
import '../../features/home/presentation/payments_screen.dart';
import '../../features/internal_system/presentation/internal_system_dashboard_screen.dart';
import '../../features/internal_system/presentation/internal_profile_screen.dart';
import '../../features/internal_system/presentation/internal_classes_screen.dart';
import '../../features/internal_system/presentation/internal_reg_requests_screen.dart';
import '../../features/internal_system/presentation/internal_reg_subjects_screen.dart';
import '../../features/internal_system/presentation/internal_att_requests_screen.dart';
import '../../features/internal_system/presentation/internal_att_subjects_screen.dart';
import '../../features/internal_system/presentation/internal_wallet_requests_screen.dart';
import '../../features/internal_system/presentation/internal_wallet_subjects_screen.dart';
import '../../features/internal_system/presentation/internal_payment_requests_screen.dart';
import '../../features/internal_system/presentation/internal_payment_subjects_screen.dart';
import '../../features/internal_system/presentation/internal_att_request_detail_screen.dart';
import '../../features/internal_system/presentation/internal_wallet_request_detail_screen.dart';
import '../../features/internal_system/presentation/internal_payment_request_detail_screen.dart';
import '../../features/internal_system/presentation/internal_reg_request_detail_screen.dart';

/// Global navigator key
final rootNavigatorKey = GlobalKey<NavigatorState>();
final _shellNavigatorHome = GlobalKey<NavigatorState>(debugLabel: 'shellHome');
final _shellNavigatorReg = GlobalKey<NavigatorState>(debugLabel: 'shellReg');
final _shellNavigatorInstructors = GlobalKey<NavigatorState>(debugLabel: 'shellInstructors');
final _shellNavigatorContact = GlobalKey<NavigatorState>(debugLabel: 'shellContact');
final _shellNavigatorProfile = GlobalKey<NavigatorState>(debugLabel: 'shellProfile');

/// GoRouter provider
final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RouteNames.welcome,
    debugLogDiagnostics: true,
    routes: [
      // Welcome / Splash
      GoRoute(
        path: RouteNames.welcome,
        name: 'welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),

      // Auth routes
      GoRoute(
        path: RouteNames.loginPage,
        name: 'loginPage',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: RouteNames.whatsappConfirm,
        name: 'whatsappConfirm',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return WhatsAppOTPScreen(
            mobile: extra['mobile'] as String? ?? '',
            accountType: extra['accountType'] as String? ?? 'student',
            registrationData: extra['registrationData'] as Map<String, dynamic>?,
            email: extra['email'] as String?,
            deliveryMethod: extra['deliveryMethod'] as String?,
          );
        },
      ),

      // Main shell with bottom navigation — uses indexedStack to preserve tab state
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            MainShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            navigatorKey: _shellNavigatorHome,
            routes: [
              GoRoute(
                path: RouteNames.homePage,
                name: 'homePage',
                builder: (context, state) => const HomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorInstructors,
            routes: [
              GoRoute(
                path: RouteNames.instructors,
                name: 'instructors',
                builder: (context, state) => const InstructorListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorReg,
            routes: [
              GoRoute(
                path: RouteNames.registration,
                name: 'registration',
                builder: (context, state) => const RegistrationScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorContact,
            routes: [
              GoRoute(
                path: RouteNames.contactUs,
                name: 'contactUs',
                builder: (context, state) => const ContactScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            navigatorKey: _shellNavigatorProfile,
            routes: [
              GoRoute(
                path: RouteNames.profile,
                name: 'profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // Class Details
      GoRoute(
        path: RouteNames.classDetails,
        name: 'classDetails',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return ClassDetailsScreen(
            classId: extra['classid'] as int? ?? 0,
            subject: extra['subject'] as String? ?? '',
            studentId: extra['studentid'] as int? ?? 0,
            drName: extra['drname'] as String? ?? '',
            wallet: extra['wallet'] as int? ?? 0,
            paymentType: extra['paymentType'] as String? ?? '',
            classFees: extra['classFees'] as num? ?? 0,
            totalPaid: extra['totalPaid'] as num? ?? 0,
            remaining: extra['remaining'] as int? ?? 0,
            refundAmount: extra['refundAmount'] as int? ?? 0,
            noGroups: extra['noGroups'] as int? ?? 1,
            showAttendanceButton: extra['showAttendanceButton'] as bool? ?? false,
            tempSessionPrice: extra['tempSessionPrice'] as int?,
            appointmentClassGroup: extra['appointmentClassGroup'] as String?,
            appointmentGroupId: extra['appointmentGroupId'] as int?,
            appointmentId: extra['appointmentId'] as int?,
            startTime: extra['startTime'] as String?,
            endTime: extra['endTime'] as String?,
            appointmentRoom: extra['appointmentRoom'] as String?,
          );
        },
      ),

      // Wallet Transaction
      GoRoute(
        path: RouteNames.walletTransaction,
        name: 'walletTransaction',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return WalletTransactionScreen(
            studentId: extra['studentId'] as int? ?? 0,
            classId: extra['classId'] as int? ?? 0,
            subject: extra['subject'] as String?,
            walletBalance: extra['walletBalance'] as int? ?? 0,
            drName: extra['drName'] as String? ?? '',
          );
        },
      ),

      // Attendance Transaction — receipt display with all 13 params
      GoRoute(
        path: RouteNames.attendanceTransaction,
        name: 'attendanceTransaction',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AttendanceTransactionScreen(
            attendanceId: extra['attendanceId'] as int? ?? 0,
            attendanceRequestId: extra['attendanceRequestId'] as int? ?? 0,
            nameSubject: extra['nameSubject'] as String? ?? '',
            moneyPaid: extra['moneyPaid'] as num? ?? 0,
            totalMoneyPaid: extra['totalMoneyPaid'] as num? ?? 0,
            educationalSystem: extra['educationalSystem'] as String? ?? '',
            date: extra['date'] as String? ?? '',
            time: extra['time'] as String? ?? '',
            addedBy: extra['addedBy'] as String? ?? '',
            expenses: extra['expenses'] as num? ?? 0,
            paymentType: extra['paymentType'] as String? ?? '',
            classGroup: extra['classGroup'] as String? ?? '',
            instructorName: extra['instructorName'] as String? ?? '',
            paymentMethod: extra['paymentMethod'] as String? ?? '',
            currency: extra['currency'] as String? ?? '',
            studentId: extra['studentId'] as int? ?? 0,
            classFees: extra['classFees'] as num? ?? 0,
          );
        },
      ),

      // Universal Receipt — fetches data from API by type + id
      GoRoute(
        path: RouteNames.universalReceipt,
        name: 'universalReceipt',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return UniversalReceiptScreen(
            receiptType: extra['receiptType'] as String? ?? '',
            recordId: extra['recordId'] as int? ?? 0,
          );
        },
      ),

      // Notifications
      GoRoute(
        path: RouteNames.notifications,
        name: 'notifications',
        builder: (context, state) => const NotificationsScreen(),
      ),

      // Recent Activity (legacy path — now opens Wallet Activity per revamp)
      GoRoute(
        path: RouteNames.recentActivity,
        name: 'recentActivity',
        builder: (context, state) => const WalletActivityScreen(),
      ),

      // Wallet Activity — grouped by subject, collapsible quick overview
      GoRoute(
        path: RouteNames.walletActivity,
        name: 'walletActivity',
        builder: (context, state) => const WalletActivityScreen(),
      ),

      // Attendance Activity — attendances + requests + add-money grouped
      GoRoute(
        path: RouteNames.attendanceActivity,
        name: 'attendanceActivity',
        builder: (context, state) => const AttendanceActivityScreen(),
      ),

      // Track Your Requests — attendance + wallet + payment requests grouped
      GoRoute(
        path: RouteNames.trackRequests,
        name: 'trackRequests',
        builder: (context, state) => const TrackRequestsScreen(),
      ),

      // Subject Activity Detail — "Show More" target
      GoRoute(
        path: RouteNames.subjectActivityDetail,
        name: 'subjectActivityDetail',
        builder: (context, state) {
          final args = state.extra as SubjectActivityDetailArgs;
          return SubjectActivityDetailScreen(args: args);
        },
      ),

      // Legacy Recent Activity Screen — kept reachable for any existing deep links
      GoRoute(
        path: '/_legacyRecentActivity',
        name: 'legacyRecentActivity',
        builder: (context, state) => const RecentActivityScreen(),
      ),

      // Rating
      GoRoute(
        path: RouteNames.ratingPage,
        name: 'ratingPage',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return RatingScreen(
            classId: extra['classId'] as int? ?? 0,
            studentId: extra['studentId'] as int? ?? 0,
            subject: extra['subject'] as String? ?? '',
            drName: extra['drName'] as String? ?? '',
          );
        },
      ),

      // Attendance Request
      GoRoute(
        path: RouteNames.attendanceRequest,
        name: 'attendanceRequest',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AttendanceRequestScreen(
            classId: extra['classId'] as int? ?? 0,
            studentId: extra['studentId'] as int? ?? 0,
            subject: extra['subject'] as String? ?? '',
            drName: extra['drName'] as String? ?? '',
            wallet: extra['wallet'] as int? ?? 0,
            paymentType: extra['paymentType'] as String? ?? '',
            classFees: extra['classFees'] as num? ?? 0,
            noGroups: extra['noGroups'] as int? ?? 1,
            classGroup: extra['classGroup'] as String? ?? extra['classgroup'] as String?,
            appointmentClassGroup: extra['appointmentClassGroup'] as String?,
            appointmentGroupId: extra['appointmentGroupId'] as int?,
            tempSessionPrice: extra['tempSessionPrice'] as int?,
            appointmentId: extra['appointmentId'] as int?,
            startTime: extra['startTime'] as String?,
            endTime: extra['endTime'] as String?,
            appointmentRoom: extra['appointmentRoom'] as String?,
            totalPaid: extra['totalPaid'] as int? ?? 0,
            remaining: extra['remaining'] as int? ?? 0,
            refundAmount: extra['refundAmount'] as int? ?? 0,
            classFeeTotal: extra['classFeeTotal'] as int? ?? 0,
          );
        },
      ),

      // Wallet Request
      GoRoute(
        path: RouteNames.walletRequest,
        name: 'walletRequest',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return WalletRequestScreen(
            classId: extra['classId'] as int? ?? 0,
            studentId: extra['studentId'] as int? ?? 0,
            subject: extra['subject'] as String? ?? '',
            drName: extra['drName'] as String? ?? '',
            paymentType: extra['paymentType'] as String? ?? 'session',
            walletBalance: extra['walletBalance'] as int? ?? 0,
          );
        },
      ),

      // Choose Student (parent)
      GoRoute(
        path: RouteNames.chooseStudent,
        name: 'chooseStudent',
        builder: (context, state) => const ChooseStudentScreen(),
      ),

      // Attendance Request List (legacy path — opens new Attendance Activity)
      GoRoute(
        path: RouteNames.attendanceRequestList,
        name: 'attendanceRequestList',
        builder: (context, state) => const AttendanceActivityScreen(),
      ),

      // Registration Request
      GoRoute(
        path: RouteNames.registerationRequest,
        name: 'registerationRequest',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is ClassModel) {
            return RegistrationRequestScreen(classModel: extra);
          }
          final map = extra as Map<String, dynamic>? ?? {};
          return RegistrationRequestScreen(
            classModel: map['classModel'] as ClassModel,
          );
        },
      ),

      // Success screens — Registration success uses generic SuccessScreen
      GoRoute(
        path: RouteNames.success,
        name: 'success',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return SuccessScreen(
            title: extra['title'] as String? ??
                'Registeration Request Submitted Successfully !',
            subtitle: extra['subtitle'] as String? ??
                'Your request has been submitted. You\'ll receive a notification once approved.',
            // Registration success goes back to Registration page
            destinationRoute: RouteNames.registration,
          );
        },
      ),
      GoRoute(
        path: RouteNames.attendanceSuccess,
        name: 'attendanceSuccess',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return AttSuccessScreen(
            subject: extra['subject'] as String?,
            message: extra['message'] as String?,
          );
        },
      ),
      GoRoute(
        path: RouteNames.walletSuccess,
        name: 'walletSuccess',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return WalletSuccessScreen(
            subject: extra['subject'] as String?,
            amount: extra['amount'] as String?,
          );
        },
      ),

      // Failed Response
      GoRoute(
        path: RouteNames.failedResponse,
        name: 'failedResponse',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return FailedResponseScreen(
            reason: extra['reason'] as String? ?? 'Something went wrong',
          );
        },
      ),

      // Mubarmij Contact
      GoRoute(
        path: RouteNames.mubarmijContact,
        name: 'mubarmijContact',
        builder: (context, state) => const MubarmijContactScreen(),
      ),

      // Instructor Classes
      GoRoute(
        path: RouteNames.instructorClasses,
        name: 'instructorClasses',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return InstructorClassesScreen(
            instructorId: extra['instructorId'] as int? ?? 0,
            instructorName: extra['instructorName'] as String? ?? '',
            studentId: extra['studentId'] as int? ?? 0,
          );
        },
      ),

      // Payment Request
      GoRoute(
        path: RouteNames.paymentRequest,
        name: 'paymentRequest',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>? ?? {};
          return PaymentRequestScreen(
            classId: extra['classId'] as int? ?? 0,
            studentId: extra['studentId'] as int? ?? 0,
            subject: extra['subject'] as String? ?? '',
            drName: extra['drName'] as String? ?? '',
          );
        },
      ),

      // Payment Request List
      GoRoute(
        path: RouteNames.paymentRequestList,
        name: 'paymentRequestList',
        builder: (context, state) => const PaymentRequestListScreen(),
      ),

      // Payments (student receipts)
      GoRoute(
        path: RouteNames.payments,
        name: 'payments',
        builder: (context, state) => const PaymentsScreen(),
      ),

      // Force Update
      GoRoute(
        path: RouteNames.forceUpdate,
        name: 'forceUpdate',
        builder: (context, state) => const ForceUpdateScreen(),
      ),

      // Internal System Dashboard
      GoRoute(
        path: RouteNames.internalDashboard,
        name: 'internalDashboard',
        builder: (context, state) => const InternalSystemDashboardScreen(),
      ),

      // Internal System Profile
      GoRoute(
        path: RouteNames.internalProfile,
        name: 'internalProfile',
        builder: (context, state) => const InternalProfileScreen(),
      ),

      // Internal — Classes Management
      GoRoute(
        path: RouteNames.internalClasses,
        name: 'internalClasses',
        builder: (context, state) => const InternalClassesScreen(),
      ),

      // Internal — Registration Subjects (pre-filter page)
      GoRoute(
        path: RouteNames.internalRegSubjects,
        name: 'internalRegSubjects',
        builder: (context, state) => const InternalRegSubjectsScreen(),
      ),

      // Internal — Registration Requests
      GoRoute(
        path: RouteNames.internalRegRequests,
        name: 'internalRegRequests',
        builder: (context, state) {
          final classId = state.extra as int?;
          return InternalRegRequestsScreen(classId: classId);
        },
      ),

      // Internal — Attendance Subjects (pre-filter page)
      GoRoute(
        path: RouteNames.internalAttSubjects,
        name: 'internalAttSubjects',
        builder: (context, state) => const InternalAttSubjectsScreen(),
      ),

      // Internal — Attendance Requests
      GoRoute(
        path: RouteNames.internalAttRequests,
        name: 'internalAttRequests',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return InternalAttRequestsScreen(
            classId: extra?['classId'] as int?,
            initialDate: extra?['date'] as String?,
            subjectName: extra?['subjectName'] as String?,
          );
        },
      ),

      // Internal — Wallet Subjects (pre-filter page)
      GoRoute(
        path: RouteNames.internalWalletSubjects,
        name: 'internalWalletSubjects',
        builder: (context, state) => const InternalWalletSubjectsScreen(),
      ),

      // Internal — Wallet Requests
      GoRoute(
        path: RouteNames.internalWalletRequests,
        name: 'internalWalletRequests',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return InternalWalletRequestsScreen(
            classId: extra?['classId'] as int?,
            initialDate: extra?['date'] as String?,
            subjectName: extra?['subjectName'] as String?,
          );
        },
      ),

      // Internal — Payment Subjects (pre-filter page)
      GoRoute(
        path: RouteNames.internalPaymentSubjects,
        name: 'internalPaymentSubjects',
        builder: (context, state) => const InternalPaymentSubjectsScreen(),
      ),

      // Internal — Payment Requests
      GoRoute(
        path: RouteNames.internalPaymentRequests,
        name: 'internalPaymentRequests',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          return InternalPaymentRequestsScreen(
            classId: extra?['classId'] as int?,
            initialDate: extra?['date'] as String?,
            subjectName: extra?['subjectName'] as String?,
          );
        },
      ),

      // Internal — Attendance Request Detail
      GoRoute(
        path: RouteNames.internalAttRequestDetail,
        name: 'internalAttRequestDetail',
        builder: (context, state) {
          final req = state.extra as Map<String, dynamic>;
          return InternalAttRequestDetailScreen(request: req);
        },
      ),

      // Internal — Wallet Request Detail
      GoRoute(
        path: RouteNames.internalWalletRequestDetail,
        name: 'internalWalletRequestDetail',
        builder: (context, state) {
          final req = state.extra as Map<String, dynamic>;
          return InternalWalletRequestDetailScreen(request: req);
        },
      ),

      // Internal — Payment Request Detail
      GoRoute(
        path: RouteNames.internalPaymentRequestDetail,
        name: 'internalPaymentRequestDetail',
        builder: (context, state) {
          final req = state.extra as Map<String, dynamic>;
          return InternalPaymentRequestDetailScreen(request: req);
        },
      ),

      // Internal — Registration Request Detail
      GoRoute(
        path: RouteNames.internalRegRequestDetail,
        name: 'internalRegRequestDetail',
        builder: (context, state) {
          final req = state.extra as Map<String, dynamic>;
          return InternalRegRequestDetailScreen(request: req);
        },
      ),
    ],

    // Error page
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              'Page not found',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(state.error.toString()),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => context.go(RouteNames.homePage),
              child: const Text('Go Home'),
            ),
          ],
        ),
      ),
    ),
  );
});
