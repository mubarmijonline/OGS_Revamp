# OGS Center — Product Requirements Document

## Flutter Rebuild v2.0 (from FlutterFlow Clone)

> **Purpose**: Complete specification for rebuilding the OGS Center mobile app from scratch in clean Flutter, preserving all features, APIs, and Firebase settings of the original FlutterFlow project so that the new build can be published as a direct update to existing Android / iOS users.

---

## 1. Project Identity

| Property | Value |
|---|---|
| App name (display) | `ogscenter` |
| New project name | `ogs_center_revamp` |
| Flutter SDK | `>=3.0.0 <4.0.0` |
| Starting version | `1.1.8+2` (increment from original `1.1.7+1`) |
| Platforms | Android · iOS · Web |
| App constant | `applicationCode = '51'` |

---

## 2. App IDs & Signing (DO NOT CHANGE — Required for Store Updates)

### Android

| Field | Value |
|---|---|
| `applicationId` | `com.mycompany.ogscenter` |
| `namespace` | `com.mycompany.ogscenter` |
| `compileSdkVersion` | `36` |
| `minSdkVersion` | `23` |
| `targetSdkVersion` | `36` |
| `ndkVersion` | `28.2.13676358` |
| Firebase project | `ogshub-af6b5` |
| Firebase Android App ID | `1:949088424726:android:44dc92ffbfc65c851cb637` |
| Firebase project number | `949088424726` |
| Firebase Android API key | `AIzaSyBilZK4IMVeXax3n1YEn8MDNeeG_5eM2B0` |
| Storage bucket | `ogshub-af6b5.firebasestorage.app` |

**Gradle plugins to apply:**

- `com.android.application`
- `kotlin-android`
- `dev.flutter.flutter-gradle-plugin`
- `com.google.gms.google-services`
- `com.google.firebase.crashlytics`

**Android permissions (AndroidManifest.xml):**

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
```

**Application attributes:**

```xml
android:label="ogscenter"
android:icon="@mipmap/ic_launcher"
android:requestLegacyExternalStorage="true"
```

**MainActivity attributes:**

```xml
android:exported="true"
android:launchMode="singleTop"
android:windowSoftInputMode="adjustResize"
android:configChanges="orientation|keyboardHidden|keyboard|screenSize|smallestScreenSize|locale|layoutDirection|fontScale|screenLayout|density|uiMode"
```

**Deep-link intent filter:**

```xml
<intent-filter android:autoVerify="true">
  <action android:name="android.intent.action.VIEW"/>
  <category android:name="android.intent.category.DEFAULT"/>
  <category android:name="android.intent.category.BROWSABLE"/>
  <data android:scheme="ogscenter" android:host="ogscenter.com"/>
</intent-filter>
```

### iOS

| Field | Value |
|---|---|
| `CFBundleIdentifier` | `com.mycompany.ogscenter` |
| `CFBundleDisplayName` | `ogscenter` |
| Firebase iOS App ID | `1:949088424726:ios:e93ec3d8cb04a0b81cb637` |
| Firebase iOS API key | `AIzaSyCmHwblEPKtESdBOMv6UhSPxMFmOftaNI0` |
| GCM Sender ID | `949088424726` |
| Storage bucket | `ogshub-af6b5.firebasestorage.app` |
| PROJECT_ID | `ogshub-af6b5` |

**Info.plist permissions:**

```xml
<key>NSCameraUsageDescription</key>
<string>In order to take a picture or video, this app requires permission to access the camera.</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>In order to upload data, this app requires permission to access the photo library.</string>
<key>PermissionGroupNotification</key>
<string>Can you please accept the Notification Permission</string>
```

**Info.plist other required keys:**

```xml
<key>FlutterDeepLinkingEnabled</key><true/>
<key>UIBackgroundModes</key>
<array><string>fetch</string><string>remote-notification</string></array>
<key>UIViewControllerBasedStatusBarAppearance</key><false/>
```

**URL Schemes (Info.plist):**

- Scheme: `ogscenter`, URLName: `ogscenter.com` (deep links)
- Scheme: `REVERSED_CLIENT_ID` from GoogleService-Info.plist (Google Sign-In)

**Runner.entitlements:**

```xml
<key>aps-environment</key><string>production</string>
```

> Change to `production` for App Store builds (original was `development`).

---

## 3. Firebase Configuration

### Project Details

| Field | Value |
|---|---|
| Project ID | `ogshub-af6b5` |
| Project number | `949088424726` |
| Storage bucket | `ogshub-af6b5.firebasestorage.app` |
| Cloud Functions region | `us-central1` |

### Firestore Rules (copy verbatim)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /user/{document} {
      allow create: if true;
      allow read: if true;
      allow write: if true;
      allow delete: if true;
    }
    match /notification/{document} {
      allow create: if true;
      allow read: if true;
      allow write: if true;
      allow delete: if true;
    }
    match /rating/{document} {
      allow create: if true;
      allow read: if true;
      allow write: if true;
      allow delete: if true;
    }
    match /student_activity/{document} {
      allow create: if true;
      allow read: if true;
      allow write: if true;
      allow delete: if true;
    }
    match /app_version/{document} {
      allow read: if true;
      allow create: if false;
      allow write: if false;
      allow delete: if false;
    }
    match /ff_user_push_notifications/{id} {
      allow read: if false;
      allow update: if false;
      allow delete: if false;
      allow create: if firestore.get(
        /databases/$(database)/documents/user/$(request.auth.uid)
      ).data.uid == request.resource.data.sender;
    }
  }
}
```

### Storage Rules (copy verbatim)

```
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read: if false;
      allow write: if false;
    }
    match /users/{userId}/{allPaths=**} {
      allow read: if true;
      allow write: if request.auth.uid == userId;
    }
  }
}
```

### Cloud Functions (firebase/functions/)

Three exported functions in `index.js`, all in `us-central1`:

| Function | Trigger | Timeout/Memory | Purpose |
|---|---|---|---|
| `addFcmToken` | HTTPS Callable | default | Store FCM token in `user/{uid}/fcm_tokens`; deduplicates |
| `sendPushNotificationsTrigger` | Firestore onCreate `ff_push_notifications/{id}` | 540s / 2GB | Broadcast push to all users |
| `sendUserPushNotificationsTrigger` | Firestore onCreate `ff_user_push_notifications/{id}` | 540s / 2GB | Targeted push to specific user refs |

The `api_manager.js` helper handles FCM HTTP v1 API calls inside the Cloud Functions.

---

## 4. Firestore Collections & Schemas

### `user`

| Field | Type | Notes |
|---|---|---|
| `uid` | String | Firebase Auth UID |
| `email` | String | |
| `display_name` | String | |
| `photo_url` | String | |
| `phone_number` | String | |
| `created_time` | Timestamp | |
| `educational_system` | String | |
| `parent_mobile` | String | |
| `account_type` | String | `'student'` or `'parent'` |
| `student_id` | Integer | OGS backend student ID |

### `notification`

| Field | Type | Notes |
|---|---|---|
| `title` | String | |
| `content` | String | |
| `image` | String | URL |
| `time` | Timestamp | |
| `student_id` | Integer | For filtering |
| `class_id` | Integer | |
| `subject` | String | |
| `dr_name` | String | |
| `source` | String | |
| `read` | Boolean | false = unread |
| `email` | String | |
| `display_name` | String | |
| `photo_url` | String | |
| `uid` | String | |

**Query:** filter by `student_id`, order by `time` desc, limit 30.  
**On page dispose:** batch update all loaded docs → `read = true`.

### `rating`

| Field | Type | Notes |
|---|---|---|
| `class_id` | Integer | |
| `student_id` | Integer | |
| `rating_date` | Timestamp | |
| `review` | String | Text review |
| `rating` | Double | 0.0 – 5.0 |
| `id` | DocumentReference | Self-reference |

### `student_activity`

| Field | Type | Notes |
|---|---|---|
| `uid` | String | Firebase Auth UID |
| `student_id` | Integer | |
| `student_name` | String | |
| `student_mobile` | String | |
| `activity` | String | e.g. `'LogIn'`, `'LogOut'`, `'RequestAttendance'` |
| `date` | Timestamp | |
| `class_id` | Integer | Nullable |
| `subject` | String | Nullable |
| `details` | String | Nullable |

**Called via `studentActivity(activity, classId, subject, details)` on every key action.**

### `app_version`

| Field | Type | Notes |
|---|---|---|
| `version` | String | e.g. `'1.1.7'` — compare against app's `LocalAppVersion` |

### `ff_user_push_notifications`

| Field | Type | Notes |
|---|---|---|
| `notification_title` | String | |
| `notification_text` | String | |
| `notification_image_url` | String | |
| `user_refs` | List\<DocumentReference\> | Target user doc refs |
| `initial_page_name` | String | For deep-link routing |
| `parameter_data` | Map | |
| `sender` | DocumentReference | `/user/{uid}` of sender |
| `timestamp` | Timestamp | |

### `user/{uid}/fcm_tokens` (subcollection)

| Field | Type |
|---|---|
| `fcm_token` | String |
| `device_type` | String |
| `created_at` | Timestamp |

---

## 5. Global App State

All fields except `waCodeFlag` and `FireBaseAppVersion` persist via SharedPreferences.  
**SharedPreferences keys must match exactly** so existing user sessions survive the update.

| Field | Type | Default | Persist | Notes |
|---|---|---|---|---|
| `studentID` | `int` | `0` | ✅ | OGS backend student ID |
| `studentName` | `String` | `''` | ✅ | |
| `studentMobile` | `String` | `''` | ✅ | |
| `logginFlag` | `bool` | `false` | ✅ | Session gate on app start |
| `walletBalance` | `int` | `0` | ✅ | |
| `parentmobile` | `String` | `''` | ✅ | |
| `email` | `String` | `''` | ✅ | |
| `educationalsystem` | `String` | `''` | ✅ | |
| `firstletter` | `String` | `''` | ✅ | Avatar initial |
| `lastletter` | `String` | `''` | ✅ | Avatar initial |
| `prParentMobile` | `String` | `''` | ✅ | Parent mobile for parent accts |
| `studentParentFlag` | `bool` | `false` | ✅ | Is parent account |
| `FCMtoken` | `String` | `''` | ✅ | Push token |
| `notificationcount` | `int` | `0` | ✅ | Unread badge count |
| `LocalAppVersion` | `String` | `'1.1.5'` | ✅ | Version gate comparison |
| `waCodeFlag` | `bool` | `false` | ❌ | WA OTP UI state (ephemeral) |
| `FireBaseAppVersion` | `String` | `''` | ❌ | Fetched from `app_version` |

---

## 6. Complete REST API Reference

**Base URL:** `https://ogs.mubarmijonline.com`  
**Headers:** none required at transport level (session via cookies)  
**HTTP Client:** FlutterFlow `ApiManager.instance.makeApiCall()` — replicate with Dio  
**Body types:** `BodyType.JSON` | `BodyType.MULTIPART` | `BodyType.NONE`

### Shared 23-Field `$.data[:]` Schema

The following APIs all return items with this identical structure. Static accessor names shown in parentheses:

```
$.state                      (String)  — state
$.data                       (List)    — regData
$.data[:].class_id           (int)     — regClassID
$.data[:].dr_name            (String)  — regDrName
$.data[:].subject            (String)  — regSubject
$.data[:].budget             (String)  — regBudget
$.data[:].count_student      (int)     — regCountStudent
$.data[:].educational_system (String)  — regEduSystem
$.data[:].date               (String)  — regDate
$.data[:].dr_mobile          (String)  — regDrMobile
$.data[:].name_subject       (String)  — regNameSubject
$.data[:].per_value          (String)  — regPerValue
$.data[:].center_share       (String)  — regCenterShare
$.data[:].instractor_share   (String)  — regInstructorShare  ← typo in original, preserve
$.data[:].added_by           (String)  — regAddedBy
$.data[:].time               (String)  — regTime
$.data[:].payment_type       (String)  — regPaymentType
$.data[:].no_groups          (int)     — regClassGroup
$.data[:].instructor_name    (String)  — regInstructorName
$.data[:].instructor_id      (int)     — regInstructorID
$.data[:].details            (String)  — regDetails
$.data[:].disappear          (int)     — regDisappear
$.data[:].code               (int)     — regCode
$.data[:].appear             (int)     — regAppear
$.reason                     (String)  — reason (all except OgsChooseStudentCall)
```

APIs using this shared schema: `OgsOpenedRegisterationCall`, `OgsRequestStatusCall`, `OgsRequestAttendanceCall`, `OgsRequestWalletRequestCall`, `OgsRequestRegisterationCall`, `OgsaddRegisterationCall`, `OgscancelRequestCall`, `OgsChooseStudentCall`.

---

### Auth APIs

#### 1. `OgsLoginCall`

- **URL:** `POST /login_mobile?postman`
- **Body (JSON):** `mobile: String`, `password: String`, `account_type: String`
- **Response:** `$.state (String)`
- **Widget reads from full jsonBody:** `$.student_id`, `$.student_name`, `$.student_mobile`, `$.wallet_balance`, `$.parent_mobile`, `$.email`, `$.educational_system`, `$.first_letter`, `$.last_letter`

#### 2. `OgsChangePasswordCall`

- **URL:** `POST /change_password_mobile?postman`
- **Body (JSON):** `mobile: String`, `password: String`
- **Response:** `$.state (String)`

#### 3. `OgsLogoutCall`

- **URL:** `POST /logout`
- **Body:** NONE
- **Response:** `$.state (String)`

#### 4. `OgsCreateParentAccountCall`

- **URL:** `POST /create_parent_account?postman`
- **Body (JSON):** `parent_mobile_create: String`, `parent_password_create: String`
- **Response:** `$.state (String)`, `$.wa_code (int)`

#### 5. `OgsCreateStudentCall`

- **URL:** `POST /create_student_mobile?postman`
- **Body (JSON):**

```json
{
  "student_name": "String",
  "student_mobile": "String",
  "parent_mobile": "String",
  "student_email": "String",
  "school_name": "String",
  "school_year": "String",
  "educational_system": "String",
  "password": "String",
  "code": "51"
}
```

- **Response:** `$.state (String)`, `$.student_id (int)`

#### 6. `OgsConfirmWAcodeCall`

- **URL:** `POST /confirm_wa_code?postman`
- **Body (JSON):** `mobile: String`, `wa_code: String`, `account_type: String`
- **Response:** `$.state (String)`, `$.wa_code (int)`

#### 7. `OgsWAcodeExpireCall`

- **URL:** `POST /wa_code_expire?postman`
- **Body (JSON):** `mobile: String`
- **Response:** `$.state (String)`, `$.wa_code (int)`

#### 8. `OgsSendWAcodeCall`

- **URL:** `POST /send_wa_code?postman`
- **Body (JSON):** `mobile: String`, `account_type: String`
- **Response:** `$.state (String)`

#### 9. `OgsDeleteStudentCall`

- **URL:** `POST /mobile_delete_student_account?postman`
- **Body (JSON):** `mobile: String`
- **Response:** `$.state (String)`

#### 10. `OgsForgotPasswordCall`

- **URL:** `POST /forgot_password_mobile?postman`
- **Body (JSON):** `mobile: String`
- **Response:** `$.state (String)`

---

### Home / Dashboard APIs

#### 11. `OgsRegisteredClassesCall`

- **URL:** `POST /mobile_registered_class?postman`
- **Body (JSON):** `student_id: int`
- **Response:** `$.state (String)` + `$.data[:]` array
- **Per-item fields accessed in widgets:**

```
$.class_id          (int)
$.display_name      (String)   — subject/class name
$.student_id        (int)
$.dr_name           (String)
$.class_group       (String)
$.date              (String)
$.attendance_count  (int)
$.payment_type      (String)   — "session" | "class"
$.class_fees        (int)
$.total_paid        (int)
```

#### 12. `OgsAttendanceRegisterationCall`

- **URL:** `POST /mobile_registered_attendance_class?postman`
- **Body (JSON):** `student_id: int`
- **Response:** `$.state (String)` + `$.data[:]` array
- **Per-item fields accessed in widgets:**

```
$.class_id           (int)
$.display_name       (String)
$.dr_name            (String)
$.class_group        (String)
$.appointment_date   (String)   — yyyy-MM-dd; compared to today
$.appointment_time   (String)
$.payment_type       (String)
$.class_fees         (int)
$.total_paid         (int)
```

