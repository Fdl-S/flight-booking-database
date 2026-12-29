-- Flight Booking Management System | Quick demonstration tests
-- Run after the simplified main SQL on a fresh project database.
-- PASS / FAIL appears in Messages. SELECT results also appear in Results.
-- All DML tests roll back; IDENTITY counters may still advance.
-- Detailed 96-test suite: testing.sql.
USE FlightBookingDB;
GO
IF @@TRANCOUNT <> 0
    THROW 51002, 'Open a new query with no active transaction before testing.', 1;
SET NOCOUNT ON;
SET XACT_ABORT OFF;
SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;

-- Sample identifiers: never assume the generated IDs.
DECLARE @P1 INT = (SELECT Passenger_ID FROM dbo.Passenger WHERE Passport_Number = 'DEMO-P001' AND Passport_Issuing_Country = N'Jordan');
DECLARE @P28 INT = (SELECT Passenger_ID FROM dbo.Passenger WHERE Passport_Number = 'DEMO-P028' AND Passport_Issuing_Country = N'UAE');
DECLARE @Full INT = (SELECT Flight_ID FROM dbo.Flight WHERE Flight_Number = 'RJ900' AND CAST(Departure_Time AS DATE) = '2027-01-22');
DECLARE @Empty INT = (SELECT Flight_ID FROM dbo.Flight WHERE Flight_Number = 'SV101');
DECLARE @EK924 INT = (SELECT Flight_ID FROM dbo.Flight WHERE Flight_Number = 'EK924' AND CAST(Departure_Time AS DATE) = '2027-01-10');
DECLARE @MS915 INT = (SELECT Flight_ID FROM dbo.Flight WHERE Flight_Number = 'MS915' AND CAST(Departure_Time AS DATE) = '2027-01-12');
DECLARE @Paid INT = (SELECT MIN(Booking_ID) FROM dbo.Payment);
DECLARE @Unpaid INT = (SELECT MIN(b.Booking_ID) FROM dbo.Booking b LEFT JOIN dbo.Payment p ON p.Booking_ID = b.Booking_ID WHERE p.Payment_ID IS NULL);
DECLARE @AMM INT = (SELECT Airport_ID FROM dbo.Airport WHERE Airport_Code = 'AMM');
DECLARE @CAI INT = (SELECT Airport_ID FROM dbo.Airport WHERE Airport_Code = 'CAI');
DECLARE @JED INT = (SELECT Airport_ID FROM dbo.Airport WHERE Airport_Code = 'JED');
DECLARE @DXB INT = (SELECT Airport_ID FROM dbo.Airport WHERE Airport_Code = 'DXB');
DECLARE @Large INT = (SELECT Aircraft_ID FROM dbo.Aircraft WHERE Registration_Number = 'A6-EBA');
DECLARE @Small INT = (SELECT Aircraft_ID FROM dbo.Aircraft WHERE Registration_Number = 'JY-EMB');
DECLARE @DemoDate DATETIME2(0) = '2026-12-19T09:00:00';
DECLARE @NewBooking INT;
DECLARE @Pass INT = 0, @Fail INT = 0;
IF @P1 IS NULL OR @P28 IS NULL OR @Full IS NULL OR @Empty IS NULL OR @EK924 IS NULL
   OR @MS915 IS NULL OR @Paid IS NULL OR @Unpaid IS NULL OR @AMM IS NULL OR @CAI IS NULL
   OR @JED IS NULL OR @DXB IS NULL OR @Large IS NULL OR @Small IS NULL
    THROW 51000, 'Load the original 190 sample records before running the quick tests.', 1;

-- 1. Sample counts and integrity constraints
-- Q01. Seven project tables and 190 sample records
IF (SELECT COUNT(*) FROM dbo.Passenger) = 30 AND (SELECT COUNT(*) FROM dbo.Airline) = 6
   AND (SELECT COUNT(*) FROM dbo.Airport) = 8 AND (SELECT COUNT(*) FROM dbo.Aircraft) = 10
   AND (SELECT COUNT(*) FROM dbo.Flight) = 22 AND (SELECT COUNT(*) FROM dbo.Booking) = 60
   AND (SELECT COUNT(*) FROM dbo.Payment) = 54
