# MediChannel – API Design Specification

> The maintained endpoint-by-endpoint reference is
> [api-reference.md](api-reference.md). This document remains the design
> overview; use the reference for current paths, roles, request examples, and
> deployment URLs.

## 1. Introduction
- Purpose of the API documentation
- API architecture
- Backend technology: Spring Boot
- Frontend technology: Next.js
- Database: PostgreSQL
- Communication: REST API and WebSocket

## 2. API General Information
- Base API URL
- API versioning
- Supported HTTP methods
- Request and response formats (JSON)
- Content-Type and Accept headers
- Authentication mechanism (JWT Bearer Token)

## 3. Authentication APIs
- User Registration
- User Login
- User Logout
- Token Validation
- Current User Information
- Password Management

## 4. Doctor APIs
- Get All Doctors
- Get Doctor by ID
- Create Doctor Profile
- Update Doctor Profile
- Delete Doctor Profile
- Search Doctors

## 5. Specialisation APIs
- Get All Specialisations
- Get Specialisation by ID
- Create Specialisation
- Update Specialisation
- Delete Specialisation

## 6. Session APIs
- Get Available Sessions
- Get Session by ID
- Create Session
- Update Session
- Cancel Session
- Manage Doctor Availability

## 7. Appointment APIs
- Book Appointment
- Get Patient Appointments
- Get Doctor Appointments
- Get Appointment by ID
- Cancel Appointment
- Update Appointment Status
- Manage Appointment Queue

## 8. Consultation APIs
- Start Consultation
- End Consultation
- Get Consultation Details
- Save Consultation Notes
- Update Consultation Records
- Manage Online Consultation Rooms

## 9. Notification APIs
- Get User Notifications
- Mark Notification as Read
- Mark All Notifications as Read
- Delete Notification
- Real-Time Notifications

## 10. Feedback APIs
- Submit Feedback
- Get Feedback
- Get Feedback by ID
- Update Feedback
- Delete Feedback

## 11. Notice APIs
- Get Published Notices
- Get Notice by ID
- Create Notice
- Update Notice
- Delete Notice

## 12. Manager APIs
- Manage Hospital Sessions
- Manage Doctors
- Manage Staff
- Manage Appointments
- Manage Payments
- View Management Dashboard

## 13. Administrator APIs
- Manage Users
- Manage User Roles
- Manage System Settings
- Manage Specialisations
- View Audit Logs
- System Administration

## 14. Reports APIs
- Appointment Reports
- Doctor Reports
- Patient Reports
- Payment Reports
- Revenue Reports
- Consultation Reports

## 15. Request and Response DTOs
Document:
- DTO names
- Request fields
- Response fields
- Data types
- Required and optional fields
- Validation constraints

## 16. Validation Rules
- Required field validation
- Email validation
- Password validation
- Date and time validation
- Numeric validation
- Business rule validation

## 17. Authentication and Authorization
- JWT authentication
- Role-Based Access Control (RBAC)
- Patient ownership verification
- Doctor permission verification
- Manager permissions
- Administrator permissions
- Public endpoint permissions

## 18. Pagination, Sorting and Filtering
- Page number
- Page size
- Sorting
- Search filters
- Response pagination metadata

## 19. HTTP Status Codes

| Status Code | Description |
|---|---|
| 200 | OK – Request successful |
| 201 | Created – Resource created |
| 204 | No Content – Successful request without response body |
| 400 | Bad Request – Invalid request |
| 401 | Unauthorized – Authentication required |
| 403 | Forbidden – Insufficient permissions |
| 404 | Not Found – Resource not found |
| 409 | Conflict – Resource conflict |
| 422 | Unprocessable Entity – Validation or business rule failure |
| 500 | Internal Server Error |

## 20. Error Response Format
Document standard API error responses and validation errors.

## 21. WebSocket API Documentation
- WebSocket connection
- STOMP configuration
- Private chat messaging
- Live notifications
- Queue updates

## 22. API Security Considerations
- JWT token protection
- HTTPS communication
- Input validation
- Authorization checks
- Sensitive data encryption
- Audit logging

## 23. API Testing
- Postman testing
- Authentication testing
- Authorization testing
- Validation testing
- Error handling testing
