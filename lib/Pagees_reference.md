## All Page Parameters Reference

All navigation uses GoRouter via `FFRoute`. Parameters are passed as **query parameters** (serialized via `serializeParam()`) and extracted in routes via `params.getParam()`. The `allParams` map merges `pathParameters`, `uri.queryParameters`, and `extraMap`.

### Pages WITHOUT Parameters (13 pages)

| # | Widget | routeName | routePath | NavBar Tab |
|---|--------|-----------|-----------|------------|
| 1 | `LoginPageWidget` | `'loginPage'` | `'/loginPage'` | — |
| 2 | `WelcomeWidget` | `'Welcome'` | `'/welcome'` | — |
| 3 | `HomePageWidget` | `'HomePage'` | `'/homePage'` | Yes |
| 4 | `RegestrationWidget` | `'Regestration'` | `'/regestration'` | Yes |
| 5 | `ProfileWidget` | `'profile'` | `'/profile'` | Yes |
| 6 | `ContactUsWidget` | `'ContactUs'` | `'/contactUs'` | Yes |
| 7 | `NotificationsWidget` | `'Notifications'` | `'/notifications'` | — |
| 8 | `SuccWidget` | `'Succ'` | `'/succ'` | — |
| 9 | `AttSuccPageWidget` | `'AttSuccPage'` | `'/attSuccPage'` | — |
| 10 | `WalletSuccPageWidget` | `'walletSuccPage'` | `'/walletSuccPage'` | — |
| 11 | `ChooseStudentWidget` | `'chooseStudent'` | `'/chooseStudent'` | — |
| 12 | `MubarmijContactWidget` | `'MubarmijContact'` | `'/mubarmijContact'` | — |
| 13 | `RecentActivityWidget` | `'RecentActivity'` | `'/recentActivity'` | — |
| 14 | `AttendanceRequestListWidget` | `'AttendanceRequestList'` | `'/attendanceRequestList'` | — |

### Pages WITH Parameters (10 pages, 54 total params)

---

#### `ClassDetailsWidget` — 8 params

| routeName | `'ClassDetails'` |
|-----------|-------------------|
| routePath | `'/classDetails'` |