BEGIN SET @Pass += 1; PRINT 'PASS Q01: Seven tables and 190 sample records'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q01: Seven tables and 190 sample records'; END
-- Q02. Seven foreign keys and seven primary keys
IF (SELECT COUNT(*) FROM sys.foreign_keys WHERE parent_object_id IN
        (OBJECT_ID('dbo.Aircraft'), OBJECT_ID('dbo.Flight'), OBJECT_ID('dbo.Booking'), OBJECT_ID('dbo.Payment'))) = 7
   AND (SELECT COUNT(*) FROM sys.key_constraints WHERE type = 'PK' AND parent_object_id IN
        (OBJECT_ID('dbo.Passenger'), OBJECT_ID('dbo.Airline'), OBJECT_ID('dbo.Airport'),
         OBJECT_ID('dbo.Aircraft'), OBJECT_ID('dbo.Flight'), OBJECT_ID('dbo.Booking'), OBJECT_ID('dbo.Payment'))) = 7
BEGIN SET @Pass += 1; PRINT 'PASS Q02: Seven foreign keys and seven primary keys'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q02: Seven foreign keys and seven primary keys'; END
-- Q03. Duplicate passport in the same country
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Passenger (First_Name, Last_Name, Date_of_Birth, Nationality, Email,
        Passport_Number, Passport_Issuing_Country, Passport_Expiry_Date)
    VALUES (N'Test', N'Dup', '1990-01-01', N'Jordanian', 'dup@example.com', 'DEMO-P001', N'Jordan', '2032-01-01');
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q03: expected error 2627';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 2627 BEGIN SET @Pass += 1; PRINT 'PASS Q03: Duplicate passport in the same country'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q03: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q04. Missing required passenger email
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Passenger (First_Name, Last_Name, Date_of_Birth, Nationality,
        Passport_Number, Passport_Issuing_Country, Passport_Expiry_Date)
    VALUES (N'Test', N'NoEmail', '1990-01-01', N'Jordanian', 'TEST-0002', N'Jordan', '2032-01-01');
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q04: expected error 515';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 515 BEGIN SET @Pass += 1; PRINT 'PASS Q04: Missing required passenger email'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q04: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q05. Duplicate airline code
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Airline (Airline_Name, IATA_Code, Country, Contact_Number)
    VALUES (N'Test Air', 'EK', N'UAE', '000');
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q05: expected error 2627';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 2627 BEGIN SET @Pass += 1; PRINT 'PASS Q05: Duplicate airline code'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q05: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q06. Duplicate airport code
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Airport (Airport_Name, City, Country, Airport_Code)
    VALUES (N'Test Airport', N'Dubai', N'UAE', 'DXB');
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q06: expected error 2627';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 2627 BEGIN SET @Pass += 1; PRINT 'PASS Q06: Duplicate airport code'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q06: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q07. Invalid aircraft capacity
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.Aircraft SET Capacity = 0 WHERE Aircraft_ID = @Large;
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q07: expected error 547';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 547 BEGIN SET @Pass += 1; PRINT 'PASS Q07: Invalid aircraft capacity'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q07: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q08. Invalid airline foreign key
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Aircraft (Registration_Number, Manufacturer, Model, Capacity, Airline_ID)
    VALUES ('TEST-001', N'Test', N'Test', 100, -1);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q08: expected error 547';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 547 BEGIN SET @Pass += 1; PRINT 'PASS Q08: Invalid airline foreign key'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q08: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q09. Arrival cannot precede departure
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Flight (Flight_Number, Departure_Time, Arrival_Time, Aircraft_ID, Departure_Airport_ID, Arrival_Airport_ID)
    VALUES ('TEST1', '2027-03-01T10:00:00', '2027-03-01T09:00:00', @Large, @DXB, @CAI);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q09: expected error 547';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 547 BEGIN SET @Pass += 1; PRINT 'PASS Q09: Arrival cannot precede departure'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q09: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q10. Same passenger cannot book the same flight twice
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    VALUES (@DemoDate, '99Z', 'Confirmed', @P1, @EK924);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q10: expected error 2627';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 2627 BEGIN SET @Pass += 1; PRINT 'PASS Q10: Same passenger cannot book the same flight twice'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q10: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q11. Invalid passenger foreign key
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    VALUES (@DemoDate, '1A', 'Confirmed', -1, @Empty);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q11: expected error 547';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 547 BEGIN SET @Pass += 1; PRINT 'PASS Q11: Invalid passenger foreign key'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q11: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q12. Active seat cannot be booked twice
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    VALUES (@DemoDate, '7C', 'Confirmed', @P28, @MS915);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q12: expected error 2601';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 2601 BEGIN SET @Pass += 1; PRINT 'PASS Q12: Active seat cannot be booked twice'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q12: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q13. Cancelled booking can reuse an occupied seat
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    VALUES (@DemoDate, '7C', 'Cancelled', @P28, @MS915);
    IF NOT (EXISTS (SELECT 1 FROM dbo.Booking WHERE Passenger_ID = @P28 AND Flight_ID = @MS915 AND Booking_Status = 'Cancelled')) THROW 51001, 'Unexpected test result.', 1;
    ROLLBACK; SET @Pass += 1; PRINT 'PASS Q13: Cancelled booking can reuse an occupied seat';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    SET @Fail += 1; PRINT CONCAT('FAIL Q13: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE());
END CATCH;
-- Q14. Payment must have a positive amount
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Payment (Amount, Payment_Date, Payment_Method, Payment_Status, Booking_ID)
    VALUES (0, @DemoDate, 'Card', 'Completed', @Unpaid);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q14: expected error 547';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 547 BEGIN SET @Pass += 1; PRINT 'PASS Q14: Payment must have a positive amount'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q14: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q15. Only one payment per booking
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Payment (Amount, Payment_Date, Payment_Method, Payment_Status, Booking_ID)
    VALUES (100, @DemoDate, 'Card', 'Completed', @Paid);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q15: expected error 2627';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 2627 BEGIN SET @Pass += 1; PRINT 'PASS Q15: Only one payment per booking'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q15: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- 2. Triggers
-- Q16. Booking cannot be after departure
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    VALUES ('2027-02-01', '1A', 'Confirmed', @P28, @Empty);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q16: expected error 50001';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50001 BEGIN SET @Pass += 1; PRINT 'PASS Q16: Booking cannot be after departure'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q16: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q17. Aircraft cannot exceed its capacity
BEGIN TRY
    BEGIN TRAN;
    EXEC dbo.usp_InsertBooking '2A', @P28, @Full, 'Confirmed', @DemoDate;
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q17: expected error 50003';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50003 BEGIN SET @Pass += 1; PRINT 'PASS Q17: Aircraft cannot exceed its capacity'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q17: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q18. Payment cannot precede booking
BEGIN TRY
    BEGIN TRAN;
    INSERT INTO dbo.Payment (Amount, Payment_Date, Payment_Method, Payment_Status, Booking_ID)
    VALUES (100, '2020-01-01', 'Card', 'Completed', @Unpaid);
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q18: expected error 50002';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50002 BEGIN SET @Pass += 1; PRINT 'PASS Q18: Payment cannot precede booking'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q18: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q19. Changing a flight cannot invalidate booking dates
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.Flight SET Departure_Time = '2026-06-01T08:00:00', Arrival_Time = '2026-06-01T11:00:00'
    WHERE Flight_ID = @EK924;
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q19: expected error 50001';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50001 BEGIN SET @Pass += 1; PRINT 'PASS Q19: Changing a flight cannot invalidate booking dates'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q19: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q20. Aircraft capacity cannot fall below bookings
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.Aircraft SET Capacity = 2 WHERE Aircraft_ID = @Large;
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q20: expected error 50003';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50003 BEGIN SET @Pass += 1; PRINT 'PASS Q20: Aircraft capacity cannot fall below bookings'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q20: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q21. A smaller aircraft cannot replace a busy aircraft
BEGIN TRY
    BEGIN TRAN;
    UPDATE dbo.Flight SET Aircraft_ID = @Small WHERE Flight_ID = @EK924;
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q21: expected error 50003';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50003 BEGIN SET @Pass += 1; PRINT 'PASS Q21: A smaller aircraft cannot replace a busy aircraft'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q21: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- 3. Insert, update and delete procedures
-- Q22. Insert update and delete a temporary booking
BEGIN TRY
    BEGIN TRAN;
    EXEC dbo.usp_InsertBooking @Seat_Number = '1A', @Passenger_ID = @P28, @Flight_ID = @Empty, @Booking_Date = @DemoDate;
    SELECT @NewBooking = Booking_ID FROM dbo.Booking WHERE Passenger_ID = @P28 AND Flight_ID = @Empty;
    IF @NewBooking IS NULL OR NOT EXISTS (SELECT 1 FROM dbo.Booking WHERE Booking_ID = @NewBooking AND Booking_Status = 'Pending')
        THROW 51001, 'Insert did not create a pending booking.', 1;
    EXEC dbo.usp_UpdateBookingStatus @NewBooking, 'Confirmed';
    IF NOT EXISTS (SELECT 1 FROM dbo.Booking WHERE Booking_ID = @NewBooking AND Booking_Status = 'Confirmed')
        THROW 51001, 'Update did not confirm booking.', 1;
    EXEC dbo.usp_DeleteBooking @NewBooking;
    IF NOT (NOT EXISTS (SELECT 1 FROM dbo.Booking WHERE Booking_ID = @NewBooking)) THROW 51001, 'Unexpected test result.', 1;
    ROLLBACK; SET @Pass += 1; PRINT 'PASS Q22: Insert update and delete a temporary booking';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    SET @Fail += 1; PRINT CONCAT('FAIL Q22: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE());
END CATCH;
-- Q23. Deleting a booking with a payment is blocked
BEGIN TRY
    BEGIN TRAN;
    EXEC dbo.usp_DeleteBooking @Paid;
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q23: expected error 50005';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50005 BEGIN SET @Pass += 1; PRINT 'PASS Q23: Deleting a booking with a payment is blocked'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q23: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- Q24. Updating a missing booking returns an error
BEGIN TRY
    BEGIN TRAN;
    EXEC dbo.usp_UpdateBookingStatus -1, 'Confirmed';
    ROLLBACK; SET @Fail += 1; PRINT 'FAIL Q24: expected error 50004';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    IF ERROR_NUMBER() = 50004 BEGIN SET @Pass += 1; PRINT 'PASS Q24: Updating a missing booking returns an error'; END
    ELSE BEGIN SET @Fail += 1; PRINT CONCAT('FAIL Q24: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE()); END
END CATCH;
-- 4. Functions and views
-- Q25. Active bookings and total paid functions
IF dbo.fn_ActiveBookings(@Full) = 4 AND dbo.fn_ActiveBookings(@Empty) = 0
   AND dbo.fn_TotalPaid(@P1) = 810.00
BEGIN SET @Pass += 1; PRINT 'PASS Q25: Active bookings and total paid functions'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q25: Active bookings and total paid functions'; END
-- Q26. Booking details include six unpaid bookings
IF (SELECT COUNT(*) FROM dbo.vw_BookingDetails) = 60
   AND (SELECT COUNT(*) FROM dbo.vw_BookingDetails WHERE Payment_Status = 'Not Paid') = 6
BEGIN SET @Pass += 1; PRINT 'PASS Q26: Booking details include six unpaid bookings'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q26: Booking details include six unpaid bookings'; END
-- Q27. Full flight has zero free seats
IF EXISTS (SELECT 1 FROM dbo.vw_FlightAvailability WHERE Flight_ID = @Full AND Capacity = 4 AND Available_Seats = 0)
   AND (SELECT COUNT(*) FROM dbo.vw_FlightAvailability) = 22
BEGIN SET @Pass += 1; PRINT 'PASS Q27: Full flight has zero free seats'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q27: Full flight has zero free seats'; END
-- Q28. Availability changes when a booking is inserted
BEGIN TRY
    BEGIN TRAN;
    EXEC dbo.usp_InsertBooking '1A', @P28, @Empty, 'Confirmed', @DemoDate;
    IF NOT (EXISTS (SELECT 1 FROM dbo.vw_FlightAvailability WHERE Flight_ID = @Empty AND Active_Bookings = 1 AND Available_Seats = 297)) THROW 51001, 'Unexpected test result.', 1;
    ROLLBACK; SET @Pass += 1; PRINT 'PASS Q28: Availability changes when a booking is inserted';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK;
    SET @Fail += 1; PRINT CONCAT('FAIL Q28: ', ERROR_NUMBER(), ' ', ERROR_MESSAGE());
END CATCH;
-- 5. Retrieval procedures (read the result grids)
DROP TABLE IF EXISTS #PassengerResults;
SELECT TOP (0) CAST(Booking_ID AS INT) AS Booking_ID, Booking_Date, Passenger_Name,
       Flight_Number, Departure_Time, Arrival_Time, Departure_Airport, Arrival_Airport,
       Seat_Number, Booking_Status, Amount, Payment_Status
INTO #PassengerResults FROM dbo.vw_BookingDetails;
INSERT INTO #PassengerResults EXEC dbo.usp_GetPassengerBookings @Passenger_ID = @P1;
-- Q29. Passenger retrieval returns two bookings
IF (SELECT COUNT(*) FROM #PassengerResults) = 2
   AND EXISTS (SELECT 1 FROM #PassengerResults WHERE Flight_Number = 'EK924' AND Seat_Number = '14A')
BEGIN SET @Pass += 1; PRINT 'PASS Q29: Passenger retrieval returns two bookings'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q29: Passenger retrieval returns two bookings'; END
SELECT * FROM #PassengerResults ORDER BY Booking_Date;
DROP TABLE #PassengerResults;
DROP TABLE IF EXISTS #FlightResults;
SELECT TOP (0) CAST(Flight_ID AS INT) AS Flight_ID, Flight_Number, Airline_Name,
       Departure_Airport, Arrival_Airport, Departure_Time, Status, Capacity,
       Active_Bookings, Available_Seats
INTO #FlightResults FROM dbo.vw_FlightAvailability;
INSERT INTO #FlightResults EXEC dbo.usp_SearchFlights @AMM, @CAI;
-- Q30. Flight search excludes the full flight
IF (SELECT COUNT(*) FROM #FlightResults) = 1
   AND EXISTS (SELECT 1 FROM #FlightResults WHERE Flight_Number = 'MS916')
BEGIN SET @Pass += 1; PRINT 'PASS Q30: Flight search excludes the full flight'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q30: Flight search excludes the full flight'; END
SELECT * FROM #FlightResults ORDER BY Departure_Time;
TRUNCATE TABLE #FlightResults;
INSERT INTO #FlightResults EXEC dbo.usp_SearchFlights @CAI, @JED;
-- Q31. Flight search excludes cancelled flights
IF NOT EXISTS (SELECT 1 FROM #FlightResults)
BEGIN SET @Pass += 1; PRINT 'PASS Q31: Flight search excludes cancelled flights'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q31: Flight search excludes cancelled flights'; END
DROP TABLE #FlightResults;

-- 6. DQL and final data check
-- Q32. Total completed payments are 16170 USD
IF (SELECT SUM(Amount) FROM dbo.Payment WHERE Payment_Status = 'Completed') = 16170.00
BEGIN SET @Pass += 1; PRINT 'PASS Q32: Total completed payments are 16170 USD'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q32: Total completed payments are 16170 USD'; END
-- Q33. Nineteen flights have at least two active bookings
IF (SELECT COUNT(*) FROM (SELECT Flight_ID FROM dbo.Booking WHERE Booking_Status <> 'Cancelled'
     GROUP BY Flight_ID HAVING COUNT(*) >= 2) AS q) = 19
BEGIN SET @Pass += 1; PRINT 'PASS Q33: Nineteen flights have at least two active bookings'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q33: Nineteen flights have at least two active bookings'; END
-- Q34. All original sample row counts are unchanged
IF (SELECT COUNT(*) FROM dbo.Booking) = 60 AND (SELECT COUNT(*) FROM dbo.Payment) = 54
   AND (SELECT COUNT(*) FROM dbo.Passenger) = 30 AND (SELECT COUNT(*) FROM dbo.Airline) = 6
   AND (SELECT COUNT(*) FROM dbo.Airport) = 8 AND (SELECT COUNT(*) FROM dbo.Aircraft) = 10
   AND (SELECT COUNT(*) FROM dbo.Flight) = 22
BEGIN SET @Pass += 1; PRINT 'PASS Q34: All original sample row counts are unchanged'; END
ELSE
BEGIN SET @Fail += 1; PRINT 'FAIL Q34: All original sample row counts are unchanged'; END
-- Final summary
SELECT @Pass AS Passed, @Fail AS Failed, 34 AS Total_Tests;
GO
