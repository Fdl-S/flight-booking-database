-- Flight Booking Management System | SQL Server 2016 SP1+
-- Fadel Suboh and Yazan Arfa.
-- Run on a fresh dedicated FlightBookingDB. Do not run over the old schema.
-- No tables are dropped; sample records are fictional. Defaults use server time.

-- 1. Create database and tables (DDL)
USE master;
GO
IF DB_ID(N'FlightBookingDB') IS NULL
    CREATE DATABASE FlightBookingDB;
GO
USE FlightBookingDB;
GO
SET ANSI_NULLS ON; SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON; SET ANSI_WARNINGS ON;
SET ARITHABORT ON; SET CONCAT_NULL_YIELDS_NULL ON;
SET NUMERIC_ROUNDABORT OFF;
GO

IF OBJECT_ID(N'dbo.Passenger', N'U') IS NULL
CREATE TABLE dbo.Passenger (
    Passenger_ID INT IDENTITY(1,1) NOT NULL,
    First_Name NVARCHAR(50) NOT NULL,
    Middle_Name NVARCHAR(50) NULL,
    Last_Name NVARCHAR(50) NOT NULL,
    Date_of_Birth DATE NOT NULL,
    Gender CHAR(1) NULL,
    Nationality NVARCHAR(50) NOT NULL,
    Email NVARCHAR(254) NOT NULL,
    Phone VARCHAR(25) NULL,
    Passport_Number VARCHAR(30) NOT NULL,
    Passport_Issuing_Country NVARCHAR(50) NOT NULL,
    Passport_Expiry_Date DATE NOT NULL,
    Created_At DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_Passenger PRIMARY KEY (Passenger_ID),
    CONSTRAINT UQ_Passenger_Passport UNIQUE (Passport_Number, Passport_Issuing_Country),
    CONSTRAINT CK_Passenger_Gender CHECK (Gender IN ('M','F','X'))
);
GO

IF OBJECT_ID(N'dbo.Airline', N'U') IS NULL
CREATE TABLE dbo.Airline (
    Airline_ID INT IDENTITY(1,1) NOT NULL,
    Airline_Name NVARCHAR(100) NOT NULL,
    IATA_Code CHAR(2) NOT NULL,
    Country NVARCHAR(80) NOT NULL,
    Contact_Number VARCHAR(25) NOT NULL,
    CONSTRAINT PK_Airline PRIMARY KEY (Airline_ID),
    CONSTRAINT UQ_Airline_Name UNIQUE (Airline_Name),
    CONSTRAINT UQ_Airline_IATA UNIQUE (IATA_Code)
);
GO

IF OBJECT_ID(N'dbo.Airport', N'U') IS NULL
CREATE TABLE dbo.Airport (
    Airport_ID INT IDENTITY(1,1) NOT NULL,
    Airport_Name NVARCHAR(100) NOT NULL,
    City NVARCHAR(80) NOT NULL,
    Country NVARCHAR(80) NOT NULL,
    Airport_Code CHAR(3) NOT NULL,
    CONSTRAINT PK_Airport PRIMARY KEY (Airport_ID),
    CONSTRAINT UQ_Airport_Code UNIQUE (Airport_Code)
);
GO

IF OBJECT_ID(N'dbo.Aircraft', N'U') IS NULL
CREATE TABLE dbo.Aircraft (
    Aircraft_ID INT IDENTITY(1,1) NOT NULL,
    Registration_Number VARCHAR(10) NOT NULL,
    Manufacturer NVARCHAR(50) NOT NULL,
    Model NVARCHAR(80) NOT NULL,
    Capacity INT NOT NULL,
    Airline_ID INT NOT NULL,
    CONSTRAINT PK_Aircraft PRIMARY KEY (Aircraft_ID),
    CONSTRAINT UQ_Aircraft_Registration UNIQUE (Registration_Number),
    CONSTRAINT FK_Aircraft_Airline FOREIGN KEY (Airline_ID) REFERENCES dbo.Airline (Airline_ID),
    CONSTRAINT CK_Aircraft_Capacity CHECK (Capacity > 0)
);
GO

IF OBJECT_ID(N'dbo.Flight', N'U') IS NULL
CREATE TABLE dbo.Flight (
    Flight_ID INT IDENTITY(1,1) NOT NULL,
    Flight_Number VARCHAR(20) NOT NULL,
    Departure_Time DATETIME2(0) NOT NULL,
    Arrival_Time DATETIME2(0) NOT NULL,
    Status VARCHAR(20) NOT NULL DEFAULT 'Scheduled',
    Aircraft_ID INT NOT NULL,
    Departure_Airport_ID INT NOT NULL,
    Arrival_Airport_ID INT NOT NULL,
    CONSTRAINT PK_Flight PRIMARY KEY (Flight_ID),
    CONSTRAINT UQ_Flight_Number_Departure UNIQUE (Flight_Number, Departure_Time),
    CONSTRAINT FK_Flight_Aircraft FOREIGN KEY (Aircraft_ID) REFERENCES dbo.Aircraft (Aircraft_ID),
    CONSTRAINT FK_Flight_Departure_Airport FOREIGN KEY (Departure_Airport_ID) REFERENCES dbo.Airport (Airport_ID),
    CONSTRAINT FK_Flight_Arrival_Airport FOREIGN KEY (Arrival_Airport_ID) REFERENCES dbo.Airport (Airport_ID),
    CONSTRAINT CK_Flight_Time CHECK (Arrival_Time > Departure_Time),
    CONSTRAINT CK_Flight_Airports CHECK (Departure_Airport_ID <> Arrival_Airport_ID),
    CONSTRAINT CK_Flight_Status CHECK (Status IN ('Scheduled', 'Delayed', 'Departed', 'Arrived', 'Cancelled'))
);
GO

IF OBJECT_ID(N'dbo.Booking', N'U') IS NULL
CREATE TABLE dbo.Booking (
    Booking_ID INT IDENTITY(1,1) NOT NULL,
    Booking_Date DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    Seat_Number VARCHAR(8) NOT NULL,
    Booking_Status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    Passenger_ID INT NOT NULL,
    Flight_ID INT NOT NULL,
    CONSTRAINT PK_Booking PRIMARY KEY (Booking_ID),
    CONSTRAINT UQ_Booking_Flight_Passenger UNIQUE (Flight_ID, Passenger_ID),
    CONSTRAINT FK_Booking_Passenger FOREIGN KEY (Passenger_ID) REFERENCES dbo.Passenger (Passenger_ID),
    CONSTRAINT FK_Booking_Flight FOREIGN KEY (Flight_ID) REFERENCES dbo.Flight (Flight_ID),
    CONSTRAINT CK_Booking_Status CHECK (Booking_Status IN ('Pending', 'Confirmed', 'Cancelled'))
);
GO
-- A cancelled booking does not reserve its seat.
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE object_id = OBJECT_ID(N'dbo.Booking')
               AND name = N'UX_Booking_Active_Seat')
