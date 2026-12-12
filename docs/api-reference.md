# MediChannel REST API reference

This reference is generated from the controllers in `backend/src/main/java`.
The backend base URL is:

```text
https://sanjaya-dev-30f572bf1f33.herokuapp.com
```

For the browser, use the frontend proxy instead:

```text
https://sanjaya-dev-web-67e4a53939a7.herokuapp.com/api/backend/<path>
```

All request and response bodies are JSON unless noted otherwise. Use
`Content-Type: application/json` for JSON request bodies and
`Accept: application/json` for responses.

## Authentication and command setup

The application uses an HTTP-only JWT cookie named `medichannel_token` and a
Spring Security CSRF cookie/header pair for state-changing requests. The
frontend login proxy obtains both automatically. The following PowerShell
variables are used in the examples:

```powershell
$Backend = "https://sanjaya-dev-30f572bf1f33.herokuapp.com"
$Frontend = "https://sanjaya-dev-web-67e4a53939a7.herokuapp.com"
$Cookies = New-Object Microsoft.PowerShell.Commands.WebRequestSession
```

Browser-style login through the frontend proxy:

```powershell
$loginBody = @{ email = "admin@example.com"; password = "<password>" } | ConvertTo-Json
Invoke-WebRequest "$Frontend/api/auth/login" -Method POST `
  -WebSession $Cookies -ContentType "application/json" -Body $loginBody