#### 13. `OgsWalletBalanceCall`

- **URL:** `POST /mobile_wallet_balance?postman`
- **Body (JSON):** `student_id: int`, `class_id: int`
- **Response:** `$.balance (int)` — no static accessor; read via `getJsonField(jsonBody, r'$.balance')`

---

### Registration APIs

#### 14. `OgsOpenedRegisterationCall`

- **URL:** `POST /mobile_open_registeration?postman`
- **Body (JSON):** `educational_system: String`, `search: String`, `student_id: int`
- **Response:** Shared 23-field schema
- **Additional widget-only fields (no static accessor):** `$.display_name`, `$.extra_details`, `$.min_class_fees`

#### 15. `OgsRequestStatusCall`

- **URL:** `POST /mobile_registeration_request_status?postman`
- **Body (JSON):** `educational_system: String`, `search: String`, `student_id: int`
- **Response:** Shared 23-field schema **plus** `$.data[:].request_status (String)` — accessor: `requestStatus`
- **Additional widget-only fields:** `$.pending_registeration_id`, `$.transaction_amount`, `$.request_date`, `$.approved_date`

#### 16. `OgsRequestRegisterationCall` (Paid Registration — MULTIPART)

- **URL:** `POST /registeration_mobile_app?add_registeration&postman`
- **Body (MULTIPART):**

| Field | Type |
|---|---|
| `class_id` | int |
| `student_id` | int |
| `money_paid` | int |
| `notes` | String |
| `instapay_image` | File (binary) |
| `transaction_status` | String |
| `transaction_date` | String (formatted `yyyy-MM-dd hh:mm`) |
| `transaction_reference` | int |
| `class_group` | String |

- **Response:** Shared 23-field schema + `$.state` + `$.reason`

#### 17. `OgsaddRegisterationCall` (Free Registration — JSON)

- **URL:** `POST /registeration_mobile_app?add_registeration&postman`
- **Body (JSON):** `class_id: int`, `student_id: int`
- **Response:** Shared 23-field schema + `$.state` + `$.reason`

#### 18. `OgscancelRequestCall`

- **URL:** `POST /cancel_registeration_request?add_registeration&postman`
- **Body (JSON):** `pending_registeration_id: int`
- **Response:** Shared 23-field schema + `$.state` + `$.reason`

---

### Attendance APIs

#### 19. `OgsRequestAttendanceCall` (MULTIPART)

- **URL:** `POST /mobile_attendance?add_attendance&postman`
- **Body (MULTIPART):**

| Field | Type |
|---|---|
| `class_id` | int |
| `student_id` | int |
| `money_paid` | int |
| `class_group` | String |
| `notes` | String |
| `instapay_image` | File (binary) |
| `session_price` | int |
| `transaction_status` | String |
| `transaction_date` | String (formatted `yyyy-MM-dd hh:mm`) |
| `transaction_reference` | int |

- **Response:** Shared 23-field schema + `$.state` + `$.reason`

#### 20. `OgsAttendanceCall` (History)

- **URL:** `POST /mobile_attendance_history?postman`
- **Body (JSON):** `student_id: int`, `class_id: int`
- **Response:** `$.state (String)` + `$.data[:]`
- **Per-item fields:**

```
$.display_name    (String)
$.instructor_name (String)
$.class_group     (String)
$.added_date2     (String)
$.money_paid      (int/String)
```

#### 21. `OgsAttendanceRequestDataCall`

- **URL:** `POST /mobile_attendance_request_data?postman`
- **Body (JSON):** `student_id: int`
- **Response:** `$.state (String)` + `$.data[:]`
- **Per-item fields:**

```
$.attendance_request_id  (int)
$.display_name           (String)
$.instructor_name        (String)
$.money_paid             (int)
$.request_date           (String)   — formatted "E, d MMM h:mm a"
$.approved_date          (String)   — shown only when request_status != 'Pending'
$.request_status         (String)   — Pending | Approved | (else=error)
```

#### 22. `OgsRecentAttendanceCall`

- **URL:** `POST /mobile_recent_attendent_class?postman`
- **Body (JSON):** `student_id: int`
- **Response:** `$.state (String)` + `$.data[:]`
- **Per-item fields:**

```
$.attendance_id      (int)
$.display_name       (String)
$.instructor_name    (String)
$.class_group        (String)
$.added_date2        (String)
$.money_paid         (int)
$.educational_system (String)
$.date               (String)
$.time               (String)
$.added_by           (String)
$.expenses           (int)
$.payment_type       (String)
$.payment_method     (String)
$.currency           (String)
```

---

### Wallet APIs

#### 23. `OgsRequestWalletRequestCall` (MULTIPART)

- **URL:** `POST /mobile_wallet_request?add_wallet_request&postman`
- **Body (MULTIPART):**

| Field | Type |
|---|---|
| `class_id` | int |
| `student_id` | int |
| `money_paid` | int |
| `notes` | String |
| `instapay_image` | File (binary) |
| `transaction_status` | String |
| `transaction_date` | String (**raw text, NOT reformatted** — differs from Attendance/Registration) |
| `transaction_reference` | int |

- **Response:** Shared 23-field schema + `$.state` + `$.reason`

#### 24. `OgsWalletRequestDataCall`

- **URL:** `POST /mobile_wallet_request_data?postman`
- **Body (JSON):** `student_id: int`, `class_id: int`
- **Response:** `$.state (String)` + `$.data[:]`
- **Per-item fields:**

```
$.wallet_request_id  (int)
$.display_name       (String)
$.instructor_name    (String)
$.request_date       (String)
$.approved_date      (String)   — shown only when request_status != 'Pending'
$.request_status     (String)   — Pending | Approved | else=error
```

#### 25. `OgsWalletTransactionsCall`

- **URL:** `POST /mobile_wallet_transactions?postman`
- **Body (JSON):** `student_id: int`, `class_id: int`
- **Response:** `$.data[:]`
- **Per-item fields:**

```
$.mobile_source  (String)
$.added_date2    (String)
$.balance        (int/String)
```

---

### Parent APIs

#### 26. `OgsChooseStudentCall`

- **URL:** `POST /choose_parent_students?postman`
- **Body (JSON):** `parent_mobile: String`
- **Response:** Shared 23-field schema (without `$.reason`)
- **Per-item fields accessed in widgets:**

```
$.student_id          (int)
$.student_name        (String)
$.student_mobile      (String)
$.parent_mobile       (String)
$.educational_system  (String)
```

---

### Class Group APIs

#### 27. `OgsgetClassGroupCall`

- **URL:** `POST /mobile_get_class_group?postman`
- **Body (JSON):** `class_id: int`
- **Response:** `$[:].class_group (List<String>)`

#### 28. `OgsgetClassGroupStudentCall`

- **URL:** `POST /mobile_get_class_group_student?postman`
- **Body (JSON):** `class_id: int`, `student_id: int`
- **Response:** `$[:].class_group (List<String>)`

---

### InstaPay APIs

#### 29. `OgsGetInstaPayAccountsCall`

- **URL:** `GET /instapay_management?get_instapay_data&postman`
- **Body:** none
- **Response (JSON array):**

```json
[
  {
    "account_name": "OGS Center",
    "number": "01012345678",
    "url": "https://ipn.eg/S/..."
  }
]
```

- **Accessors:** `$[:].account_name (List<String>)`, `$[:].number (List<String>)`, `$[:].url (List<String>)`

#### 30. `OgsParseImageCall` (OCR)

- **URL:** `POST /mobile_parse_image?postman`
- **Body (MULTIPART):** `student_id: int`, `class_id: int`, `instapay_image: File`
- **Response:**

```json
{
  "state": "success",
  "transaction_approved": "Transaction Approved",
  "total_amount": "500",
  "date": "2026-02-24 14:30",
  "reference": "123456789",
  "receiver_account": "01234567890",
  "ogs_account_found": "Exist"
}
```

- **Accessor:** `$.state (String)` only — all other fields read via direct `getJsonField` in widgets

---

### Third-Party APIs

#### 31. `OgsWhatsAppCall`

- **URL:** `POST https://waapi.app/api/v1/instances/28923/client/action/send-message`
- **Headers:**

```
Authorization: Bearer Tz6pPqpclpDc8l6sDb406a1B4v7FaPwh2ovCucQFb334b504
Content-Type: application/json
accept: application/json
```

- **Body (JSON):** `chatId: "2{phoneNumber}@c.us"`, `message: String`
- **Response:** `$.data.status (String)` — accessor: `waMessageStatus`

#### 32. `SendpushNotificationCall`

- **URL:** `POST https://fcm.googleapis.com/v1/projects/ogshub-af6b5/messages:send`
- **Headers:** `Content-Type: application/json`
- **Body:** empty (placeholder — superseded by Cloud Functions)

---

## 7. InstaPay Image Upload — Full Technical Specification

### Architecture Overview

All three payment screens share a **two-phase upload pattern**:

```
Phase 1 — OCR Parse (on image select):
  selectMedia(gallery) → bytes stored in memory (NOT Firebase Storage)
  → OgsParseImageCall (MULTIPART POST) → OCR extracts transaction data
  → 6 read-only text fields populated from response

Phase 2 — Submit (on button press):
  Validate all fields + business rules
  → OgsRequestXxxCall (MULTIPART POST) — includes image bytes + all fields
  → Navigate to success or failed screen
```

### Image Selection Code (replicate exactly)

```dart
final selectedMedia = await selectMedia(
  maxWidth: 10000000.00,
  maxHeight: 100000.00,
  imageQuality: 100,
  mediaSource: MediaSource.photoGallery,
  multiImage: false,
);
// Image is stored ONLY in memory — never uploaded to Firebase Storage
```

### OCR Response → UI Field Mapping (6 read-only TextFormFields)

| Response field | Controller | Display label | Color logic |
|---|---|---|---|
| `$.transaction_approved` | `transactionStatusTextController` | Transaction Status | Green if `== "Transaction Approved"`, red otherwise |
| `$.total_amount` | `transactionAmountTextController` | Amount | Green if `!= "Not Found"` |
| `$.date` | `transactionDateTextController` | Transaction Date | — |
| `$.reference` | `transactionReferenceTextController` | Reference | — |
| `$.receiver_account` | `transactionReceiverAccountTextController` | Receiver Account | — |
| `$.ogs_account_found` | `transactionValidTextController` | OGS Account Valid | Green if `== "Exist"`, red otherwise |

### OCR Failure Path

Condition: `$.state != "success"` OR `$.total_amount == "Not Found"`

```
Reset all 6 fields to default:
  status    → "No Image Uploaded"
  amount    → "0"
  date      → "No Image Uploaded"
  reference → "No Image Uploaded"
  receiver  → "No Image Uploaded"
  valid     → "No Image Uploaded"
Clear uploaded image bytes
SnackBar: "Kindly upload clear image"
```

### InstaPay Accounts UI Behavior

- Loaded via `FutureBuilder` on page build from `OgsGetInstaPayAccountsCall`
- Each account rendered as a tappable row: `account_name` + `number`
- On tap: `launchURL(item['url'])` — opens InstaPay deep link in browser/app
- Placeholder receipt image shown before upload: `assets/images/WhatsApp_Image_2025-02-14_at_19.21.27.jpeg`

### Comparison: All 3 Payment Screens

| Property | Attendance Request | Wallet Request | Registration Request |
|---|---|---|---|
| Entry from | ClassDetails | ClassDetails (via WalletTransaction) | RegisterationButtomSheet |
| API endpoint | `/mobile_attendance?add_attendance` | `/mobile_wallet_request?add_wallet_request` | `/registeration_mobile_app?add_registeration` |
| Method | MULTIPART POST | MULTIPART POST | MULTIPART POST (paid) / JSON POST (free) |
| `class_group` in body | ✅ (from dropdown) | ❌ | ✅ (from widget param) |
| `session_price` in body | ✅ | ❌ | ❌ |
| `transaction_date` format | `dateTimeFormat("yyyy-MM-dd hh:mm", parseDateTime(...))` | **raw text string** | `dateTimeFormat("yyyy-MM-dd hh:mm", parseDateTime(...))` |
| No-image path | ✅ (dialog confirm, skips payment) | ❌ | ❌ |
| Navigation on success | `pushNamed` → AttSuccPage | `goNamed` → WalletSuccPage (replaces stack) | `pushNamed` → SuccWidget |
| Push notification on success | ❌ | ❌ | ✅ (writes Firestore doc + triggers CF) |
| Firestore notification doc | ❌ | ❌ | ✅ |
| Student activity label | `'Request Attendance'` | `'Add Wallet Transaction'` | `'Request Registeration'` |

---

## 8. Authentication Flow (full detail)

```
App Start
  └─► Check SharedPreferences: logginFlag == true?
        ├─ YES  → navigate to HomePage (skip login)
        └─ NO   → navigate to Welcome splash → loginPage

loginPage — Tab 1: LOGIN
  Form: mobile, password, account_type (student/parent)
  → OgsLoginCall POST
  → if $.state == 'success':
      → Firebase signInWithEmailAndPassword(mobile+'@ogscenter.com', password)
      → if Firebase user not found: createUserWithEmailAndPassword
      → populate AppState from response:
          studentID         = $.student_id
          studentName       = $.student_name
          studentMobile     = $.student_mobile
          walletBalance     = $.wallet_balance
          parentmobile      = $.parent_mobile
          email             = $.email
          educationalsystem = $.educational_system
          firstletter       = $.first_letter
          lastletter        = $.last_letter
      → AppState.logginFlag = true
      → studentActivity('LogIn')
      → if studentParentFlag: navigate to chooseStudent
      → else: navigate to HomePage

loginPage — Tab 2: REGISTER (Student)
  Form: student_name, student_mobile, parent_mobile, student_email,
        school_name, school_year, educational_system, password
  → OgsCreateStudentCall POST (body includes "code": "51")
  → if $.state == 'success':
      → OgsSendWAcodeCall with mobile
      → navigate to whatsapp_confirm(mobile, accountType='student')

loginPage — Tab 2: REGISTER (Parent)
  Form: parent_mobile_create, parent_password_create
  → OgsCreateParentAccountCall POST
  → if $.state == 'success':
      → OgsSendWAcodeCall with mobile
      → navigate to whatsapp_confirm(mobile, accountType='parent')

whatsapp_confirm
  Params: mobile (String), accountType (String)
  → 6-digit pin input
  → OgsConfirmWAcodeCall: if $.state == 'success' → navigate to HomePage
  → OgsWAcodeExpireCall: called after confirm to expire code
  → Resend: OgsSendWAcodeCall again

Sign Out
  → OgsLogoutCall POST
  → Firebase authManager.signOut()
  → studentActivity('LogOut')
  → AppState reset (logginFlag = false, all fields cleared)
  → navigate to loginPage

Delete Account
  → OgsDeleteStudentCall POST
  → Firebase deleteUser()
  → AppState reset → navigate to loginPage

Force Update Gate (checked in HomePage.initState)
  → Query Firestore app_version collection
  → if version != LocalAppVersion:
      → sign out
      → show NeedToUpdateAndroid or NeedToUpdateIOS widget (blocking)
      → link to store listing
```

---

## 9. Navigation Structure

**go_router** — same route paths as original for deep-link compatibility.

```
/welcome                → WelcomeScreen (splash)
/loginPage              → LoginScreen
/whatsappConfirm        → WhatsAppOTPScreen (params: mobile, accountType)
/homePage               → MainShell
  /homePage             → HomeTab
  /regestration         → RegistrationTab
  /contactUs            → ContactTab
  /profile              → ProfileTab
/classDetails           → ClassDetailsScreen
/walletTransaction      → WalletTransactionScreen
/attendanceTransaction  → AttendanceTransactionScreen
/notifications          → NotificationsScreen
/recentActivity         → RecentActivityScreen
/ratingPage             → RatingScreen
/attendanceRequest      → AttendanceRequestScreen
/walletRequest          → WalletRequestScreen
/chooseStudent          → ChooseStudentScreen
/attendanceRequestList  → AttendanceRequestListScreen
/registerationRequest   → RegistrationRequestScreen
/succ                   → SuccessScreen
/attSucc                → AttendanceSuccessScreen
/walletSucc             → WalletSuccessScreen
/failedResponse         → FailedResponseScreen
/mubarmijContact        → MubarmijContactScreen
```