CREATE UNIQUE INDEX UX_Booking_Active_Seat
    ON dbo.Booking (Flight_ID, Seat_Number)
    WHERE Booking_Status <> 'Cancelled';
GO

IF OBJECT_ID(N'dbo.Payment', N'U') IS NULL
CREATE TABLE dbo.Payment (
    Payment_ID INT IDENTITY(1,1) NOT NULL,
    Amount DECIMAL(12,2) NOT NULL,
    Payment_Date DATETIME2(0) NOT NULL DEFAULT SYSDATETIME(),
    Payment_Method VARCHAR(30) NOT NULL,
    Payment_Status VARCHAR(20) NOT NULL DEFAULT 'Pending',
    Booking_ID INT NOT NULL,
    CONSTRAINT PK_Payment PRIMARY KEY (Payment_ID),
    CONSTRAINT FK_Payment_Booking FOREIGN KEY (Booking_ID) REFERENCES dbo.Booking (Booking_ID),
    CONSTRAINT UQ_Payment_Booking UNIQUE (Booking_ID),
    CONSTRAINT CK_Payment_Amount CHECK (Amount > 0),
    CONSTRAINT CK_Payment_Method CHECK (Payment_Method IN ('Card', 'Cash', 'Bank Transfer', 'Online Wallet')),
    CONSTRAINT CK_Payment_Status CHECK (Payment_Status IN ('Pending', 'Completed', 'Failed', 'Refunded'))
);
GO

-- Capacity helper: used by triggers and the availability view.
CREATE OR ALTER FUNCTION dbo.fn_ActiveBookings (@Flight_ID INT)
RETURNS INT
AS BEGIN
    DECLARE @Total INT;
    SELECT @Total = COUNT(*) FROM dbo.Booking
    WHERE Flight_ID = @Flight_ID AND Booking_Status <> 'Cancelled';
    RETURN @Total;
END;
GO

-- 2. Triggers: validate booking dates, payment dates and capacity
CREATE OR ALTER TRIGGER dbo.trg_Booking_Validate
ON dbo.Booking AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.Flight f ON f.Flight_ID = i.Flight_ID
        WHERE i.Booking_Date > f.Departure_Time)
        THROW 50001, 'Booking date cannot be after flight departure.', 1;
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.Payment p ON p.Booking_ID = i.Booking_ID
        WHERE p.Payment_Date < i.Booking_Date)
        THROW 50002, 'Payment date cannot precede booking date.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Flight f
        JOIN dbo.Aircraft a ON a.Aircraft_ID = f.Aircraft_ID
        WHERE f.Flight_ID IN (SELECT Flight_ID FROM inserted)
          AND dbo.fn_ActiveBookings(f.Flight_ID) > a.Capacity)
        THROW 50003, 'Aircraft capacity has been exceeded.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_Payment_Validate
ON dbo.Payment AFTER INSERT, UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.Booking b ON b.Booking_ID = i.Booking_ID
        WHERE i.Payment_Date < b.Booking_Date)
        THROW 50002, 'Payment date cannot precede booking date.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_Flight_Validate
ON dbo.Flight AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.Booking b ON b.Flight_ID = i.Flight_ID
        WHERE b.Booking_Date > i.Departure_Time)
        THROW 50001, 'Departure cannot precede an existing booking.', 1;
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.Aircraft a ON a.Aircraft_ID = i.Aircraft_ID
        WHERE dbo.fn_ActiveBookings(i.Flight_ID) > a.Capacity)
        THROW 50003, 'Aircraft capacity has been exceeded.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_Aircraft_Validate
ON dbo.Aircraft AFTER UPDATE AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted i
        JOIN dbo.Flight f ON f.Aircraft_ID = i.Aircraft_ID
        WHERE dbo.fn_ActiveBookings(f.Flight_ID) > i.Capacity)
        THROW 50003, 'Capacity cannot be below active bookings.', 1;
END;
GO

