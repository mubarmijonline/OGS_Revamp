# OGS Center - Mobile App API Documentation

**Base URL:** `https://ogs.mubarmijonline.com`

All endpoints use **HTTPS** and accept **POST** requests with JSON body unless otherwise specified.

---

## 1. List Instructors

**Endpoint:** `POST /mobile_get_instructors`

Returns all active instructors who have classes enabled for the mobile app.

### Request
```json
// No body required – just POST to the endpoint
{}
```

### Response (Success)
```json
{
  "state": "success",
  "data": [
    {
      "instructor_id": 13,
      "instructor_name": "Dr. Ahmed"
    },
    {
      "instructor_id": 14,
      "instructor_name": "Dr. Sara"
    }
  ]
}
```

### Response (Error)
```json
{
  "state": "error",
  "reason": "error description"
}
```

### Notes
- Only returns instructors whose classes have `disappear=false`, `mobile_app_enable=true`, `mobile_app_flag=true`.
- Results are ordered alphabetically by instructor name.

---

## 2. List Instructor Classes

**Endpoint:** `POST /mobile_get_instructor_classes`

Returns all active classes for a specific instructor.

### Request
```json
{
  "instructor_id": 13,
  "student_id": 1234
}
```

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `instructor_id` | int | Yes | The instructor's ID (from `/mobile_get_instructors`) |
| `student_id` | int | Yes | The student's ID (for future use / filtering) |

### Response (Success)
```json
{
  "state": "success",
  "data": [
    {
      "class_id": 101,
      "display_name": "Math - Grade 10",
      "name_subject": "Mathematics",
      "educational_system": "National",
      "payment_type": "session",
      "dr_name": "Dr. Ahmed",
      "class_fees": 150.00,
      "extra_details": "Payment per session"
    }
  ]
}
```

### Response (Error)
```json
{
  "state": "error",
  "reason": "error description"
}
```

### Notes
- `payment_type` is either `"session"` (per-session payment) or another value (full class payment).
- `class_fees` corresponds to the `budget` field of the class.
- `extra_details` is a human-readable label derived from `payment_type`.

---

## 2b. List All Instructors with Classes (Consolidated)

**Endpoint:** `POST /mobile_get_instructors_with_classes`

Returns all instructors with their nested classes and `is_registered` flag in a **single request**. Replaces the N+1 pattern of calling `/mobile_get_instructors` + `/mobile_get_instructor_classes` per instructor.

### Request
```json
{
  "student_id": 123
}
```

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `student_id` | int | Yes | The student's ID (used to determine `is_registered` per class) |

### Response (Success)
```json
{
  "state": "success",
  "data": [
    {
      "instructor_id": 5,
      "instructor_name": "Dr. Ahmed",
      "classes": [
        {
          "class_id": 10,
          "display_name": "Math - Grade 10",
          "name_subject": "Mathematics",
          "educational_system": "National",
          "payment_type": "session",
          "dr_name": "Dr. Ahmed",
          "class_fees": 200,
          "extra_details": "Payment per session",
          "is_registered": true
        }
      ]
    }
  ]
}
```

### Response (Error)
```json
{
  "state": "error",
  "reason": "error description"
}
```

### Notes
- `is_registered` is `true` if the student is currently registered in that class, `false` otherwise.
- Same filtering rules apply: only classes with `disappear=false`, `mobile_app_enable=true`, `mobile_app_flag=true`.
- Instructors with zero matching classes may be omitted or included with an empty `classes` array.

---

## 3. Submit Payment Request (Money Without Attendance)

**Endpoint:** `POST /mobile_payment_request?postman&add_payment_request`

Submits a payment request for a class — money is added to the student's wallet without creating an attendance record. Uses **multipart/form-data** (since it includes an image upload).

### Request (multipart/form-data)

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `student_id` | int | Yes | Student ID |
| `class_id` | int | Yes | Class ID (from `/mobile_get_instructor_classes`) |
| `money_paid` | int | Yes | Amount paid (must be > 0) |
| `notes` | string | No | Optional notes |
| `transaction_status` | string | Yes | Status from OCR parsing (e.g. "Approved"). Must NOT be "No Image Uploaded" |
| `transaction_reference` | string | Yes | Reference number from InstaPay image. Must not be "Not Found" or empty |
| `transaction_date` | string | Yes | Date from InstaPay image, format: `"DD Mon YYYY HH:MM AM/PM"` (e.g. `"15 Jan 2025 02:30 PM"`) |
| `instapay_image` | file | Yes | The InstaPay receipt image file |

### Response (Success)
```json
{
  "state": "success",
  "reason": "Request Submitted Successfully with Request ID = 42",
  "print_id": 42
}
```

### Response (Error)
```json
{
  "state": "error",
  "reason": "error description"
}
```