### Full Navigation Map

```
LoginPageWidget
  ├─ (parent login) ──────────────────────────────► ChooseStudentWidget
  │                                                    └─ (tap student) ──► HomePageWidget
  └─ (student login) ─────────────────────────────► HomePageWidget
       ├─ AppBar bell ────────────────────────────► NotificationsWidget
       ├─ AppBar add ─────────────────────────────► RegestrationWidget
       │    ├─ Tab0 item tap ─────────────────────► RegisterationButtomSheetWidget
       │    │    └─ "Proceed" ────────────────────► RegisterationRequestWidget
       │    │         ├─ paid success ────────────► SuccWidget → RegestrationWidget
       │    │         ├─ free success ────────────► SuccWidget → RegestrationWidget
       │    │         └─ failure ─────────────────► FailedResponseWidget → HomePageWidget
       │    └─ Tab1 Pending tap ──────────────────► CancelRequestWidget (dialog)
       ├─ RegisteredClass card ───────────────────► ClassDetailsWidget
       │    ├─ paymentType==session ──────────────► WalletTransactionWidget
       │    │    └─ "Add Transactions" ───────────► WalletRequestWidget
       │    │         ├─ success ─────────────────► WalletSuccPageWidget → HomePageWidget
       │    │         └─ failure ─────────────────► FailedResponseWidget → HomePageWidget
       │    └─ Rating row ────────────────────────► RatingPageWidget
       ├─ AttendanceRegistered card (today) ──────► AttendanceRequestWidget
       │    ├─ submit success ────────────────────► AttSuccPageWidget → HomePageWidget
       │    └─ submit failure ────────────────────► FailedResponseWidget → HomePageWidget
       ├─ "Recent Activity" bottom card ──────────► RecentActivityWidget
       │    └─ tap item ──────────────────────────► AttendanceTransactionWidget (receipt + QR)
       └─ "Attendance History" bottom card ───────► AttendanceRequestListWidget
```

---

## 10. All 23 Screens — Detail Specification

### Screen 1: Welcome (Splash)

- **Route:** `/welcome`
- **Params:** none
- **APIs:** none
- **Behavior:** 2-second branded animation → check `logginFlag` → if true go to `/homePage`, else `/loginPage`

---

### Screen 2: Login / Register

- **Route:** `/loginPage`
- **Params:** none
- **APIs on load:** `queryAppVersionRecordOnce` (Firestore `app_version`)
- **Tab 1 — Login:**
  - Fields: mobile (text), password (text), account_type (Student/Parent toggle)
  - Submit → `OgsLoginCall` → Firebase signIn/createUser → populate AppState → navigate
  - Forgot Password expandable → `OgsForgotPasswordCall(mobile)`
  - Contact dialog button → `ContactDialogWidget`
- **Tab 2 — Register:**
  - Student fields: student_name, student_mobile, parent_mobile, student_email, school_name, school_year, educational_system, password
  - → `OgsCreateStudentCall` → `OgsSendWAcodeCall` → navigate to `/whatsappConfirm`
  - Parent fields: parent_mobile_create, parent_password_create
  - → `OgsCreateParentAccountCall` → `OgsSendWAcodeCall` → navigate to `/whatsappConfirm`

---

### Screen 3: WhatsApp OTP Confirm

- **Route:** `/whatsappConfirm`
- **Params:** `mobile: String`, `accountType: String`
- **APIs:** `OgsConfirmWAcodeCall`, `OgsWAcodeExpireCall`, `OgsSendWAcodeCall` (resend)
- **UI:** 6-digit pin input, 60-second countdown resend timer

---

### Screen 4: Home Dashboard

- **Route:** `/homePage`
- **Params:** none
- **Page load sequence:**
  1. `manualInternetChecker()` → if false: show `NoInternetConnectionWidget`
  2. `queryUserRecordCount(where email=='' AND display_name=='' AND student_id==0 AND phone_number=='' AND educational_system=='')` — if count != 0 → logout
  3. `getVersionAndBuildNumber()` → `FFAppState().LocalAppVersion`
  4. `queryAppVersionRecordOnce(singleRecord: true)` → `FFAppState().FireBaseAppVersion`
  5. Version mismatch → logout + show `NeedToUpdateWidget`
- **Firestore:** `queryNotificationRecordCount(where read==false AND student_id==FFAppState().studentID)` → notification bell badge
- **FutureBuilder 1 — Registered Classes:** `OgsRegisteredClassesCall(studentId: FFAppState().studentID)`
  - Displays per card: `$.display_name`, `$.dr_name`, `$.class_group`, `$.date`, `$.attendance_count`
  - On tap → `ClassDetailsWidget` with params:

```
classid:     $.class_id       (int)
subject:     $.display_name   (String)
studentid:   $.student_id     (int)
drname:      $.dr_name        (String)
wallet:      0                (hardcoded)
paymentType: $.payment_type   (String)
classFees:   $.class_fees     (int)
totalPaid:   $.total_paid     (int)
```

- **FutureBuilder 2 — Attendance Classes:** `OgsAttendanceRegisterationCall(studentId: FFAppState().studentID)`
  - On tap: first calls `OgsWalletBalanceCall(studentId, classId)` to get balance
  - If `$.appointment_date == today (yyyy-MM-dd)` → `AttendanceRequestWidget` with params:

```
subject:       $.display_name             (String)
drname:        $.dr_name                  (String)
classid:       $.class_id                 (int)
paymenttype:   $.payment_type             (String)
classfees:     $.class_fees               (int)
classgroup:    $.class_group              (String)
walletBalance: walletAPI.jsonBody.balance  (int)
totalPaid:     $.total_paid               (int)
```

  - If NOT today → snackbar "Sorry, Date of Attendance passed" + refresh
- **Navigation:** Bell → `NotificationsWidget`, Add → `RegestrationWidget`, "Recent Activity" card → `RecentActivityWidget`, "Attendance History" card → `AttendanceRequestListWidget`

---

### Screen 5: Registration Tab

- **Route:** `/regestration`
- **Params:** none
- **Tab 0 — "New Request":**
  - Search controller debounced (400ms)
  - API: `OgsOpenedRegisterationCall(educationalSystem, studentId, search)`
  - Displays: `$.display_name`, `$.dr_name`, `$.payment_type`, `$.budget`
  - On tap → `RegisterationButtomSheetWidget` with params:

```
subject:        $.display_name   (String)
drname:         $.dr_name        (String)
details:        $.details        (String)
paymenttype:    $.payment_type   (String)
classfees:      $.budget         (String)
classid:        $.class_id       (int)
paymentdetails: $.extra_details  (String)
min:            $.min_class_fees (int)
```

- **Tab 1 — "Your Requests":**
  - Search controller debounced
  - API: `OgsRequestStatusCall(educationalSystem, search: text ?? 'EMPTY', studentId)`
  - Displays: `$.pending_registeration_id`, `$.display_name`, `$.instructor_name`, `$.transaction_amount`, `$.request_date` (formatted `"E, d MMM h:mm a"`), `$.approved_date` (if not Pending/Canceled), `$.request_status`
  - Status colors: `Canceled` → error red, `Pending` → tertiary yellow, `Approved` → `#19B374` green, `Rejected` → error red
  - If status == `'Pending'` on tap → `CancelRequestWidget`:

```
reqNo:          $.pending_registeration_id  (int)
displayName:    $.display_name              (String)
instructorName: $.instructor_name           (String)
reqDate:        $.request_date              (String)
status:         $.request_status            (String)
classID:        $.class_id                  (int)
```

---

### Screen 6: Contact Us

- **Route:** `/contactUs`
- **Params:** none
- **APIs:** none
- **UI:** Card-based layout with `url_launcher` for phone, WhatsApp, Instagram, website, location
- **Navigation:** Link to `MubarmijContactScreen`

---

### Screen 7: Profile Tab

- **Route:** `/profile`
- **Params:** none
- **APIs on demand:** `OgsChangePasswordCall`, `OgsDeleteStudentCall`, `OgsLogoutCall`
- **AppState reads:** `studentName`, `studentID`, `studentMobile`, `educationalsystem`, `firstletter`, `lastletter`
- **Firebase reads:** `currentUserEmail`
- **Displayed rows:** Avatar initials, studentName, ID, Phone (`0` + studentMobile), Educational System, Email
- **Logout flow:** confirm dialog → `logginFlag = false` → parallel: `authManager.signOut()` + `studentActivity('LogOut')` + `OgsLogoutCall()` → `LoginPageWidget`
- **More Settings (ExpandablePanel):**
  - "Change Password" → `ChangePasswordWidget` dialog
  - "Delete Account" → confirm → `ConfirmPasswordWidget` → `OgsDeleteStudentCall` + `deleteUser()`

---

### Screen 8: Class Details

- **Route:** `/classDetails`
- **Params:**

```dart
required int?    classid
required String? subject
required int?    studentid
required String? drname
int?             wallet       // default 0
required String? paymentType  // "session" | "class"
int?             classFees
int?             totalPaid
```

- **On load:** `OgsWalletBalanceCall(studentId, classId)` → stores balance in model → `FFAppState().walletBalance`
- **If `paymentType == 'session'`:** Shows balance from API; "Manage Balance" → `WalletTransactionWidget`:

```
classid:       widget.classid        (int)
studentid:     widget.studentid      (int)
subject:       widget.subject        (String)
walletbalance: jsonBody.balance      (int)
drname:        widget.drname         (String)
```

- **If `paymentType == 'class'`:** Shows Class Fees, Total Payments, Remaining = `classFees - totalPaid`
- **Rating:** Firestore `queryRatingRecordOnce(where class_id AND student_id)` → `RatingBarIndicator(rating)` → tap → `RatingPageWidget`:

```
classid:   widget.classid    (int)
studentid: widget.studentid  (int)
subject:   widget.subject    (String)
drname:    widget.drname     (String)
```

- **FutureBuilder — Attendance History:** `OgsAttendanceCall(studentId, classId)` → displays: `$.display_name`, `$.instructor_name`, `$.class_group`, `$.added_date2`, `$.money_paid`

---

### Screen 9: Attendance Request

- **Route:** `/attendanceRequest`
- **Params:**

```dart
String? subject
String? drname
int?    classid
required String? paymenttype   // "session" | "class"
int?    classfees
String? classgroup
int?    walletBalance
int?    totalPaid
```

- **APIs on load:** `OgsGetInstaPayAccountsCall` (GET), `OgsgetClassGroupStudentCall(classId, studentId)` → dropdown
- **Form fields:**

| Controller | Label | Editable | Validator | Default |
|---|---|---|---|---|
| `transactionStatusTextController` | Transaction Status | Read-only | required | `'No Image Uploaded'` |
| `transactionAmountTextController` | Amount | Read-only | required | `'0'` |
| `transactionDateTextController` | Transaction Date | Read-only | required | `'No Image Uploaded'` |
| `transactionReferenceTextController` | Reference | Read-only | required | `'No Image Uploaded'` |
| `transactionReceiverAccountTextController` | Receiver Account | Read-only | — | `'No Image Uploaded'` |
| `transactionValidTextController` | OGS Account Valid | Read-only | — | `'No Image Uploaded'` |
| `notesTextController` | Notes | Editable | — | `''` |
| `dropDownValue` | Class Group | Dropdown | — | first from API |

- **Image upload:** selectMedia → `OgsParseImageCall` → populate 6 fields (see §7)
- **Submit validation (sequential gates):**

```
1. formKey.validate() → fail → return
2. If status == "Not Found" OR amount == "Not Found" → SnackBar "Invalid Image" → return
3. If amount == "0" AND status == "No Image Uploaded":
     a. If walletBalance < classfees AND paymenttype != "class"
        → SnackBar "Insufficient balance" → return
     b. AlertDialog: "Confirm attendance without payment?"
        → Cancel: return
        → Confirm: noImageClassFlag = true
4. Else (image path):
     If NOT ((walletBalance + amount) >= classfees AND paymenttype == "session")
     → SnackBar "Balance + paid < session price" → return
5. If noImageClassFlag is NOT true:
     a. If amount=="0" OR status=="No Image Uploaded" OR status!="Transaction Approved"
        OR reference=="Not Found" OR date=="Not Found"
        → SnackBar "Something is missing in InstaPay Image" → return
     b. If transactionValidTextController.text != "Exist"
        → SnackBar "InstaPay account not linked to OGS HUB" → return
6. Call OgsRequestAttendanceCall
```

- **On success:** `studentActivity('Request Attendance')` → `pushNamed(AttSuccPage)`
- **On `$.state != 'success'`:** `studentActivity(details: $.reason)` → `pushNamed(FailedResponse, reason: $.reason)`
- **On HTTP fail:** SnackBar "Sorry, Something Went Wrong"

---

### Screen 10: Wallet Request

- **Route:** `/walletRequest`
- **Params:**

```dart
String? subject
String? drname
int?    classid
required String? paymenttype
int?    walletBalance
```

- **Differences from Attendance Request:**
  - No `class_group` dropdown — not sent in body
  - `session_price` not sent in body
  - `transaction_date` sent **raw** (no reformatting via `dateTimeFormat`/`parseDateTime`)
  - `transactionReceiverAccountTextController` and `transactionValidTextController` have **required** validators (stricter)
  - No "no-image" path — image is always required
  - Uses `goNamed` (replaces stack) not `pushNamed` on success
- **Submit validation:**

```
1. formKey.validate()
2. If amount == "0" → SnackBar "Transaction Amount Must be Greater than 0" → return
3. If amount=="0" OR status=="No Image Uploaded" OR status!="Transaction Approved"
   OR reference=="Not Found" OR date=="Not Found"
   → SnackBar "Something Missing in instaPay Image" → return
4. Call OgsRequestWalletRequestCall
```

- **On success:** `studentActivity('Add Wallet Transaction')` → `goNamed(WalletSuccPage)`
- **On `$.state != 'success'`:** `studentActivity(details: $.reason)` → `pushNamed(FailedResponse, reason: $.reason)`

---

### Screen 11: Registration Request

- **Route:** `/registerationRequest`
- **Entry via `RegisterationButtomSheetWidget`:**

```dart
// Bottom sheet shows: subject, fees, min fees, group dropdown
// On "Proceed to Register":
context.pushNamed(RegisterationRequestWidget.routeName, queryParameters: {
  'subject', 'drname', 'classid', 'paymenttype',
  'classfees': widget.min,        // minimum registration fees
  'classgroup': _model.dropDownValue,  // pre-selected
  'walletBalance': 0,
  'totalPaid': 0,
});
```

- **Params:**

```dart
String? subject
String? drname
int?    classid
required String? paymenttype
int?    classfees          // minimum registration fees
String? classgroup         // already selected in bottom sheet
int?    walletBalance
int?    totalPaid
```

- **Differences from Attendance Request:**
  - No `class_group` dropdown on page — `classgroup` comes from `widget.classgroup`
  - `session_price` not sent in body
  - Two paths: **Paid** (MULTIPART) and **Free** (JSON with only `class_id` + `student_id`)
  - On success: fires **push notification** AND writes **Firestore notification doc**
  - Navigates to `SuccWidget` (not `AttSuccPageWidget`)

- **On PAID success — extra actions (unique to registration):**

```dart
// 1. Trigger push notification
triggerPushNotification(
  notificationTitle: 'Registeration Request',
  notificationText: 'Your Request for ${subject} submitted successfully',
  userRefs: [currentUserReference!],
  initialPageName: 'Notifications',
);

// 2. Write Firestore NotificationRecord
await NotificationRecord.collection.doc().set({
  'student_id': studentID,
  'class_id': classid,
  'subject': subject,
  'dr_name': drname,
  'source': 'Registeration',
  'read': false,
  'title': 'Registeration',
  'content': 'Your Request for ${subject} submitted successfully',
  'uid': currentUserUid,
  'time': FieldValue.serverTimestamp(),
});

// 3. Audit log
studentActivity('Request Registeration', classId, subject, '');

// 4. Navigate
context.pushNamed(SuccWidget.routeName);
```

---

### Screen 12: Attendance Transaction (Receipt + QR)

- **Route:** `/attendanceTransaction`
- **Params:**

```dart
int?    attendanceID
String? namesubject
int?    moneypaid
String? educationalsystem
String? date
String? time
String? addedby
int?    expenses
String? paymenttype
String? classgroup
String? instructorname
String? paymentmethod
String? currency
```