-- 3. Insert sample data (DML): 190 records
BEGIN TRY
    BEGIN TRANSACTION;

    -- Airline
    INSERT INTO dbo.Airline (Airline_Name, IATA_Code, Country, Contact_Number)
    SELECT s.Airline_Name, s.IATA_Code, s.Country, s.Contact_Number
    FROM (VALUES
        (N'Emirates',          'EK', N'UAE',          '+971-4-000-0001'),
        (N'Qatar Airways',     'QR', N'Qatar',        '+974-4-000-0002'),
        (N'EgyptAir',          'MS', N'Egypt',        '+20-2-000-0003'),
        (N'Royal Jordanian',   'RJ', N'Jordan',       '+962-6-000-0004'),
        (N'Turkish Airlines',  'TK', N'Türkiye',      '+90-212-000-0005'),
        (N'Saudia',            'SV', N'Saudi Arabia', '+966-12-000-0006')
    ) AS s (Airline_Name, IATA_Code, Country, Contact_Number)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Airline a WHERE a.IATA_Code = s.IATA_Code);

    -- Airport
    INSERT INTO dbo.Airport (Airport_Name, City, Country, Airport_Code)
    SELECT s.Airport_Name, s.City, s.Country, s.Airport_Code
    FROM (VALUES
        (N'Dubai International Airport',         N'Dubai',    N'UAE',          'DXB'),
        (N'Cairo International Airport',         N'Cairo',    N'Egypt',        'CAI'),
        (N'Hamad International Airport',         N'Doha',     N'Qatar',        'DOH'),
        (N'Queen Alia International Airport',    N'Amman',    N'Jordan',       'AMM'),
        (N'Istanbul Airport',                    N'Istanbul', N'Türkiye',      'IST'),
        (N'King Khalid International Airport',   N'Riyadh',   N'Saudi Arabia', 'RUH'),
        (N'King Abdulaziz International Airport',N'Jeddah',   N'Saudi Arabia', 'JED'),
        (N'London Heathrow Airport',             N'London',   N'United Kingdom','LHR')
    ) AS s (Airport_Name, City, Country, Airport_Code)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Airport a WHERE a.Airport_Code = s.Airport_Code);

    -- Aircraft
    INSERT INTO dbo.Aircraft (Registration_Number, Manufacturer, Model, Capacity, Airline_ID)
    SELECT s.Registration_Number, s.Manufacturer, s.Model, s.Capacity, al.Airline_ID
    FROM (VALUES
        ('A6-EBA', N'Boeing', N'777-300ER',      354, 'EK'),
        ('A6-EEA', N'Airbus', N'A380-800',       489, 'EK'),
        ('A7-BAA', N'Airbus', N'A350-900',       283, 'QR'),
        ('SU-GEA', N'Boeing', N'737-800',        160, 'MS'),
        ('SU-GDA', N'Airbus', N'A320-200',       144, 'MS'),
        ('JY-AYA', N'Airbus', N'A320-200',       150, 'RJ'),
        ('JY-EMB', N'Embraer',N'E175 (demo)',      4, 'RJ'),
        ('TC-JJA', N'Boeing', N'737-800',        165, 'TK'),
        ('TC-LJA', N'Airbus', N'A321neo',        200, 'TK'),
        ('HZ-AKA', N'Boeing', N'787-9',          298, 'SV')
    ) AS s (Registration_Number, Manufacturer, Model, Capacity, IATA)
    JOIN dbo.Airline al ON al.IATA_Code = s.IATA
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Aircraft a WHERE a.Registration_Number = s.Registration_Number);

    -- Passenger
    INSERT INTO dbo.Passenger
        (First_Name, Middle_Name, Last_Name, Date_of_Birth, Gender, Nationality,
         Email, Phone, Passport_Number, Passport_Issuing_Country, Passport_Expiry_Date)
    SELECT s.First_Name, s.Middle_Name, s.Last_Name, s.Date_of_Birth, s.Gender, s.Nationality,
           s.Email, s.Phone, s.Passport_Number, s.Issuing_Country, s.Expiry
    FROM (VALUES
        (N'Omar',    NULL,      N'Saleh',     '1998-04-12', 'M', N'Jordanian',     'omar.saleh@example.com',     '+962-79-000-0001', 'DEMO-P001', N'Jordan',         '2031-05-01'),
        (N'Lina',    NULL,      N'Nasser',    '2000-09-03', 'F', N'Egyptian',      'lina.nasser@example.com',    '+20-10-000-0002',  'DEMO-P002', N'Egypt',          '2030-03-15'),
        (N'Ahmad',   N'Samir',  N'Khalil',    '1995-01-22', 'M', N'Jordanian',     'ahmad.khalil@example.com',   '+962-79-000-0003', 'DEMO-P003', N'Jordan',         '2032-08-20'),
        (N'Maya',    NULL,      N'Hassan',    '2002-06-15', 'F', N'Egyptian',      'maya.hassan@example.com',    '+20-10-000-0004',  'DEMO-P004', N'Egypt',          '2029-11-09'),
        (N'Yousef',  NULL,      N'Ali',       '1990-11-30', 'M', N'Emirati',       'yousef.ali@example.com',     '+971-50-000-0005', 'DEMO-P005', N'UAE',            '2033-02-14'),
        (N'Sara',    NULL,      N'Ibrahim',   '1999-02-08', 'F', N'Jordanian',     'sara.ibrahim@example.com',   '+962-79-000-0006', 'DEMO-P006', N'Jordan',         '2031-10-30'),
        (N'Khaled',  NULL,      N'Mansour',   '1985-07-19', 'M', N'Egyptian',      'khaled.mansour@example.com', '+20-11-000-0007',  'DEMO-P007', N'Egypt',          '2030-12-12'),
        (N'Noor',    N'Fahad',  N'Al-Thani',  '2001-03-27', 'F', N'Qatari',        'noor.althani@example.com',   '+974-55-000-0008', 'DEMO-P008', N'Qatar',          '2032-06-05'),
        (N'Hassan',  NULL,      N'Farouk',    '1978-12-05', 'M', N'Egyptian',      'hassan.farouk@example.com',  '+20-12-000-0009',  'DEMO-P009', N'Egypt',          '2029-09-18'),
        (N'Fatima',  NULL,      N'Zahrani',   '1993-08-14', 'F', N'Saudi',         'fatima.zahrani@example.com', '+966-50-000-0010', 'DEMO-P010', N'Saudi Arabia',   '2033-04-22'),
        (N'Mohammed',NULL,      N'Al-Rashid', '1988-05-09', 'M', N'Saudi',         'mohammed.rashid@example.com','+966-50-000-0011', 'DEMO-P011', N'Saudi Arabia',   '2031-01-27'),
        (N'Aisha',   NULL,      N'Karim',     '1996-10-21', 'F', N'Emirati',       'aisha.karim@example.com',    '+971-52-000-0012', 'DEMO-P012', N'UAE',            '2032-09-09'),
        (N'Mehmet',  NULL,      N'Yilmaz',    '1992-04-03', 'M', N'Turkish',       'mehmet.yilmaz@example.com',  '+90-532-000-0013', 'DEMO-P013', N'Türkiye',        '2030-07-07'),
        (N'Elif',    NULL,      N'Demir',     '1997-09-18', 'F', N'Turkish',       'elif.demir@example.com',     '+90-533-000-0014', 'DEMO-P014', N'Türkiye',        '2031-03-03'),
        (N'James',   N'Arthur', N'Carter',    '1984-02-11', 'M', N'British',       'james.carter@example.com',   '+44-7700-000015',  'DEMO-P015', N'United Kingdom', '2033-11-11'),
        (N'Emily',   NULL,      N'Clarke',    '1991-06-25', 'F', N'British',       'emily.clarke@example.com',   '+44-7700-000016',  'DEMO-P016', N'United Kingdom', '2032-05-25'),
        (N'Tariq',   NULL,      N'Aziz',      '1987-03-30', 'M', N'Jordanian',     'tariq.aziz@example.com',     '+962-79-000-0017', 'DEMO-P017', N'Jordan',         '2030-10-10'),
        (N'Rania',   NULL,      N'Haddad',    '1994-12-12', 'F', N'Jordanian',     'rania.haddad@example.com',   '+962-79-000-0018', 'DEMO-P018', N'Jordan',         '2031-12-01'),
        (N'Ibrahim', NULL,      N'Sami',      '2003-01-07', 'M', N'Egyptian',      'ibrahim.sami@example.com',   '+20-10-000-0019',  'DEMO-P019', N'Egypt',          '2029-08-08'),
        (N'Dina',    NULL,      N'Wael',      '1989-07-02', 'F', N'Egyptian',      'dina.wael@example.com',      '+20-11-000-0020',  'DEMO-P020', N'Egypt',          '2032-02-02'),
        (N'Zaid',    NULL,      N'Qasem',     '1997-05-16', 'M', N'Jordanian',     'zaid.qasem@example.com',     '+962-79-000-0021', 'DEMO-P021', N'Jordan',         '2033-06-16'),
        (N'Huda',    NULL,      N'Mahmoud',   '1982-10-28', 'F', N'Qatari',        'huda.mahmoud@example.com',   '+974-55-000-0022', 'DEMO-P022', N'Qatar',          '2030-04-04'),
        (N'Faisal',  NULL,      N'Otaibi',    '1990-08-23', 'M', N'Saudi',         'faisal.otaibi@example.com',  '+966-50-000-0023', 'DEMO-P023', N'Saudi Arabia',   '2031-07-23'),
        (N'Layla',   NULL,      N'Mostafa',   '2004-04-19', 'F', N'Egyptian',      'layla.mostafa@example.com',  '+20-12-000-0024',  'DEMO-P024', N'Egypt',          '2032-10-19'),
        (N'Can',     NULL,      N'Aksoy',     '1999-11-11', 'M', N'Turkish',       'can.aksoy@example.com',      '+90-535-000-0025', 'DEMO-P025', N'Türkiye',        '2030-11-11'),
        (N'Sophie',  NULL,      N'Turner',    '1986-09-09', 'F', N'British',       'sophie.turner@example.com',  '+44-7700-000026',  'DEMO-P026', N'United Kingdom', '2033-09-09'),
        (N'Nadia',   NULL,      N'Suleiman',  '1975-03-14', 'F', N'Jordanian',     'nadia.suleiman@example.com', '+962-79-000-0027', 'DEMO-P027', N'Jordan',         '2029-12-20'),
        (N'Adam',    NULL,      N'Hussein',   '2005-02-26', 'M', N'Emirati',       'adam.hussein@example.com',   '+971-55-000-0028', 'DEMO-P028', N'UAE',            '2032-03-26'),
        (N'Sam',     NULL,      N'Rivera',    '1993-07-07', 'X', N'British',       'sam.rivera@example.com',     '+44-7700-000029',  'DEMO-P029', N'United Kingdom', '2031-08-07'),
        (N'Salma',   NULL,      N'Gamal',     '2000-12-01', 'F', N'Egyptian',      'salma.gamal@example.com',    '+20-10-000-0030',  'DEMO-P030', N'Egypt',          '2030-09-01')
    ) AS s (First_Name, Middle_Name, Last_Name, Date_of_Birth, Gender, Nationality,
            Email, Phone, Passport_Number, Issuing_Country, Expiry)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Passenger p
                      WHERE p.Passport_Number = s.Passport_Number
                        AND p.Passport_Issuing_Country = s.Issuing_Country);

    -- Flight
    INSERT INTO dbo.Flight
        (Flight_Number, Departure_Time, Arrival_Time, Status,
         Aircraft_ID, Departure_Airport_ID, Arrival_Airport_ID)
    SELECT s.Flight_Number, s.Dep, s.Arr, s.Status, ac.Aircraft_ID, dp.Airport_ID, ar.Airport_ID
    FROM (VALUES
        ('EK924',  '2027-01-10T08:00:00', '2027-01-10T11:30:00', 'Scheduled', 'A6-EBA', 'DXB', 'CAI'),
        ('EK925',  '2027-01-10T14:00:00', '2027-01-10T18:30:00', 'Scheduled', 'A6-EBA', 'CAI', 'DXB'),
        ('EK924',  '2027-01-17T08:00:00', '2027-01-17T11:30:00', 'Scheduled', 'A6-EBA', 'DXB', 'CAI'),
        ('QR1301', '2027-01-11T06:30:00', '2027-01-11T09:15:00', 'Scheduled', 'A7-BAA', 'DOH', 'CAI'),
        ('QR1302', '2027-01-11T11:00:00', '2027-01-11T14:30:00', 'Scheduled', 'A7-BAA', 'CAI', 'DOH'),
        ('MS915',  '2027-01-12T09:00:00', '2027-01-12T11:00:00', 'Scheduled', 'SU-GDA', 'CAI', 'AMM'),
        ('MS916',  '2027-01-12T12:30:00', '2027-01-12T14:30:00', 'Delayed',   'SU-GDA', 'AMM', 'CAI'),
        ('RJ501',  '2027-01-13T10:00:00', '2027-01-13T14:15:00', 'Scheduled', 'JY-AYA', 'AMM', 'DXB'),
        ('RJ502',  '2027-01-13T16:00:00', '2027-01-13T19:15:00', 'Scheduled', 'JY-AYA', 'DXB', 'AMM'),
        ('TK693',  '2027-01-14T07:00:00', '2027-01-14T10:30:00', 'Scheduled', 'TC-JJA', 'IST', 'CAI'),
        ('TK694',  '2027-01-14T12:00:00', '2027-01-14T15:30:00', 'Scheduled', 'TC-JJA', 'CAI', 'IST'),
        ('SV301',  '2027-01-15T13:00:00', '2027-01-15T14:45:00', 'Scheduled', 'HZ-AKA', 'JED', 'RUH'),
        ('SV302',  '2027-01-15T17:00:00', '2027-01-15T18:45:00', 'Delayed',   'HZ-AKA', 'RUH', 'JED'),
        ('EK1',    '2027-01-16T02:30:00', '2027-01-16T07:00:00', 'Scheduled', 'A6-EEA', 'DXB', 'LHR'),
        ('EK2',    '2027-01-17T09:00:00', '2027-01-17T16:30:00', 'Scheduled', 'A6-EEA', 'LHR', 'DXB'),
        ('QR1',    '2027-01-18T08:00:00', '2027-01-18T13:00:00', 'Scheduled', 'A7-BAA', 'DOH', 'LHR'),
        ('TK1',    '2027-01-19T10:00:00', '2027-01-19T13:00:00', 'Scheduled', 'TC-LJA', 'IST', 'LHR'),
        ('RJ600',  '2027-01-20T06:00:00', '2027-01-20T08:30:00', 'Scheduled', 'JY-AYA', 'AMM', 'IST'),
        ('MS777',  '2027-01-21T15:00:00', '2027-01-21T17:30:00', 'Cancelled', 'SU-GEA', 'CAI', 'JED'),
        ('RJ900',  '2027-01-22T09:00:00', '2027-01-22T11:00:00', 'Scheduled', 'JY-EMB', 'AMM', 'CAI'),
        ('SV101',  '2027-01-23T11:00:00', '2027-01-23T13:00:00', 'Scheduled', 'HZ-AKA', 'RUH', 'DXB'),
        ('MS915',  '2026-12-05T09:00:00', '2026-12-05T11:00:00', 'Arrived',   'SU-GEA', 'CAI', 'AMM')
    ) AS s (Flight_Number, Dep, Arr, Status, Reg, DepCode, ArrCode)
    JOIN dbo.Aircraft ac ON ac.Registration_Number = s.Reg
    JOIN dbo.Airport  dp ON dp.Airport_Code = s.DepCode
    JOIN dbo.Airport  ar ON ar.Airport_Code = s.ArrCode
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Flight f
                      WHERE f.Flight_Number = s.Flight_Number
                        AND f.Departure_Time = CAST(s.Dep AS DATETIME2(0)));

    -- Booking
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    SELECT CAST(s.Booking_Date AS DATETIME2(0)), s.Seat, s.Status, p.Passenger_ID, f.Flight_ID
    FROM (VALUES
        ('DEMO-P002', 'MS915',  '2026-12-05', '3A',  'Confirmed', '2026-11-20T10:00:00'),
        ('DEMO-P007', 'MS915',  '2026-12-05', '3B',  'Confirmed', '2026-11-20T10:05:00'),
        ('DEMO-P009', 'MS915',  '2026-12-05', '12C', 'Confirmed', '2026-11-25T15:30:00'),
        ('DEMO-P020', 'MS915',  '2026-12-05', '12D', 'Confirmed', '2026-11-28T09:10:00'),
        ('DEMO-P001', 'EK924',  '2027-01-10', '14A', 'Confirmed', '2026-12-10T09:15:00'),
        ('DEMO-P005', 'EK924',  '2027-01-10', '14B', 'Confirmed', '2026-12-10T09:20:00'),
        ('DEMO-P012', 'EK924',  '2027-01-10', '22C', 'Confirmed', '2026-12-11T14:00:00'),
        ('DEMO-P015', 'EK924',  '2027-01-10', '30D', 'Pending',   '2026-12-15T16:45:00'),
        ('DEMO-P026', 'EK924',  '2027-01-10', '30E', 'Pending',   '2026-12-15T16:50:00'),
        ('DEMO-P001', 'EK925',  '2027-01-10', '15A', 'Confirmed', '2026-12-10T09:30:00'),
        ('DEMO-P005', 'EK925',  '2027-01-10', '15B', 'Confirmed', '2026-12-10T09:32:00'),
        ('DEMO-P028', 'EK925',  '2027-01-10', '40F', 'Cancelled', '2026-12-12T10:00:00'),
        ('DEMO-P007', 'EK924',  '2027-01-17', '8A',  'Confirmed', '2026-12-14T11:00:00'),
        ('DEMO-P009', 'EK924',  '2027-01-17', '8B',  'Confirmed', '2026-12-14T11:05:00'),
        ('DEMO-P008', 'QR1301', '2027-01-11', '5A',  'Confirmed', '2026-12-08T08:00:00'),
        ('DEMO-P022', 'QR1301', '2027-01-11', '5B',  'Confirmed', '2026-12-08T08:05:00'),
        ('DEMO-P010', 'QR1301', '2027-01-11', '18C', 'Pending',   '2026-12-16T19:30:00'),
        ('DEMO-P008', 'QR1302', '2027-01-11', '6A',  'Confirmed', '2026-12-08T08:10:00'),
        ('DEMO-P022', 'QR1302', '2027-01-11', '6B',  'Confirmed', '2026-12-08T08:12:00'),
        ('DEMO-P004', 'MS915',  '2027-01-12', '7C',  'Cancelled', '2026-12-02T10:00:00'),
        ('DEMO-P019', 'MS915',  '2027-01-12', '7C',  'Confirmed', '2026-12-03T12:30:00'),
        ('DEMO-P030', 'MS915',  '2027-01-12', '9A',  'Confirmed', '2026-12-05T17:00:00'),
        ('DEMO-P024', 'MS915',  '2027-01-12', '9B',  'Confirmed', '2026-12-05T17:05:00'),
        ('DEMO-P020', 'MS915',  '2027-01-12', '11D', 'Pending',   '2026-12-17T13:00:00'),
        ('DEMO-P019', 'MS916',  '2027-01-12', '4A',  'Confirmed', '2026-12-03T12:35:00'),
        ('DEMO-P030', 'MS916',  '2027-01-12', '4B',  'Confirmed', '2026-12-05T17:10:00'),
        ('DEMO-P003', 'RJ501',  '2027-01-13', '10A', 'Confirmed', '2026-12-09T10:00:00'),
        ('DEMO-P006', 'RJ501',  '2027-01-13', '10B', 'Confirmed', '2026-12-09T10:05:00'),
        ('DEMO-P017', 'RJ501',  '2027-01-13', '12C', 'Confirmed', '2026-12-09T10:10:00'),
        ('DEMO-P018', 'RJ501',  '2027-01-13', '12D', 'Pending',   '2026-12-18T20:00:00'),
        ('DEMO-P021', 'RJ501',  '2027-01-13', '14A', 'Confirmed', '2026-12-12T09:00:00'),
        ('DEMO-P003', 'RJ502',  '2027-01-13', '3A',  'Confirmed', '2026-12-09T10:15:00'),
        ('DEMO-P017', 'RJ502',  '2027-01-13', '3B',  'Confirmed', '2026-12-09T10:20:00'),
        ('DEMO-P027', 'RJ502',  '2027-01-13', '3C',  'Cancelled', '2026-12-13T18:00:00'),
        ('DEMO-P013', 'TK693',  '2027-01-14', '2A',  'Confirmed', '2026-12-06T07:45:00'),
        ('DEMO-P014', 'TK693',  '2027-01-14', '2B',  'Confirmed', '2026-12-06T07:50:00'),
        ('DEMO-P025', 'TK693',  '2027-01-14', '16F', 'Pending',   '2026-12-17T21:10:00'),
        ('DEMO-P013', 'TK694',  '2027-01-14', '2C',  'Confirmed', '2026-12-06T07:55:00'),
        ('DEMO-P014', 'TK694',  '2027-01-14', '2D',  'Confirmed', '2026-12-06T08:00:00'),
        ('DEMO-P010', 'SV301',  '2027-01-15', '6A',  'Confirmed', '2026-12-07T12:00:00'),
        ('DEMO-P011', 'SV301',  '2027-01-15', '6B',  'Confirmed', '2026-12-07T12:05:00'),
        ('DEMO-P023', 'SV301',  '2027-01-15', '20C', 'Confirmed', '2026-12-11T15:30:00'),
        ('DEMO-P010', 'SV302',  '2027-01-15', '7A',  'Confirmed', '2026-12-07T12:10:00'),
        ('DEMO-P011', 'SV302',  '2027-01-15', '7B',  'Confirmed', '2026-12-07T12:15:00'),
        ('DEMO-P026', 'EK1',    '2027-01-16', '1A',  'Confirmed', '2026-12-01T10:00:00'),
        ('DEMO-P016', 'EK1',    '2027-01-16', '1B',  'Confirmed', '2026-12-01T10:05:00'),
        ('DEMO-P029', 'EK1',    '2027-01-16', '25A', 'Pending',   '2026-12-18T09:00:00'),
        ('DEMO-P026', 'EK2',    '2027-01-17', '2A',  'Confirmed', '2026-12-01T10:10:00'),
        ('DEMO-P016', 'EK2',    '2027-01-17', '2B',  'Confirmed', '2026-12-01T10:12:00'),
        ('DEMO-P008', 'QR1',    '2027-01-18', '4A',  'Confirmed', '2026-12-12T10:00:00'),
        ('DEMO-P012', 'QR1',    '2027-01-18', '4B',  'Confirmed', '2026-12-12T10:05:00'),
        ('DEMO-P006', 'RJ600',  '2027-01-20', '9A',  'Confirmed', '2026-12-14T10:00:00'),
        ('DEMO-P021', 'RJ600',  '2027-01-20', '9B',  'Pending',   '2026-12-18T10:00:00'),
        ('DEMO-P002', 'MS777',  '2027-01-21', '5A',  'Cancelled', '2026-12-10T10:00:00'),
        ('DEMO-P007', 'MS777',  '2027-01-21', '5B',  'Cancelled', '2026-12-10T10:05:00'),
        ('DEMO-P003', 'RJ900',  '2027-01-22', '1A',  'Confirmed', '2026-12-14T08:00:00'),
        ('DEMO-P006', 'RJ900',  '2027-01-22', '1B',  'Confirmed', '2026-12-14T08:05:00'),
        ('DEMO-P017', 'RJ900',  '2027-01-22', '1C',  'Confirmed', '2026-12-14T08:10:00'),
        ('DEMO-P018', 'RJ900',  '2027-01-22', '1D',  'Cancelled', '2026-12-14T08:15:00'),
        ('DEMO-P021', 'RJ900',  '2027-01-22', '1D',  'Confirmed', '2026-12-15T08:20:00')
    ) AS s (Passport, Flight_Number, Flight_Date, Seat, Status, Booking_Date)
    JOIN dbo.Passenger p ON p.Passport_Number = s.Passport
    JOIN dbo.Flight    f ON f.Flight_Number = s.Flight_Number
                        AND CAST(f.Departure_Time AS DATE) = CAST(s.Flight_Date AS DATE)
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Booking b
                      WHERE b.Passenger_ID = p.Passenger_ID
                        AND b.Flight_ID = f.Flight_ID);

    -- Payment
    INSERT INTO dbo.Payment (Amount, Payment_Date, Payment_Method, Payment_Status, Booking_ID)
    SELECT s.Amount, DATEADD(MINUTE, s.Mins, b.Booking_Date), s.Method, s.Status, b.Booking_ID
    FROM (VALUES
        ('DEMO-P002', 'MS915',  '2026-12-05',  250.00, 'Card',          'Completed',  5),
        ('DEMO-P007', 'MS915',  '2026-12-05',  250.00, 'Card',          'Completed',  8),
        ('DEMO-P009', 'MS915',  '2026-12-05',  110.00, 'Cash',          'Completed', 12),
        ('DEMO-P020', 'MS915',  '2026-12-05',  110.00, 'Online Wallet', 'Completed',  6),
        ('DEMO-P001', 'EK924',  '2027-01-10',  420.00, 'Card',          'Completed',  5),
        ('DEMO-P005', 'EK924',  '2027-01-10',  420.00, 'Card',          'Completed',  7),
        ('DEMO-P012', 'EK924',  '2027-01-10',  380.00, 'Bank Transfer', 'Completed', 30),
        ('DEMO-P015', 'EK924',  '2027-01-10',  410.00, 'Card',          'Pending',    2),
        ('DEMO-P026', 'EK924',  '2027-01-10',  410.00, 'Online Wallet', 'Failed',     3),
        ('DEMO-P001', 'EK925',  '2027-01-10',  390.00, 'Card',          'Completed',  6),
        ('DEMO-P005', 'EK925',  '2027-01-10',  390.00, 'Card',          'Completed',  8),
        ('DEMO-P028', 'EK925',  '2027-01-10',  390.00, 'Card',          'Refunded',  20),
        ('DEMO-P007', 'EK924',  '2027-01-17',  400.00, 'Cash',          'Completed', 15),
        ('DEMO-P009', 'EK924',  '2027-01-17',  400.00, 'Cash',          'Completed', 20),
        ('DEMO-P008', 'QR1301', '2027-01-11',  300.00, 'Card',          'Completed',  5),
        ('DEMO-P022', 'QR1301', '2027-01-11',  300.00, 'Card',          'Completed',  6),
        ('DEMO-P010', 'QR1301', '2027-01-11',  280.00, 'Online Wallet', 'Pending',    4),
        ('DEMO-P008', 'QR1302', '2027-01-11',  310.00, 'Card',          'Completed',  8),
        ('DEMO-P022', 'QR1302', '2027-01-11',  310.00, 'Card',          'Completed',  9),
        ('DEMO-P008', 'QR1',    '2027-01-18',  520.00, 'Card',          'Completed', 10),
        ('DEMO-P012', 'QR1',    '2027-01-18',  520.00, 'Online Wallet', 'Completed', 11),
        ('DEMO-P004', 'MS915',  '2027-01-12',  180.00, 'Card',          'Refunded',  10),
        ('DEMO-P019', 'MS915',  '2027-01-12',  180.00, 'Online Wallet', 'Completed', 10),
        ('DEMO-P030', 'MS915',  '2027-01-12',  175.00, 'Card',          'Completed',  8),
        ('DEMO-P024', 'MS915',  '2027-01-12',  175.00, 'Cash',          'Completed', 25),
        ('DEMO-P019', 'MS916',  '2027-01-12',  150.00, 'Online Wallet', 'Completed', 12),
        ('DEMO-P030', 'MS916',  '2027-01-12',  150.00, 'Card',          'Completed',  9),
        ('DEMO-P002', 'MS777',  '2027-01-21',  230.00, 'Card',          'Refunded',  10),
        ('DEMO-P007', 'MS777',  '2027-01-21',  230.00, 'Card',          'Refunded',  11),
        ('DEMO-P003', 'RJ501',  '2027-01-13',  260.00, 'Card',          'Completed',  5),
        ('DEMO-P006', 'RJ501',  '2027-01-13',  260.00, 'Card',          'Completed',  6),
        ('DEMO-P017', 'RJ501',  '2027-01-13',  260.00, 'Bank Transfer', 'Completed', 40),
        ('DEMO-P021', 'RJ501',  '2027-01-13',  255.00, 'Card',          'Completed', 10),
        ('DEMO-P003', 'RJ502',  '2027-01-13',  240.00, 'Card',          'Completed',  7),
        ('DEMO-P017', 'RJ502',  '2027-01-13',  240.00, 'Bank Transfer', 'Completed', 41),
        ('DEMO-P027', 'RJ502',  '2027-01-13',  240.00, 'Card',          'Refunded',  15),
        ('DEMO-P006', 'RJ600',  '2027-01-20',  190.00, 'Card',          'Completed',  9),
        ('DEMO-P003', 'RJ900',  '2027-01-22',  120.00, 'Card',          'Completed',  5),
        ('DEMO-P006', 'RJ900',  '2027-01-22',  120.00, 'Card',          'Completed',  6),
        ('DEMO-P017', 'RJ900',  '2027-01-22',  120.00, 'Cash',          'Completed',  7),
        ('DEMO-P021', 'RJ900',  '2027-01-22',  120.00, 'Card',          'Completed',  8),
        ('DEMO-P013', 'TK693',  '2027-01-14',  210.00, 'Card',          'Completed',  4),
        ('DEMO-P014', 'TK693',  '2027-01-14',  210.00, 'Card',          'Completed',  5),
        ('DEMO-P013', 'TK694',  '2027-01-14',  205.00, 'Card',          'Completed',  6),
        ('DEMO-P014', 'TK694',  '2027-01-14',  205.00, 'Card',          'Completed',  7),
        ('DEMO-P010', 'SV301',  '2027-01-15',  150.00, 'Card',          'Completed',  5),
        ('DEMO-P011', 'SV301',  '2027-01-15',  150.00, 'Card',          'Completed',  6),
        ('DEMO-P023', 'SV301',  '2027-01-15',  145.00, 'Cash',          'Completed', 12),
        ('DEMO-P010', 'SV302',  '2027-01-15',  150.00, 'Card',          'Completed',  8),
        ('DEMO-P011', 'SV302',  '2027-01-15',  150.00, 'Card',          'Completed',  9),
        ('DEMO-P026', 'EK1',    '2027-01-16', 1500.00, 'Card',          'Completed',  5),
        ('DEMO-P016', 'EK1',    '2027-01-16', 1500.00, 'Card',          'Completed',  6),
        ('DEMO-P026', 'EK2',    '2027-01-17', 1400.00, 'Card',          'Completed',  7),
        ('DEMO-P016', 'EK2',    '2027-01-17', 1400.00, 'Card',          'Completed',  8)
    ) AS s (Passport, Flight_Number, Flight_Date, Amount, Method, Status, Mins)
    JOIN dbo.Passenger p ON p.Passport_Number = s.Passport
    JOIN dbo.Flight    f ON f.Flight_Number = s.Flight_Number
                        AND CAST(f.Departure_Time AS DATE) = CAST(s.Flight_Date AS DATE)
    JOIN dbo.Booking   b ON b.Passenger_ID = p.Passenger_ID AND b.Flight_ID = f.Flight_ID
    WHERE NOT EXISTS (SELECT 1 FROM dbo.Payment x WHERE x.Booking_ID = b.Booking_ID);
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- 4. Procedures: insert, update and delete bookings
-- Insert: date defaults to "now" and status defaults to Pending.
CREATE OR ALTER PROCEDURE dbo.usp_InsertBooking
    @Seat_Number VARCHAR(8), @Passenger_ID INT,
    @Flight_ID INT, @Booking_Status VARCHAR(20)  = 'Pending',
    @Booking_Date   DATETIME2(0) = NULL