```dart
const ClassDetailsWidget({
  super.key,
  required this.classid,
  required this.subject,
  required this.studentid,
  required this.drname,
  int? wallet,
  required this.paymentType,
  this.classFees,
  this.totalPaid,
}) : this.wallet = wallet ?? 0;
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `classid` | `int?` | **required** | — |
| `subject` | `String?` | **required** | — |
| `studentid` | `int?` | **required** | — |
| `drname` | `String?` | **required** | — |
| `wallet` | `int` | optional | `0` |
| `paymentType` | `String?` | **required** | — |
| `classFees` | `int?` | optional | `null` |
| `totalPaid` | `int?` | optional | `null` |

---

#### `AttendanceRequestWidget` — 8 params

| routeName | `'AttendanceRequest'` |
|-----------|------------------------|
| routePath | `'/attendanceRequest'` |

```dart
const AttendanceRequestWidget({
  super.key,
  this.subject,
  this.drname,
  this.classid,
  required this.paymenttype,
  this.classfees,
  this.classgroup,
  this.walletBalance,
  this.totalPaid,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `subject` | `String?` | optional | `null` |
| `drname` | `String?` | optional | `null` |
| `classid` | `int?` | optional | `null` |
| `paymenttype` | `String?` | **required** | — |
| `classfees` | `int?` | optional | `null` |
| `classgroup` | `String?` | optional | `null` |
| `walletBalance` | `int?` | optional | `null` |
| `totalPaid` | `int?` | optional | `null` |

---

#### `RegisterationRequestWidget` — 8 params

| routeName | `'RegisterationRequest'` |
|-----------|---------------------------|
| routePath | `'/registerationRequest'` |

```dart
const RegisterationRequestWidget({
  super.key,
  this.subject,
  this.drname,
  this.classid,
  required this.paymenttype,
  this.classfees,
  this.classgroup,
  this.walletBalance,
  this.totalPaid,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `subject` | `String?` | optional | `null` |
| `drname` | `String?` | optional | `null` |
| `classid` | `int?` | optional | `null` |
| `paymenttype` | `String?` | **required** | — |
| `classfees` | `int?` | optional | `null` |
| `classgroup` | `String?` | optional | `null` |
| `walletBalance` | `int?` | optional | `null` |
| `totalPaid` | `int?` | optional | `null` |

---

#### `AttendanceTransactionWidget` — 13 params

| routeName | `'attendance_transaction'` |
|-----------|------------------------------|
| routePath | `'/attendanceTransaction'` |

```dart
const AttendanceTransactionWidget({
  super.key,
  this.attendanceID,
  this.namesubject,
  this.moneypaid,
  this.educationalsystem,
  this.date,
  this.time,
  this.addedby,
  this.expenses,
  this.paymenttype,
  this.classgroup,
  this.instructorname,
  this.paymentmethod,
  this.currency,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `attendanceID` | `int?` | optional | `null` |
| `namesubject` | `String?` | optional | `null` |
| `moneypaid` | `int?` | optional | `null` |
| `educationalsystem` | `String?` | optional | `null` |
| `date` | `String?` | optional | `null` |
| `time` | `String?` | optional | `null` |
| `addedby` | `String?` | optional | `null` |
| `expenses` | `int?` | optional | `null` |
| `paymenttype` | `String?` | optional | `null` |
| `classgroup` | `String?` | optional | `null` |
| `instructorname` | `String?` | optional | `null` |
| `paymentmethod` | `String?` | optional | `null` |
| `currency` | `String?` | optional | `null` |

---

#### `WalletTransactionWidget` — 5 params

| routeName | `'walletTransaction'` |
|-----------|------------------------|
| routePath | `'/walletTransaction'` |

```dart
const WalletTransactionWidget({
  super.key,
  required this.classid,
  required this.studentid,
  required this.subject,
  int? walletbalance,
  this.drname,
}) : this.walletbalance = walletbalance ?? 0;
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `classid` | `int?` | **required** | — |
| `studentid` | `int?` | **required** | — |
| `subject` | `String?` | **required** | — |
| `walletbalance` | `int` | optional | `0` |
| `drname` | `String?` | optional | `null` |

---

#### `WalletRequestWidget` — 5 params

| routeName | `'WalletRequest'` |
|-----------|---------------------|
| routePath | `'/walletRequest'` |

```dart
const WalletRequestWidget({
  super.key,
  this.subject,
  this.drname,
  this.classid,
  required this.paymenttype,
  this.walletBalance,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `subject` | `String?` | optional | `null` |
| `drname` | `String?` | optional | `null` |
| `classid` | `int?` | optional | `null` |
| `paymenttype` | `String?` | **required** | — |
| `walletBalance` | `int?` | optional | `null` |

---

#### `RatingPageWidget` — 4 params

| routeName | `'ratingPage'` |
|-----------|------------------|
| routePath | `'/ratingPage'` |

```dart
const RatingPageWidget({
  super.key,
  required this.classid,
  required this.studentid,
  required this.subject,
  this.drname,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `classid` | `int?` | **required** | — |
| `studentid` | `int?` | **required** | — |
| `subject` | `String?` | **required** | — |
| `drname` | `String?` | optional | `null` |

---

#### `WhatsappConfirmWidget` — 2 params

| routeName | `'whatsapp_confirm'` |
|-----------|------------------------|
| routePath | `'/whatsappConfirm'` |

```dart
const WhatsappConfirmWidget({
  super.key,
  required this.mobile,
  required this.accountType,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `mobile` | `String?` | **required** | — |
| `accountType` | `String?` | **required** | — |

---

#### `FailedResponseWidget` — 1 param

| routeName | `'FailedResponse'` |
|-----------|----------------------|
| routePath | `'/failedResponse'` |

```dart
const FailedResponseWidget({
  super.key,
  required this.reason,
});
```

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `reason` | `String?` | **required** | — |

---

### Component Widget Parameters (shown in dialogs/bottom sheets — NOT in router)

Components are instantiated directly (not via GoRouter). They receive params via constructor.

#### `CancelRequestWidget` — 6 params

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `reqNo` | `int?` | optional | `null` |
| `displayName` | `String?` | optional | `null` |
| `instructorName` | `String?` | optional | `null` |
| `reqDate` | `String?` | optional | `null` |
| `status` | `String?` | optional | `null` |
| `classID` | `int?` | optional | `null` |

#### `RegisterationButtomSheetWidget` — 9 params

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `subject` | `String?` | **required** | — |
| `drname` | `String?` | **required** | — |
| `details` | `String?` | **required** | — |
| `paymenttype` | `String?` | **required** | — |
| `classfees` | `String?` | **required** | — |
| `classid` | `int?` | **required** | — |
| `paymentdetails` | `String?` | optional | `null` |
| `min` | `int` | optional | `0` |
| `classGroup` | `List<String>?` | optional | `null` |

#### `WhatsAppCodeConfrimWidget` — 2 params

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `mobile` | `String?` | **required** | — |
| `accountType` | `String?` | **required** | — |

#### `WhatsAppCodeConfrimCopyWidget` — 2 params

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `mobile` | `String?` | **required** | — |
| `accountType` | `String?` | **required** | — |

#### `ResponseSheetWidget` — 2 params

| Parameter | Type | Required | Default |
|-----------|------|----------|---------|
| `state` | `String?` | optional | `null` |
| `reason` | `String?` | optional | `null` |

#### Components with NO params (14 widgets)

`ChangePasswordWidget`, `ConfirmPasswordWidget`, `ContactdialogWidget`, `EmptyActivityWidget`, `EmptyAttendanceClassesWidget`, `EmptyAttendanceWidget`, `EmptyClassesWidget`, `EmptyNotificationsWidget`, `EmptyRegisteredClassesWidget`, `EmptySearchWidget`, `EmptyTransactionsWidget`, `EmptyWidget`, `LoadingWidget`, `NeedToUpdateAndroidWidget`, `NeedToUpdateIOSWidget`, `NoInternetConnectionWidget`, `NotificationComponentWidget`

---

### Navigation Call Examples (How params flow from caller → page)

#### Home → ClassDetails

```dart
context.pushNamed(
  ClassDetailsWidget.routeName,
  queryParameters: {
    'classid': serializeParam(classId, ParamType.int),
    'subject': serializeParam(displayName, ParamType.String),
    'studentid': serializeParam(FFAppState().studentID, ParamType.int),
    'drname': serializeParam(drName, ParamType.String),
    'wallet': serializeParam(0, ParamType.int),
    'paymentType': serializeParam(paymentType, ParamType.String),
    'classFees': serializeParam(classFees, ParamType.int),
    'totalPaid': serializeParam(totalPaid, ParamType.int),
  }.withoutNulls,
);
```

#### Home → AttendanceRequest

```dart
context.pushNamed(
  AttendanceRequestWidget.routeName,
  queryParameters: {
    'subject': serializeParam(displayName, ParamType.String),
    'drname': serializeParam(drName, ParamType.String),
    'classid': serializeParam(classId, ParamType.int),
    'paymenttype': serializeParam(paymentType, ParamType.String),
    'classfees': serializeParam(classFees, ParamType.int),
    'classgroup': serializeParam(classGroup, ParamType.String),
    'walletBalance': serializeParam(walletBalance, ParamType.int),
    'totalPaid': serializeParam(totalPaid, ParamType.int),
  }.withoutNulls,
);
```

#### RecentActivity → AttendanceTransaction

```dart
context.pushNamed(
  'attendance_transaction',
  queryParameters: {
    'attendanceID': serializeParam(attendanceId, ParamType.int),
    'namesubject': serializeParam(displayName, ParamType.String),
    'moneypaid': serializeParam(moneyPaid, ParamType.int),
    'educationalsystem': serializeParam(educationalSystem, ParamType.String),
    'date': serializeParam(date, ParamType.String),
    'time': serializeParam(time, ParamType.String),
    'addedby': serializeParam(addedBy, ParamType.String),
    'expenses': serializeParam(expenses, ParamType.int),
    'paymenttype': serializeParam(paymentType, ParamType.String),
    'classgroup': serializeParam(classGroup, ParamType.String),
    'instructorname': serializeParam(instructorName, ParamType.String),
    'paymentmethod': serializeParam(paymentMethod, ParamType.String),
    'currency': serializeParam(currency, ParamType.String),
  }.withoutNulls,
);
```

#### RegistrationBottomSheet → RegisterationRequest

```dart
context.pushNamed(
  RegisterationRequestWidget.routeName,
  queryParameters: {
    'subject': serializeParam(widget.subject, ParamType.String),
    'drname': serializeParam(widget.drname, ParamType.String),
    'classid': serializeParam(widget.classid, ParamType.int),
    'paymenttype': serializeParam(widget.paymenttype, ParamType.String),
    'classfees': serializeParam(widget.min, ParamType.int),  // NOTE: passes min, NOT classfees
    'classgroup': serializeParam(dropDownValue, ParamType.String),
    'walletBalance': serializeParam(0, ParamType.int),
    'totalPaid': serializeParam(0, ParamType.int),
  }.withoutNulls,
);
```

#### ClassDetails → WalletTransaction

```dart
context.pushNamed(
  WalletTransactionWidget.routeName,
  queryParameters: {
    'classid': serializeParam(widget.classid, ParamType.int),
    'studentid': serializeParam(widget.studentid, ParamType.int),
    'subject': serializeParam(widget.subject, ParamType.String),
    'walletbalance': serializeParam(walletBalance, ParamType.int),
    'drname': serializeParam(widget.drname, ParamType.String),
  }.withoutNulls,
);
```

#### WalletTransaction → WalletRequest

```dart
context.pushNamed(
  WalletRequestWidget.routeName,
  queryParameters: {
    'subject': serializeParam(widget.subject, ParamType.String),
    'drname': serializeParam(widget.drname, ParamType.String),
    'classid': serializeParam(widget.classid, ParamType.int),
    'paymenttype': serializeParam('session', ParamType.String),
    'walletBalance': serializeParam(widget.walletbalance, ParamType.int),
  }.withoutNulls,
);
```

#### ClassDetails → RatingPage

```dart
context.pushNamed(
  RatingPageWidget.routeName,
  queryParameters: {
    'classid': serializeParam(widget.classid, ParamType.int),
    'studentid': serializeParam(widget.studentid, ParamType.int),
    'subject': serializeParam(widget.subject, ParamType.String),
    'drname': serializeParam(widget.drname, ParamType.String),
  }.withoutNulls,
);
```