### Error Reasons
| Reason | Description |
|--------|-------------|
| `"No Image Added"` | `transaction_status` was "No Image Uploaded" |
| `"Money Paid Must be Greater than 0"` | `money_paid` is 0 |
| `"Reference Number Not Defined .. Kindly try to upload clear InstaPay Image."` | `transaction_reference` is "Not Found", empty, or null |
| `"Sorry You are Blocked .."` | Student is blocked in the system |
| `"Reference Number Added Before to our system .. "` | Duplicate reference across wallet_request, attendance_request, registeration_pending, or payment_request |
| `"You already have pending request"` | Student already has a pending (unapproved) payment request for this class |
| `"You not registered in this class .. Make a Registeration first .."` | Student is not registered in the given class |
| `"Sorry Something Went Wrong"` | Class ID not found |

### Flow
1. Validate image & amount
2. Check reference validity
3. Parse and reformat `transaction_date` to `YYYY-MM-DD HH:MM`
4. Save InstaPay image to `./instapay_image/{student_id}_{class_id}/`
5. Check if student is blocked
6. Check for duplicate reference across ALL request tables
7. Check for existing pending request for same student+class
8. Fetch class info (subject, payment type, instructor)
9. Fetch student info (name, mobile, school, etc.)
10. Verify student is registered in the class
11. Insert into `payment_request` table
12. Return the new `payment_request_id`

---

## 4. Get Payment Request History

**Endpoint:** `POST /mobile_payment_request_data`

Returns a student's payment request history (all statuses).

### Request
```json
{
  "student_id": 1234
}
```

| Field | Type | Required | Description |
|-------|------|----------|-------------|
| `student_id` | int | Yes | Student ID |

### Response (Success)
```json
{
  "state": "success",
  "data": [
    {
      "payment_request_id": 42,
      "student_id": 1234,
      "class_id": 101,
      "student_name": "Mohamed Ali",
      "student_mobile": "01012345678",
      "subject": "Mathematics",
      "money_paid": 150.00,
      "educational_system": "National",
      "parent_mobile": "01098765432",
      "school": "Al Noor School",
      "code": "51",
      "instructor_id": 13,
      "instructor_name": "Dr. Ahmed",
      "payment_type": "session",
      "transaction_status": "Approved",
      "transaction_reference": "REF123456",
      "transaction_date": "2025-01-15 14:30",
      "instapay_image_path": "./instapay_image/1234_101/receipt.jpg",
      "notes": null,
      "added_by": "mobileApp user",
      "source": "MobileApp",
      "approved_flag": null,
      "approved_by": null,
      "approved_date": null,
      "wallet_transaction_id": null,
      "reason": null,
      "request_date": "2025-01-15 14:35:00",
      "display_name": "Math - Grade 10"
    }
  ]
}
```

### Notes
- `approved_flag`: `null` = pending, `1` = approved, `0` = declined
- `display_name` is the class display name joined from the `class` table
- Results are ordered by `payment_request_id DESC` (newest first)

---

## Existing Endpoints Reference

These endpoints already exist and are used by the mobile app:

### Wallet Request
- `POST /mobile_wallet_request?postman&add_mobile_wallet_request` — Submit wallet top-up request (multipart/form-data, same field pattern as payment request)
- `POST /mobile_get_wallet_request_data` — Get wallet request history (`{"student_id": int}`)

### Attendance Request
- `POST /mobile_attendance?postman&attendance_approved_request` — Submit attendance request (multipart/form-data)

### Wallet Balance
- `POST /mobile_wallet_balance` — Get student wallet balance (`{"student_id": int}`)

### Student Registration
- `POST /mobile_registration?postman&add_mobile_registration` — Register student for a class (multipart/form-data)

### Student Data
- `POST /mobile_get_student_data` — Get student information
- `POST /mobile_student_classes` — Get student's registered classes
- `POST /mobile_get_class_attendance` — Get attendance records for a class

---

## Common Response Format

All endpoints return JSON with at minimum:
```json
{
  "state": "success" | "error",
  "reason": "message (on error)"
}
```

For list endpoints, data is returned in:
```json
{
  "state": "success",
  "data": [...]
}
```

---

## Database Table: payment_request

```sql
CREATE TABLE payment_request (
    payment_request_id INT AUTO_INCREMENT PRIMARY KEY,
    student_id INT,
    class_id INT,
    student_name VARCHAR(255),
    student_mobile VARCHAR(50),
    subject VARCHAR(255),
    money_paid DECIMAL(10,2) DEFAULT 0,
    educational_system VARCHAR(100),
    parent_mobile VARCHAR(50),
    school VARCHAR(255),
    code VARCHAR(50),
    instructor_id INT,
    instructor_name VARCHAR(255),
    payment_type VARCHAR(100),
    transaction_status VARCHAR(50),
    transaction_reference VARCHAR(255),
    transaction_date VARCHAR(50),
    instapay_image_path VARCHAR(500),
    notes TEXT,
    added_by VARCHAR(255),
    source VARCHAR(50),
    approved_flag TINYINT(1) DEFAULT NULL COMMENT 'NULL=pending, 1=approved, 0=declined',
    approved_by VARCHAR(255) DEFAULT NULL,
    approved_date DATETIME DEFAULT NULL,
    wallet_transaction_id INT DEFAULT NULL,
    reason TEXT DEFAULT NULL,
    request_date DATETIME DEFAULT NOW()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
```