AS BEGIN
    SET NOCOUNT ON;
    INSERT INTO dbo.Booking (Booking_Date, Seat_Number, Booking_Status, Passenger_ID, Flight_ID)
    VALUES (ISNULL(@Booking_Date, SYSDATETIME()), @Seat_Number, @Booking_Status,
            @Passenger_ID, @Flight_ID);
    SELECT SCOPE_IDENTITY() AS New_Booking_ID;
END;
GO
-- Update: change the status of one booking.
CREATE OR ALTER PROCEDURE dbo.usp_UpdateBookingStatus
    @Booking_ID     INT,
    @Booking_Status VARCHAR(20)
AS BEGIN
    SET NOCOUNT ON;
    UPDATE dbo.Booking SET Booking_Status = @Booking_Status
    WHERE Booking_ID = @Booking_ID;
    IF @@ROWCOUNT = 0
        THROW 50004, 'Booking not found.', 1;
END;
GO
-- Delete: a booking that has a payment is protected.
CREATE OR ALTER PROCEDURE dbo.usp_DeleteBooking
    @Booking_ID INT
AS BEGIN
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM dbo.Payment WHERE Booking_ID = @Booking_ID)
        THROW 50005, 'A booking with a payment cannot be deleted.', 1;
    DELETE FROM dbo.Booking WHERE Booking_ID = @Booking_ID;
    IF @@ROWCOUNT = 0
        THROW 50004, 'Booking not found.', 1;