- **APIs:** none (display-only)
- **QR Code:** `BarcodeWidget(data: '{attendanceID}__{currentUserDocument.studentId}', barcode: Barcode.qrCode())`
- **Displayed rows:** Transaction ID, Date+Time, Subject (`namesubject`), Instructor, Group, Payment Method, Added By, Money Paid, Extra Payment (`expenses`), **Total = `moneypaid + expenses`** + currency

---

### Screen 13: Wallet Transaction History

- **Route:** `/walletTransaction`
- **Params:**

```dart
required int?    classid
required int?    studentid
required String? subject
int?             walletbalance  // default 0
String?          drname
```

- **Header:** displays `walletbalance` as "Available Balance"
- **"Add Transactions" button** → `WalletRequestWidget`:

```
subject:       widget.subject        (String)
drname:        widget.drname         (String)
classid:       widget.classid        (int)
paymenttype:   'session'             (hardcoded)
walletBalance: widget.walletbalance  (int)
```

- **Tab 1 — "Your Transactions":** `OgsWalletTransactionsCall(studentId, classId)` → fields: `$.mobile_source`, `$.added_date2`, `$.balance`
- **Tab 2 — "Transaction Requests":** `OgsWalletRequestDataCall(studentId, classId)` → fields: `$.wallet_request_id`, `$.display_name`, `$.instructor_name`, `$.request_date` (formatted), `$.approved_date` (if not Pending), `$.request_status`
  - Status colors: Pending → tertiary, Approved → success green, else → error red

---

### Screen 14: Notifications

- **Route:** `/notifications`
- **Params:** none
- **APIs:** none (Firestore only)
- **Firestore StreamBuilder:** `queryNotificationRecord(where student_id==FFAppState().studentID, orderBy time desc, limit 30)`
  - Displays: `content`, `time` (relative via `timeago`), unread dot if `!record.read`
- **On dispose:** queries all notifications once, iterates and updates each unread → `read: true`

---

### Screen 15: Recent Activity

- **Route:** `/recentActivity`
- **Params:** none
- **FutureBuilder:** `OgsRecentAttendanceCall(studentId: FFAppState().studentID)`
- **Displayed fields per item:** `$.display_name`, `$.instructor_name`, `$.class_group`, `$.added_date2`, `$.money_paid`
- **On tap item:** `studentActivity('Check Attendance Transaction')` → `AttendanceTransactionWidget` with all 13 params:

```
attendanceID:      $.attendance_id       (int)
namesubject:       $.display_name        (String)
moneypaid:         $.money_paid          (int)
educationalsystem: $.educational_system  (String)
date:              $.date                (String)
time:              $.time                (String)
addedby:           $.added_by            (String)
expenses:          $.expenses            (int)
paymenttype:       $.payment_type        (String)
classgroup:        $.class_group         (String)
instructorname:    $.instructor_name     (String)
paymentmethod:     $.payment_method      (String)
currency:          $.currency            (String)
```

---

### Screen 16: Rating Page

- **Route:** `/ratingPage`
- **Params:**

```dart
required int?    classid
required int?    studentid
required String? subject
required String? drname
```

- **APIs:** none (Firestore only)
- **UI:** Star rating (1–5) via `flutter_rating_bar`, text review field
- **Submit:** write to Firestore `rating` collection:
  - `class_id`, `student_id`, `rating_date: DateTime.now()`, `review: text`, `rating: double`

---

### Screen 17: Choose Student (Parent Accounts)

- **Route:** `/chooseStudent`
- **Params:** none
- **FutureBuilder:** `OgsChooseStudentCall(parentMobile: FFAppState().prParentMobile)`
- **Displayed per card:** `$.student_name`, `$.student_id`
- **On tap card (AppState writes):**

```dart
FFAppState().studentID         = $.student_id
FFAppState().studentName       = $.student_name
FFAppState().studentMobile     = $.student_mobile
FFAppState().logginFlag        = false            // ← note: set to false, not true
FFAppState().parentmobile      = $.parent_mobile
FFAppState().educationalsystem = $.educational_system
FFAppState().studentParentFlag = true
```

→ `context.goNamed(HomePageWidget.routeName)`

---

### Screen 18: Attendance Request List

- **Route:** `/attendanceRequestList`
- **Params:** none
- **FutureBuilder:** `OgsAttendanceRequestDataCall(studentId: FFAppState().studentID)`
- **Displayed per card:**

```
$.attendance_request_id  (int)     — "Request Number"
$.display_name           (String)  — subject name
$.instructor_name        (String)  — "display_name - instructor_name"
$.money_paid             (int)     — "X EGP"
$.request_date           (String)  — formatted "E, d MMM h:mm a"
$.approved_date          (String)  — "Response Date", shown only if status != 'Pending'
$.request_status         (String)  — status chip
```

- **Status colors (left border + text):** `Pending` → tertiary yellow, `Approved` → success green, else → error red
- **No tap navigation** (display-only list)
- **Pull-to-refresh** supported
- **Empty state:** `EmptyActivityWidget`

---

### Screen 19: Success Screen (Generic — Registration)

- **Route:** `/succ`
- **Params:** none
- **APIs:** none
- **Displays:** "Registeration Request Submitted Successfully!"
- **CTA:** "Go Home" → `RegestrationWidget`

---

### Screen 20: Attendance Success Screen

- **Route:** `/attSucc`
- **Params:** none
- **APIs:** none
- **Displays:** "Attendance Request Submitted Successfully!"
- **CTA:** "Go Home" → `HomePageWidget`

---

### Screen 21: Wallet Success Screen

- **Route:** `/walletSucc`
- **Params:** none
- **APIs:** none
- **Displays:** "Wallet Request Submitted Successfully!"
- **CTA:** "Go Home" → `HomePageWidget`

---

### Screen 22: Failed Response Screen

- **Route:** `/failedResponse`
- **Params:** `reason: String?`
- **APIs:** none
- **Displays:** `widget.reason` (fallback: "Sorry, Something Went Wrong")
- **CTA:** "Go Home" → pop then → `HomePageWidget`

---

### Screen 23: Force Update Screen (Android + iOS)

- **Component widgets:** `NeedToUpdateAndroidWidget`, `NeedToUpdateIOSWidget`
- **Trigger:** Version mismatch detected in `HomePageWidget.initState`
- **Behavior:** Full-screen blocking overlay, no dismiss
- **CTA:** Platform store deep-link (Play Store / App Store)

---

## 11. Push Notifications Architecture

```
App Start
  └─► FirebaseMessaging.requestPermission()   (iOS + Android 13+)
  └─► getToken() → FFAppState().FCMtoken
  └─► addFcmToken() Cloud Function call (HTTPS Callable)
      → writes to user/{uid}/fcm_tokens subcollection
  └─► onTokenRefresh stream → re-call addFcmToken

Foreground message  → show local notification banner
Background message  → system tray
Terminated tap      → AppState populated? → route to page
                    → else → navigate to loginPage

Dispatch a push (used in Registration success):
  → write doc to ff_user_push_notifications collection
  → sendUserPushNotificationsTrigger Cloud Function fires
  → FCM HTTP v1 via api_manager.js

Deep-link from push:
  → message.data['initialPageName'] → go_router.push(route)
```

---

## 12. Reusable Widgets to Build

| Widget | Purpose |
|---|---|
| `AppButton` | Primary / secondary / destructive variants; loading state |
| `AppTextField` | Floating label, error state, obscure toggle |
| `AppPinField` | 6-digit OTP pin input |
| `AvatarInitials` | Circle with `firstletter + lastletter`, navy bg, white text |
| `StatusBadge` | Colored chip: pending/approved/cancelled/rejected |
| `ClassCard` | Summary card for class listings (used in Home + Registration) |
| `EmptyState` | SVG illustration + title + subtitle |
| `SkeletonLoader` | Shimmer placeholder for loading lists |
| `LoadingOverlay` | Full-screen semi-transparent overlay during API calls |
| `ConfirmDialog` | Generic yes/no dialog (cancel, logout, delete) |
| `ResponseSheet` | Bottom sheet for API success/failure feedback |
| `InstapayAccountTile` | Selectable tile: account name + number + deeplink |
| `ImageUploadTile` | Upload picker + preview thumbnail |
| `StepIndicator` | Progress bar for multi-step forms |
| `NotificationItem` | Individual notification row with read/unread state |
| `TimelineItem` | Activity feed row with icon + time |
| `ForceUpdateSheet` | Blocking update modal with store link |
| `NoInternetBanner` | Inline connectivity warning |
| `CancelRequestWidget` | Confirm-cancel dialog for pending registration |
| `ChangePasswordWidget` | Change password form (bottom sheet) |
| `ConfirmPasswordWidget` | Confirm password dialog (for destructive actions) |
| `ContactDialogWidget` | Contact dialog shown from Login page |
| `RegisterationButtomSheetWidget` | Registration confirmation bottom sheet with group picker |

---

## 13. Architecture

### Folder Structure

```
lib/
  core/
    constants/
      app_constants.dart          # applicationCode = '51', LocalAppVersion
      api_constants.dart          # base URL, all endpoint paths
      firebase_constants.dart     # collection names, field names
      route_names.dart            # all route path constants
    theme/
      app_theme.dart
      app_colors.dart
      app_text_styles.dart
    router/
      app_router.dart             # go_router, all 23 routes
    network/
      dio_client.dart             # Dio, base URL, cookie jar, interceptors
      api_response.dart           # Typed response wrapper
    utils/
      extensions.dart
      validators.dart
      formatters.dart             # dateTimeFormat, parseDateTime
      connectivity_service.dart
  shared/
    models/
      class_model.dart
      student_model.dart
      notification_model.dart
      instapay_account_model.dart
      attendance_model.dart
      wallet_transaction_model.dart
    widgets/                      # All reusable widgets from §12
    providers/
      app_state_provider.dart     # Riverpod: same field names + SP keys
  firebase/
    auth/
      firebase_auth_manager.dart  # signIn, createUser, signOut, deleteUser
    firestore/
      collections.dart
      user_record.dart
      notification_record.dart
      rating_record.dart
      student_activity_record.dart
      app_version_record.dart
    messaging/
      push_notification_service.dart
      fcm_token_service.dart
  features/
    auth/
      data/
        auth_repository.dart      # Login, Logout, Create, WA OTP, Delete, ForgotPW
      presentation/
        login_screen.dart
        whatsapp_otp_screen.dart
        forgot_password_sheet.dart
    home/
      data/
        home_repository.dart      # RegisteredClasses, AttendanceRegisteration, WalletBalance
      presentation/
        home_screen.dart
        notifications_screen.dart
        recent_activity_screen.dart
    classes/
      data/
        classes_repository.dart   # AttendanceCall, WalletTransactions, ClassGroup
      presentation/
        class_details_screen.dart
        attendance_transaction_screen.dart
        wallet_transaction_screen.dart
        rating_screen.dart
    attendance/
      data/
        attendance_repository.dart  # RequestAttendance, ParseImage, GetInstaPay, AttendanceRequestData
      presentation/
        attendance_request_screen.dart
        attendance_request_list_screen.dart
        att_success_screen.dart
    wallet/
      data/
        wallet_repository.dart    # RequestWalletRequest, WalletRequestData
      presentation/
        wallet_request_screen.dart
        wallet_success_screen.dart
    registration/
      data/
        registration_repository.dart  # OpenedRegisteration, RequestStatus, RequestRegisteration, addRegisteration, cancelRequest
      presentation/
        registration_screen.dart
        registration_request_screen.dart
        registration_bottom_sheet.dart
    contact/
      presentation/
        contact_screen.dart
        mubarmij_contact_screen.dart
    profile/
      data/
        profile_repository.dart   # ChangePassword, DeleteStudent, ChooseStudent
      presentation/
        profile_screen.dart
        choose_student_screen.dart
    shared_results/
      presentation/
        success_screen.dart
        failed_response_screen.dart
  main.dart
```

### State Management: Riverpod 2.x

- `AppStateNotifier` replaces `FFAppState` — same fields, same SharedPreferences keys
- Feature-level `AsyncNotifierProvider` for API loading states
- Firestore streams via `StreamProvider`

### HTTP: Dio

- Single `DioClient` singleton, base URL `https://ogs.mubarmijonline.com`
- Cookie jar for session management
- Multipart: `FormData.fromMap()` with `MultipartFile.fromBytes()`
- Interceptors: logging, error normalization

---

## 14. Dependencies (pubspec.yaml)

```yaml
dependencies:
  flutter:
    sdk: flutter
  # Firebase
  firebase_core: ^3.x.x
  cloud_firestore: ^5.6.9
  firebase_auth: ^5.6.0
  firebase_messaging: ^15.2.7
  firebase_crashlytics: ^4.3.7
  firebase_storage: ^12.4.7
  firebase_performance: ^0.10.1+7
  cloud_functions: ^5.5.2
  # State / nav
  flutter_riverpod: ^2.x.x
  riverpod_annotation: ^2.x.x
  go_router: ^12.1.3
  # Auth
  google_sign_in: ^6.3.0
  sign_in_with_apple: ^7.0.1
  # HTTP / storage
  dio: ^5.x.x
  cookie_jar: ^4.x.x
  dio_cookie_manager: ^3.x.x
  shared_preferences: ^2.5.3
  # Media
  image_picker: ^1.1.2
  file_picker: ^10.1.9
  photo_view: ^0.15.0
  video_player: ^2.10.0
  # UI
  google_fonts: ^6.3.3
  flutter_animate: ^4.5.0
  flutter_spinkit: ^5.2.0
  shimmer: ^3.x.x
  flutter_rating_bar: ^4.0.1
  barcode_widget: ^2.0.3
  auto_size_text: ^3.0.0
  expandable: ^5.0.1
  font_awesome_flutter: ^10.7.0
  pinput: ^5.x.x
  # Utilities
  easy_debounce: ^2.0.1
  url_launcher: ^6.3.1
  internet_connection_checker_plus: any
  package_info_plus: any
  intl: ^0.20.2
  timeago: ^3.7.1
  lottie: ^3.1.2
  flutter_local_notifications: ^18.0.1

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^4.x.x
  build_runner: ^2.x.x
  riverpod_generator: ^2.x.x
```

---

## 15. Design System

### Color Palette

| Token | Hex | Usage |
|---|---|---|
| `primary` | `#0B2A4D` | Nav bar, headers, primary buttons |
| `accent` | `#C9A84C` | CTA highlight, active nav indicator, badges |
| `surface` | `#FFFFFF` | Cards, sheets |
| `background` | `#F4F6FA` | Screen background |
| `error` | `#E53935` | Error states, Canceled/Rejected status |
| `success` | `#19B374` | Success states, Approved status |
| `warning` | `#C96F46` | Pending status (tertiary) |
| `textPrimary` | `#0D1B2A` | Primary text |
| `textSecondary` | `#6B7280` | Secondary / hint text |

### Original FlutterFlow Theme Colors (for reference)

| Token | Light | Dark |
|---|---|---|
| `primary` | `#105DFB` | `#105DFB` |
| `secondary` | `#8AC7FF` | `#8AC7FF` |
| `tertiary` | `#EE8B60` | `#EE8B60` |
| `alternate` | `#E0E3E7` | `#212836` |
| `primaryText` | `#12151C` | `#FFFFFF` |
| `secondaryText` | `#5A5C60` | `#A1A0A3` |
| `primaryBackground` | `#F6F6F6` | `#12151C` |
| `secondaryBackground` | `#FFFFFF` | `#151820` |
| `success` | `#02CA79` | `#02CA79` |
| `warning` | `#C96F46` | `#C96F46` |
| `error` | `#E65454` | `#E65454` |

### Typography

| Style | Font | Weight | Size |
|---|---|---|---|
| `displayLarge` | Outfit | Bold | 28 |
| `headlineMedium` | Outfit | SemiBold | 22 |
| `titleLarge` | Outfit | SemiBold | 18 |
| `bodyLarge` | Inter | Regular | 16 |
| `bodyMedium` | Inter | Regular | 14 |
| `labelLarge` | Outfit | Medium | 14 |
| `labelSmall` | Outfit | Medium | 11 |

### Component Patterns

