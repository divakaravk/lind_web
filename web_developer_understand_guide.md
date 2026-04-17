# Web Application – Supabase & API Guide for Developers

This document gives web developers everything needed to integrate with the **Lakshmi Indus** backend: Supabase credentials, table names, and how to call the Customer, Leave, Advance Payment, and Attendance APIs.

---

## 1. Supabase configuration

### URL and keys

Use these for the **web app** (browser). Prefer environment variables in production.

| Setting | Value | Notes |
|--------|--------|--------|
| **Supabase URL** | `https://vmaeopmdsgftaimiljqr.supabase.co` | Project URL |
| **Supabase Anon Key** | `eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InZtYWVvcG1kc2dmdGFpbWlsanFyIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NDc0OTI2MjgsImV4cCI6MjA2MzA2ODYyOH0.0Szm-AawRu_VYRt0BQSBxHIc8iafsEXRs2WQUTyURMM` | Public key for client apps |

**Important:**  
- Use the **anon key** in the browser. Never expose the **service role key** in frontend code.  
- For production, set these in env (e.g. `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY` for Vite) and keep the anon key in env only.

### Initialize Supabase in JavaScript/TypeScript

```javascript
import { createClient } from '@supabase/supabase-js'

const supabaseUrl = 'https://vmaeopmdsgftaimiljqr.supabase.co'
const supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...' // use env in production

const supabase = createClient(supabaseUrl, supabaseAnonKey)
```

All APIs below use this `supabase` client (Table and RPC calls). Row Level Security (RLS) applies; ensure your Supabase project has the right policies for the web app (e.g. authenticated users, or public read where intended).

---

## 2. Customer / user list API

**Table:** `user_profiles`

### List all users (customer data)

```javascript
// All users, ordered by name
const { data, error } = await supabase
  .from('user_profiles')
  .select('id, user_name, user_email, mob_number, user_active, user_role, created_at')
  .order('user_name')

// Only active users with role "user" (e.g. employees)
const { data, error } = await supabase
  .from('user_profiles')
  .select('id, user_name, user_email, mob_number')
  .eq('user_active', true)
  .eq('user_role', 'user')
  .order('user_name')
```

### Get a single user by ID

```javascript
const { data, error } = await supabase
  .from('user_profiles')
  .select('*')
  .eq('id', userId)
  .single()
```

### Typical columns (reference)

| Column         | Type   | Description                |
|----------------|--------|----------------------------|
| `id`           | UUID   | Primary key                |
| `user_name`    | string | Display name               |
| `user_email`   | string | Email                      |
| `mob_number`   | string | Mobile                     |
| `user_active`  | bool   | Active flag                |
| `user_role`    | string | e.g. `'user'`, `'admin'`   |
| `created_at`   | timestamp | Created at              |

---

## 3. Leave request API

**Table:** `leave`  
**RPC for creating leave:** `insert_leave_request`

### List leave requests (with filters)

```javascript
// All leave overlapping a date range (with user names)
const dateStr = '2025-03-06' // YYYY-MM-DD
const { data, error } = await supabase
  .from('leave')
  .select('*, user_profiles!inner(user_name, user_email, mob_number)')
  .lte('start_date', dateStr)
  .gte('end_date', dateStr)
  .order('created_at', { ascending: false })

// Leave for a specific user
const { data, error } = await supabase
  .from('leave')
  .select('*')
  .eq('user_id', userId)
  .order('created_at', { ascending: false })

// Only approved leave in a month (for reports)
const { data, error } = await supabase
  .from('leave')
  .select('*')
  .eq('user_id', userId)
  .eq('status', 'approved')
  .lte('start_date', monthEnd)
  .gte('end_date', monthStart)
```

### Create a leave request (recommended: RPC)

The app uses an RPC that handles `user_id` and inserts into `leave`. Use the same RPC from the web app:

```javascript
const { data, error } = await supabase.rpc('insert_leave_request', {
  p_user_id: userId,           // UUID string
  p_leave_type: 'Sick Leave',   // e.g. Sick Leave, Casual Leave, Emergency Leave, Medical Leave, Personal Leave, Family Emergency
  p_start_date: '2025-03-10',   // YYYY-MM-DD
  p_end_date: '2025-03-12',     // YYYY-MM-DD
  p_reason: 'Medical appointment',
  p_status: 'pending'
})
```

### Update leave status (approve/reject)

```javascript
await supabase
  .from('leave')
  .update({
    status: 'approved',  // or 'rejected'
    updated_at: new Date().toISOString()
  })
  .eq('id', leaveId)
```

### Leave table columns (reference)