END;
GO

-- 5. Functions: total completed payments (fn_ActiveBookings is defined before section 2)

CREATE OR ALTER FUNCTION dbo.fn_TotalPaid (@Passenger_ID INT)
RETURNS DECIMAL(18,2)
AS BEGIN
    DECLARE @Total DECIMAL(18,2);
    SELECT @Total = ISNULL(SUM(p.Amount), 0)
    FROM dbo.Payment p
    JOIN dbo.Booking b ON b.Booking_ID = p.Booking_ID
    WHERE b.Passenger_ID = @Passenger_ID
      AND p.Payment_Status = 'Completed';
    RETURN @Total;
END;
GO

-- 6. Views: booking details and flight availability
CREATE OR ALTER VIEW dbo.vw_BookingDetails AS
    SELECT b.Booking_ID, b.Booking_Date,
           pe.First_Name + N' ' + pe.Last_Name AS Passenger_Name,
           f.Flight_Number, f.Departure_Time, f.Arrival_Time,
           dep.Airport_Code AS Departure_Airport,
           arr.Airport_Code AS Arrival_Airport,
           b.Seat_Number, b.Booking_Status, p.Amount,
           ISNULL(p.Payment_Status, 'Not Paid') AS Payment_Status
    FROM dbo.Booking b
    JOIN dbo.Passenger pe ON pe.Passenger_ID = b.Passenger_ID
    JOIN dbo.Flight f ON f.Flight_ID = b.Flight_ID
    JOIN dbo.Airport dep ON dep.Airport_ID = f.Departure_Airport_ID
    JOIN dbo.Airport arr ON arr.Airport_ID = f.Arrival_Airport_ID
    LEFT JOIN dbo.Payment p ON p.Booking_ID = b.Booking_ID;
