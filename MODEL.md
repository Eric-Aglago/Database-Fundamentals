# The Hub Coworking: Data Model

This file shows how The Hub's data is organised and why.
It has four parts:

1. **Conceptual ERD**: the main things the business deals with and how they connect.
2. **Logical ERD**: the same things with the details each one stores.
3. **Ambiguity log**: what the brief left unclear, what I decided, and why.
4. **Design rationale**: the key design decisions, and the one improvement.

---

## 1. Conceptual ERD

![Conceptual ERD](erd/conceptual-erd.png)

<details>
<summary>Same diagram as text (Mermaid)</summary>

```mermaid
erDiagram
    COMPANY    |o--o{ MEMBER       : "has"
    MEMBER     ||--o{ MEMBERSHIP   : "holds"
    PLAN       ||--o{ MEMBERSHIP   : "is used in"
    PLAN       ||--|{ PLAN_PRICE   : "has prices over time"
    PLAN       ||--o{ PLAN_SERVICE : "includes"
    MEMBER     ||--o{ BOOKING      : "makes"
    RESOURCE   ||--o{ BOOKING      : "is booked in"
    MEMBER     ||--o{ INVOICE      : "receives"
    PLAN_PRICE ||--o{ INVOICE      : "sets the amount of"
    MEMBER     ||--o{ MEMBER_NOTE  : "has"
    STAFF      ||--o{ AUDIT_LOG    : "makes changes recorded in"
```

</details>

**In plain words**

- A **member** is a person who uses The Hub. They may work for a company, or be freelance.
- A **plan** is what a member pays for each month (FLEX, RESIDENT, STUDIO, and soon VIRTUAL).
- A **membership** records which plan a member was on, and from when to when. When a member changes plan, a new membership is added and the old one is kept.
- A **plan price** records a plan's monthly fee, included room hours and extra-hour rate for a period, so old prices are not lost when prices change.
- A **plan service** lists what a plan gives the member: desk access, a business address, mail handling.
- A **resource** is something that can be booked: a meeting room or a desk.
- A **booking** is one member using one resource for one hour.
- An **invoice** is the monthly bill. It records which plan price it was charged at.
- A **member note** holds free-form notes about a member, such as "brings a dog on Fridays".
- **Staff** are the people who run The Hub. The audit log records every change to a booking, price, plan or invoice: who made it, when, and what it was before and after.

---

## 2. Logical ERD

`PK` = the unique identifier of a row. `FK` = a link to another table. `UK` = must be unique.

![Logical ERD](erd/logical-erd.png)

How to read the lines: `||` = exactly one, `|o` = zero or one, `o{` = zero or many, `|{` = one or many. Dashed lines link a change to the staff member who made it (empty for rows imported from the old files).

<details>
<summary>Same diagram as text (Mermaid)</summary>

```mermaid
erDiagram
    COMPANY {
        int  company_id PK
        text name UK
    }
    MEMBER {
        int       member_id PK
        text      full_name
        text      email UK "always lower case"
        int       company_id FK "empty for freelancers"
        timestamp created_at
    }
    PLAN {
        text plan_code PK "FLEX, RESIDENT, STUDIO, VIRTUAL"
        text name
        text plan_kind "PHYSICAL or VIRTUAL"
    }
    PLAN_PRICE {
        int     plan_price_id PK
        text    plan_code FK
        numeric monthly_fee_ghs
        int     included_room_hours
        numeric extra_room_hour_ghs
        date    valid_from
        date    valid_to "empty = current price"
    }
    PLAN_SERVICE {
        text plan_code PK, FK
        text service_code PK "DESK_ACCESS, BUSINESS_ADDRESS, MAIL_HANDLING"
    }
    MEMBERSHIP {
        int  membership_id PK
        int  member_id FK
        text plan_code FK
        date valid_from
        date valid_to "empty = current plan"
        int  changed_by FK
    }
    RESOURCE {
        int  resource_id PK
        text name UK "Room A, Desk 1"
        text resource_type "ROOM or DESK"
    }
    BOOKING {
        int       booking_id PK
        int       member_id FK
        int       resource_id FK
        timestamp hour_start "unique together with resource_id"
        timestamp created_at
        int       created_by FK
    }
    INVOICE {
        text      invoice_no PK
        int       member_id FK
        date      billing_month "one invoice per member per month"
        int       plan_price_id FK
        int       extra_room_hours
        numeric   amount_ghs
        text      status "ISSUED or PAID"
        timestamp issued_at
    }
    MEMBER_NOTE {
        int       note_id PK
        int       member_id FK
        text      body
        timestamp created_at
        int       created_by FK
    }
    STAFF {
        int  staff_id PK
        text name
        text role
    }
    AUDIT_LOG {
        bigint    audit_id PK
        text      table_name
        text      row_key
        text      action "INSERT, UPDATE or DELETE"
        jsonb     old_values
        jsonb     new_values
        int       changed_by FK
        timestamp changed_at
    }

    COMPANY    |o--o{ MEMBER       : "company_id"
    MEMBER     ||--o{ MEMBERSHIP   : "member_id"
    PLAN       ||--o{ MEMBERSHIP   : "plan_code"
    PLAN       ||--|{ PLAN_PRICE   : "plan_code"
    PLAN       ||--o{ PLAN_SERVICE : "plan_code"
    MEMBER     ||--o{ BOOKING      : "member_id"
    RESOURCE   ||--o{ BOOKING      : "resource_id"
    MEMBER     ||--o{ INVOICE      : "member_id"
    PLAN_PRICE ||--o{ INVOICE      : "plan_price_id"
    MEMBER     ||--o{ MEMBER_NOTE  : "member_id"
    STAFF      ||--o{ MEMBERSHIP   : "changed_by"
    STAFF      ||--o{ BOOKING      : "created_by"
    STAFF      ||--o{ MEMBER_NOTE  : "created_by"
    STAFF      ||--o{ AUDIT_LOG    : "changed_by"
```

