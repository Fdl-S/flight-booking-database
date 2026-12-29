# Flight Booking Database

An educational database project that models a flight booking system, from a Chen ERD to a relational schema and SQL Server scripts. The model includes airlines, aircraft, airports, flights, passengers, bookings, and payments.

## Design

![Chen ERD](Flight_Booking_Chen_ERD.png)

[View the relational mapping](Flight_Booking_Relational_Mapping.png)

## Files

[Project report](Flight_Booking_Project_Report_public.pdf) — design and expected test results.

[Main SQL script](Flight_Booking_SQL_public.sql) — database schema and fictional sample records.

[Quick tests](Flight_Booking_Quick_Tests.sql) — demonstration tests to run after the main script.

## Running

Requires SQL Server 2016 SP1 or later and a client that understands GO, such as SQL Server Management Studio.

Review and run the main SQL script on a fresh, dedicated FlightBookingDB. The script creates the database if absent; do not run it over an old schema.

Then run the quick tests in a new query with no active transaction. PASS/FAIL appears in Messages and SELECT output in Results. DML tests roll back, but identity counters may still advance.

## Testing status

The report describes expected outcomes; execution on SQL Server has not been independently verified. The quick tests refer to a separate detailed testing.sql suite that is not included here.