GO

CREATE OR ALTER VIEW dbo.vw_FlightAvailability AS
    SELECT f.Flight_ID, f.Flight_Number, al.Airline_Name,
           dep.Airport_Code AS Departure_Airport,
           arr.Airport_Code AS Arrival_Airport,
           f.Departure_Time, f.Status, a.Capacity,
           dbo.fn_ActiveBookings(f.Flight_ID) AS Active_Bookings,
           a.Capacity - dbo.fn_ActiveBookings(f.Flight_ID) AS Available_Seats
    FROM dbo.Flight f
    JOIN dbo.Aircraft a ON a.Aircraft_ID = f.Aircraft_ID
    JOIN dbo.Airline al ON al.Airline_ID = a.Airline_ID
    JOIN dbo.Airport dep ON dep.Airport_ID = f.Departure_Airport_ID
    JOIN dbo.Airport arr ON arr.Airport_ID = f.Arrival_Airport_ID;
GO

-- 7. Procedures: retrieve bookings and search flights
CREATE OR ALTER PROCEDURE dbo.usp_GetPassengerBookings
    @Passenger_ID INT
AS BEGIN
    SET NOCOUNT ON;
    SELECT d.*
    FROM dbo.vw_BookingDetails d
    JOIN dbo.Booking b ON b.Booking_ID = d.Booking_ID
    WHERE b.Passenger_ID = @Passenger_ID
    ORDER BY d.Booking_Date;