</details>

**How the model meets the business's main needs**

- **No double booking.** A booking is one resource for one hour. The pair (resource, hour) must be unique, and every booking must start exactly on the hour. So the same room or desk can never be booked twice for the same hour.
- **Plan history.** Plans are kept in `MEMBERSHIP` with start and end dates and are never overwritten, so we can tell which plan a member was on, on any date.
- **Price history.** Prices are kept in `PLAN_PRICE` with start and end dates. A price change adds a new row and the old one stays.
- **Explaining an invoice.** Each invoice links to the exact plan price it was charged at, so any past invoice can be explained.
- **Who changed what.** `AUDIT_LOG` records every change to bookings, prices, plans and invoices, with who made it and when.
- **Virtual office.** The new membership is just a new plan with its own services. No table needs to change.

---

## 3. Ambiguity log

| # | What was unclear | My decision | Why |
|---|------------------|-------------|-----|
| 1 | How do we tell members apart? | By email, always stored in lower case. Each member also gets a number (`member_id`) as their ID. | Email appears in every file. The data has `LINDA@owusuco.com` and `linda@owusuco.com` for the same person, so lower case stops duplicates. A number as ID means an email change doesn't affect old bookings or invoices. |
| 2 | Is "Freelance" a company? | No. Freelancers have no company. | Kojo and Naa both say "Freelance", but they don't work together. Treating it as a company would wrongly link them. |
| 3 | Every booking row repeats the member's details, and one of Linda's rows has her company missing. | Member details are stored once, in `MEMBER`. | Stored once, they can't disagree. |
| 4 | Room A was booked twice for 20 Feb 2025 at 11:00 (bookings 44 and 45). Which one stays? | Booking 44 (Nii, entered first) stays. Booking 45 (Zainab) is not loaded and is reported to staff. | First come, first served is the fairest rule. Staff can settle it with the member. |
| 5 | Can a booking be for part of an hour? | No. Every booking starts exactly on the hour and lasts one hour. | The business books by the whole hour. Without this rule, an 11:30 booking would overlap 11:00 without being caught. |
| 6 | What happens to a cancelled booking? | It is deleted, and the audit log keeps a copy of it. | The slot becomes free again, and the history is still there if there is a dispute. |
| 7 | The bookings file only shows each member's current plan. When did their plans start? | Everyone's plan starts on 2025-01-01, unless the plan changes log shows a change. Then the old plan runs until the change date. | The earliest data is from January 2025. Nothing earlier is known. |
| 8 | How is a member billed if they change plan mid-month? | The plan they are on at the end of the month sets the fee for the whole month. No part-month charges. | Bright moved to STUDIO on 15 January and was charged the full STUDIO fee (2000) for January. |
| 9 | Why do Zainab's January (900) and February (300) invoices differ? | Each invoice stores the plan price it was charged at. | She moved from RESIDENT to FLEX on 1 February. Without this link, nobody could explain the difference. |
| 10 | Efua appears in invoices but has no bookings and no name. | She is a member on STUDIO since 2025-01-01, with her name left empty until staff provide it. | Her invoices are 2000, which is the STUDIO fee. Making up a name would be wrong. |
| 11 | Do desk bookings count towards a plan's "included room hours"? | No, only meeting room bookings count. Desk use is part of the membership. | The plan says "included **room** hours" and has an "extra **room** hour" rate. |
| 12 | Which hours count as "available" when measuring room use? | Weekdays, 09:00 to 17:00. | This is given in the business questions. It is used for reports only, not to block bookings, because The Hub might open later in future. |
| 13 | Who receives the invoice: the member or their company? | The member. | All invoices in the data are per member. Linda's "invoice to the company" is kept as a note for now. |
| 14 | The plan changes log says "changed by Manager". Who is that? | Changes are linked to a staff member in a `STAFF` table, not typed as a name. | A typed name can be misspelled. A link to a real staff record can't. |
| 15 | Prices may change. How do old invoices stay correct? | Prices are kept with start and end dates and are never edited, only replaced by a new row. | If a price were overwritten, every old invoice would seem to be wrong. |