Invoke-WebRequest "$Frontend/api/backend/auth/me" -WebSession $Cookies
```

For direct backend clients, first request CSRF, read the `XSRF-TOKEN` cookie,
and send that value in the `X-XSRF-TOKEN` header for `POST`, `PUT`, `PATCH`, and
`DELETE`. Never place a JWT or password in source control.

## Role names

`PUBLIC` means no login is required. Other values are backend roles:

| Role | Meaning |
|---|---|
| `CUSTOMER` | Patient |
| `DOCTOR` | Doctor |
| `MANAGER` | Hospital manager |
| `ADMIN` | System administrator |
| `CASHIER` | Cashier |
| `PHARMACY` | Pharmacy staff |

## Authentication APIs

| Method and path | Permission | Purpose and example |
|---|---|---|
| `GET /api/auth/csrf` | `PUBLIC` | Initialize CSRF cookie. `Invoke-WebRequest "$Backend/api/auth/csrf" -WebSession $Cookies` |
| `POST /api/auth/register` | `PUBLIC` | Create a patient. Example body: `{"fullName":"A Patient","nic":"200012345678","dateOfBirth":"2000-01-01","gender":"Other","phone":"0712345678","email":"patient@example.com","address":"Colombo","timeZone":"Asia/Colombo","password":"Patient!2026"}` |
| `POST /api/auth/login` | `PUBLIC` | Sign in. Body: `{"email":"patient@example.com","password":"Patient!2026"}` |
| `POST /api/auth/logout` | Authenticated or idempotent | Revoke the current session. `Invoke-WebRequest "$Backend/api/auth/logout" -Method POST -WebSession $Cookies` |
| `GET /api/auth/me` | Authenticated | Return the current user. `Invoke-WebRequest "$Backend/api/auth/me" -WebSession $Cookies` |
| `GET /api/auth/websocket-token` | Authenticated | Return a short-lived WebSocket token. `Invoke-WebRequest "$Backend/api/auth/websocket-token" -WebSession $Cookies` |
| `POST /api/auth/change-password` | Authenticated | Body: `{"currentPassword":"Old!2026","newPassword":"New!2026"}` |

## Doctor directory APIs

All read endpoints in this section are public. Management writes require
`MANAGER` or `ADMIN`.

| Method and path | Permission | Example |
|---|---|---|
| `GET /api/doctors` | `PUBLIC` | `GET $Backend/api/doctors` |
| `GET /api/doctors/search?keyword=cardio` | `PUBLIC` | Search doctors by keyword |
| `GET /api/doctors/specialisation/{specialisationId}` | `PUBLIC` | `GET $Backend/api/doctors/specialisation/2` |
| `GET /api/doctors/active` | `PUBLIC` | List active doctors |
| `GET /api/doctors/public` | `PUBLIC` | Public doctor profiles used by landing/search pages |
| `GET /api/doctors/public/search?name=Perera&specialisationId=2&date=2026-12-15&sessionType=ONLINE` | `PUBLIC` | Search doctors with available sessions; all query parameters are optional |
| `GET /api/doctors/{id}` | `PUBLIC` | `GET $Backend/api/doctors/12` |
| `POST /api/doctors` | `MANAGER`, `ADMIN` | Create a doctor profile using the `Doctor` JSON entity |
| `PUT /api/doctors/{id}` | `MANAGER`, `ADMIN` | Replace editable doctor fields |
| `PATCH /api/doctors/{id}/deactivate` | `MANAGER`, `ADMIN` | Deactivate doctor 12 |
| `PATCH /api/doctors/{id}/active?value=true` | `MANAGER`, `ADMIN` | Set doctor active state |
| `GET /api/doctors/{id}/fee` | `PUBLIC` | Read the consultation fee |
| `PUT /api/doctors/{id}/fee?fee=2500.00` | `MANAGER`, `ADMIN` | Update consultation fee |
| `GET /api/doctors/{id}/qualifications` | `PUBLIC` | Read qualification text |
| `PUT /api/doctors/{id}/qualifications?qualifications=MBBS%2C%20MD` | `MANAGER`, `ADMIN` | Update qualification text |

## Specialisation APIs

| Method and path | Permission | Example |
|---|---|---|
| `GET /api/specialisations` | `PUBLIC` | List specialisations |
| `GET /api/specialisations/{id}` | `PUBLIC` | `GET $Backend/api/specialisations/2` |
| `GET /api/specialisations/search?name=cardio` | `PUBLIC` | Search by name |
| `POST /api/specialisations` | `MANAGER`, `ADMIN` | Body: `{"name":"Cardiology","description":"Heart and vascular care"}` |
| `PUT /api/specialisations/{id}` | `MANAGER`, `ADMIN` | Replace name and description |
| `PATCH /api/specialisations/{id}/active?value=false` | `MANAGER`, `ADMIN` | Activate or deactivate without deleting history |

## Room APIs

| Method and path | Permission | Example |
|---|---|---|
| `GET /api/rooms` | `PUBLIC` | List rooms |
| `GET /api/rooms/active` | `PUBLIC` | List active rooms |
| `POST /api/rooms` | `MANAGER`, `ADMIN` | Body: `{"roomName":"Room 1","location":"First floor","active":true}` |
| `PUT /api/rooms/{id}` | `MANAGER`, `ADMIN` | Update room name, location, and active state |
| `PATCH /api/rooms/{id}/active?value=false` | `MANAGER`, `ADMIN` | Change active state |

## Session APIs

Read endpoints are public so the patient can discover availability. Session
management requires the roles shown below.

`SessionRequest` body example:

```json
{
  "doctorId": 12,
  "roomId": 3,
  "sessionDate": "2026-12-15",
  "startTime": "09:00:00",
  "endTime": "12:00:00",
  "sessionType": "PHYSICAL",
  "maxPatients": 20,
  "minutesPerPatient": 15,
  "consultationFee": 2500.00
}
```

| Method and path | Permission | Example |
|---|---|---|
| `GET /api/sessions` | `PUBLIC` | List sessions |
| `GET /api/sessions/{id}` | `PUBLIC` | Read session 31 |
| `GET /api/sessions/availability?doctorId=12&roomId=3&sessionDate=2026-12-15&startTime=09:00:00&endTime=12:00:00&sessionType=PHYSICAL` | `PUBLIC` | Check doctor/room availability |
| `POST /api/sessions` | `MANAGER`, `ADMIN` | Create a session using `SessionRequest` |
| `PUT /api/sessions/{id}` | `MANAGER`, `ADMIN` | Update session details |
| `PATCH /api/sessions/{id}/open` | `MANAGER`, `ADMIN` | Open a session for booking |
| `PATCH /api/sessions/{id}/close` | `DOCTOR`, `MANAGER`, `ADMIN` | Close a session |
| `PATCH /api/sessions/{id}/start` | `DOCTOR`, `MANAGER`, `ADMIN` | Start the session |
| `PATCH /api/sessions/{id}/next` | `DOCTOR`, `MANAGER`, `ADMIN` | Advance the persisted queue counter |
| `PATCH /api/sessions/{id}/delay?additionalDelayMinutes=15` | `MANAGER`, `ADMIN` | Delay session and audit the action |
| `PATCH /api/sessions/{id}/cancel` | `MANAGER`, `ADMIN` | Cancel session and audit the action |

## Appointment APIs

Appointment body example:

```json
{
  "sessionId": 31,
  "patientId": 7,
  "reasonForVisit": "Recurring headache"
}
```

| Method and path | Permission | Example |
|---|---|---|
| `POST /api/appointments` | `CUSTOMER`, `MANAGER`, `ADMIN` | Create an appointment with the body above |
| `GET /api/appointments` | `DOCTOR`, `MANAGER`, `ADMIN` | List appointments visible to staff |
| `GET /api/appointments/mine` | `CUSTOMER` | List the signed-in patient's appointments |
| `GET /api/appointments/{id}` | Authenticated | Read an appointment subject to ownership/role checks |
| `GET /api/appointments/session/{sessionId}` | `DOCTOR`, `MANAGER`, `ADMIN` | List appointments for a session |
| `GET /api/appointments/patient/{patientId}` | Authenticated | Read a patient's history subject to service authorization |
| `PATCH /api/appointments/{id}/cancel` | `CUSTOMER`, `MANAGER`, `ADMIN` | Cancel an appointment; patient ownership and timing rules apply |
| `PATCH /api/appointments/{id}/status` | `DOCTOR`, `MANAGER`, `ADMIN` | Body: `{"appointmentStatus":"COMPLETED"}` |

## Queue APIs

| Method and path | Permission | Example |
|---|---|---|
| `POST /api/queue/sessions/{sessionId}/next` | `DOCTOR`, `MANAGER`, `ADMIN` | Call the next patient |
| `PATCH /api/queue/appointments/{appointmentId}/arrive` | `CASHIER`, `MANAGER`, `ADMIN` | Mark patient arrived |
| `PATCH /api/queue/appointments/{appointmentId}/complete` | `DOCTOR`, `MANAGER`, `ADMIN` | Complete appointment |
| `PATCH /api/queue/appointments/{appointmentId}/no-show` | `DOCTOR`, `MANAGER`, `CASHIER`, `ADMIN` | Mark no-show |
| `GET /api/queue/sessions/{sessionId}` | `DOCTOR`, `MANAGER`, `CASHIER`, `ADMIN` | Read staff queue |
| `GET /api/queue/sessions/{sessionId}/mine` | `CUSTOMER` | Read the signed-in patient's queue entry |

## Consultation and chat APIs

The consultation service checks appointment ownership and the treating doctor
even when the role is otherwise allowed.

Consultation save body example:

```json
{
  "diagnosisSummary": "Migraine symptoms",
  "advice": "Rest and hydrate",
  "prescriptions": [
    {"name":"Paracetamol","dosage":"500 mg","frequency":"Twice daily","duration":"3 days"}
  ],
  "consultationNotes": "Follow-up if symptoms continue.",
  "complete": true
}
```

| Method and path | Permission | Example |
|---|---|---|
| `POST /api/consultations/appointment/{appointmentId}/open` | `DOCTOR` | Open a consultation room |
| `PUT /api/consultations/appointment/{appointmentId}` | `DOCTOR` | Save or complete consultation using the body above |
| `GET /api/consultations/appointment/{appointmentId}` | `CUSTOMER`, `DOCTOR` | Read the consultation record |
| `GET /api/consultations/{consultationId}/messages` | `CUSTOMER`, `DOCTOR` | Read private chat messages |
| `POST /api/consultations/{consultationId}/messages` | `CUSTOMER`, `DOCTOR` | Body: `{"message":"Thank you, doctor."}` |

## Doctor workspace APIs

All endpoints in this section require `DOCTOR` and restrict data to the signed-
in doctor where applicable.

| Method and path | Example |
|---|---|
| `GET /api/doctor/overview?date=2026-12-15` | Doctor dashboard summary |
| `GET /api/doctor/sessions?date=2026-12-15` | Doctor's sessions |
| `GET /api/doctor/patients?search=Perera` | Assigned patients; search is optional |
| `PATCH /api/doctor/appointments/{id}/status` | Body: `{"appointmentStatus":"IN_PROGRESS"}` |
| `GET /api/doctor/appointments/{id}/consultation` | Read appointment consultation |
| `PUT /api/doctor/appointments/{id}/consultation` | Save consultation using the consultation body |
| `POST /api/doctor/appointments/{id}/consultation/open` | Open consultation for an appointment |
| `GET /api/doctor/consultations/{id}/messages` | Read consultation chat |
| `POST /api/doctor/consultations/{id}/messages` | Body: `{"message":"Please join the consultation."}` |

## Patient profile and feedback APIs

| Method and path | Permission | Example |
|---|---|---|
| `GET /api/patients/me` | `CUSTOMER` | Read the signed-in patient's profile |
| `PUT /api/patients/me` | `CUSTOMER` | Body: `{"phone":"0712345678","address":"Colombo","gender":"OTHER","timeZone":"Asia/Colombo"}` |
| `GET /api/feedback/mine` | `CUSTOMER` | List own feedback |
| `POST /api/feedback/appointments/{appointmentId}` | `CUSTOMER` | Body: `{"rating":5,"comment":"Excellent service"}` |

## Notification and public notice APIs

| Method and path | Permission | Example |
|---|---|---|
| `GET /api/notices` | `PUBLIC` | List active, published, non-expired notices |
| `GET /api/notifications/mine` | Authenticated | List notifications owned by the signed-in user |
| `PATCH /api/notifications/{id}/read` | Authenticated | Mark an owned notification as read |

## Manager APIs

All endpoints in this section require `MANAGER`. Payment and appointment
services still apply their own business rules.

| Method and path | Example |
|---|---|
| `GET /api/manager/overview` | Manager dashboard summary |
| `GET /api/manager/payments` | List payments |
| `GET /api/manager/payments/page?page=0&size=25` | Paginated payments; size is capped at 100 |
| `POST /api/manager/payments` | Body: `{"appointmentId":42,"amount":2500.00,"paymentMethod":"CASH","paymentStatus":"PAID"}` |
| `PUT /api/manager/payments/{id}` | Replace manager payment record |
| `GET /api/manager/notices` | List managed notices |
| `GET /api/manager/notices/page?page=0&size=25` | Paginated notices |
| `POST /api/manager/notices` | Body: `{"title":"Clinic holiday","content":"Closed on Monday","publishedDate":"2026-12-20","expiresDate":"2026-12-22","active":true}` |
| `PUT /api/manager/notices/{id}` | Update notice |
| `DELETE /api/manager/notices/{id}` | Deactivate notice |
| `GET /api/manager/feedback` | List feedback |
| `GET /api/manager/feedback/page?page=0&size=25` | Paginated feedback |
| `PATCH /api/manager/feedback/{id}?approved=true&hidden=false` | Moderate feedback |
| `DELETE /api/manager/feedback/{id}` | Delete feedback |
| `GET /api/manager/patients` | Patient options for reception |
| `GET /api/manager/patients/page?page=0&size=25` | Paginated patient options |
| `GET /api/manager/appointments?date=2026-12-15` | Appointments for a date |
| `GET /api/manager/appointments/page?date=2026-12-15&page=0&size=25` | Paginated appointments for a date |
| `PATCH /api/manager/appointments/{id}/status` | Body: `{"appointmentStatus":"COMPLETED"}` |
| `GET /api/manager/reports?from=2026-12-01&to=2026-12-12&paymentStatus=PAID` | Filtered report; all filters are optional |

## Cashier APIs

All endpoints require `CASHIER`.

| Method and path | Example |
|---|---|
| `GET /api/cashier/payments` | List cashier payment records |
| `POST /api/cashier/payments` | Body: `{"appointmentId":42,"amount":2500.00,"paymentMethod":"CASH","paymentStatus":"PAID"}` |
| `PUT /api/cashier/payments/{id}` | Update a payment record |
| `GET /api/cashier/balance` | Read current cash balance |

## Pharmacy APIs

All endpoints require `PHARMACY`.

| Method and path | Example |
|---|---|
| `GET /api/pharmacy/prescriptions` | List pending and dispensed prescriptions |
| `PATCH /api/pharmacy/prescriptions/{id}/dispense` | Dispense prescription 15 |

## Administrator APIs

All endpoints require `ADMIN`.

| Method and path | Example |
|---|---|
| `POST /api/admin/users` | Body: `{"fullName":"New Doctor","email":"doctor@example.com","temporaryPassword":"Temp!2026","role":"DOCTOR"}` |
| `GET /api/admin/users?page=0&size=25&role=DOCTOR&active=true&search=doctor%40example.com` | Filtered staff list; all filters except page/size are optional |
| `PATCH /api/admin/users/{id}/active?value=false` | Activate/deactivate staff account |
| `POST /api/admin/users/{id}/reset-password` | Body: `{"temporaryPassword":"Reset!2026"}` |
| `GET /api/admin/audit-logs?page=0&size=50&search=LOGIN` | Search audit logs; size is capped at 100 |

Admin-created roles are `DOCTOR`, `MANAGER`, `CASHIER`, and `PHARMACY`.
Admin and customer accounts cannot be created through the staff endpoint.

## Local fixture APIs

These are development/test helpers, require `MANAGER`, and return `404` unless
`APP_LOCAL_FIXTURES_ENABLED=true`. They must remain disabled in production.

| Method and path | Example |
|---|---|
| `POST /api/local-fixtures/sessions` | Create a historical test session using `SessionRequest` |
| `POST /api/local-fixtures/appointments` | Create a historical test appointment using `AppointmentRequest` |

## HTTP status and error handling

| Status | Meaning |
|---|---|
| `200` | Successful read or update |
| `201` | Resource created |
| `204` | Successful operation with no response body |
| `400` | Invalid request, validation failure, or invalid enum/value |
| `401` | Missing, invalid, or expired authentication |
| `403` | Authenticated user lacks the required role or ownership |
| `404` | Resource or route not found |
| `409` | Conflict, duplicate, overlap, or business-rule conflict |
| `500` | Unexpected server error |

Typical errors are JSON objects with a `message` field. Validation errors may
also contain field-level details. The frontend converts these responses into
user-friendly messages in `frontend/src/lib/api.js`.

## WebSocket

The backend WebSocket endpoint is `/ws`. Production clients use:

```text
wss://sanjaya-dev-30f572bf1f33.herokuapp.com/ws
```

The frontend first calls `GET /api/auth/websocket-token`, then uses the returned
short-lived token when opening its STOMP connection. Queue updates and private
consultation chat must still be authorized by the backend.