END;
GO

CREATE OR ALTER PROCEDURE dbo.usp_SearchFlights
    @Departure_Airport_ID INT,
    @Arrival_Airport_ID INT
AS BEGIN
    SET NOCOUNT ON;
    SELECT v.*
    FROM dbo.vw_FlightAvailability v
    JOIN dbo.Flight f ON f.Flight_ID = v.Flight_ID
    WHERE f.Departure_Airport_ID = @Departure_Airport_ID
      AND f.Arrival_Airport_ID = @Arrival_Airport_ID
      AND f.Status IN ('Scheduled', 'Delayed')
      AND v.Available_Seats > 0
    ORDER BY v.Departure_Time;
END;
GO

-- 8. Query examples (DQL)
-- Q1: all bookings, including bookings without payment.
SELECT * FROM dbo.vw_BookingDetails ORDER BY Booking_ID;
-- Q2: available seats per flight.
SELECT * FROM dbo.vw_FlightAvailability ORDER BY Flight_ID;
-- Q3: bookings with no payment record (LEFT JOIN).
SELECT b.Booking_ID, b.Passenger_ID, b.Flight_ID, b.Booking_Status
FROM dbo.Booking b
LEFT JOIN dbo.Payment p ON p.Booking_ID = b.Booking_ID
WHERE p.Payment_ID IS NULL
ORDER BY b.Booking_ID;
-- Q4: completed payments by airline; include airlines with no payments.
SELECT al.Airline_Name,
       ISNULL(SUM(p.Amount), 0) AS Total_Revenue_USD
