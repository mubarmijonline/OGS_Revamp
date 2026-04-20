# OGS Center - Complete API & Page Flow Analysis

---

## TASK 1 & 3: ALL 31 API CALLS - Complete Details & Example Response JSON

---

### 1. OgsLoginCall

- **URL:** `https://ogs.mubarmijonline.com/login_mobile?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string",
  "password": "string",
  "account_type": "string"  // "student" | "parent"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (login_page_widget.dart, choose_student_widget.dart):
  - `$.state` → String
  - `$.student_id` → int
  - `$.student_name` → String
  - `$.student_mobile` → String
  - `$.parent_mobile` → String
  - `$.educational_system` → String
  - `$.first_letter` → String
  - `$.last_letter` → String
  - `$.student_email` → String

- **Example Response (student login):**
```json
{
  "state": "success",
  "student_id": 123,
  "student_name": "Ahmed Mohamed",
  "student_mobile": "01012345678",
  "parent_mobile": "01098765432",
  "educational_system": "IGCSE",
  "first_letter": "A",
  "last_letter": "M",
  "student_email": "ahmed@example.com"
}
```

---

### 2. OgsChangePasswordCall

- **URL:** `https://ogs.mubarmijonline.com/change_password_mobile?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string",
  "password": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Example Response:**
```json
{
  "state": "success"
}
```

---

### 3. OgsLogoutCall

- **URL:** `https://ogs.mubarmijonline.com/logout`
- **Method:** POST (no body)
- **Request Body:** None
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Example Response:**
```json
{
  "state": "success"
}
```

---

### 4. OgsCreateParentAccountCall

- **URL:** `https://ogs.mubarmijonline.com/create_parent_account?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "parent_mobile_create": "string",
  "parent_password_create": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`
  - `waCode(response)` → `int?` — `$.wa_code`

- **Example Response:**
```json
{
  "state": "success",
  "wa_code": 123456
}
```

---

### 5. OgsConfirmWAcodeCall

- **URL:** `https://ogs.mubarmijonline.com/confirm_wa_code?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string",
  "wa_code": "string",
  "account_type": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`
  - `waCode(response)` → `int?` — `$.wa_code`

- **Example Response:**
```json
{
  "state": "success",
  "wa_code": 123456
}
```

---

### 6. OgsWAcodeExpireCall

- **URL:** `https://ogs.mubarmijonline.com/wa_code_expire?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`
  - `waCode(response)` → `int?` — `$.wa_code`

- **Example Response:**
```json
{
  "state": "success",
  "wa_code": 654321
}
```

---

### 7. OgsSendWAcodeCall

- **URL:** `https://ogs.mubarmijonline.com/send_wa_code?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string",
  "account_type": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Example Response:**
```json
{
  "state": "success"
}
```

---

### 8. OgsDeleteStudentCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_delete_student_account?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Example Response:**
```json
{
  "state": "success"
}
```

---

### 9. OgsForgotPasswordCall

- **URL:** `https://ogs.mubarmijonline.com/forgot_password_mobile?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "mobile": "string"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Example Response:**
```json
{
  "state": "success"
}
```

---

### 10. OgsRegisteredClassesCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_registered_class?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (home_page_widget.dart):
  - `$.data` → List (array of class objects)
  - `$.data[:].class_id` → int
  - `$.data[:].display_name` → String
  - `$.data[:].student_id` → int
  - `$.data[:].dr_name` → String
  - `$.data[:].payment_type` → String
  - `$.data[:].class_fees` → int
  - `$.data[:].total_paid` → int
  - `$.data[:].date` → String
  - `$.data[:].attendance_count` → int
  - `$.data[:].display_name` → String
  - `$.data[:].dr_name` → String
  - `$.data[:].class_group` → String

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "class_id": 101,
      "display_name": "Mathematics - Grade 10",
      "student_id": 123,
      "dr_name": "Dr. Ahmed",
      "payment_type": "Per Session",
      "class_fees": 200,
      "total_paid": 1000,
      "date": "2025-02-01",
      "attendance_count": 5,
      "class_group": "Group A"
    }
  ]
}
```

---

### 11. OgsAttendanceRegisterationCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_registered_attendance_class?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (home_page_widget.dart):
  - `$.data` → List
  - `$.data[:].class_id` → int
  - `$.data[:].display_name` → String
  - `$.data[:].dr_name` → String
  - `$.data[:].payment_type` → String
  - `$.data[:].class_fees` → int
  - `$.data[:].class_group` → String
  - `$.data[:].total_paid` → int
  - `$.data[:].appointment_date` → String (yyyy-MM-dd)
  - `$.data[:].appointment_time` → String
  - `$.data[:].balance` → int (from wallet API)

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "class_id": 101,
      "display_name": "Physics - Grade 11",
      "dr_name": "Dr. Mohamed",
      "payment_type": "Per Session",
      "class_fees": 150,
      "class_group": "Group B",
      "total_paid": 600,
      "appointment_date": "2025-02-25",
      "appointment_time": "14:00"
    }
  ]
}
```

---

### 12. OgsOpenedRegisterationCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_open_registeration?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "educational_system": "string",
  "search": "string",
  "student_id": 123
}
```
- **Static Accessors (22 total):**
  - `state(response)` → `String?` — `$.state`
  - `regClassID(response)` → `List<int>?` — `$.data[:].class_id`
  - `regDrName(response)` → `List<String>?` — `$.data[:].dr_name`
  - `regSubject(response)` → `List<String>?` — `$.data[:].subject`
  - `regBudget(response)` → `List<String>?` — `$.data[:].budget`
  - `regCountStudent(response)` → `List<int>?` — `$.data[:].count_student`
  - `regEduSystem(response)` → `List<String>?` — `$.data[:].educational_system`
  - `regDate(response)` → `List<String>?` — `$.data[:].date`
  - `regDrMobile(response)` → `List<String>?` — `$.data[:].dr_mobile`
  - `regNameSubject(response)` → `List<String>?` — `$.data[:].name_subject`
  - `regPerValue(response)` → `List<String>?` — `$.data[:].per_value`
  - `regCenterShare(response)` → `List<String>?` — `$.data[:].center_share`
  - `regInstructorShare(response)` → `List<String>?` — `$.data[:].instractor_share`
  - `regAddedBy(response)` → `List<String>?` — `$.data[:].added_by`
  - `regTime(response)` → `List<String>?` — `$.data[:].time`
  - `regPaymentType(response)` → `List<String>?` — `$.data[:].payment_type`
  - `regClassGroup(response)` → `List<int>?` — `$.data[:].no_groups`
  - `regInstructorName(response)` → `List<String>?` — `$.data[:].instructor_name`
  - `regInstructorID(response)` → `List<int>?` — `$.data[:].instructor_id`
  - `regDetails(response)` → `List<String>?` — `$.data[:].details`
  - `regDisappear(response)` → `List<int>?` — `$.data[:].disappear`
  - `regCode(response)` → `List<int>?` — `$.data[:].code`
  - `regAppear(response)` → `List<int>?` — `$.data[:].appear`
  - `regData(response)` → `List?` — `$.data`

- **Widget-discovered fields** (regestration_widget.dart):
  - `$.data[:].display_name` → String
  - `$.data[:].dr_name` → String
  - `$.data[:].details` → String
  - `$.data[:].payment_type` → String
  - `$.data[:].budget` → String
  - `$.data[:].class_id` → int
  - `$.data[:].extra_details` → String
  - `$.data[:].min_class_fees` → String/int

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "class_id": 201,
      "dr_name": "Dr. Ahmed Ali",
      "subject": "Mathematics",
      "budget": "200",
      "count_student": 30,
      "educational_system": "IGCSE",
      "date": "2025-01-15",
      "dr_mobile": "01011112222",
      "name_subject": "Math - IGCSE",
      "per_value": "100",
      "center_share": "50",
      "instractor_share": "150",
      "added_by": "Admin",
      "time": "14:00",
      "payment_type": "Per Session",
      "no_groups": 3,
      "instructor_name": "Instructor Ahmed",
      "instructor_id": 55,
      "details": "Advanced Math Class",
      "disappear": 0,
      "code": 5001,
      "appear": 1,
      "display_name": "Math - Grade 10",
      "extra_details": "Includes homework review",
      "min_class_fees": "100"
    }
  ]
}
```

---

### 13. OgsRequestStatusCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_registeration_request_status?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "educational_system": "string",
  "search": "string",
  "student_id": 123
}
```
- **Static Accessors (24 total):**
  - Same 22 as OgsOpenedRegisterationCall PLUS:
  - `requestStatus(response)` → `String?` — `$.data[:].request_status`
  - `reason(response)` → `String?` — `$.reason` (note: **not** under data)

- **Widget-discovered fields** (regestration_widget.dart):
  - `$.data[:].request_status` → String ("Pending", "Approved", "Rejected", "Cancelled")
  - `$.data[:].pending_registeration_id` → int
  - `$.data[:].display_name` → String
  - `$.data[:].instructor_name` → String
  - `$.data[:].request_date` → String
  - `$.data[:].class_id` → int
  - `$.data[:].transaction_amount` → String/int
  - `$.data[:].approved_date` → String

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "class_id": 201,
      "dr_name": "Dr. Ahmed Ali",
      "subject": "Mathematics",
      "budget": "200",
      "count_student": 30,
      "educational_system": "IGCSE",
      "date": "2025-01-15",
      "dr_mobile": "01011112222",
      "name_subject": "Math - IGCSE",
      "per_value": "100",
      "center_share": "50",
      "instractor_share": "150",
      "added_by": "Admin",
      "time": "14:00",
      "payment_type": "Per Session",
      "no_groups": 3,
      "instructor_name": "Instructor Ahmed",
      "instructor_id": 55,
      "details": "Advanced Math Class",
      "disappear": 0,
      "code": 5001,
      "appear": 1,
      "request_status": "Pending",
      "pending_registeration_id": 777,
      "display_name": "Math - Grade 10",
      "request_date": "2025-02-20",
      "transaction_amount": "200",
      "approved_date": "2025-02-21"
    }
  ]
}
```

---

### 14. OgsRequestAttendanceCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_attendance?add_attendance&postman`
- **Method:** POST (MULTIPART)
- **Request Params (multipart):**
  - `class_id`: int
  - `student_id`: int
  - `money_paid`: int
  - `class_group`: String
  - `notes`: String
  - `instapay_image`: FFUploadedFile (image)
  - `session_price`: int
  - `transaction_status`: String
  - `transaction_date`: String
  - `transaction_reference`: int

- **Static Accessors (24 total):**
  - Same 22 data list fields as OgsOpenedRegisterationCall PLUS:
  - `reason(response)` → `String?` — `$.reason`

- **Widget-discovered fields** (attendance_request_widget.dart):
  - `$.state` → String
  - `$.reason` → String

- **Example Response:**
```json
{
  "state": "success",
  "reason": "",
  "data": [
    {
      "class_id": 101,
      "dr_name": "Dr. Ahmed",
      "subject": "Physics",
      "budget": "150",
      "count_student": 25,
      "educational_system": "National",
      "date": "2025-02-25",
      "dr_mobile": "01099998888",
      "name_subject": "Physics Grade 11",
      "per_value": "75",
      "center_share": "50",
      "instractor_share": "100",
      "added_by": "Student",
      "time": "16:00",
      "payment_type": "Per Session",
      "no_groups": 2,
      "instructor_name": "Inst. Mohamed",
      "instructor_id": 42,
      "details": "",
      "disappear": 0,
      "code": 3001,
      "appear": 1
    }
  ]
}
```

---

### 15. OgsRequestWalletRequestCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_wallet_request?add_wallet_request&postman`
- **Method:** POST (MULTIPART)
- **Request Params (multipart):**
  - `class_id`: int
  - `student_id`: int
  - `money_paid`: int
  - `notes`: String
  - `instapay_image`: FFUploadedFile (image)
  - `transaction_status`: String
  - `transaction_date`: String
  - `transaction_reference`: int

- **Static Accessors (24 total):**
  - Same 22 data list fields PLUS:
  - `reason(response)` → `String?` — `$.reason`

- **Widget-discovered fields** (wallet_request_widget.dart):
  - `$.state` → String
  - `$.reason` → String

- **Example Response:**
```json
{
  "state": "success",
  "reason": "",
  "data": []
}
```

---

### 16. OgsRequestRegisterationCall

- **URL:** `https://ogs.mubarmijonline.com/registeration_mobile_app?add_registeration&postman`
- **Method:** POST (MULTIPART)
- **Request Params (multipart):**
  - `class_id`: int
  - `student_id`: int
  - `money_paid`: int
  - `notes`: String
  - `instapay_image`: FFUploadedFile (image)
  - `transaction_status`: String
  - `transaction_date`: String
  - `transaction_reference`: int
  - `class_group`: String

- **Static Accessors (24 total):**
  - Same 22 data list fields PLUS:
  - `reason(response)` → `String?` — `$.reason`

- **Widget-discovered fields** (registeration_request_widget.dart):
  - `$.state` → String
  - `$.reason` → String

- **Example Response:**
```json
{
  "state": "success",
  "reason": "",
  "data": []
}
```

---

### 17. OgsaddRegisterationCall