---

## 4. Design rationale

### 4.1 Problems in the raw data

Each problem shaped part of the design.

- **Member details repeat on every booking** (Nii's appear 9 times). → Stored once, in `member`.
- **Same person, two emails** (`LINDA@` vs `linda@`), and one row has no company. → Emails are lower case and unique.
- **"Freelance" used as a company.** → Freelancers have no company.
- **Room A double-booked** (bookings 44 and 45). → Room + hour must be unique.
- **Only the current plan is shown**, so Zainab's January plan is lost. → Plan history in `membership`.
- **Invoices only have an amount** (900 vs 300, no reason). → Each invoice links to the price it was charged at.
- **Prices have no dates.** → Price history in `plan_price`.
- **"Changed by Manager" is typed text.** → Changes link to `staff`, and an audit log records them.
- **Notes repeat on every booking.** → Stored once, in `member_note`.

### 4.2 Why the tables are in 3NF

3NF means each fact is stored in one place, and every column describes only its own table's thing.

- Each table has one key, for example `member_id`, `booking_id` or `invoice_no`.
- Nothing is copied from another table. For example, `booking` has no member name and `invoice` has no plan code. These are looked up through links, so they can't disagree.
- `plan_service` is all key (plan + service), so nothing can depend on only part of it.
- **Deliberate choice:** `invoice.amount_ghs` is stored because it is what was actually billed. It must not change if prices or billing rules change later.

### 4.3 History and audit

- **Plans and prices** have start and end dates (`valid_from`, `valid_to`). A change adds a new row, and old rows are never overwritten.
- The database **refuses overlapping periods**, so a member is never on two plans on the same day.
- Each **invoice links to its price row**, so any old invoice can be explained.
- An **audit trigger** (it runs automatically) logs every change to bookings, prices, plans and invoices: before, after, who and when.
- **Cancelled bookings** are deleted, and the audit log keeps a copy.

### 4.4 Virtual office without a rebuild

- What a plan includes is a list of rows (`plan_service`), not fixed columns.
- The virtual office is just new rows: a `VIRTUAL` plan with `BUSINESS_ADDRESS` + `MAIL_HANDLING` and no `DESK_ACCESS`.
- Its price is added as a `plan_price` row once the fee is set.
- Memberships, invoices and reports work as they are. No table changes.

### 4.5 Where the notes belong

**Decision: keep the notes in PostgreSQL**, in `member_note`.

- They are few and short, and staff read them alongside the member.
- The database checks that every note belongs to a real member, and a member's notes are deleted with them.
- A separate document store (such as MongoDB) would be a second system to run and keep in sync, for no real gain.
- If notes ever need more structure, PostgreSQL's `jsonb` column can hold it.
- Linda's "invoice to the company" is really a billing rule. If The Hub starts billing companies, it should become a column.

### 4.6 One improvement: a monthly room-use report

**What:** a view called `room_utilisation` (`sql/05_improvement.sql`). For each meeting room and month it shows hours booked, hours open (weekdays 09:00 to 17:00) and the % used.

**Why it helps The Hub:**
- Rooms are their biggest fixed cost. Knowing how full each room is, every month, tells the manager whether to keep a room, change its price, promote it, or turn it into desks.
- Before, this answer (Q1) needed a 30-line query with February typed in by hand. Any other month meant editing four dates, and one typo gives a wrong number with no error.
- Now it is one line: `SELECT * FROM room_utilisation WHERE month = '2025-02-01';`. Staff, a report tool or the Java app can all use it.
- It also shows the **trend**, month by month, which the one-off query could not.

**How it works:**
- A view is a saved query with a name. It stores no data, so it is always up to date with the bookings.
- It finds the months by itself, and rooms with no bookings in a month still show 0%.
- The script shows the old query and the new one-liner giving the same February result (Room B 8.8%, Room A 3.8%), plus a check that returns 0 rows when they match.

**Why a view and not an index:** the view looks up bookings by room and hour. The "no double booking" rule, `UNIQUE (resource_id, hour_start)`, already created an index on exactly those columns, so another index would add nothing.
