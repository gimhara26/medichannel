# MediChannel frontend routes and permissions

The frontend is a Next.js App Router application. The role prefixes are
protected by `frontend/src/middleware.js`:

- `/admin/*` requires `ADMIN`.
- `/manager/*` requires `MANAGER`.
- `/doctor/*` requires `DOCTOR`.
- `/cashier/*` requires `CASHIER`.
- `/pharmacy/*` requires `PHARMACY`.
- `/patient/*` requires `CUSTOMER`.

An unauthenticated request is redirected to that role's login page. An
authenticated user with a different role is redirected to `/forbidden`.

## Public and shared pages

| Route | Permission | Behaviour |
|---|---|---|
| `/` | Public | Landing page |
| `/doctors` | Public | Public doctor search and session discovery |
| `/specialisations` | Public | Public specialisation list |
| `/notices` | Public | Published hospital notices |
| `/forbidden` | Public | Role mismatch page |
| `/portal` | Public redirect | Redirects to `/patient/dashboard` |
| `/book/[sessionId]` | Public shell; booking API requires `CUSTOMER` | Legacy booking entry point |
| `/consultation/[id]` | Public redirect | Redirects to `/patient/online_consult` |
| `/appointments` | Page shell is public; data requires `CUSTOMER` | Legacy patient appointments page |
| `/api/config` | Public | Runtime application and WebSocket configuration |

## Login and registration pages

| Route | Permission | Destination after success |
|---|---|---|
| `/admin/login` | Public | `/admin/dashboard` |
| `/manager/login` | Public | `/manager/dashboard` |
| `/doctor/login` | Public | `/doctor/dashboard` |
| `/cashier/login` | Public | `/cashier/dashboard` |
| `/pharmacy/login` | Public | `/pharmacy/dashboard` |
| `/patient/login` | Public | `/patient/dashboard` |
| `/patient/register` | Public | `/patient/dashboard` |

## Administrator routes

| Route | Permission | Purpose |
|---|---|---|
| `/admin/dashboard` | `ADMIN` | Administration overview |
| `/admin/users` | `ADMIN` | Create, activate/deactivate, and reset staff accounts |
| `/admin/audit-logs` | `ADMIN` | Search and review audit records |

## Manager routes

| Route | Permission | Purpose |
|---|---|---|
| `/manager/dashboard` | `MANAGER` | Manager overview |
| `/manager/doctors` | `MANAGER` | Doctor profiles and availability information |
| `/manager/specialisations` | `MANAGER` | Specialisation management |
| `/manager/rooms` | `MANAGER` | Consultation room management |
| `/manager/sessions` | `MANAGER` | Create, edit, open, delay, and cancel sessions |
| `/manager/reception` | `MANAGER` | Reception patients, appointments, and queue actions |
| `/manager/payments` | `MANAGER` | Payment records and status management |
| `/manager/notices` | `MANAGER` | Notices and feedback moderation |
| `/manager/reports` | `MANAGER` | Operational and financial reports |

## Doctor routes

| Route | Permission | Purpose |
|---|---|---|
| `/doctor/dashboard` | `DOCTOR` | Doctor overview |
| `/doctor/sessions` | `DOCTOR` | Today's sessions, queue, and appointment statuses |
| `/doctor/patients` | `DOCTOR` | Assigned patient list |
| `/doctor/consultations` | `DOCTOR` | Consultation notes and prescriptions |
| `/doctor/online-consultations` | `DOCTOR` | Online consultation room and private chat |

## Cashier routes

| Route | Permission | Purpose |
|---|---|---|
| `/cashier/dashboard` | `CASHIER` | Cashier overview and balance |
| `/cashier/record-payment` | `CASHIER` | Record a payment |
| `/cashier/payment-records` | `CASHIER` | View and update cashier payment records |

## Pharmacy routes

| Route | Permission | Purpose |
|---|---|---|
| `/pharmacy/dashboard` | `PHARMACY` | Pharmacy overview |
| `/pharmacy/pending-prescriptions` | `PHARMACY` | Pending prescriptions and dispense action |
| `/pharmacy/dispensed-prescriptions` | `PHARMACY` | Dispensed prescription history |

## Patient routes

| Route | Permission | Purpose |
|---|---|---|
| `/patient/dashboard` | `CUSTOMER` | Patient overview, appointments, and notifications |
| `/patient/overview` | `CUSTOMER` | Compatibility route; redirects to dashboard |
| `/patient/appointments/book_appointment` | `CUSTOMER` | Select a doctor/session and book |
| `/patient/appointments/session` | `CUSTOMER` | Compatibility redirect to booking |
| `/patient/appointments/session_mode` | `CUSTOMER` | Confirm reason and session mode |
| `/patient/appointments/review` | `CUSTOMER` | Review appointment details |
| `/patient/appointments/receipt` | `CUSTOMER` | Appointment receipt |
| `/patient/appointments/appointments_history` | `CUSTOMER` | Appointment history and cancellation |
| `/patient/queue` | `CUSTOMER` | Own live queue position |
| `/patient/online_consult` | `CUSTOMER` | Patient online consultation and chat |
| `/patient/feedback` | `CUSTOMER` | Submit and view feedback |
| `/patient/profile` | `CUSTOMER` | View and update own profile |

## Frontend API handlers

These are Next.js server routes, not direct Spring Boot endpoints:

| Route | Methods | Permission |
|---|---|---|
| `/api/auth/csrf` | `GET` | Public bootstrap route |
| `/api/auth/login` | `POST` | Public |
| `/api/auth/logout` | `POST` | Public/idempotent; clears the browser session |
| `/api/auth/me` | `GET` | Requires the browser session |
| `/api/auth/register` | `POST` | Public patient registration |
| `/api/backend/[...path]` | `GET`, `POST`, `PUT`, `PATCH`, `DELETE`, `HEAD` | Proxies to Spring Boot and forwards the session/CSRF cookies |

## Permission notes

Frontend route protection is a user experience and routing layer. The backend
also enforces role authorization with Spring Security and `@PreAuthorize`.
Never rely on hiding a link or page alone to protect data.