- **URL:** `https://ogs.mubarmijonline.com/registeration_mobile_app?add_registeration&postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "class_id": 201,
  "student_id": 123
}
```
- **Static Accessors (23 total):**
  - Same 22 data list fields PLUS:
  - `reason(response)` → `String?` — `$.reason`

- **Example Response:**
```json
{
  "state": "success",
  "reason": "",
  "data": []
}
```

---

### 18. OgscancelRequestCall

- **URL:** `https://ogs.mubarmijonline.com/cancel_registeration_request?add_registeration&postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "pending_registeration_id": 777
}
```
- **Static Accessors (24 total):**
  - Same 22 data list fields PLUS:
  - `reason(response)` → `String?` — `$.reason`

- **Example Response:**
```json
{
  "state": "success",
  "reason": "",
  "data": []
}
```

---

### 19. OgsChooseStudentCall

- **URL:** `https://ogs.mubarmijonline.com/choose_parent_students?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "parent_mobile": "string"
}
```
- **Static Accessors (22 total):**
  - Same 22 data list fields as OgsOpenedRegisterationCall

- **Widget-discovered fields** (choose_student_widget.dart):
  - `$.data` → List
  - `$.data[:].student_id` → int
  - `$.data[:].student_name` → String
  - `$.data[:].student_mobile` → String
  - `$.data[:].parent_mobile` → String
  - `$.data[:].educational_system` → String

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "student_id": 123,
      "student_name": "Ahmed Mohamed",
      "student_mobile": "01012345678",
      "parent_mobile": "01098765432",
      "educational_system": "National",
      "class_id": 0,
      "dr_name": "",
      "subject": "",
      "budget": "",
      "count_student": 0
    }
  ]
}
```

---

### 20. OgsRecentAttendanceCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_recent_attendent_class?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (recent_activity_widget.dart):
  - `$.data` → List
  - `$.data[:].attendance_id` → int
  - `$.data[:].display_name` → String
  - `$.data[:].money_paid` → int
  - `$.data[:].educational_system` → String
  - `$.data[:].date` → String
  - `$.data[:].time` → String
  - `$.data[:].added_by` → String
  - `$.data[:].expenses` → int
  - `$.data[:].payment_type` → String
  - `$.data[:].class_group` → String
  - `$.data[:].instructor_name` → String
  - `$.data[:].payment_method` → String
  - `$.data[:].currency` → String
  - `$.data[:].added_date2` → String

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "attendance_id": 5001,
      "display_name": "Physics - Grade 11",
      "money_paid": 200,
      "educational_system": "National",
      "date": "2025-02-24",
      "time": "14:00",
      "added_by": "Student",
      "expenses": 0,
      "payment_type": "Per Session",
      "class_group": "Group A",
      "instructor_name": "Inst. Mohamed",
      "payment_method": "InstaPay",
      "currency": "EGP",
      "added_date2": "Feb 24, 2025"
    }
  ]
}
```

---

### 21. OgsAttendanceRequestDataCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_attendance_request_data?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (attendance_request_list_widget.dart):
  - `$.data` → List
  - `$.data[:].attendance_request_id` → int
  - `$.data[:].display_name` → String
  - `$.data[:].instructor_name` → String
  - `$.data[:].money_paid` → int
  - `$.data[:].request_date` → String
  - `$.data[:].request_status` → String ("Pending", "Approved", "Rejected")
  - `$.data[:].approved_date` → String

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "attendance_request_id": 8001,
      "display_name": "Chemistry - Grade 10",
      "instructor_name": "Inst. Ali",
      "money_paid": 150,
      "request_date": "2025-02-20",
      "request_status": "Approved",
      "approved_date": "2025-02-21"
    }
  ]
}
```

---

### 22. OgsWalletRequestDataCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_wallet_request_data?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123,
  "class_id": 101
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Example Response:**
```json
{
  "state": "success"
}
```

---

### 23. OgsAttendanceCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_attendance_history?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123,
  "class_id": 101
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (class_details_widget.dart):
  - `$.data` → List
  - `$.data[:].display_name` → String
  - `$.data[:].instructor_name` → String
  - `$.data[:].class_group` → String
  - `$.data[:].added_date2` → String
  - `$.data[:].money_paid` → int

- **Example Response:**
```json
{
  "state": "success",
  "data": [
    {
      "display_name": "Physics - Grade 11",
      "instructor_name": "Inst. Mohamed",
      "class_group": "Group A",
      "added_date2": "Feb 24, 2025",
      "money_paid": 200
    }
  ]
}
```

---

### 24. OgsParseImageCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_parse_image?postman`
- **Method:** POST (MULTIPART)
- **Request Params (multipart):**
  - `student_id`: int
  - `class_id`: int
  - `instapay_image`: FFUploadedFile

- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`

- **Widget-discovered fields** (attendance_request_widget.dart, wallet_request_widget.dart, registeration_request_widget.dart):
  - `$.state` → String
  - `$.transaction_approved` → String (used for color conditions & display)
  - `$.total_amount` → String/int (amount parsed from image)
  - `$.date` → String (transaction date parsed)
  - `$.reference` → String/int (transaction reference parsed)
  - `$.receiver_account` → String
  - `$.ogs_account_found` → String ("true"/"false")

- **Example Response:**
```json
{
  "state": "success",
  "transaction_approved": "true",
  "total_amount": "200",
  "date": "2025-02-25",
  "reference": "123456789",
  "receiver_account": "01012345678",
  "ogs_account_found": "true"
}
```

---

### 25. OgsCreateStudentCall

- **URL:** `https://ogs.mubarmijonline.com/create_student_mobile?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_name": "string",
  "student_mobile": "string",
  "parent_mobile": "string",
  "student_email": "string",
  "school_name": "string",
  "school_year": "string",
  "educational_system": "string",
  "password": "string",
  "code": "51"
}
```
- **Static Accessors:**
  - `state(response)` → `String?` — `$.state`
  - `studentid(response)` → `int?` — `$.student_id`

- **Example Response:**
```json
{
  "state": "success",
  "student_id": 456
}
```

---

### 26. OgsWalletBalanceCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_wallet_balance?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123,
  "class_id": 101
}
```
- **Static Accessors:** None

- **Widget-discovered fields** (home_page_widget.dart, class_details_widget.dart):
  - `$.balance` → int

- **Example Response:**
```json
{
  "balance": 500
}
```

---

