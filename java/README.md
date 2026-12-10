# Java data-access layer

Plain Java (no frameworks) over JDBC for two entities, **Member** and **Booking**, with full
create, read, update and delete, and a runnable demo.

## Before you start

- JDK 17 or newer (`java -version` to check). Maven is not needed: `mvnw` downloads it.
- PostgreSQL with a `hub_lab` database.

## Run it

1. Load the database: run `sql/01_schema.sql` then `sql/02_seed.sql` on `hub_lab`.
2. Give the password, either way (the password is never committed):
   - copy `db.properties.example` to `db.properties` in this folder and fill in `db.password`, or
   - set an environment variable, e.g. PowerShell: `$env:HUB_DB_PASSWORD = "yourpassword"`
3. From this `java` folder:
   - Demo: `.\mvnw compile exec:java` (Windows) or `./mvnw compile exec:java` (Mac/Linux)
   - Tests: `.\mvnw test` (10 tests; the DAO tests need the same database and remove
     whatever they add)

Or open this `java` folder in VS Code (with the Extension Pack for Java) and click **Run**
above `main` in `src/main/java/com/thehub/demo/Demo.java`.

Settings: `HUB_DB_URL` (default `jdbc:postgresql://localhost:5432/hub_lab`), `HUB_DB_USER`
(default `postgres`), `HUB_DB_PASSWORD` (no default). Environment variables win over
`db.properties`.

## What the demo shows

1. Creates member **Aoife O'Brien**: the quote is stored as data and can't break the SQL.
2. Reads by id, by email (in capitals), lists all, and looks up `' OR '1'='1`, which finds nobody.
3. Updates the member's name.
4. Creates a booking for Room B, then 5. moves it an hour later.
6. Tries Room A on 2025-02-20 11:00, which Nii already holds: refused with `DoubleBookingException`.
7. Tries to delete the member while a booking exists: refused by the database (ON DELETE RESTRICT).
8. Deletes the booking, then 9. deletes the member. Everything the demo added is gone.

## The classes

| Class | What it does |
|---|---|
| `Database` | Reads the connection settings (env vars, then `db.properties`, then defaults) and opens connections. Only the DAOs can call it. |
| `Member`, `Booking` | One row each, as a Java record. They refuse bad input (blank name, email without `@`, a booking not on the hour). |
| `MemberDao`, `BookingDao` | Create, read, update and delete, one method each, all with `PreparedStatement`. |
| `DoubleBookingException` | Thrown when the database refuses a taken room or desk. |
| `DataAccessException` | Any other database failure, with the original error kept inside. |
| `demo.Demo` | The runnable walk-through. |

## Design choices

- **Only `PreparedStatement` with `?` placeholders.** Values go to the server separately from
  the SQL text, so input can never change the query.
- **Try-with-resources for every `Connection`, `PreparedStatement` and `ResultSet`.** They close
  on success and on every error path.
- **Callers never see a `Connection` or `ResultSet`.** `Database.getConnection()` is
  package-private, so only the DAOs can use it; they return records, `Optional` or `List`.
- **The database is the judge of double booking.** `UNIQUE (resource_id, hour_start)` refuses
  it, and `BookingDao` turns that error (code 23505) into `DoubleBookingException`. Checking in
  Java first would leave a gap between the check and the insert.
- **Audit with the acting staff member.** Before each booking change, `BookingDao` runs
  `set_config('hub.staff_id', ?, false)` so the audit trigger records who did it. `SET` can't
  take a placeholder; `set_config` can.
- **Ids are null until saved.** The database creates them, and `RETURNING` sends the saved row
  back in the same round trip.
- **A connection per operation, no pool.** Simple and enough here; a real app would add a pool.