- **Cards:** `BorderRadius.circular(16)`, elevation 2, surface color
- **Bottom sheets:** `DraggableScrollableSheet` with handle indicator
- **Dialogs:** `BorderRadius.circular(20)` |
- **Status badges left border:** Pending → tertiary/yellow, Approved → `#19B374` green, Canceled/Rejected → error red
- **Loading:** Shimmer skeleton for list content; `CircularProgressIndicator` for button actions
- **Empty states:** SVG illustration (120×120) + heading + body + optional CTA
- **Motion:** Staggered fade+slide-up via `flutter_animate`, shared-axis page transitions

---

## 16. Implementation Phases

### Phase 1 — Bootstrap

- [ ] `flutter create ogs_center_revamp --org com.mycompany`
- [ ] Set `applicationId` = `com.mycompany.ogscenter`
- [ ] Set `CFBundleIdentifier` = `com.mycompany.ogscenter`
- [ ] Copy `google-services.json` from original `android/app/`
- [ ] Copy `GoogleService-Info.plist` from original `ios/Runner/`
- [ ] `flutterfire configure --project=ogshub-af6b5` or manual `firebase_options.dart`
- [ ] Add all dependencies to `pubspec.yaml`
- [ ] `AppTheme`, `AppColors`, `AppTextStyles`
- [ ] `AppRouter` (go_router, all 23 routes)
- [ ] `DioClient` with base URL + cookie jar
- [ ] `AppStateNotifier` (Riverpod, all 17 fields, same SP keys)
- [ ] `android/app/build.gradle`: compileSdk 36, minSdk 23, all plugins
- [ ] `AndroidManifest.xml`: permissions, deep-links, launch mode
- [ ] `Info.plist`: permissions, URL schemes, background modes
- [ ] `Runner.entitlements`: `aps-environment = production`
- [ ] Copy `proguard-rules.pro`

### Phase 2 — Auth Feature

- [ ] `firebase_auth_manager.dart` (signIn, createUser, signOut, deleteUser)
- [ ] All 10 auth API methods in `auth_repository.dart`
- [ ] `WelcomeScreen` (splash + session check)
- [ ] `LoginScreen` (Login tab + Register tabs for student & parent)
- [ ] `WhatsAppOTPScreen`
- [ ] `ForgotPasswordSheet`
- [ ] `ContactDialogWidget`

### Phase 3 — Main Shell + Home

- [ ] Bottom nav shell (4 tabs, Material 3 `NavigationBar`)
- [ ] `HomeScreen` (2 API calls, class cards, notification bell + badge)
- [ ] `NotificationsScreen` (Firestore stream, mark-as-read on dispose)
- [ ] `RecentActivityScreen` (`OgsRecentAttendanceCall`, timeline list)
- [ ] Internet connectivity guard
- [ ] App version gate (Firestore query on home init)
- [ ] `ForceUpdateScreen` (Android + iOS variants)

### Phase 4 — Class + Payment Features

- [ ] `ClassDetailsScreen` (wallet balance API, payment info, rating, attendance history)
- [ ] `AttendanceRequestScreen` (InstaPay flow: accounts GET → image upload → OCR parse → validation → MULTIPART submit)
- [ ] `WalletRequestScreen` (same InstaPay flow, different validation + body)
- [ ] `AttendanceTransactionScreen` (receipt + QR code)
- [ ] `WalletTransactionScreen` (2-tab history)
- [ ] `RatingScreen` (Firestore write)
- [ ] `AttendanceRequestListScreen`

### Phase 5 — Registration Feature

- [ ] `RegistrationScreen` (2-tab: browse + your requests)
- [ ] `RegisterationButtomSheet` (group picker, class details display)
- [ ] `RegistrationRequestScreen` (paid MULTIPART + free JSON paths, push notification on success)
- [ ] Search with `easy_debounce` (400ms)
- [ ] Cancel request dialog + `OgscancelRequestCall`

### Phase 6 — Profile + Contact

- [ ] `ProfileScreen` (avatar, info rows, expandable settings)
- [ ] `ChangePasswordWidget` + `ConfirmPasswordWidget`
- [ ] `ChooseStudentScreen` (parent accounts)
- [ ] `ContactScreen` (card layout, all `url_launcher` links)
- [ ] `MubarmijContactScreen`

### Phase 7 — Push Notifications + Audit

- [ ] `PushNotificationService` (permission, token, onTokenRefresh)
- [ ] `FcmTokenService` (`addFcmToken` Cloud Function via `cloud_functions`)
- [ ] Background / terminated message routing
- [ ] `studentActivity()` audit writes on all key actions
- [ ] `ff_user_push_notifications` write for registration success push dispatch

### Phase 8 — Polish & QA

- [ ] `flutter_animate` staggered list animations
- [ ] Shared-axis page transitions
- [ ] Shimmer skeleton loaders on all lists
- [ ] All empty states with illustrations
- [ ] Pull-to-refresh on all list screens
- [ ] Image viewing (`photo_view`) on InstaPay screenshots
- [ ] Firebase Crashlytics initialization
- [ ] Firebase Performance monitoring
- [ ] Android proguard / minification check
- [ ] iOS `Podfile` pod install
- [ ] Test all 32 API endpoints
- [ ] Test push notification (foreground, background, terminated)
- [ ] Test version gate (mismatch → force update)
- [ ] Test parent account full flow
- [ ] Verify SharedPreferences keys match original

---

## 17. Verification Checklist

- [ ] Student login → session persists on cold restart
- [ ] Parent login → chooseStudent gate → switch student updates all AppState
- [ ] `chooseStudent` sets `logginFlag = false` and `studentParentFlag = true` (exactly as original)
- [ ] WhatsApp OTP: send → enter code → confirm → expire
- [ ] Register new student account (with `code: "51"`) → OTP → home
- [ ] Register new parent account → OTP → home → chooseStudent
- [ ] Home loads both registered class & attendance class lanes
- [ ] Notification badge shows correct unread count from Firestore
- [ ] Attendance card only navigable if `appointment_date == today`; else shows snackbar
- [ ] Home calls `OgsWalletBalanceCall` before navigating to attendance (gets current balance)
- [ ] InstaPay OCR: upload clear image → 6 fields populated (green = approved)
- [ ] InstaPay OCR: blurry/wrong image → fields reset → snackbar "Kindly upload clear image"
- [ ] InstaPay OCR: `total_amount == "Not Found"` → treated as failure
- [ ] Attendance request: no-image path → dialog → submit without payment (only if balance sufficient or paymentType == "class")
- [ ] Attendance request: MULTIPART upload → receipt + QR renders
- [ ] Wallet request: MULTIPART upload → success screen (stack replaced via goNamed)
- [ ] Wallet request: image is required (no no-image path)
- [ ] Registration paid: MULTIPART → push notification fired → Firestore notification doc written → SuccWidget
- [ ] Registration free: JSON path (only `class_id` + `student_id`)
- [ ] Cancel pending registration → `OgscancelRequestCall`
- [ ] Rating write to Firestore `rating` collection
- [ ] Notifications stream live from Firestore; all marked `read: true` on page dispose
- [ ] Recent Activity tap → `AttendanceTransactionWidget` with all 13 params
- [ ] Class Details: `paymentType == 'session'` shows wallet balance; `paymentType == 'class'` shows fees/paid/remaining
- [ ] Wallet Transaction: Tab 1 shows transactions; Tab 2 shows requests with status colors
- [ ] Change password → re-login verified
- [ ] Delete account → Firebase user removed + AppState cleared
- [ ] Force update: version mismatch → user signed out → blocking screen → store link
- [ ] Push in foreground / background / terminated → correct routing
- [ ] Deep link `ogscenter://ogscenter.com` opens correct screen
- [ ] No-internet → `NoInternetConnectionWidget` dialog shown
- [ ] All `url_launcher` links work (phone, WhatsApp, Instagram, website, maps)
- [ ] QR encodes `{attendanceID}__{studentId}` correctly via `barcode_widget`
- [ ] SharedPreferences keys match original → session survives app update
- [ ] `transaction_date` formatted `"yyyy-MM-dd hh:mm"` in Attendance + Registration
- [ ] `transaction_date` sent **raw** in Wallet Request
- [ ] `class_group` present in Attendance + Registration body, absent from Wallet
- [ ] `session_price` present in Attendance body only
- [ ] Status colors: Pending → tertiary yellow, Approved → `#19B374`, Canceled/Rejected → error red
- [ ] `studentActivity` audit logged for: LogIn, LogOut, Request Attendance, Add Wallet Transaction, Request Registeration, Check Attendance Transaction

---

## 18. Complete API Response JSON Examples

Every API's exact response JSON shape, extracted from source code static accessors and widget `getJsonField` usage.

### API 1 — `OgsLoginCall` Response

```json
{
  "state": "success",
  "student_id": 123,
  "student_name": "Ahmed Diab",
  "student_mobile": "1234567890",
  "parent_mobile": "0987654321",
  "educational_system": "IGCSE",
  "first_letter": "A",
  "last_letter": "D",
  "student_email": "ahmed@example.com"
}
```

**Other `state` values:** `"wrong_password"`, `"user_does_not_exist"`, `"needs_to_register"`, `"parent_not_verified"`, `"parent_needs_to_register"`, `"wrong_account_type"`

> **Note:** `wallet_balance` is NOT in the login response. It is fetched separately via `OgsWalletBalanceCall`.

### API 2 — `OgsChangePasswordCall` Response

```json
{
  "state": "success"
}
```

### API 3 — `OgsLogoutCall` Response

```json
{
  "state": "success"
}
```

### API 4 — `OgsCreateParentAccountCall` Response

```json
{
  "state": "success",
  "wa_code": 1234
}
```

### API 5 — `OgsCreateStudentCall` Response

```json
{
  "state": "success",
  "student_id": 456
}
```

**Other `state` values:** `"student_already_exists"`

### API 6 — `OgsConfirmWAcodeCall` Response

```json
{
  "state": "success",
  "wa_code": 1234
}
```

### API 7 — `OgsWAcodeExpireCall` Response

```json
{
  "state": "success",
  "wa_code": 1234
}
```

### API 8 — `OgsSendWAcodeCall` Response

```json
{
  "state": "success"
}
```

**Other `state` values:** `"account_already_exists"`

### API 9 — `OgsDeleteStudentCall` Response

```json
{
  "state": "success"
}
```

### API 10 — `OgsForgotPasswordCall` Response

```json
{
  "state": "success"
}
```