### 27. OgsgetClassGroupCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_get_class_group?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "class_id": 101
}
```
- **Static Accessors:**
  - `classGroup(response)` → `List<String>?` — `$[:].class_group`

- **Example Response:**
```json
[
  { "class_group": "Group A" },
  { "class_group": "Group B" },
  { "class_group": "Group C" }
]
```

---

### 28. OgsgetClassGroupStudentCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_get_class_group_student?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "class_id": 101,
  "student_id": 123
}
```
- **Static Accessors:**
  - `classGroup(response)` → `List<String>?` — `$[:].class_group`

- **Example Response:**
```json
[
  { "class_group": "Group A" }
]
```

---

### 29. OgsWalletTransactionsCall

- **URL:** `https://ogs.mubarmijonline.com/mobile_wallet_transactions?postman`
- **Method:** POST (JSON body)
- **Request Body:**
```json
{
  "student_id": 123,
  "class_id": 101
}
```
- **Static Accessors:** None

- **Widget-discovered fields** (wallet_transaction_widget.dart):
  - `$.data` → List (wallet deposits)
  - `$.data[:].mobile_source` → String
  - `$.data[:].added_date2` → String
  - `$.data[:].balance` → int
  - Also second request for wallet requests:
  - `$.data[:].request_status` → String ("Approved", "Pending", "Rejected")
  - `$.data[:].wallet_request_id` → int
  - `$.data[:].display_name` → String
  - `$.data[:].instructor_name` → String
  - `$.data[:].request_date` → String
  - `$.data[:].approved_date` → String

- **Example Response:**
```json
{
  "data": [
    {
      "mobile_source": "01012345678",
      "added_date2": "Feb 24, 2025",
      "balance": 200
    }
  ]
}
```

---

### 30. OgsWhatsAppCall

- **URL:** `https://waapi.app/api/v1/instances/28923/client/action/send-message`
- **Method:** POST (JSON body)
- **Headers:**
  - `Authorization: Bearer Tz6pPqpclpDc8l6sDb406a1B4v7FaPwh2ovCucQFb334b504`
  - `Content-Type: application/json`
  - `accept: application/json`
- **Request Body:**
```json
{
  "chatId": "2PHONE_NUMBER@c.us",
  "message": "string"
}
```
- **Static Accessors:**
  - `waMessageStatus(response)` → `String?` — `$.data.status`

- **Example Response:**
```json
{
  "data": {
    "status": "sent"
  }
}
```

---

### 31. SendpushNotificationCall

- **URL:** `https://fcm.googleapis.com/v1/projects/ogshub-af6b5/messages:send`
- **Method:** POST (JSON body)
- **Headers:**
  - `Content-Type: application/json`
- **Request Body:** Empty string body `''`
- **Static Accessors:** None

- **Example Response:**
```json
{}
```

---

### 32. OgsGetInstaPayAccountsCall

- **URL:** `https://ogs.mubarmijonline.com/instapay_management?get_instapay_data&postman`
- **Method:** GET
- **Request Body:** None
- **Static Accessors:**
  - `instaPayAccName(response)` → `List<String>?` — `$[:].account_name`
  - `instaPayAccNum(response)` → `List<String>?` — `$[:].number`
  - `instaPayURL(response)` → `List<String>?` — `$[:].url`

- **Widget-discovered fields** (attendance_request_widget.dart, registeration_request_widget.dart, wallet_request_widget.dart):
  - `$[:].url` → String
  - `$[:].account_name` → String

- **Example Response:**
```json
[
  {
    "account_name": "OGS Center",
    "number": "01234567890",
    "url": "https://instapay.eg/pay/ogscenter"
  },
  {
    "account_name": "OGS Branch 2",
    "number": "01198765432",
    "url": "https://instapay.eg/pay/ogsbranch2"
  }
]
```

---

## TASK 2: Complete Widget-to-API Field Mapping Summary

### Fields discovered ONLY in widgets (not in static accessors):

| API | Widget | Extra Fields |
|-----|--------|-------------|
| OgsLoginCall | login_page_widget | `$.student_id`, `$.student_name`, `$.student_mobile`, `$.parent_mobile`, `$.educational_system`, `$.first_letter`, `$.last_letter`, `$.student_email` |
| OgsRegisteredClassesCall | home_page_widget | `$.data`, `$.data[:].class_id`, `$.data[:].display_name`, `$.data[:].student_id`, `$.data[:].dr_name`, `$.data[:].payment_type`, `$.data[:].class_fees`, `$.data[:].total_paid`, `$.data[:].date`, `$.data[:].attendance_count`, `$.data[:].class_group` |
| OgsAttendanceRegisterationCall | home_page_widget | `$.data`, `$.data[:].class_id`, `$.data[:].display_name`, `$.data[:].dr_name`, `$.data[:].payment_type`, `$.data[:].class_fees`, `$.data[:].class_group`, `$.data[:].total_paid`, `$.data[:].appointment_date`, `$.data[:].appointment_time`, `$.data[:].balance` |
| OgsChooseStudentCall | choose_student_widget | `$.data`, `$.data[:].student_id`, `$.data[:].student_name`, `$.data[:].student_mobile`, `$.data[:].parent_mobile`, `$.data[:].educational_system` |
| OgsRecentAttendanceCall | recent_activity_widget | `$.data`, `$.data[:].attendance_id`, `$.data[:].display_name`, `$.data[:].money_paid`, `$.data[:].educational_system`, `$.data[:].date`, `$.data[:].time`, `$.data[:].added_by`, `$.data[:].expenses`, `$.data[:].payment_type`, `$.data[:].class_group`, `$.data[:].instructor_name`, `$.data[:].payment_method`, `$.data[:].currency`, `$.data[:].added_date2` |
| OgsAttendanceRequestDataCall | attendance_request_list_widget | `$.data`, `$.data[:].attendance_request_id`, `$.data[:].display_name`, `$.data[:].instructor_name`, `$.data[:].money_paid`, `$.data[:].request_date`, `$.data[:].request_status`, `$.data[:].approved_date` |
| OgsAttendanceCall | class_details_widget | `$.data`, `$.data[:].display_name`, `$.data[:].instructor_name`, `$.data[:].class_group`, `$.data[:].added_date2`, `$.data[:].money_paid` |
| OgsParseImageCall | attendance_request_widget, wallet_request_widget, registeration_request_widget | `$.transaction_approved`, `$.total_amount`, `$.date`, `$.reference`, `$.receiver_account`, `$.ogs_account_found` |
| OgsWalletBalanceCall | home_page_widget, class_details_widget | `$.balance` |
| OgsWalletTransactionsCall | wallet_transaction_widget | `$.data`, `$.data[:].mobile_source`, `$.data[:].added_date2`, `$.data[:].balance`, `$.data[:].request_status`, `$.data[:].wallet_request_id`, `$.data[:].display_name`, `$.data[:].instructor_name`, `$.data[:].request_date`, `$.data[:].approved_date` |
| OgsOpenedRegisterationCall | regestration_widget | `$.data[:].display_name`, `$.data[:].extra_details`, `$.data[:].min_class_fees` |
| OgsRequestStatusCall | regestration_widget | `$.data[:].pending_registeration_id`, `$.data[:].display_name`, `$.data[:].instructor_name`, `$.data[:].request_date`, `$.data[:].transaction_amount`, `$.data[:].approved_date` |

