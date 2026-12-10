# The Hub Coworking: Database

The Hub Coworking rents meeting rooms and desks by the hour. Its bookings and invoices lived in a
calendar and a spreadsheet, which could not answer basic questions, allowed a room to be booked twice,
and lost a member's old plan when they changed plan.

This repository replaces them with a PostgreSQL database and a small Java data-access layer.

- **Rooms and desks can never be double-booked.** The database itself refuses it.
- **Nothing is lost.** Plans and prices keep their history, and every invoice links to the price it was charged at.
- **Every change is recorded.** An audit log keeps who changed a booking, price, plan or invoice, and when.

**Start with [MODEL.md](MODEL.md):** the ERDs, the ambiguity log, the design rationale and the improvement.

## What is where

| Path | What it holds |
|---|---|
| [MODEL.md](MODEL.md) | Conceptual and logical ERD, ambiguity log, design rationale, the improvement |
| [erd/](erd/) | The two ERDs as images |
| [BUSINESS_QUESTIONS.md](BUSINESS_QUESTIONS.md) | The rule to enforce and the five questions to answer (given) |
| [data/](data/) | The business's original CSV files, unchanged (given) |
| [sql/01_schema.sql](sql/01_schema.sql) | Creates the tables, keys, constraints and the audit trigger |
| [sql/02_seed.sql](sql/02_seed.sql) | Loads and cleans the CSV data |
| [sql/03_double_booking_test.sql](sql/03_double_booking_test.sql) | Proves the database refuses a double booking |
| [sql/04_queries.sql](sql/04_queries.sql) | Answers the five business questions |
| [sql/05_improvement.sql](sql/05_improvement.sql) | The improvement: a monthly room-use view |
| [java/](java/) | Java data-access layer (JDBC) for Member and Booking, with a demo and tests |

## Run the SQL (pgAdmin)

You need PostgreSQL 16 or newer.

1. Create an empty database called `hub_lab`.
2. Open the Query Tool on `hub_lab`. Open each file below, then run it all (F5), in this order:
   1. `sql/01_schema.sql`
   2. `sql/02_seed.sql` (the CSV data is inside the script, so no import is needed)
   3. `sql/03_double_booking_test.sql` (each test shows PASS in the Messages tab, and nothing is changed)
   4. `sql/04_queries.sql` (one result tab per question)
   5. `sql/05_improvement.sql`

The scripts are safe to run again: `01` rebuilds the tables and `02` reloads the data.

## Run the Java demo

You need JDK 17 or newer. Maven is not needed, because `mvnw` downloads it.

1. Run `sql/01_schema.sql` and `sql/02_seed.sql` first (above).
2. Give the database password, one of these two ways. It is never committed.
   - Copy `java/db.properties.example` to `java/db.properties` and fill in `db.password`, or
   - set an environment variable, e.g. PowerShell: `$env:HUB_DB_PASSWORD = "yourpassword"`
3. From the `java` folder:
   - Demo: `.\mvnw compile exec:java` (Windows) or `./mvnw compile exec:java` (Mac/Linux)
   - Tests: `.\mvnw test`

More detail, including what each step of the demo shows: [java/README.md](java/README.md).