### API 11 — `OgsRegisteredClassesCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "class_id": 101,
      "display_name": "Mathematics",
      "student_id": 123,
      "dr_name": "Dr. Ahmed",
      "class_group": "Group A",
      "date": "2026-02-25",
      "attendance_count": 12,
      "payment_type": "session",
      "class_fees": 500,
      "total_paid": 300
    }
  ]
}
```

### API 12 — `OgsAttendanceRegisterationCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "class_id": 101,
      "display_name": "Mathematics",
      "dr_name": "Dr. Ahmed",
      "class_group": "Group A",
      "appointment_date": "2026-02-25",
      "appointment_time": "10:00 AM",
      "payment_type": "session",
      "class_fees": 500,
      "total_paid": 300
    }
  ]
}
```

### API 13 — `OgsWalletBalanceCall` Response

```json
{
  "balance": 750
}
```

> No static accessors — accessed directly via `getJsonField(jsonBody, r'$.balance')`.

### API 14 — `OgsOpenedRegisterationCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "class_id": 201,
      "dr_name": "Dr. Mona",
      "subject": "Physics",
      "budget": "300",
      "count_student": 25,
      "educational_system": "IGCSE",
      "date": "2026-03-01",
      "dr_mobile": "01012345678",
      "name_subject": "Advanced Physics",
      "per_value": "100",
      "center_share": "150",
      "instractor_share": "150",
      "added_by": "Admin",
      "time": "14:00",
      "payment_type": "class",
      "no_groups": 3,
      "instructor_name": "Dr. Mona Ibrahim",
      "instructor_id": 50,
      "details": "Advanced level physics course",
      "disappear": 0,
      "code": 51,
      "appear": 1,
      "display_name": "Physics 101",
      "extra_details": "Min 2 sessions per week",
      "min_class_fees": 200
    }
  ],
  "reason": ""
}
```

> `display_name`, `extra_details`, `min_class_fees` are accessed only via `getJsonField` in widgets (no static accessor).

### API 15 — `OgsRequestStatusCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "class_id": 201,
      "pending_registeration_id": 555,
      "display_name": "Physics 101",
      "instructor_name": "Dr. Mona Ibrahim",
      "transaction_amount": 300,
      "request_date": "2026-02-24 10:30 AM",
      "approved_date": "2026-02-24 02:00 PM",
      "request_status": "Approved",
      "dr_name": "Dr. Mona",
      "subject": "Physics",
      "budget": "300",
      "count_student": 25,
      "educational_system": "IGCSE",
      "date": "2026-03-01",
      "dr_mobile": "01012345678",
      "name_subject": "Advanced Physics",
      "per_value": "100",
      "center_share": "150",
      "instractor_share": "150",
      "added_by": "Admin",
      "time": "14:00",
      "payment_type": "class",
      "no_groups": 3,
      "instructor_id": 50,
      "details": "Advanced level physics course",
      "disappear": 0,
      "code": 51,
      "appear": 1
    }
  ],
  "reason": ""
}
```

> `request_status` values: `"Pending"`, `"Approved"`, `"Canceled"`, `"Rejected"`
> Widget-only fields (no static accessor): `pending_registeration_id`, `display_name`, `instructor_name`, `transaction_amount`, `request_date`, `approved_date`

### API 16 — `OgsRequestRegisterationCall` Response (Paid — MULTIPART)

```json
{
  "state": "success",
  "data": [],
  "reason": "Registration submitted successfully"
}
```

> Same shared 23-field schema in `data`. Widget reads `$.reason` on failure.

### API 17 — `OgsaddRegisterationCall` Response (Free — JSON)

```json
{
  "state": "success",
  "data": [],
  "reason": ""
}
```

### API 18 — `OgscancelRequestCall` Response

```json
{
  "state": "success",
  "data": [],
  "reason": "Request cancelled successfully"
}
```

> Widget reads `$.reason` via `OgscancelRequestCall.reason()` static accessor for SnackBar message.

### API 19 — `OgsRequestAttendanceCall` Response (MULTIPART)

```json
{
  "state": "success",
  "data": [],
  "reason": "Attendance registered successfully"
}
```

> On `state != "success"`, `$.reason` is passed to the FailedResponse screen.

### API 20 — `OgsAttendanceCall` Response (History)

```json
{
  "state": "success",
  "data": [
    {
      "display_name": "Mathematics",
      "instructor_name": "Dr. Ahmed",
      "class_group": "Group A",
      "added_date2": "25 Feb 2026 10:00 AM",
      "money_paid": 150
    }
  ]
}
```

### API 21 — `OgsAttendanceRequestDataCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "attendance_request_id": 789,
      "display_name": "Mathematics",
      "instructor_name": "Dr. Ahmed",
      "money_paid": 150,
      "request_date": "Mon, 24 Feb 10:30 AM",
      "approved_date": "Mon, 24 Feb 02:00 PM",
      "request_status": "Approved"
    }
  ]
}
```

> `request_status` values: `"Pending"`, `"Approved"`, else = error

### API 22 — `OgsRecentAttendanceCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "attendance_id": 1001,
      "display_name": "Mathematics",
      "instructor_name": "Dr. Ahmed",
      "class_group": "Group A",
      "added_date2": "25 Feb 2026 10:00 AM",
      "money_paid": 150,
      "educational_system": "IGCSE",
      "date": "2026-02-25",
      "time": "10:00",
      "added_by": "Mobile App",
      "expenses": 50,
      "payment_type": "session",
      "payment_method": "InstaPay",
      "currency": "EGP"
    }
  ]
}
```

### API 23 — `OgsRequestWalletRequestCall` Response (MULTIPART)

```json
{
  "state": "success",
  "data": [],
  "reason": "Wallet request submitted successfully"
}
```

### API 24 — `OgsWalletRequestDataCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "wallet_request_id": 333,
      "display_name": "Mathematics",
      "instructor_name": "Dr. Ahmed",
      "request_date": "Mon, 24 Feb 10:30 AM",
      "approved_date": "Mon, 24 Feb 02:00 PM",
      "request_status": "Approved"
    }
  ]
}
```

### API 25 — `OgsWalletTransactionsCall` Response

```json
{
  "data": [
    {
      "mobile_source": "InstaPay",
      "added_date2": "25 Feb 2026 10:00 AM",
      "balance": 500
    }
  ]
}
```

### API 26 — `OgsChooseStudentCall` Response

```json
{
  "state": "success",
  "data": [
    {
      "student_id": 123,
      "student_name": "Ahmed Diab",
      "student_mobile": "1234567890",
      "parent_mobile": "0987654321",
      "educational_system": "IGCSE",
      "class_id": 0,
      "dr_name": "",
      "subject": "",
      "budget": "",
      "count_student": 0,
      "date": "",
      "dr_mobile": "",
      "name_subject": "",
      "per_value": "",
      "center_share": "",
      "instractor_share": "",
      "added_by": "",
      "time": "",
      "payment_type": "",
      "no_groups": 0,
      "instructor_name": "",
      "instructor_id": 0,
      "details": "",
      "disappear": 0,
      "code": 0,
      "appear": 0
    }
  ]
}
```

> No `$.reason` accessor (unlike other shared-schema APIs).
> Widget reads: `$.data`, then per-item `$.student_id`, `$.student_name`, `$.student_mobile`, `$.parent_mobile`, `$.educational_system`.

### API 27 — `OgsgetClassGroupCall` Response

```json
[
  { "class_group": "Group A" },
  { "class_group": "Group B" },
  { "class_group": "Group C" }
]
```

> Root is a JSON array (not object). Accessor: `$[:].class_group` → `List<String>`.

### API 28 — `OgsgetClassGroupStudentCall` Response

```json
[
  { "class_group": "Group A" }
]
```

> Same shape as `OgsgetClassGroupCall`.

### API 29 — `OgsGetInstaPayAccountsCall` Response

```json
[
  {
    "account_name": "OGS Center",
    "number": "01012345678",
    "url": "https://ipn.eg/S/ogscenter/instapay/..."
  }
]
```

> Root is a JSON array. Accessors: `$[:].account_name`, `$[:].number`, `$[:].url`.

### API 30 — `OgsParseImageCall` Response (OCR)

```json
{
  "state": "success",
  "transaction_approved": "Transaction Approved",
  "total_amount": "500",
  "date": "2026-02-24 14:30",
  "reference": "123456789",
  "receiver_account": "01234567890",
  "ogs_account_found": "Exist"
}
```

**Failure case:**

```json
{
  "state": "failed",
  "transaction_approved": "Not Found",
  "total_amount": "Not Found",
  "date": "Not Found",
  "reference": "Not Found",
  "receiver_account": "Not Found",
  "ogs_account_found": "Not Found"
}
```

> Only `$.state` has a static accessor. All other fields accessed via `getJsonField` in widgets.

### API 31 — `OgsWhatsAppCall` Response

```json
{
  "data": {
    "status": "sent"
  }
}
```

> Accessor: `$.data.status (String)` via `waMessageStatus`.

### API 32 — `SendpushNotificationCall` Response

```json
{}
```

> Placeholder — actual push dispatch is via Firestore `ff_user_push_notifications` + Cloud Functions.

---

## 19. Complete Page-by-Page Flow Sequences

### Page Flow 1: Welcome (Splash)

```
┌──────────────────────────────────────────────────────────┐
│ WELCOME SCREEN                                            │
├──────────────────────────────────────────────────────────┤
│ 1. Show branded animation (fade + scale + bounce)         │
│ 2. Post-frame callback fires immediately:                 │
│    → context.goNamed('loginPage')                         │
│      with bottomToTop transition, 2000ms duration         │
│                                                           │
│ NOTE: No logginFlag check here — that happens on Login    │
│       page's initState                                    │
└──────────────────────────────────────────────────────────┘
```

### Page Flow 2: Login / Register

```
┌──────────────────────────────────────────────────────────────────┐
│ LOGIN PAGE — initState                                            │
├──────────────────────────────────────────────────────────────────┤
│ 1. setDarkModeSetting(context, ThemeMode.light)                   │
│ 2. getVersionAndBuildNumber() → _model.versionNumber              │
│ 3. IF FFAppState().logginFlag == true:                            │
│    → context.pushNamed('HomePage') → RETURN                      │
│ 4. ELSE → show login UI                                          │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ TAB 1: SIGN IN — Button Handler                                   │
├──────────────────────────────────────────────────────────────────┤
│ 1. IF accountTypeLoginValue == null/'':                           │
│    → SnackBar: "Must Choose Account Type..."                      │
│    → RETURN                                                       │
│                                                                   │
│ 2. Validate formKey1                                              │
│                                                                   │
│ 3. manualInternetChecker()                                        │
│    ├─ FALSE → show NoInternetConnectionWidget dialog              │
│    │           → RETURN                                           │
│    └─ TRUE ↓                                                      │
│                                                                   │
│ 4. VERSION CHECK:                                                 │
│    a. queryAppVersionRecordOnce() → versionNumberFirebase         │
│    b. getVersionAndBuildNumber() → localAppVersion                │
│    c. FFAppState().LocalAppVersion = localAppVersion              │
│    d. FFAppState().FireBaseAppVersion = versionNumberFirebase      │
│    e. IF isVersionUpToDate() == false:                            │
│       ├─ Android → show NeedToUpdateAndroidWidget dialog          │
│       └─ iOS → show NeedToUpdateIOSWidget dialog                  │
│       → RETURN                                                    │
│                                                                   │
│ 5. OgsLoginCall(mobile, password, accountType)                    │
│                                                                   │
│ 6. RESPONSE BRANCHING:                                            │
│                                                                   │
│    ● "success":                                                   │
│      a. Firebase signInWithEmail(email, password)                 │
│         - Student email: $.student_email from response            │
│         - Parent email: "no_email@ogscenter.com"                  │
│      b. getFCM() → FFAppState().FCMtoken                          │
│                                                                   │
│      IF accountType == 'student':                                 │
│        - Set AppState: studentID, studentName, studentMobile,     │
│          logginFlag=true, parentmobile, educationalsystem,        │
│          firstletter (fallback 'O'), lastletter (fallback 'G'),   │
│          studentParentFlag=false, email                           │
│        - Firestore UPDATE user doc: studentId, displayName,       │
│          educationalSystem, phoneNumber                           │
│        - studentActivity('Login')                                 │
│        → goNamedAuth('HomePage')                                  │
│                                                                   │
│      IF accountType == 'parent':                                  │
│        - FFAppState().prParentMobile = mobileTextField            │
│        - FFAppState().studentParentFlag = true                    │
│        → goNamedAuth('ChooseStudent')                             │
│                                                                   │
│    ● "wrong_password":                                            │
│      → AlertDialog: "Sorry" / "Wrong Password .."                 │
│                                                                   │
│    ● "user_does_not_exist":                                       │
│      → ConfirmDialog: "Would you like to register?"               │
│        YES → switch to register tab, pre-fill mobile+password     │
│        NO → dismiss                                               │
│                                                                   │
│    ● "needs_to_register":                                         │
│      → AlertDialog: "Complete Registeration" /                    │
│        "Please complete your registeration"                       │
│      → Switch to register tab, pre-fill mobile                    │
│                                                                   │
│    ● "parent_not_verified":                                       │
│      → Show ContactDialogWidget dialog                            │
│        (shows admin contact info)                                 │
│                                                                   │
│    ● "parent_needs_to_register":                                  │
│      → AlertDialog: "Complete Registeration"                      │
│      → Switch to last tab (parent register)                       │
│                                                                   │
│    ● "wrong_account_type":                                        │
│      → AlertDialog: "Wrong Credentials" /                         │
│        "Kindly Review Entered Data"                               │
│                                                                   │
│    ● default:                                                     │
│      → SnackBar: "Something Went Wrong..."                        │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ TAB 1: FORGOT PASSWORD — Handler                                  │
├──────────────────────────────────────────────────────────────────┤
│ 1. OgsForgotPasswordCall(mobile: mobileTextField)                 │
│ 2. IF state == 'success':                                         │
│    → AlertDialog: "New Password sent to you mobile via WhatsApp." │
│ 3. ELSE IF state == 'user_does_not_exist':                        │
│    → AlertDialog: "Number does not exist"                         │
│ 4. ELSE:                                                          │
│    → SnackBar: "Something Went Wrong..."                          │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ TAB 2: REGISTER STUDENT — Button Handler                          │
├──────────────────────────────────────────────────────────────────┤
│ 1. IF passwords don't match:                                      │
│    → SnackBar: "Passwords don't match!" → RETURN                  │
│                                                                   │
│ 2. IF student mobile == parent mobile:                            │
│    → SnackBar: "Student and Parent Mobile are the same!" → RETURN │
│                                                                   │
│ 3. Validate formKey2                                              │
│                                                                   │
│ 4. IF educationalSystemCreateValue == null:                       │
│    → SnackBar: "Please Choose Edu System" → RETURN                │
│                                                                   │
│ 5. SnackBar: "Checking..."                                        │
│                                                                   │
│ 6. OgsSendWAcodeCall(mobile, accountType:'student')               │
│    ├─ 'success':                                                  │
│    │   → Show WhatsAppCodeConfrimWidget bottom sheet               │
│    │     (PIN code: 4 digits, 60-second timer)                    │
│    │                                                              │
│    │   AFTER sheet closes:                                        │
│    │   IF waCodeFlag == true:                                     │
│    │     a. OgsCreateStudentCall(all fields, code:"51")           │
│    │     b. IF state=='success':                                  │
│    │        - Show LoadingWidget (blocking)                       │
│    │        - Firebase createAccountWithEmail(email, password)    │
│    │        - Firestore: create user doc                          │
│    │        - Wait 2 seconds                                     │
│    │        - QueryUserRecordCount(email) → countOfEmail          │
│    │        - IF countOfEmail == '1':                             │
│    │          → SnackBar: "Account Created!"                     │
│    │          → Switch to login tab                              │
│    │          → Pre-fill all login fields                        │
│    │          → waCodeFlag = false                               │
│    │        - ELSE:                                              │
│    │          → OgsDeleteStudentCall(mobile) [cleanup]           │
│    │          → AlertDialog: "Failed to create account"          │
│    │     c. IF state=='student_already_exists':                   │
│    │        → SnackBar: "Student Already Exists"                  │
│    │     d. ELSE:                                                 │
│    │        → SnackBar: "Something Went Wrong With Account..."    │
│    │   ELSE (waCodeFlag false):                                   │
│    │     → SnackBar: "Something Went Wrong With Code..."          │
│    │                                                              │
│    ├─ 'account_already_exists':                                   │
│    │   → SnackBar: "Account Already Exists!"                      │
│    └─ else:                                                       │
│        → SnackBar: "Something Went Wrong Sending WA Code"         │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ TAB 2: REGISTER PARENT — Button Handler                           │
├──────────────────────────────────────────────────────────────────┤
│ (Same WA code flow but with accountType:'parent')                 │
│ 1. OgsCreateParentAccountCall(parentMobileCreate, parentPassword) │
│ 2. IF state=='success':                                           │
│    → OgsSendWAcodeCall(mobile, 'parent')                          │
│    → Show WhatsAppCodeConfrimWidget                               │
│ 3. Handle same as student registration flow                       │
└──────────────────────────────────────────────────────────────────┘

### Page Flow 3: WhatsApp OTP Confirm (Standalone Page)

```
┌──────────────────────────────────────────────────────────────────┐
│ WHATSAPP CONFIRM — Standalone Page (not component)                │
├──────────────────────────────────────────────────────────────────┤
│ Params: mobile (String), accountType (String)                     │
│                                                                   │
│ Form: text field (waCodeTextController), no timer on this page    │
│                                                                   │
│ "Confirm" button:                                                 │
│   1. OgsConfirmWAcodeCall(waCode, accountType, mobile)            │
│   2. IF state == 'success':                                       │
│      → context.pushNamed('loginPage')                             │
│   3. ELSE:                                                        │
│      → SnackBar: "Wrong Code"                                     │
└──────────────────────────────────────────────────────────────────┘

### WhatsApp OTP Component (in bottom sheet during registration)

```
┌──────────────────────────────────────────────────────────────────┐
│ WHATSAPP CODE CONFRIM WIDGET (Component — shown in bottom sheet)  │
├──────────────────────────────────────────────────────────────────┤
│ Params: mobile (String), accountType (String)                     │
│                                                                   │
│ PIN field: 4-digit PinCodeTextField, auto-focus, numeric keyboard │
│ Timer: FlutterFlowTimer (60 seconds countdown, MM:SS format)      │
│                                                                   │
│ ON TIMER END:                                                     │
│   1. OgsWAcodeExpireCall(mobile)                                  │
│   2. Navigator.pop(context)                                       │
│   3. SnackBar: "Expired!"                                         │
│   4. waCodeFlag = false                                           │
│                                                                   │
│ "Verify" button:                                                  │
│   1. OgsConfirmWAcodeCall(waCode, accountType, mobile)            │
│   2. IF state == 'success':                                       │
│      → Navigator.pop(context)                                     │
│      → FFAppState().waCodeFlag = true                             │
│   3. ELSE:                                                        │
│      → FFAppState().waCodeFlag = false                            │
│      → Navigator.pop(context)                                     │
│      → SnackBar: "Wrong Code!"                                    │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 4: Home Dashboard