---

## TASK 4: COMPLETE PAGE/SCREEN FLOWS

---

### PAGE 1: LoginPageWidget

- **Route:** `/loginPage`
- **Constructor params:** None
- **initState actions (in order):**
  1. Set theme to light mode: `setDarkModeSetting(context, ThemeMode.light)`
  2. Get version number: `actions.getVersionAndBuildNumber()`
  3. Check `FFAppState().logginFlag == true` → if true, `pushNamed(HomePage)`; else return
  4. Initialize TabBarController (2 tabs: Login, Create Account)
  5. Initialize all text controllers and focus nodes

- **Tab 1 — Login Form:**
  - **Form fields:**
    - `mobile` — TextEditingController, validated: required, min 10, max 16, regex `[0-9]+`
    - `password` — TextEditingController (obscured), validated: required, min 8, max 64
    - `account_type_login` — DropDown (values: "student", "parent")
  - **Login Button action (in order):**
    1. Validate form
    2. `actions.manualInternetChecker()` → if no internet → show `NoInternetConnectionWidget` dialog
    3. Query Firestore `AppVersionRecord` to check version
    4. `actions.getVersionAndBuildNumber()` → compare with Firebase version
    5. If version mismatch → show `NeedToUpdateAndroidWidget` or `NeedToUpdateIOSWidget` dialog → return
    6. Call `OgsLoginCall.call(mobile, password, accountType)`
    7. Check `OgsLoginCall.state(response) == 'success'`
    8. **If student login:**
       - `authManager.signInWithEmail(student_email, password)` (Firebase Auth)
       - `actions.getFCM()` → save to `FFAppState().FCMtoken`
       - Set AppState: `studentID`, `studentName`, `studentMobile`, `logginFlag=true`, `parentmobile`, `educationalsystem`, `firstletter`, `lastletter`, `studentParentFlag=false`, `email`
       - Update Firestore `currentUserReference` with `studentId`, `displayName`, `educationalSystem`, `phoneNumber`
       - Call `action_blocks.studentActivity(context, studentID, uid, studentname, studentMobile, activity: 'Login')`
       - Navigate: `context.goNamedAuth(HomePage)` 
    9. **If parent login:**
       - Set `FFAppState().prParentMobile`, `studentParentFlag=true`
       - Navigate: `context.goNamedAuth(ChooseStudent)`
  - **Forgot Password Button:**
    - Call `OgsForgotPasswordCall.call(mobile)`
    - Shows dialog

- **Tab 2 — Create Account Form:**
  - **Form fields:**
    - `student_first_name_create` — validated: required, min 3
    - `student_last_name_create` — validated: required, min 3
    - `student_mobile_create` — validated: required, min 10, regex `^01[0-9]+`
    - `student_password_Create` — validated: required, min 8 (obscured)
    - `student_password_confir_Create` — validated: required, min 8 (obscured)
    - `parent_mobile_create` — validated: required, min 10, regex `[0-9]+`
    - `student_email_create` — validated: required, email regex
    - `educational_system_create` — DropDown
    - `school_name_create` — validated: required
    - `year_create` — validated: required
  - **Create Account Button:**
    1. Validate form
    2. Check `password == confirm_password`
    3. Call `OgsSendWAcodeCall.call(mobile, accountType)` — if state == 'success'
    4. Call `OgsCreateStudentCall.call(...)` — with all fields, code hardcoded "51"
    5. If state == 'success' → store `student_id`
    6. Counts Firestore emails → if 0 → create Firebase Auth user → navigate to `WhatsappConfirmWidget`
    7. Shows `WhatsAppCodeConfrimWidget` bottom sheet

- **Dispose:** Disposes all TextControllers, FocusNodes, TabBarController

- **AppState reads:** `logginFlag`, `prParentMobile`, `studentParentFlag`, `FCMtoken`
- **AppState writes:** `studentID`, `studentName`, `studentMobile`, `logginFlag`, `parentmobile`, `educationalsystem`, `firstletter`, `lastletter`, `studentParentFlag`, `email`, `FCMtoken`, `prParentMobile`

---

### PAGE 2: HomePageWidget

- **Route:** `/homePage`
- **Constructor params:** None
- **initState actions (in order):**
  1. `actions.manualInternetChecker()` → if no internet → show `NoInternetConnectionWidget` dialog
  2. Query Firestore `UserRecord` count (check if all fields empty/zero)
  3. If data exists AND AppState has valid data:
     - Get local app version
     - Query Firestore `AppVersionRecord`
     - Set `FFAppState().LocalAppVersion` and `FireBaseAppVersion`
     - If version outdated:
       - Set `logginFlag = false`
       - Sign out from Firebase Auth
       - Call `OgsLogoutCall.call()`
       - Call `action_blocks.studentActivity(activity: 'LogOut')`
       - Navigate to `LoginPage`
       - Show `NeedToUpdateAndroidWidget`/`NeedToUpdateIOSWidget` dialog
  4. Else (data invalid):
     - Set `logginFlag = false`
     - Sign out, call `OgsLogoutCall.call()`
     - Navigate to `LoginPage`

- **API Calls in build:**
  1. `OgsRegisteredClassesCall.call(studentId: FFAppState().studentID)` — FutureBuilder, pull-to-refresh
  2. `OgsAttendanceRegisterationCall.call(studentId: FFAppState().studentID)` — FutureBuilder, pull-to-refresh
  3. `OgsWalletBalanceCall.call(studentId, classId)` — on attendance card tap

- **Firestore Queries:**
  1. `StreamBuilder` on `NotificationRecord` collection (filtered by `student_id == FFAppState().studentID`, `seen == false`) — gets notification count for badge
  2. Query `UserRecord` on init
  3. Query `AppVersionRecord` on init

- **Registered Classes card tap action:**
  - Navigate: `pushNamed(ClassDetails)` with queryParams: `classid`, `subject`, `studentid`, `drname`, `wallet=0`, `paymentType`, `classFees`, `totalPaid`

- **Attendance Classes card tap action:**
  1. Call `OgsWalletBalanceCall.call(studentId, classId)`
  2. Check if `appointment_date == today` (yyyy-MM-dd)
  3. If today → navigate: `pushNamed(AttendanceRequest)` with queryParams: `subject`, `drname`, `classid`, `paymenttype`, `classfees`, `classgroup`, `walletBalance`, `totalPaid`
  4. Else → show SnackBar: "Sorry, Date of Attendance passed .. New Classes will be fetched" → refresh