| Column       | Type   | Description                          |
|--------------|--------|--------------------------------------|
| `id`         | UUID   | Primary key                          |
| `user_id`    | UUID   | References user_profiles.id          |
| `leave_type` | string | Type of leave                        |
| `start_date` | date   | YYYY-MM-DD                           |
| `end_date`   | date   | YYYY-MM-DD                           |
| `reason`     | string | Optional reason                      |
| `status`     | string | `pending`, `approved`, `rejected`    |
| `created_at` | timestamp | Created at                        |
| `updated_at` | timestamp | Updated at                        |

---

## 4. Advance payment API

**Table:** `salary_advances`

### List advance payments

```javascript
// All advances (optionally filter by date range)
let query = supabase
  .from('salary_advances')
  .select('*')
  .order('request_date', { ascending: false })

// Optional: filter by date range
query = query.gte('request_date', '2025-03-01').lte('request_date', '2025-03-31')
const { data, error } = await query

// Advances for one employee
const { data, error } = await supabase
  .from('salary_advances')
  .select('*')
  .eq('employee_id', employeeId)
  .eq('status', 'approved')
  .gte('request_date', monthStart)
  .lte('request_date', monthEnd)
  .order('request_date', { ascending: false })
```

### Create an advance (admin)

```javascript
await supabase.from('salary_advances').insert({
  employee_id: employeeId,   // UUID from user_profiles
  amount: 5000,
  request_date: '2025-03-06', // YYYY-MM-DD
  status: 'approved',
  approved_by: null,
  reason: 'Optional reason text'
})
```

### Advance table columns (reference)

| Column        | Type    | Description                |
|---------------|---------|----------------------------|
| `id`          | UUID    | Primary key                |
| `employee_id` | UUID    | References user_profiles.id |
| `amount`      | number  | Advance amount             |
| `request_date`| date    | YYYY-MM-DD                 |
| `status`      | string  | e.g. `approved`            |
| `approved_by` | UUID?   | Optional                   |
| `reason`      | string? | Optional                   |

---

## 5. Attendance by user API

**Table:** `attendance`

### Attendance for a specific date (all users)

Get all users, then match with attendance for one date to get “checked in” vs “not checked in”:

```javascript
const dateStr = '2025-03-06' // YYYY-MM-DD

// All active users
const { data: users } = await supabase
  .from('user_profiles')
  .select('id, user_name, user_email, mob_number')
  .eq('user_active', true)

// Attendance for that date
const { data: attendanceRecords } = await supabase
  .from('attendance')
  .select('user_id, check_in_time, check_out_time, check_in_time_local, check_out_time_local, working_hours, status, check_in_location')
  .eq('date', dateStr)
```

Merge in code: map each user to the record in `attendanceRecords` where `record.user_id === user.id`.

### Attendance for a single user (e.g. for reports)

```javascript
const { data, error } = await supabase
  .from('attendance')
  .select('*')
  .eq('user_id', userId)
  .gte('date', monthStart)   // e.g. '2025-03-01'
  .lte('date', monthEnd)     // e.g. '2025-03-31'
  .order('date')
```

### Attendance table columns (reference)

| Column                | Type      | Description              |
|-----------------------|-----------|--------------------------|
| `id`                  | UUID      | Primary key              |
| `user_id`             | UUID      | References user_profiles |
| `date`                | date      | YYYY-MM-DD               |
| `check_in_time`       | timestamp | UTC                     |
| `check_out_time`      | timestamp | UTC (null if not out)    |
| `check_in_time_local` | string    | Local time display       |
| `check_out_time_local`| string    | Local time display       |
| `working_hours`       | number    | Hours worked             |
| `status`              | string    | e.g. `present`           |
| `check_in_location`   | string?   | Optional                 |

---

## 6. Quick reference – tables and RPC

| Purpose            | Table / RPC           | Main operations                          |
|--------------------|------------------------|------------------------------------------|
| Customer/user list | `user_profiles`       | `select` (list, get by id)               |
| Leave requests     | `leave`               | `select`, `update` (status)              |
| Create leave       | RPC `insert_leave_request` | `supabase.rpc('insert_leave_request', {...})` |
| Advance payment    | `salary_advances`     | `select`, `insert`                       |
| Attendance by user | `attendance`          | `select` by `user_id` and/or `date`      |

---

## 7. Authentication (optional for web app)

If the web app uses Supabase Auth (e.g. login with email/password):

```javascript
// Sign in
const { data, error } = await supabase.auth.signInWithPassword({ email, password })

// Current user
const { data: { user } } = await supabase.auth.getUser()
```

RLS policies on `user_profiles`, `leave`, `salary_advances`, and `attendance` may depend on `auth.uid()`. Ensure the web app uses the same Supabase project and anon key so that authenticated users get the correct access.

---

## 8. CORS and security

- Supabase project URL is public; the anon key is designed for client use but must be protected with RLS.
- In production, use environment variables for URL and anon key.
- Do not use the service role key in the browser.

Use this guide with the Supabase URL and anon key above to implement the customer list, leave request, advance payment, and attendance-by-user APIs in your web application.