```
┌──────────────────────────────────────────────────────────────────┐
│ HOME PAGE — initState (Sequential)                                │
├──────────────────────────────────────────────────────────────────┤
│ 1. manualInternetChecker()                                        │
│    └─ FALSE → show NoInternetConnectionWidget dialog              │
│                                                                   │
│ 2. queryUserRecordCount(where:                                    │
│      email=='', display_name=='', student_id==0,                  │
│      phone_number=='', educational_system=='')                    │
│    └─ IF count != 0 → signOut + go to LoginPage                   │
│                                                                   │
│ 3. getVersionAndBuildNumber() → LocalAppVersion                   │
│                                                                   │
│ 4. queryAppVersionRecordOnce(singleRecord) → FireBaseAppVersion   │
│                                                                   │
│ 5. IF isVersionUpToDate() == false:                               │
│    → signOut                                                      │
│    ├─ Android → NeedToUpdateAndroidWidget (blocking dialog)       │
│    └─ iOS → NeedToUpdateIOSWidget (blocking dialog)               │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ HOME PAGE — build (3 main sections)                               │
├──────────────────────────────────────────────────────────────────┤
│                                                                   │
│ ● NOTIFICATION BADGE (Firestore stream):                          │
│   queryNotificationRecordCount(                                   │
│     where: student_id == FFAppState().studentID,                  │
│            read == false)                                         │
│   → Shows count badge on bell icon                                │
│   → Bell tap → NotificationsWidget                                │
│                                                                   │
│ ● SECTION 1 — Registered Classes (FutureBuilder):                 │
│   API: OgsRegisteredClassesCall(studentId)                        │
│   Empty → EmptyRegisteredClassesWidget                            │
│   Per card displays: display_name, dr_name, class_group,          │
│     date, attendance_count                                        │
│   Card tap → ClassDetailsWidget(                                  │
│     classid, subject=display_name, studentid,                     │
│     drname, wallet=0, paymentType, classFees, totalPaid)          │
│                                                                   │
│ ● SECTION 2 — Attendance Classes (FutureBuilder):                 │
│   API: OgsAttendanceRegisterationCall(studentId)                  │
│   Empty → EmptyAttendanceClassesWidget                            │
│   Card tap:                                                       │
│     a. OgsWalletBalanceCall(studentId, classId)                   │
│     b. IF appointment_date == today (yyyy-MM-dd):                 │
│        → AttendanceRequestWidget(                                 │
│            subject=display_name, drname, classid,                 │
│            paymenttype, classfees, classgroup,                    │
│            walletBalance=$.balance, totalPaid)                    │
│     c. ELSE:                                                      │
│        → SnackBar: "Sorry, Date of Attendance passed"             │
│        → setState (refresh)                                       │
│                                                                   │
│ ● BOTTOM LINKS:                                                   │
│   "Recent Activity" → RecentActivityWidget                        │
│   "Attendance History" → AttendanceRequestListWidget              │
│                                                                   │
│ ● APPBAR:                                                         │
│   Bell → NotificationsWidget                                      │
│   Plus → RegestrationWidget                                       │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 5: Registration Tab

```
┌──────────────────────────────────────────────────────────────────┐
│ REGISTRATION — Tab 0 "New Request"                                │
├──────────────────────────────────────────────────────────────────┤
│ Search: TextField with EasyDebounce (400ms delay, key:'search')   │
│   → On change: rebuild FutureBuilder with new search text         │
│                                                                   │
│ FutureBuilder: OgsOpenedRegisterationCall(                        │
│   educationalSystem: FFAppState().educationalsystem,              │
│   studentId: FFAppState().studentID,                              │
│   search: searchText ?? 'EMPTY')                                  │
│                                                                   │
│ Per card displays:                                                │
│   display_name, dr_name,                                          │
│   "Payment Per: {payment_type}", budget                           │
│                                                                   │
│ Card tap → show RegisterationButtomSheetWidget(                   │
│   subject=display_name, drname=dr_name,                           │
│   details, paymenttype=payment_type,                              │
│   classfees=budget, classid=class_id,                             │
│   paymentdetails=extra_details, min=min_class_fees)               │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ REGISTRATION — Tab 1 "Your Requests"                              │
├──────────────────────────────────────────────────────────────────┤
│ Search: same debounce pattern                                     │
│                                                                   │
│ FutureBuilder: OgsRequestStatusCall(                              │
│   educationalSystem, search: text ?? 'EMPTY', studentId)          │
│                                                                   │
│ Per card displays:                                                │
│   pending_registeration_id, display_name,                         │
│   instructor_name, transaction_amount,                            │
│   request_date (formatted "E, d MMM h:mm a"),                     │
│   approved_date (if not Pending and not Canceled),                │
│   request_status                                                  │
│                                                                   │
│ Status colors:                                                    │
│   Canceled → error red                                            │
│   Pending → tertiary (#EE8B60)                                    │
│   Approved → success (#19B374)                                    │
│   Rejected → error red                                            │
│                                                                   │
│ IF status == 'Pending':                                           │
│   Card tap → show CancelRequestWidget bottom sheet(               │
│     reqNo=pending_registeration_id,                               │
│     displayName, instructorName,                                  │
│     reqDate=request_date, status=request_status,                  │
│     classID=class_id)                                             │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 5A: Registration Bottom Sheet

```
┌──────────────────────────────────────────────────────────────────┐
│ REGISTERATION BOTTOM SHEET                                        │
├──────────────────────────────────────────────────────────────────┤
│ Displays: subject, drname, paymenttype, classfees + " EGP",      │
│   min + " EGP" (minimum fees), details (read-only text field)    │
│                                                                   │
│ Group dropdown:                                                   │
│   FutureBuilder → OgsgetClassGroupCall(classId)                   │
│   Options: classGroup list from API                               │
│   Hint: "Select Your Group"                                       │
│   Searchable: yes ("Search...")                                   │
│                                                                   │
│ "Proceed to Register" button:                                     │
│   1. IF dropDownValue is null or empty:                           │
│      → AlertDialog: "Kindly Choose Group"                         │
│   2. ELSE:                                                        │
│      → pushNamed('RegisterationRequest',                          │
│          queryParams: subject, drname, classid,                   │
│          paymenttype, classfees=min,                              │
│          classgroup=dropDownValue,                                │
│          walletBalance=0, totalPaid=0)                            │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 5B: Cancel Request Component

```
┌──────────────────────────────────────────────────────────────────┐
│ CANCEL REQUEST WIDGET (Bottom Sheet)                              │
├──────────────────────────────────────────────────────────────────┤
│ Displays: reqNo, displayName, instructorName, reqDate, status     │
│                                                                   │
│ "Cancel Request" button:                                          │
│   1. OgscancelRequestCall(pendingRegisterationId: reqNo)          │
│   2. IF succeeded:                                                │
│      → SnackBar: {reason from API} (bg=secondary)                 │
│      → studentActivity('Cancel Registeration Request',            │
│          classID, subject=displayName, details=reason)            │
│   3. ELSE:                                                        │
│      → SnackBar: "Something Went Wrong" (bg=error)                │
│   4. Navigator.pop() → pushNamed('Regestration')                  │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 6: Contact Us

```
┌──────────────────────────────────────────────────────────────────┐
│ CONTACT US (Static page — no APIs)                                │
├──────────────────────────────────────────────────────────────────┤
│ Location card → launchURL(Google Maps link)                       │
│ Phone +201025188218 → tel: launch                                 │
│ Phone +201080751162 → tel: launch                                 │
│ Website → launchURL('https://oghub.org')                          │
│ Instagram → launchURL(instagram link)                             │
│ WhatsApp → launchURL('https://wa.me/201025188218')                │
│ "Powered By MubarmiJ" → pushNamed('MubarmijContact')             │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 7: Profile

```
┌──────────────────────────────────────────────────────────────────┐
│ PROFILE PAGE                                                      │
├──────────────────────────────────────────────────────────────────┤
│ Displays from AppState:                                           │
│   Avatar: firstletter (fallback 'O') + lastletter (fallback 'G') │
│   Name: studentName                                               │
│   ID: studentID                                                   │
│   Phone: "0{studentMobile}"                                       │
│   Educational System: educationalsystem                           │
│   Email: currentUserEmail (Firebase Auth)                         │
│                                                                   │
│ Phone row tap:                                                    │
│   → AlertDialog: "To Edit Your Mobile Number,                     │
│     Kindly contact Admin"                                         │
│                                                                   │
│ "Log Out" button:                                                 │
│   1. Confirm AlertDialog: "Are you sure?" / "Cancel" / "Yes"     │
│   2. IF confirmed:                                                │
│      - FFAppState().logginFlag = false                            │
│      - Future.wait([                                              │
│          authManager.signOut(),                                    │
│          studentActivity('LogOut'),                               │
│          OgsLogoutCall()                                          │
│        ])                                                         │
│      → goNamedAuth('loginPage')                                   │
│                                                                   │
│ Expandable "More Settings":                                       │
│   "Change Password" → show ChangePasswordWidget dialog            │
│   "Delete Account":                                               │
│     1. Confirm: "Are you sure?" / "This action cannot be undone!" │
│     2. IF confirmed → show ConfirmPasswordWidget dialog           │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 7A: Change Password Component

```
┌──────────────────────────────────────────────────────────────────┐
│ CHANGE PASSWORD (Dialog)                                          │
├──────────────────────────────────────────────────────────────────┤
│ Fields: newPassword (obscure), confirmPassword (obscure)          │
│ Button disabled IF passwords don't match                          │
│                                                                   │
│ "Change Password" button:                                         │
│   1. Validate form                                                │
│   2. manualInternetChecker()                                      │
│   3. OgsChangePasswordCall(mobile: studentMobile, password)       │
│   4. IF state == 'success':                                       │
│      - studentActivity('Change Password')                         │
│      - CLEAR ALL AppState fields to defaults:                     │
│        studentID=0, studentName='', studentMobile='',             │
│        logginFlag=false, walletBalance=0, parentmobile='',        │
│        email='', educationalsystem='', firstletter='',            │
│        lastletter='', prParentMobile='',                          │
│        studentParentFlag=false, FCMtoken='',                      │
│        waCodeFlag=false, notificationcount=0                      │
│      - Navigator.pop()                                            │
│      → goNamed('loginPage') with fade transition                  │
│      → SnackBar: "Password Changed, try to login."                │
│   5. ELSE:                                                        │
│      - Navigator.pop()                                            │
│      → SnackBar: "Something Went Wrong"                           │
│                                                                   │
│ "Cancel" → Navigator.pop()                                        │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 7B: Confirm Password (Delete Account)

```
┌──────────────────────────────────────────────────────────────────┐
│ CONFIRM PASSWORD → DELETE ACCOUNT (Dialog)                        │
├──────────────────────────────────────────────────────────────────┤
│ Field: password (obscure)                                         │
│                                                                   │
│ "Delete Account" button:                                          │
│   1. Validate form                                                │
│   2. OgsLoginCall(mobile: '0{studentMobile}', password,           │
│        accountType: 'student')                                    │
│   3. IF state == 'success' (password correct):                    │
│      a. authManager.deleteUser(context) ← Firebase delete         │
│      b. OgsDeleteStudentCall(mobile) [unawaited]                  │
│      c. studentActivity('Delete Account')                         │
│      d. CLEAR ALL AppState fields (same as Change Password)       │
│      e. Navigator.pop()                                           │
│      → goNamed('loginPage') with fade transition                  │
│   4. ELSE (wrong password):                                       │
│      - Navigator.pop()                                            │
│      → SnackBar: "Wrong Password"                                 │
│                                                                   │
│ "Cancel" → Navigator.pop()                                        │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 8: Class Details

```
┌──────────────────────────────────────────────────────────────────┐
│ CLASS DETAILS                                                     │
├──────────────────────────────────────────────────────────────────┤
│ Params: classid, subject, studentid, drname,                      │
│   wallet(default 0), paymentType, classFees, totalPaid            │
│                                                                   │
│ ON LOAD: OgsWalletBalanceCall(studentId, classId)                 │
│   → stores balance → FFAppState().walletBalance                   │
│                                                                   │
│ IF paymentType == 'session':                                      │
│   Shows: "Available Balance: {balance}" (from API)                │
│   "Manage Balance" button → WalletTransactionWidget(              │
│     classid, studentid, subject,                                  │
│     walletbalance=$.balance, drname)                              │
│                                                                   │
│ IF paymentType == 'class':                                        │
│   Shows: Class Fees, Total Payments,                              │
│   Remaining = classFees - totalPaid                               │
│                                                                   │
│ RATING section:                                                   │
│   Firestore: queryRatingRecordOnce(class_id, student_id)          │
│   → RatingBarIndicator(rating from Firestore)                     │
│   Tap → RatingPageWidget(classid, studentid, subject, drname)     │
│                                                                   │
│ ATTENDANCE HISTORY (FutureBuilder):                               │
│   OgsAttendanceCall(studentId, classId)                           │
│   Empty → EmptyAttendanceWidget                                   │
│   Per row: display_name, instructor_name,                         │
│     class_group, added_date2, money_paid                          │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 9: Attendance Request (InstaPay)

```
┌──────────────────────────────────────────────────────────────────┐
│ ATTENDANCE REQUEST — Full InstaPay Flow                            │
├──────────────────────────────────────────────────────────────────┤
│ ON LOAD:                                                          │
│   1. OgsGetInstaPayAccountsCall (GET) → InstaPay account list     │
│   2. OgsgetClassGroupStudentCall(classId, studentId) → dropdown   │
│                                                                   │
│ INSTAPAY SECTION (FutureBuilder):                                 │
│   Each account: "InstaPay : {account_name}"                       │
│   Tap → launchURL(account.url)                                    │
│                                                                   │
│ IMAGE UPLOAD:                                                     │
│   Tap receipt area → selectMedia(gallery, quality:100)            │
│   → In memory (NOT Firebase Storage)                              │
│   → OgsParseImageCall(studentId, classId, instapayImage)          │
│                                                                   │
│   IF $.state == 'success' AND $.total_amount != 'Not Found':      │
│     Populate 6 read-only fields:                                  │
│       Status = $.transaction_approved                             │
│       Amount = $.total_amount                                     │
│       Date = $.date                                               │
│       Reference = $.reference                                     │
│       Receiver = $.receiver_account                               │
│       Valid = $.ogs_account_found                                 │
│                                                                   │
│   ELSE (OCR failure):                                             │
│     Reset all 6 fields to defaults                                │
│     Clear uploaded image                                          │
│     → SnackBar: "Kindly upload clear image"                       │
│                                                                   │
│ SUBMIT VALIDATION (sequential gates):                             │
│   1. formKey.validate() → fail → return                           │
│   2. status=="Not Found" OR amount=="Not Found"                   │
│      → SnackBar: "Invalid Image" → return                         │
│   3. amount=="0" AND status=="No Image Uploaded":                  │
│      a. IF walletBalance < classfees AND paymenttype != 'class':  │
│         → SnackBar: "Insufficient balance" → return               │
│      b. AlertDialog: "Confirm attendance without payment?"        │
│         → Cancel: return                                          │
│         → Confirm: noImageClassFlag = true                        │
│   4. ELSE (has image):                                            │
│      IF NOT (walletBalance + amount >= classfees)                 │
│        AND paymenttype == 'session':                              │
│      → SnackBar: "Balance + paid < session price" → return        │
│   5. IF noImageClassFlag is NOT true:                             │
│      a. amount=="0" OR status=="No Image Uploaded"                │
│         OR status!="Transaction Approved"                         │
│         OR reference=="Not Found" OR date=="Not Found"            │
│         → SnackBar: "Something is missing in InstaPay Image"      │
│      b. transactionValid != "Exist"                               │
│         → SnackBar: "InstaPay account not linked to OGS HUB"     │
│                                                                   │
│ SUBMIT API: OgsRequestAttendanceCall(MULTIPART)                   │
│   Body: class_id, student_id, money_paid=int.parse(amount),       │
│     class_group=dropDown, notes, instapay_image,                  │
│     session_price=classfees,                                      │
│     transaction_status, transaction_reference,                    │
│     transaction_date=dateTimeFormat("yyyy-MM-dd hh:mm",           │
│       parseDateTime(dateController))                              │
│                                                                   │
│ ON SUCCESS (state == 'success'):                                  │
│   → studentActivity('Request Attendance')                         │
│   → pushNamed('AttSuccPage')                                      │
│                                                                   │
│ ON FAILURE (state != 'success'):                                  │
│   → studentActivity(details: $.reason)                            │
│   → pushNamed('FailedResponse', reason: $.reason)                 │
│                                                                   │
│ ON HTTP ERROR:                                                    │
│   → SnackBar: "Sorry, Something Went Wrong"                       │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 10: Wallet Request (InstaPay)

```
┌──────────────────────────────────────────────────────────────────┐
│ WALLET REQUEST — Differences from Attendance Request              │
├──────────────────────────────────────────────────────────────────┤
│ ✗ No class_group dropdown (not in body)                           │
│ ✗ No session_price in body                                        │
│ ✗ transaction_date sent RAW (no dateTimeFormat/parseDateTime)     │
│ ✓ transactionReceiverAccount + transactionValid have REQUIRED     │
│   validators (stricter than attendance)                           │
│ ✗ No "no-image" path — image ALWAYS required                     │
│ ✓ Uses goNamed (replaces stack) on success, not pushNamed         │
│                                                                   │
│ SUBMIT VALIDATION:                                                │
│   1. formKey.validate()                                           │
│   2. IF amount == "0":                                            │
│      → SnackBar: "Transaction Amount Must be Greater than 0"      │
│   3. IF amount=="0" OR status=="No Image Uploaded"                │
│      OR status!="Transaction Approved"                            │
│      OR reference=="Not Found" OR date=="Not Found":              │
│      → SnackBar: "Something Missing in instaPay Image"            │
│   4. OgsRequestWalletRequestCall(MULTIPART)                       │
│                                                                   │
│ ON SUCCESS → studentActivity('Add Wallet Transaction')            │
│   → goNamed('walletSuccPage')                                     │
│ ON FAILURE → studentActivity(details: $.reason)                   │
│   → pushNamed('FailedResponse', reason: $.reason)                 │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 11: Registration Request (InstaPay)

```
┌──────────────────────────────────────────────────────────────────┐
│ REGISTRATION REQUEST — Differences from Attendance Request        │
├──────────────────────────────────────────────────────────────────┤
│ ✗ No class_group dropdown — classgroup from widget.classgroup     │
│ ✗ No session_price in body                                        │
│ ✓ Two paths: PAID (MULTIPART) and FREE (JSON)                    │
│ ✓ On success: fires push notification + Firestore notification    │
│ ✓ Navigates to SuccWidget (not AttSuccPage)                       │
│                                                                   │
│ PAID PATH (has instapay image):                                   │
│   OgsRequestRegisterationCall(MULTIPART)                          │
│   transaction_date = dateTimeFormat("yyyy-MM-dd hh:mm",           │
│     parseDateTime(dateController))                                │
│                                                                   │
│ FREE PATH (no image, classfees == 0 or similar):                  │
│   OgsaddRegisterationCall(JSON: class_id, student_id only)        │
│                                                                   │
│ ON SUCCESS — EXTRA ACTIONS (unique to registration):              │
│   1. triggerPushNotification(                                     │
│        title: 'Registeration Request',                            │
│        text: 'Your Request for {subject} submitted successfully', │
│        userRefs: [currentUserReference],                          │
│        initialPageName: 'Notifications')                          │
│   2. Firestore WRITE → notification collection:                   │
│        student_id, class_id, subject, dr_name,                    │
│        source='Registeration', read=false,                        │
│        title='Registeration',                                     │
│        content='Your Request for {subject} submitted...',         │
│        uid, time=serverTimestamp                                   │
│   3. studentActivity('Request Registeration', classID, subject)   │
│   4. pushNamed('Succ')                                            │
│                                                                   │
│ ON FAILURE:                                                       │
│   → studentActivity(details: $.reason)                            │
│   → pushNamed('FailedResponse', reason: $.reason)                 │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 12: Attendance Transaction (Receipt + QR)

```
┌──────────────────────────────────────────────────────────────────┐
│ ATTENDANCE TRANSACTION (Display-only — no APIs)                   │
├──────────────────────────────────────────────────────────────────┤
│ 13 Params: attendanceID, namesubject, moneypaid,                  │
│   educationalsystem, date, time, addedby, expenses,               │
│   paymenttype, classgroup, instructorname,                        │
│   paymentmethod, currency                                         │
│                                                                   │
│ QR Code:                                                          │
│   BarcodeWidget(                                                  │
│     data: '{attendanceID}__{currentUserDocument.studentId}',      │
│     barcode: Barcode.qrCode())                                    │
│                                                                   │
│ Displayed rows:                                                   │
│   Transaction ID: attendanceID                                    │
│   Date + Time: date, time                                         │
│   Subject: namesubject                                            │
│   Instructor: instructorname                                      │
│   Group: classgroup                                               │
│   Payment Method: paymentmethod                                   │
│   Added By: addedby                                               │
│   Money Paid: moneypaid                                           │
│   Extra Payment: expenses                                         │
│   Total: (moneypaid + expenses) + " " + currency                  │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 13: Wallet Transaction History

```
┌──────────────────────────────────────────────────────────────────┐
│ WALLET TRANSACTION                                                │
├──────────────────────────────────────────────────────────────────┤
│ Params: classid, studentid, subject, walletbalance, drname        │
│                                                                   │
│ Header: "Available Balance: {walletbalance}"                      │
│                                                                   │
│ "Add Transactions" button → WalletRequestWidget(                  │
│   subject, drname, classid,                                       │
│   paymenttype='session', walletBalance=walletbalance)             │
│                                                                   │
│ TAB 1 — "Your Transactions":                                      │
│   FutureBuilder: OgsWalletTransactionsCall(studentId, classId)    │
│   Per row: mobile_source, added_date2, balance                    │
│                                                                   │
│ TAB 2 — "Transaction Requests":                                   │
│   FutureBuilder: OgsWalletRequestDataCall(studentId, classId)     │
│   Per card: wallet_request_id, display_name,                      │
│     instructor_name,                                              │
│     request_date (formatted "E, d MMM h:mm a"),                   │
│     approved_date (if not Pending),                               │
│     request_status (with color coding)                            │
│   Status: Pending→tertiary, Approved→success, else→error          │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 14: Notifications

```
┌──────────────────────────────────────────────────────────────────┐
│ NOTIFICATIONS                                                     │
├──────────────────────────────────────────────────────────────────┤
│ BUILD — Firestore StreamBuilder:                                  │
│   queryNotificationRecord(                                        │
│     where: student_id == FFAppState().studentID,                  │
│     orderBy: time desc, limit: 30)                                │
│                                                                   │
│ Empty → EmptyNotificationsWidget                                  │
│                                                                   │
│ Per row:                                                          │
│   content text, time (relative via timeago),                      │
│   Unread dot: 8×8 blue circle IF read == false                    │
│                                                                   │
│ ON DISPOSE:                                                       │
│   1. Query all notifications for studentID (once)                 │
│   2. Iterate, for each where (read == null || read == false):     │
│      → Update doc: read = true                                    │
│   3. _model.currIndex tracks progress through loop                │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 15: Recent Activity

```
┌──────────────────────────────────────────────────────────────────┐
│ RECENT ACTIVITY                                                   │
├──────────────────────────────────────────────────────────────────┤
│ FutureBuilder: OgsRecentAttendanceCall(studentId)                 │
│ Empty → EmptyActivityWidget                                       │
│                                                                   │
│ Per row: display_name, instructor_name, class_group,              │
│   added_date2, money_paid                                         │
│                                                                   │
│ Row tap:                                                          │
│   1. studentActivity('Check Attendance Transaction')              │
│   2. pushNamed('AttendanceTransaction', queryParams:              │
│        attendanceID=attendance_id,                                │
│        namesubject=display_name,                                  │
│        moneypaid=money_paid,                                      │
│        educationalsystem, date, time,                             │
│        addedby=added_by, expenses,                                │
│        paymenttype=payment_type,                                  │
│        classgroup=class_group,                                    │
│        instructorname=instructor_name,                            │
│        paymentmethod=payment_method,                              │
│        currency)                                                  │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 16: Rating Page

```
┌──────────────────────────────────────────────────────────────────┐
│ RATING PAGE                                                       │
├──────────────────────────────────────────────────────────────────┤
│ Params: classid, studentid, subject, drname (optional)            │
│                                                                   │
│ Firestore STREAM (build):                                         │
│   queryRatingRecord(where class_id AND student_id)                │
│   → Pre-populates RatingBar initialRating                         │
│                                                                   │
│ Form: Star rating (1-5), text review field                        │
│                                                                   │
│ "Submit Your Feedback" button:                                    │
│   1. queryRatingRecordCount(class_id, student_id)                 │
│   2. IF count == 0 (new):                                         │
│      → Firestore CREATE: rating doc                               │
│        (classId, studentId, review, rating, rating_date)          │
│      → studentActivity('Cancel Registeration Request',            │
│          classID, subject)                                        │
│        NOTE: activity label appears to be a copy-paste bug —      │
│        should be 'Submit Rating' but original uses                │
│        'Cancel Registeration Request'                             │
│      → pushNamed('HomePage')                                      │
│      → SnackBar: "Thank you for your Feedback" (bg=success)       │
│   3. IF count != 0 (already rated):                               │
│      → SnackBar: "You have already submitted your feedback"       │
│        (bg=error)                                                 │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 17: Choose Student (Parent Accounts)

```
┌──────────────────────────────────────────────────────────────────┐
│ CHOOSE STUDENT                                                    │
├──────────────────────────────────────────────────────────────────┤
│ FutureBuilder: OgsChooseStudentCall(                              │
│   parentMobile: FFAppState().prParentMobile)                      │
│                                                                   │
│ Grid/List: Extracts $.data list                                   │
│                                                                   │
│ Per card: student_name, student_id                                │
│                                                                   │
│ Card tap → AppState WRITES:                                       │
│   FFAppState().studentID = $.student_id                           │
│   FFAppState().studentName = $.student_name                       │
│   FFAppState().studentMobile = $.student_mobile                   │
│   FFAppState().logginFlag = false   ← NOTE: set to false!         │
│   FFAppState().parentmobile = $.parent_mobile                     │
│   FFAppState().educationalsystem = $.educational_system            │
│   FFAppState().studentParentFlag = true                           │
│   → goNamed('HomePage')                                          │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 18: Attendance Request List

```
┌──────────────────────────────────────────────────────────────────┐
│ ATTENDANCE REQUEST LIST                                           │
├──────────────────────────────────────────────────────────────────┤
│ FutureBuilder: OgsAttendanceRequestDataCall(studentId)            │
│ Empty → EmptyActivityWidget                                       │
│ Pull-to-refresh supported                                         │
│                                                                   │
│ Per card:                                                         │
│   attendance_request_id — "Request Number"                        │
│   display_name — subject                                          │
│   instructor_name — "{display_name} - {instructor_name}"          │
│   money_paid — "{X} EGP"                                          │
│   request_date — formatted "E, d MMM h:mm a"                     │
│   approved_date — only if status != 'Pending'                     │
│   request_status — status chip                                    │
│                                                                   │
│ Status colors (left border + text):                               │
│   Pending → tertiary (#EE8B60)                                    │
│   Approved → success (#19B374)                                    │
│   else → error red                                                │
│                                                                   │
│ NO TAP NAVIGATION (display-only list)                             │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 19-22: Success/Failure Screens

```
┌──────────────────────────────────────────────────────────────────┐
│ SUCCESS SCREENS (3 variants)                                      │
├──────────────────────────────────────────────────────────────────┤
│                                                                   │
│ SUCC (Registration):                                              │
│   Text: "Registeration Request Submitted Successfully !"          │
│   Subtext: "...you'll receive a notification once approved."      │
│   "Go Home" → goNamed('Regestration')   ← goes to registration   │
│                                                                   │
│ ATT SUCC PAGE (Attendance):                                       │
│   Text: "Attendance Request Submitted Successfully !"             │
│   Subtext: same                                                   │
│   "Go Home" → goNamed('HomePage')                                 │
│                                                                   │
│ WALLET SUCC PAGE (Wallet):                                        │
│   Text: "Wallet Transaction Request Submitted Successfully !"     │
│   Subtext: same                                                   │
│   "Go Home" → goNamed('HomePage')                                 │
│                                                                   │
│ All 3 have identical animations: containerFade, iconScale,        │
│ textFade × 2, dividerFade, buttonFade                             │
└──────────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────────┐
│ FAILED RESPONSE                                                   │
├──────────────────────────────────────────────────────────────────┤
│ Param: reason (String?)                                           │
│ Displays: widget.reason (fallback: "Sorry, Something Went Wrong") │
│ "Go Home" button:                                                 │
│   1. IF canPop() → pop                                            │
│   2. pushNamed('HomePage')                                        │
└──────────────────────────────────────────────────────────────────┘
```

### Page Flow 23: Force Update

```
┌──────────────────────────────────────────────────────────────────┐
│ FORCE UPDATE SCREENS (Blocking — no dismiss)                      │
├──────────────────────────────────────────────────────────────────┤
│                                                                   │
│ ANDROID:                                                          │
│   Text: "Please Update to Latest Version"                         │
│   "Go to Play Store" → launchURL(                                 │
│     'https://play.google.com/store/apps/details?               │
│      id=com.mycompany.ogscenter&hl=en')                           │
│   Animations: fade+move, icon looping fade, button shimmer loop   │
│                                                                   │
│ iOS:                                                              │
│   Text: "Please Update to Latest Version"                         │
│   "Go to App Store" → launchURL(                                  │
│     'https://apps.apple.com/eg/app/ogs-hub/id6739254942')         │
│   Animations: same as Android                                     │
│                                                                   │
│ NO INTERNET:                                                      │
│   Text: "Kindly check Internet Connection"                        │
│   Icon: FontAwesomeIcons.globeAfrica                              │
│   No buttons (display-only dialog)                                │
│   Animations: fade+move, icon looping fade                        │
└──────────────────────────────────────────────────────────────────┘
```

---

## 20. SharedPreferences Keys — Exact Reference

All keys are prefixed with `ff_`. These MUST match exactly for session migration on app update.

| AppState Field | SharedPreferences Key | Type | Default |
|---|---|---|---|
| `studentID` | `ff_studentID` | `int` | `0` |
| `studentName` | `ff_studentName` | `String` | `''` |
| `studentMobile` | `ff_studentMobile` | `String` | `''` |
| `logginFlag` | `ff_logginFlag` | `bool` | `false` |
| `walletBalance` | `ff_walletBalance` | `int` | `0` |
| `parentmobile` | `ff_parentmobile` | `String` | `''` |
| `email` | `ff_email` | `String` | `''` |
| `educationalsystem` | `ff_educationalsystem` | `String` | `''` |
| `firstletter` | `ff_firstletter` | `String` | `''` |
| `lastletter` | `ff_lastletter` | `String` | `''` |
| `prParentMobile` | `ff_prParentMobile` | `String` | `''` |
| `studentParentFlag` | `ff_studentParentFlag` | `bool` | `false` |
| `FCMtoken` | `ff_FCMtoken` | `String` | `''` |
| `notificationcount` | `ff_notificationcount` | `int` | `0` |
| `LocalAppVersion` | `ff_LocalAppVersion` | `String` | `'1.1.5'` |
| `waCodeFlag` | *(not persisted)* | `bool` | `false` |
| `FireBaseAppVersion` | *(not persisted)* | `String` | `'1.1.5'` |

---

## 21. Custom Functions Reference

### `isVersionUpToDate(localVersion, updatedVersion) → bool`

```dart
// Compares semantic version strings segment by segment
// Returns true if local >= updated (up to date)
// Returns false if updated is newer
// Pads shorter version with zeros
// Example: isVersionUpToDate("1.1.5", "1.1.7") → false
```

### `convertDateStrToDateTime(dateStr) → DateTime`

```dart
// Uses DateTime.parse(dateStr)
// Fallback: DateTime(2000, 1, 1)
```

### `parseDateTime(dateStr) → DateTime`

```dart
// Uses DateFormat("dd MMM yyyy hh:mm a").parse(dateStr)
// Fallback: DateTime(2000, 1, 1)
// Used in transaction_date formatting for Attendance + Registration
```

### `getFCM() → String`

```dart
// FirebaseMessaging.instance.getToken()
// Returns FCM token string (empty string if null)
```

### `getVersionAndBuildNumber() → String`

```dart
// PackageInfo.fromPlatform() → returns version only (ignores build number)
// Example: returns "1.1.7"
```

### `manualInternetChecker() → bool`

```dart
// InternetConnection().hasInternetAccess
// Returns true if connected, false otherwise
```

### `studentActivity(context, {studentID, uid, studentname, studentMobile, activity, classID?, subject?, details?})`

```dart
// Writes to Firestore 'student_activity' collection (auto-ID doc)
// Fields: uid, studentId, studentName, studentMobile, activity,
//   date (current timestamp), classId (nullable), subject (nullable),
//   details (nullable)
```

---

## 22. Contact Dialog Component

```
┌──────────────────────────────────────────────────────────────────┐
│ CONTACT DIALOG (shown when parent_not_verified)                   │
├──────────────────────────────────────────────────────────────────┤
│ Title: "Sorry"                                                    │
│ Body: "Your Mobile Number not Verified, Kindly contact            │
│   system adminstrator to verify your mobile number."              │
│                                                                   │
│ Network image (desktop only) or local 'assets/images/download.png'│
│                                                                   │
│ Phone number text: "01008510893"                                  │
│ Phone call link: tel:01024527770 (tap row)                        │
│ Phone call link: tel:+201024527770 (tap icon)                     │
└──────────────────────────────────────────────────────────────────┘
```

---

## 23. Response Sheet Component

```
┌──────────────────────────────────────────────────────────────────┐
│ RESPONSE SHEET (Bottom Sheet)                                     │
├──────────────────────────────────────────────────────────────────┤
│ Params: state (String?), reason (String?)                         │
│                                                                   │
│ IF state == 'Success':                                            │
│   Icon: check_circle_rounded (green, animated scale)              │
│   Text color: success green                                       │
│   Button color: success green                                     │
│ ELSE:                                                             │
│   Icon: close_sharp (red)                                         │
│   Text color: error red                                           │
│   Button color: error red                                         │
│                                                                   │
│ Displays: state text, reason text                                 │
│ "Done" button: print('Button pressed ...') — NO-OP               │
└──────────────────────────────────────────────────────────────────┘
```

## 24. AppState Full Reset Template

Used in: Change Password, Delete Account, Logout (partial).

```dart
// FULL RESET (Change Password + Delete Account):
FFAppState().studentID = 0;
FFAppState().studentName = '';
FFAppState().studentMobile = '';
FFAppState().logginFlag = false;
FFAppState().walletBalance = 0;
FFAppState().parentmobile = '';
FFAppState().email = '';
FFAppState().educationalsystem = '';
FFAppState().firstletter = '';
FFAppState().lastletter = '';
FFAppState().prParentMobile = '';
FFAppState().studentParentFlag = false;
FFAppState().FCMtoken = '';
FFAppState().waCodeFlag = false;
FFAppState().notificationcount = 0;
FFAppState().update(() {});

// LOGOUT (partial — only sets logginFlag):
FFAppState().logginFlag = false;
// Then calls authManager.signOut() + OgsLogoutCall()
// Does NOT clear other fields
```