- **Bottom navigation cards:**
  - "Recent Activity" → `pushNamed(RecentActivity)`
  - "Attendance History" → `pushNamed(AttendanceRequestList)`

- **AppBar actions:**
  - Notifications bell icon → `pushNamed(Notifications)` — shows badge count
  - Profile icon → `pushNamed(Profile)`

- **SnackBars:** "Sorry, Date of Attendance passed .. New Classes will be fetched"
- **Dialogs:** `NoInternetConnectionWidget`, `NeedToUpdateAndroidWidget`, `NeedToUpdateIOSWidget`

- **AppState reads:** `studentID`, `studentName`, `studentMobile`, `email`, `educationalsystem`, `LocalAppVersion`, `FireBaseAppVersion`, `firstletter`, `lastletter`
- **AppState writes:** `logginFlag`, `LocalAppVersion`, `FireBaseAppVersion`

---

### PAGE 3: ChooseStudentWidget

- **Route:** `/chooseStudent`
- **Constructor params:** None
- **initState:** No custom actions
- **API Calls:**
  - `OgsChooseStudentCall.call(parentMobile: FFAppState().prParentMobile)` — FutureBuilder, pull-to-refresh
- **Grid displays student cards. On tap:**
  1. Set `FFAppState().studentID`, `studentName`, `studentMobile`, `logginFlag=false`, `parentmobile`, `educationalsystem`, `studentParentFlag=true`
  2. Navigate: `context.goNamed(HomePage)`
- **AppState reads:** `prParentMobile`
- **AppState writes:** `studentID`, `studentName`, `studentMobile`, `logginFlag`, `parentmobile`, `educationalsystem`, `studentParentFlag`

---

### PAGE 4: ClassDetailsWidget

- **Route:** `/classDetails`
- **Constructor params:**
  - `classid` (int, required)
  - `subject` (String, required)
  - `studentid` (int, required)
  - `drname` (String, required)
  - `wallet` (int, default 0)
  - `paymentType` (String, required)
  - `classFees` (int?, optional)
  - `totalPaid` (int?, optional)

- **API Calls:**
  1. `OgsWalletBalanceCall.call(studentId, classId)` — on init, stored as `apiResult71h`
  2. `OgsAttendanceCall.call(studentId, classId)` — FutureBuilder for attendance history list

- **Displays:**
  - Class name, instructor name
  - Wallet balance from `$.balance`
  - Attendance history list: `$.data[:].display_name`, `$.data[:].instructor_name`, `$.data[:].class_group`, `$.data[:].added_date2`, `$.data[:].money_paid`
  
- **Button actions:**
  - "Add Wallet" → `pushNamed(WalletRequest)` with params: `subject`, `drname`, `classid`, `paymenttype`, `walletBalance`
  - "Wallet Transaction" → `pushNamed(WalletTransaction)` with params: `classid`, `studentid`, `subject`, `walletbalance`, `drname`
  - "Attendance Transaction" (on list item tap) — passes attendance data

- **AppState reads:** `studentID`

---

### PAGE 5: RecentActivityWidget

- **Route:** `/recentActivity`
- **Constructor params:** None
- **API Calls:**
  - `OgsRecentAttendanceCall.call(studentId: FFAppState().studentID)` — FutureBuilder, pull-to-refresh
- **On card tap:**
  - Navigate: `pushNamed(AttendanceTransaction)` with queryParams: `attendanceID`, `namesubject`, `moneypaid`, `educationalsystem`, `date`, `time`, `addedby`, `expenses`, `paymenttype`, `classgroup`, `instructorname`, `paymentmethod`, `currency`
- **Empty state:** Shows `EmptyActivityWidget`
- **AppState reads:** `studentID`

---

### PAGE 6: AttendanceTransactionWidget

- **Route:** `/attendanceTransaction`
- **Constructor params:**
  - `attendanceID` (int?)
  - `namesubject` (String?)
  - `moneypaid` (int?)
  - `educationalsystem` (String?)
  - `date` (String?)
  - `time` (String?)
  - `addedby` (String?)
  - `expenses` (int?)
  - `paymenttype` (String?)
  - `classgroup` (String?)
  - `instructorname` (String?)
  - `paymentmethod` (String?)
  - `currency` (String?)
- **API Calls:** None (display-only page)
- **Back button:** `context.pop()`
- **Displays all params in a receipt/detail card format**

---

### PAGE 7: AttendanceRequestWidget

- **Route:** `/attendanceRequest`
- **Constructor params:**
  - `subject` (String?)
  - `drname` (String?)
  - `classid` (int?)
  - `paymenttype` (String, required)
  - `classfees` (int?)
  - `classgroup` (String?)
  - `walletBalance` (int?)
  - `totalPaid` (int?)

- **API Calls:**
  1. `OgsGetInstaPayAccountsCall.call()` — FutureBuilder for InstaPay account list
  2. `OgsParseImageCall.call(studentId, classId, instapayImage)` — on image upload
  3. `OgsRequestAttendanceCall.call(classId, studentId, moneyPaid, classGroup, notes, instapayImage, sessionPrice, transactionStatus, transactionDate, transactionReference)` — on submit

- **Form fields:**
  - Money paid text field
  - Notes text field
  - InstaPay image upload
  - Session price display

- **Key conditional logic:**
  - Checks `paymenttype` to display different UI (per session vs wallet)
  - OgsParseImage response: checks `$.transaction_approved`, `$.ogs_account_found` to color-code validation
  - After `OgsRequestAttendance`:
    - If `$.state == "success"` → `pushNamed(AttSuccPage)`
    - Else → `pushNamed(FailedResponse)` with `reason` param

- **Navigation:**
  - Success → `pushNamed(AttSuccPage)`
  - Failure → `pushNamed(FailedResponse, reason: $.reason)`

- **AppState reads:** `studentID`

---

### PAGE 8: AttendanceRequestListWidget

- **Route:** `/attendanceRequestList`
- **Constructor params:** None
- **API Calls:**
  - `OgsAttendanceRequestDataCall.call(studentId: FFAppState().studentID)` — FutureBuilder, pull-to-refresh
- **Displays list of requests with:**
  - `attendance_request_id`, `display_name`, `instructor_name`, `money_paid`, `request_date`, `request_status`, `approved_date`
- **Conditional rendering:**
  - Status badges: "Pending" (yellow), "Approved" (green), "Rejected" (red), "Cancelled" (grey)
- **Empty state:** Shows `EmptyAttendanceClassesWidget`
- **AppState reads:** `studentID`