FROM dbo.Airline al
LEFT JOIN dbo.Aircraft a ON a.Airline_ID = al.Airline_ID
LEFT JOIN dbo.Flight f ON f.Aircraft_ID = a.Aircraft_ID
LEFT JOIN dbo.Booking b ON b.Flight_ID = f.Flight_ID
LEFT JOIN dbo.Payment p ON p.Booking_ID = b.Booking_ID AND p.Payment_Status = 'Completed'
GROUP BY al.Airline_ID, al.Airline_Name
ORDER BY Total_Revenue_USD DESC;
-- Q5: flights with at least two active bookings.
SELECT f.Flight_Number, COUNT(*) AS Active_Bookings
FROM dbo.Flight f
JOIN dbo.Booking b ON b.Flight_ID = f.Flight_ID
WHERE b.Booking_Status <> 'Cancelled'
GROUP BY f.Flight_ID, f.Flight_Number
HAVING COUNT(*) >= 2
ORDER BY f.Flight_Number;
-- Q6: invoke the functions and retrieve data through procedures.
DECLARE @RJ900 INT = (SELECT Flight_ID FROM dbo.Flight WHERE Flight_Number = 'RJ900' AND CAST(Departure_Time AS DATE) = '2027-01-22');
DECLARE @Omar  INT = (SELECT Passenger_ID FROM dbo.Passenger WHERE Passport_Number = 'DEMO-P001' AND Passport_Issuing_Country = N'Jordan');
DECLARE @AMM   INT = (SELECT Airport_ID FROM dbo.Airport WHERE Airport_Code = 'AMM');
DECLARE @CAI   INT = (SELECT Airport_ID FROM dbo.Airport WHERE Airport_Code = 'CAI');
SELECT dbo.fn_ActiveBookings(@RJ900) AS RJ900_Active_Bookings,
       dbo.fn_TotalPaid(@Omar)       AS Omar_Total_Paid_USD;
EXEC dbo.usp_GetPassengerBookings @Passenger_ID = @Omar;
EXEC dbo.usp_SearchFlights @Departure_Airport_ID = @AMM, @Arrival_Airport_ID = @CAI;
GO

-- 9. Verify SQL objects and row counts
SELECT name, type_desc
FROM sys.objects
WHERE schema_id = SCHEMA_ID('dbo')
  AND type IN ('U','P','V','FN','TR')
ORDER BY type_desc, name;
SELECT 'Passenger' AS Table_Name, COUNT(*) AS Row_Count FROM dbo.Passenger
UNION ALL SELECT 'Airline', COUNT(*) FROM dbo.Airline
UNION ALL SELECT 'Airport', COUNT(*) FROM dbo.Airport
UNION ALL SELECT 'Aircraft', COUNT(*) FROM dbo.Aircraft
UNION ALL SELECT 'Flight', COUNT(*) FROM dbo.Flight
UNION ALL SELECT 'Booking', COUNT(*) FROM dbo.Booking
UNION ALL SELECT 'Payment', COUNT(*) FROM dbo.Payment;
GO