---

### PAGE 9: WalletRequestWidget

- **Route:** `/walletRequest`
- **Constructor params:**
  - `subject` (String?)
  - `drname` (String?)
  - `classid` (int?)
  - `paymenttype` (String, required)
  - `walletBalance` (int?)

- **API Calls:**
  1. `OgsGetInstaPayAccountsCall.call()` — FutureBuilder for InstaPay accounts
  2. `OgsParseImageCall.call(studentId, classId, instapayImage)` — on image upload
  3. `OgsRequestWalletRequestCall.call(classId, studentId, moneyPaid, notes, instapayImage, transactionStatus, transactionDate, transactionReference)` — on submit

- **Conditional logic:**
  - OgsParseImage: checks `$.transaction_approved`, `$.ogs_account_found` for validation display
  - On submit: checks `$.state == "success"` → `goNamed(WalletSuccPage)`
  - Else → `pushNamed(FailedResponse, reason: $.reason)`

- **AppState reads:** `studentID`

---

### PAGE 10: RegisterationRequestWidget

- **Route:** `/registerationRequest`
- **Constructor params:**
  - `subject` (String?)
  - `drname` (String?)
  - `classid` (int?)
  - `paymenttype` (String, required)
  - `classfees` (int?)
  - `classgroup` (String?)
  - `walletBalance` (int?)
  - `totalPaid` (int?)

- **API Calls:**
  1. `OgsGetInstaPayAccountsCall.call()` — FutureBuilder for InstaPay accounts
  2. `OgsParseImageCall.call(studentId, classId, instapayImage)` — on image upload
  3. `OgsRequestRegisterationCall.call(classId, studentId, moneyPaid, notes, instapayImage, transactionStatus, transactionDate, transactionReference, classGroup)` — on submit

- **On submit:**
  - If `$.state == "success"` → `pushNamed(Succ)`
  - Else → `pushNamed(FailedResponse, reason: $.reason)`

- **AppState reads:** `studentID`

---

### PAGE 11: RegestrationWidget

- **Route:** `/regestration`
- **Constructor params:** None
- **initState:** Creates TabBarController (2 tabs), TextControllers for search fields

- **Tab 1 — "Open Registration" (Available Classes):**
  - **API Call:** `OgsOpenedRegisterationCall.call(educationalSystem, search, studentId: FFAppState().studentID)` — FutureBuilder
  - Displays list of classes with: `display_name`, `dr_name`, `details`, `payment_type`, `budget`, `extra_details`, `min_class_fees`
  - **On class card tap → shows `RegisterationButtomSheetWidget`** (bottom sheet with class details and register button)
    - Bottom sheet navigates to `RegisterationRequestWidget` with class params

- **Tab 2 — "Your Requests" (Registration status):**
  - **API Call:** `OgsRequestStatusCall.call(educationalSystem, search, studentId: FFAppState().studentID)` — FutureBuilder
  - Displays list with: `pending_registeration_id`, `display_name`, `instructor_name`, `request_date`, `request_status`, `class_id`, `transaction_amount`, `approved_date`
  - **Conditional rendering by `request_status`:**
    - "Pending" → yellow, shows cancel button
    - "Approved" → green
    - "Rejected" → red
    - "Cancelled" → grey
  - **Cancel button → shows `CancelRequestWidget`** dialog

- **Search functionality:** Text field filters by educational_system and search term
- **DropDown:** Educational system filter
- **AppState reads:** `studentID`, `educationalsystem`

---

### PAGE 12: WalletTransactionWidget

- **Route:** `/walletTransaction`
- **Constructor params:**
  - `classid` (int, required)
  - `studentid` (int, required)
  - `subject` (String, required)
  - `walletbalance` (int, default 0)
  - `drname` (String?)

- **API Calls (2 tabs, 2 FutureBuilders):**
  1. Tab 1 — `OgsWalletTransactionsCall.call(studentId, classId)` — wallet deposits list
     - Fields: `$.data[:].mobile_source`, `$.data[:].added_date2`, `$.data[:].balance`
  2. Tab 2 — `OgsWalletRequestDataCall.call(studentId, classId)` — wallet requests list
     - Fields: `$.data[:].request_status`, `$.data[:].wallet_request_id`, `$.data[:].display_name`, `$.data[:].instructor_name`, `$.data[:].request_date`, `$.data[:].approved_date`

- **Conditional rendering:**
  - Request status: "Approved" (green), "Pending" (yellow), "Rejected" (red)

- **Navigation:**
  - "Add Wallet" button → `pushNamed(WalletRequest)` with params

- **AppState reads:** none directly (uses widget params)

---

### PAGE 13: ProfileWidget

- **Route:** `/profile`
- **Constructor params:** None
- **initState:** Creates ExpandableController
- **API Calls:** None
- **Displays AppState data:**
  - `studentName`, `studentID`, `studentMobile`, `parentmobile`, `educationalsystem`, `email`
- **Actions:**
  - Logout button:
    1. Set `logginFlag = false`
    2. `authManager.signOut()` (Firebase)
    3. `OgsLogoutCall.call()` (API logout)
    4. `action_blocks.studentActivity(activity: 'LogOut')`
    5. `context.goNamedAuth(LoginPage)`
  - Change Password → shows `ChangePasswordWidget` bottom sheet
  - Contact Us → `pushNamed(ContactUs)`
  - Delete Account → shows `ConfirmPasswordWidget` dialog
  - Rating → `pushNamed(RatingPage)`

- **AppState reads:** `studentName`, `studentID`, `studentMobile`, `parentmobile`, `educationalsystem`, `email`, `firstletter`, `lastletter`, `studentParentFlag`
- **AppState writes:** `logginFlag`

---

### PAGE 14: NotificationsWidget

- **Route:** `/notifications` (inferred from navigation)
- **Constructor params:** None
- **Firestore:** Reads `NotificationRecord` collection filtered by `student_id`

---

### PAGE 15: ContactUsWidget

- **Route:** `/contactUs`
- **Constructor params:** None
- **Navigation:** `pushNamed(MubarmijContact)` button

---

### PAGE 16: MubarmijContactWidget

- **Route:** `/mubarmijContact`
- **Constructor params:** None
- **Back button:** `context.pop()`

---

### PAGE 17: SuccWidget

- **Route:** `/succ`
- **Constructor params:** None
- **Display:** Success animation/message for registration
- **Button:** "Continue" → `context.goNamed(Regestration)`

---

### PAGE 18: AttSuccPageWidget

- **Route:** `/attSuccPage`
- **Constructor params:** None
- **Display:** Success animation/message for attendance request
- **Button:** "Continue" → `context.goNamed(HomePage)`

---

### PAGE 19: WalletSuccPageWidget

- **Route:** `/walletSuccPage`
- **Constructor params:** None
- **Display:** Success animation/message for wallet request
- **Button:** "Continue" → `context.goNamed(HomePage)`

---

### PAGE 20: FailedResponseWidget

- **Route:** `/failedResponse`
- **Constructor params:**
  - `reason` (String, required)
- **Display:** Error animation + reason message
- **Button:** `context.pop()` then `pushNamed(HomePage)`

---

### PAGE 21: RatingPageWidget

- **Route:** `/ratingPage` (inferred)
- **Constructor params:** None
- **Button:** `pushNamed(HomePage)`

---

### PAGE 22: WelcomeWidget

- **Route:** (splash/welcome)
- **initState:** `context.goNamed(LoginPage)` — auto-redirects

---

### PAGE 23: WhatsappConfirmWidget

- **Route:** `/whatsappConfirm`
- **Constructor params:** Unknown (from create student flow)
- **Navigation:** `pushNamed(LoginPage)` after WhatsApp code confirmation

---

## COMPONENT DIALOGS/SHEETS

### CancelRequestWidget (Bottom Sheet)
- **API Call:** `OgscancelRequestCall.call(pendingRegisterationId)`
- **On success:** `pushNamed(Regestration)` (refreshes page)

### ChangePasswordWidget (Bottom Sheet)
- **API Call:** `OgsChangePasswordCall.call(mobile, password)`
- **On success:** `context.goNamed(LoginPage)` with logout

### ConfirmPasswordWidget (Dialog)
- **API Call:** `OgsDeleteStudentCall.call(mobile)`
- **On success:** `context.goNamed(LoginPage)` with logout

### RegisterationButtomSheetWidget (Bottom Sheet)
- Displays class details from passed params
- **Navigation:** `pushNamed(RegisterationRequest)` with class params

### WhatsAppCodeConfrimWidget / WhatsAppCodeConfrimCopyWidget (Bottom Sheet)
- **API Call:** `OgsConfirmWAcodeCall.call(mobile, waCode, accountType)`
- **Timer-based resend:** `OgsWAcodeExpireCall.call(mobile)` + `OgsSendWAcodeCall.call(mobile, accountType)`

### ResponseSheetWidget (Bottom Sheet)
- Display-only response details

### ContactDialogWidget
- Display contact info

### NoInternetConnectionWidget (Dialog)
- Display "No internet" message

### NeedToUpdateAndroidWidget / NeedToUpdateIOSWidget (Dialog)
- Display "Please update" with store links

### NotificationComponentWidget
- Displays individual notification items

### Loading Widget
- Spinner display

### Empty State Widgets (7 types)
- `EmptyWidget`, `EmptyActivityWidget`, `EmptyAttendanceWidget`, `EmptyAttendanceClassesWidget`, `EmptyClassesWidget`, `EmptyRegisteredClassesWidget`, `EmptySearchWidget`, `EmptyNotificationsWidget`, `EmptyTransactionsWidget`

---

## APPSTATE (FFAppState) — All Persisted Fields

| Field | Type | Persisted | Default |
|-------|------|-----------|---------|
| `studentID` | int | Yes | 0 |
| `studentName` | String | Yes | '' |
| `studentMobile` | String | Yes | '' |
| `logginFlag` | bool | Yes | false |
| `walletBalance` | int | Yes | 0 |
| `parentmobile` | String | Yes | '' |
| `email` | String | Yes | '' |
| `educationalsystem` | String | Yes | '' |
| `firstletter` | String | Yes | '' |
| `lastletter` | String | Yes | '' |
| `prParentMobile` | String | Yes | '' |
| `studentParentFlag` | bool | Yes | false |
| `FCMtoken` | String | Yes | '' |
| `notificationcount` | int | Yes | 0 |
| `LocalAppVersion` | String | Yes | '1.1.5' |
| `waCodeFlag` | bool | **No** (memory only) | false |
| `FireBaseAppVersion` | String | **No** (memory only) | '1.1.5' |

---

## COMPLETE NAVIGATION MAP

```
WelcomeWidget → LoginPageWidget
LoginPageWidget (student) → HomePageWidget
LoginPageWidget (parent) → ChooseStudentWidget → HomePageWidget
HomePageWidget → NotificationsWidget
HomePageWidget → ProfileWidget → ContactUsWidget → MubarmijContactWidget
HomePageWidget → ProfileWidget → ChangePasswordWidget → LoginPageWidget
HomePageWidget → ProfileWidget → ConfirmPasswordWidget → LoginPageWidget
HomePageWidget → ProfileWidget → RatingPageWidget → HomePageWidget
HomePageWidget → RegestrationWidget
HomePageWidget → ClassDetailsWidget → WalletRequestWidget → WalletSuccPageWidget → HomePageWidget
HomePageWidget → ClassDetailsWidget → WalletRequestWidget → FailedResponseWidget → HomePageWidget
HomePageWidget → ClassDetailsWidget → WalletTransactionWidget → WalletRequestWidget
HomePageWidget → ClassDetailsWidget → AttendanceTransactionWidget
HomePageWidget → AttendanceRequestWidget → AttSuccPageWidget → HomePageWidget
HomePageWidget → AttendanceRequestWidget → FailedResponseWidget → HomePageWidget
HomePageWidget → RecentActivityWidget → AttendanceTransactionWidget
HomePageWidget → AttendanceRequestListWidget
RegestrationWidget → RegisterationRequestWidget → SuccWidget → RegestrationWidget
RegestrationWidget → RegisterationRequestWidget → FailedResponseWidget → HomePageWidget
RegestrationWidget → CancelRequestWidget → RegestrationWidget
LoginPageWidget → WhatsappConfirmWidget → LoginPageWidget
```

---

## Firestore Collections Referenced

1. **UserRecord** — user profile data (`email`, `display_name`, `student_id`, `phone_number`, `educational_system`, `uid`)
2. **AppVersionRecord** — app version (`version` field)
3. **NotificationRecord** — push notifications (`student_id`, `seen`, `date`, `title`, `body`)
4. **StudentActivityRecord** — activity logging (`uid`, `student_id`, `student_name`, `student_mobile`, `activity`, `date`, `class_id`, `subject`, `details`)

---

## Custom Actions

1. **`manualInternetChecker()`** → `bool` — checks internet using `internet_connection_checker_plus`
2. **`getVersionAndBuildNumber()`** → `String` — gets app version from `package_info_plus`
3. **`initPushNotification()`** → `void` — initializes Firebase messaging + local notifications
4. **`getFCM()`** → `String?` — gets Firebase Cloud Messaging token
