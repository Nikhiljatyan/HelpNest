-- ============================================================================
-- PROJECT: HelpNest - Local On-Demand Home Service Management System
-- ENGINE : MySQL 8.0 (MySQL Workbench Ready)
-- SCOPE  : 11 BCNF Tables + 1 Audit Table + 2 Views + Sample Data
--          + 2 Cursors + 2 Stored Procedures + 2 Functions + 2 Triggers
-- ============================================================================

DROP DATABASE IF EXISTS helpnest_db;
CREATE DATABASE helpnest_db;
USE helpnest_db;

-- ============================================================================
-- SECTION 1: DDL - 11 NORMALIZED (BCNF) TABLES + 1 AUDIT TABLE
-- ============================================================================

-- 1. Customer
CREATE TABLE Customer (
    Customer_ID        INT AUTO_INCREMENT PRIMARY KEY,
    First_Name         VARCHAR(50)  NOT NULL,
    Last_Name          VARCHAR(50),
    Email              VARCHAR(100) UNIQUE,
    Phone              VARCHAR(15)  NOT NULL UNIQUE,
    Password           VARCHAR(255) NOT NULL,
    Registration_Date  DATE         NOT NULL DEFAULT (CURRENT_DATE),
    Account_Status     VARCHAR(10)  NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_customer_status
        CHECK (Account_Status IN ('Active','Inactive','Suspended'))
) ENGINE=InnoDB;

-- 2. Address (Composite Full_Address flattened into atomic columns - 1NF)
CREATE TABLE Address (
    Address_ID    INT AUTO_INCREMENT PRIMARY KEY,
    Customer_ID   INT          NOT NULL,
    Address_Type  VARCHAR(10)  NOT NULL DEFAULT 'Home',
    House_Number  VARCHAR(20),
    Street        VARCHAR(100),
    Area          VARCHAR(100) NOT NULL,
    City          VARCHAR(50)  NOT NULL,
    State         VARCHAR(50)  NOT NULL,
    Pincode       CHAR(6)      NOT NULL,
    CONSTRAINT chk_address_type CHECK (Address_Type IN ('Home','Work','Other')),
    CONSTRAINT chk_address_pin  CHECK (Pincode REGEXP '^[0-9]{6}$'),
    CONSTRAINT fk_address_customer FOREIGN KEY (Customer_ID)
        REFERENCES Customer (Customer_ID)
        ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

-- 3. Helper
CREATE TABLE Helper (
    Helper_ID            INT AUTO_INCREMENT PRIMARY KEY,
    First_Name           VARCHAR(50)  NOT NULL,
    Last_Name            VARCHAR(50),
    Phone                VARCHAR(15)  NOT NULL UNIQUE,
    Email                VARCHAR(100) UNIQUE,
    Date_of_Birth        DATE         NOT NULL,
    Profile_Description  VARCHAR(500),
    Experience_Years     TINYINT UNSIGNED NOT NULL DEFAULT 0,
    Verification_Status  VARCHAR(10)  NOT NULL DEFAULT 'Pending',
    Availability_Status  VARCHAR(12)  NOT NULL DEFAULT 'Available',
    Registration_Date    DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT chk_helper_exp   CHECK (Experience_Years <= 60),
    CONSTRAINT chk_helper_verif CHECK (Verification_Status IN ('Pending','Verified','Rejected','Suspended')),
    CONSTRAINT chk_helper_avail CHECK (Availability_Status IN ('Available','Unavailable'))
) ENGINE=InnoDB;

-- 4. Verification
CREATE TABLE Verification (
    Verification_ID     INT AUTO_INCREMENT PRIMARY KEY,
    Helper_ID           INT          NOT NULL,
    Verification_Type   VARCHAR(30)  NOT NULL,
    Document_Reference  VARCHAR(100),
    Verification_Date   DATE,
    Verification_Status VARCHAR(10)  NOT NULL DEFAULT 'Pending',
    Verified_By         VARCHAR(50),
    Remarks             VARCHAR(255),
    CONSTRAINT chk_verif_status CHECK (Verification_Status IN ('Pending','Verified','Rejected')),
    CONSTRAINT chk_verif_date   CHECK (Verification_Status = 'Pending' OR Verification_Date IS NOT NULL),
    CONSTRAINT fk_verif_helper FOREIGN KEY (Helper_ID)
        REFERENCES Helper (Helper_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 5. Service_Category
CREATE TABLE Service_Category (
    Category_ID           INT AUTO_INCREMENT PRIMARY KEY,
    Category_Name         VARCHAR(50)  NOT NULL UNIQUE,
    Category_Description  VARCHAR(255),
    Category_Status       VARCHAR(10)  NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_category_status CHECK (Category_Status IN ('Active','Inactive'))
) ENGINE=InnoDB;

-- 6. Service
CREATE TABLE Service (
    Service_ID           INT AUTO_INCREMENT PRIMARY KEY,
    Category_ID          INT           NOT NULL,
    Service_Name         VARCHAR(80)   NOT NULL,
    Service_Description  VARCHAR(255),
    Base_Price           DECIMAL(10,2) NOT NULL,
    Estimated_Duration   SMALLINT UNSIGNED NOT NULL,
    Service_Status       VARCHAR(10)   NOT NULL DEFAULT 'Active',
    Urgent_Available     BOOLEAN       NOT NULL DEFAULT FALSE,
    CONSTRAINT uq_service_name      UNIQUE (Category_ID, Service_Name),
    CONSTRAINT chk_service_price    CHECK (Base_Price >= 0),
    CONSTRAINT chk_service_duration CHECK (Estimated_Duration > 0),
    CONSTRAINT chk_service_status   CHECK (Service_Status IN ('Active','Inactive')),
    CONSTRAINT fk_service_category FOREIGN KEY (Category_ID)
        REFERENCES Service_Category (Category_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 7. Helper_Service (Resolves M:N between Helper and Service)
CREATE TABLE Helper_Service (
    Helper_Service_ID  INT AUTO_INCREMENT PRIMARY KEY,
    Helper_ID          INT           NOT NULL,
    Service_ID         INT           NOT NULL,
    Experience_Level   VARCHAR(12)   NOT NULL DEFAULT 'Beginner',
    Service_Price      DECIMAL(10,2) NOT NULL,
    Is_Active          BOOLEAN       NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_helper_service UNIQUE (Helper_ID, Service_ID),
    CONSTRAINT chk_hs_level CHECK (Experience_Level IN ('Beginner','Intermediate','Expert')),
    CONSTRAINT chk_hs_price CHECK (Service_Price >= 0),
    CONSTRAINT fk_hs_helper  FOREIGN KEY (Helper_ID)  REFERENCES Helper (Helper_ID)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT fk_hs_service FOREIGN KEY (Service_ID) REFERENCES Service (Service_ID)
        ON UPDATE CASCADE ON DELETE CASCADE
) ENGINE=InnoDB;

-- 8. Booking (Customer_ID & Total_Amount removed for 3NF/BCNF compliance)
CREATE TABLE Booking (
    Booking_ID            INT AUTO_INCREMENT PRIMARY KEY,
    Address_ID            INT           NOT NULL,
    Service_ID            INT           NOT NULL,
    Helper_ID             INT           NULL,
    Booking_Date          DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Requested_Date        DATE          NOT NULL,
    Requested_Time        TIME          NOT NULL,
    Completion_Time       DATETIME,
    Booking_Status        VARCHAR(12)   NOT NULL DEFAULT 'Requested',
    Quantity              SMALLINT UNSIGNED NOT NULL DEFAULT 1,
    Base_Amount           DECIMAL(10,2) NOT NULL,
    Urgent_Charge         DECIMAL(10,2) NOT NULL DEFAULT 0,
    Special_Instructions  VARCHAR(255),
    Cancellation_Reason   VARCHAR(255),
    CONSTRAINT chk_booking_status CHECK (Booking_Status IN
        ('Requested','Accepted','Assigned','In Progress','Completed','Cancelled','Rejected')),
    CONSTRAINT chk_booking_qty    CHECK (Quantity > 0),
    CONSTRAINT chk_booking_base   CHECK (Base_Amount >= 0),
    CONSTRAINT chk_booking_urgent CHECK (Urgent_Charge >= 0),
    CONSTRAINT chk_booking_helper CHECK
        (Booking_Status IN ('Requested','Cancelled','Rejected') OR Helper_ID IS NOT NULL),
    CONSTRAINT chk_booking_cancel CHECK
        (Booking_Status <> 'Cancelled' OR Cancellation_Reason IS NOT NULL),
    CONSTRAINT chk_booking_done   CHECK
        (Completion_Time IS NULL OR Booking_Status = 'Completed'),
    CONSTRAINT chk_booking_time   CHECK
        (Completion_Time IS NULL OR Completion_Time >= Booking_Date),
    CONSTRAINT fk_booking_address FOREIGN KEY (Address_ID) REFERENCES Address (Address_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_booking_service FOREIGN KEY (Service_ID) REFERENCES Service (Service_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_booking_helper  FOREIGN KEY (Helper_ID)  REFERENCES Helper (Helper_ID)
        ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 9. Payment (1:0..1 with Booking via UNIQUE on Booking_ID)
CREATE TABLE Payment (
    Payment_ID             INT AUTO_INCREMENT PRIMARY KEY,
    Booking_ID             INT           NOT NULL UNIQUE,
    Payment_Date           DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Amount                 DECIMAL(10,2) NOT NULL,
    Payment_Method         VARCHAR(15)   NOT NULL,
    Payment_Status         VARCHAR(10)   NOT NULL DEFAULT 'Pending',
    Transaction_Reference  VARCHAR(50)   UNIQUE,
    CONSTRAINT chk_payment_amount CHECK (Amount >= 0),
    CONSTRAINT chk_payment_method CHECK (Payment_Method IN ('Cash','UPI','Card','Net Banking','Wallet')),
    CONSTRAINT chk_payment_status CHECK (Payment_Status IN ('Pending','Successful','Failed','Refunded')),
    CONSTRAINT fk_payment_booking FOREIGN KEY (Booking_ID) REFERENCES Booking (Booking_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 10. Review (1:0..1 with Booking via UNIQUE on Booking_ID)
CREATE TABLE Review (
    Review_ID    INT AUTO_INCREMENT PRIMARY KEY,
    Booking_ID   INT          NOT NULL UNIQUE,
    Customer_ID  INT          NOT NULL,
    Helper_ID    INT          NOT NULL,
    Rating       TINYINT      NOT NULL,
    Review_Text  VARCHAR(500),
    Review_Date  DATE         NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT chk_review_rating CHECK (Rating BETWEEN 1 AND 5),
    CONSTRAINT fk_review_booking  FOREIGN KEY (Booking_ID)  REFERENCES Booking (Booking_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_review_customer FOREIGN KEY (Customer_ID) REFERENCES Customer (Customer_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT fk_review_helper   FOREIGN KEY (Helper_ID)   REFERENCES Helper (Helper_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 11. Subscription
CREATE TABLE Subscription (
    Subscription_ID      INT AUTO_INCREMENT PRIMARY KEY,
    Customer_ID          INT           NOT NULL,
    Plan_Name            VARCHAR(50)   NOT NULL,
    Start_Date           DATE          NOT NULL,
    End_Date             DATE          NOT NULL,
    Subscription_Fee     DECIMAL(10,2) NOT NULL,
    Subscription_Status  VARCHAR(10)   NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_sub_fee    CHECK (Subscription_Fee >= 0),
    CONSTRAINT chk_sub_status CHECK (Subscription_Status IN ('Active','Expired','Cancelled')),
    CONSTRAINT chk_sub_dates  CHECK (End_Date >= Start_Date),
    CONSTRAINT fk_sub_customer FOREIGN KEY (Customer_ID) REFERENCES Customer (Customer_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- 12. Supporting Audit Table (for Trigger 2)
CREATE TABLE Booking_Audit_Log (
    Log_ID         INT AUTO_INCREMENT PRIMARY KEY,
    Booking_ID     INT          NOT NULL,
    Old_Status     VARCHAR(12)  NOT NULL,
    New_Status     VARCHAR(12)  NOT NULL,
    Old_Helper_ID  INT          NULL,
    New_Helper_ID  INT          NULL,
    Changed_At     DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Changed_By     VARCHAR(100) NOT NULL DEFAULT 'SYSTEM',
    CONSTRAINT fk_audit_booking FOREIGN KEY (Booking_ID)
        REFERENCES Booking (Booking_ID)
        ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ============================================================================
-- SECTION 2: VIEWS (DERIVED ATTRIBUTES - NEVER STORED)
-- ============================================================================

CREATE VIEW Booking_Details AS
SELECT b.Booking_ID, a.Customer_ID, b.Address_ID, b.Service_ID, b.Helper_ID,
       b.Booking_Status, b.Quantity, b.Base_Amount, b.Urgent_Charge,
       (b.Base_Amount + b.Urgent_Charge) AS Total_Amount
FROM   Booking b
JOIN   Address a ON a.Address_ID = b.Address_ID;

CREATE VIEW Helper_Rating AS
SELECT Helper_ID,
       ROUND(AVG(Rating), 2) AS Average_Rating,
       COUNT(*)              AS Review_Count
FROM   Review
GROUP  BY Helper_ID;

-- ============================================================================
-- SECTION 3: SAMPLE DATA (INSERT STATEMENTS)
-- ============================================================================

INSERT INTO Customer (Customer_ID, First_Name, Last_Name, Email, Phone, Password, Registration_Date, Account_Status) VALUES
(1, 'Aarav',  'Sharma', 'aarav.sharma@example.com', '9876543210', '$2b$12$aaravHashDemo001', '2026-03-12', 'Active'),
(2, 'Simran', 'Kaur',   'simran.kaur@example.com',   '9876501234', '$2b$12$simranHashDemo02', '2026-04-02', 'Active'),
(3, 'Rohit',  'Verma',  NULL,                        '9815012345', '$2b$12$rohitHashDemo003', '2026-05-20', 'Active'),
(4, 'Priya',  'Singh',  'priya.singh@example.com',   '9988776655', '$2b$12$priyaHashDemo004', '2026-06-18', 'Active');

INSERT INTO Address (Address_ID, Customer_ID, Address_Type, House_Number, Street, Area, City, State, Pincode) VALUES
(1, 1, 'Home',  '12-B',     'Model Town Road',      'Model Town',   'Rajpura',    'Punjab',     '140401'),
(2, 1, 'Work',  'SCO 45',   'Main Bazaar',          'Old Rajpura',  'Rajpura',    'Punjab',     '140401'),
(3, 2, 'Home',  'H.No 221', 'Urban Estate Phase 2', 'Urban Estate', 'Patiala',    'Punjab',     '147002'),
(4, 3, 'Home',  '78',       'Sector 70 Main Road',  'Sector 70',    'Mohali',     'Punjab',     '160071'),
(5, 4, 'Home',  'Flat 5C',  'Sector 22-A',          'Sector 22',    'Chandigarh', 'Chandigarh', '160022'),
(6, 2, 'Other', NULL,       NULL,                   'Bhadson Road', 'Patiala',    'Punjab',     '147001');

INSERT INTO Helper (Helper_ID, First_Name, Last_Name, Phone, Email, Date_of_Birth, Profile_Description, Experience_Years, Verification_Status, Availability_Status, Registration_Date) VALUES
(1, 'Gurpreet', 'Singh', '9814011111', 'gurpreet.plumber@example.com', '1988-03-14', 'Plumber with 9 years of home repair experience.', 9,  'Verified', 'Available',   '2026-02-10'),
(2, 'Manoj',    'Kumar', '9814022222', 'manoj.electric@example.com',   '1991-07-21', 'Electrician, fans, wiring and switchboards.',     6,  'Verified', 'Available',   '2026-02-15'),
(3, 'Sunita',   'Devi',  '9814033333', NULL,                           '1985-11-02', 'Home and sofa deep-cleaning specialist.',          12, 'Verified', 'Unavailable', '2026-03-01'),
(4, 'Harjeet',  'Singh', '9814044444', 'harjeet.carp@example.com',     '1996-01-30', 'Carpenter, furniture assembly and small repairs.', 2,  'Pending',  'Available',   '2026-09-01');

INSERT INTO Verification (Verification_ID, Helper_ID, Verification_Type, Document_Reference, Verification_Date, Verification_Status, Verified_By, Remarks) VALUES
(1, 1, 'PAN Card',            'PAN-DEMO-4821',    '2026-02-12', 'Verified', 'Admin Ritu', NULL),
(2, 1, 'Police Verification', 'PCC-PB-2026-0187', '2026-02-20', 'Verified', 'Admin Ritu', NULL),
(3, 2, 'PAN Card',            'PAN-DEMO-7310',    '2026-02-17', 'Verified', 'Admin Ritu', NULL),
(4, 3, 'PAN Card',            'PAN-DEMO-5594',    '2026-03-03', 'Verified', 'Admin Ritu', NULL),
(5, 4, 'PAN Card',            'PAN-DEMO-6650',    NULL,         'Pending',  NULL,         NULL),
(6, 4, 'Police Verification', 'PCC-PB-2026-0954', '2026-09-05', 'Rejected', 'Admin Ritu', 'Document image unclear, resubmit.');

INSERT INTO Service_Category (Category_ID, Category_Name, Category_Description, Category_Status) VALUES
(1, 'Plumbing',   'Taps, pipes, tanks and leakage repair', 'Active'),
(2, 'Electrical', 'Fans, wiring, switches and fittings',   'Active'),
(3, 'Cleaning',   'Home, sofa and tank cleaning',          'Active'),
(4, 'Carpentry',  'Furniture repair and assembly',         'Active');

INSERT INTO Service (Service_ID, Category_ID, Service_Name, Service_Description, Base_Price, Estimated_Duration, Service_Status, Urgent_Available) VALUES
(1, 1, 'Tap and Pipe Repair', 'Fix leaking taps and pipes',        349.00,  60,  'Active', TRUE),
(2, 1, 'Water Tank Cleaning', 'Full cleaning of overhead tank',    799.00,  120, 'Active', FALSE),
(3, 2, 'Fan Installation',    'Ceiling or wall fan installation',  249.00,  45,  'Active', TRUE),
(4, 2, 'Switchboard Repair',  'Repair or replace switchboards',    299.00,  40,  'Active', TRUE),
(5, 3, 'Deep Home Cleaning',  'Full 2 BHK deep cleaning',          1999.00, 240, 'Active', FALSE),
(6, 3, 'Sofa Cleaning',       'Dry and wet sofa shampooing',       699.00,  90,  'Active', FALSE),
(7, 4, 'Furniture Assembly',  'Assemble beds, wardrobes, tables',  549.00,  90,  'Active', FALSE);

INSERT INTO Helper_Service (Helper_Service_ID, Helper_ID, Service_ID, Experience_Level, Service_Price, Is_Active) VALUES
(1, 1, 1, 'Expert',       400.00,  TRUE),
(2, 1, 2, 'Intermediate', 850.00,  TRUE),
(3, 2, 3, 'Expert',       280.00,  TRUE),
(4, 2, 4, 'Intermediate', 320.00,  TRUE),
(5, 3, 5, 'Expert',       2200.00, TRUE),
(6, 3, 6, 'Expert',       750.00,  TRUE),
(7, 4, 7, 'Beginner',     500.00,  TRUE),
(8, 2, 1, 'Beginner',     380.00,  FALSE);

INSERT INTO Booking (Booking_ID, Address_ID, Service_ID, Helper_ID, Booking_Date, Requested_Date, Requested_Time, Completion_Time, Booking_Status, Quantity, Base_Amount, Urgent_Charge, Special_Instructions, Cancellation_Reason) VALUES
(1, 1, 1, 1,    '2026-09-10 09:15:00', '2026-09-12', '10:00:00', '2026-09-12 11:20:00', 'Completed',   1, 349.00,  0.00,   'Kitchen tap is leaking.', NULL),
(2, 2, 3, 2,    '2026-09-20 18:30:00', '2026-09-22', '16:00:00', '2026-09-22 16:50:00', 'Completed',   2, 498.00,  0.00,   'Two fans in the shop.',   NULL),
(3, 3, 5, 3,    '2026-10-02 12:00:00', '2026-10-05', '09:00:00', '2026-10-05 13:30:00', 'Completed',   1, 1999.00, 0.00,   NULL,                      NULL),
(4, 4, 4, 2,    '2026-11-10 08:00:00', '2026-11-12', '11:00:00', NULL,                  'In Progress', 1, 299.00,  100.00, 'Urgent: sparks from board.', NULL),
(5, 5, 2, NULL, '2026-11-11 20:10:00', '2026-11-15', '10:00:00', NULL,                  'Requested',   1, 799.00,  0.00,   NULL,                      NULL),
(6, 6, 6, NULL, '2026-10-25 14:00:00', '2026-10-28', '15:00:00', NULL,                  'Cancelled',   1, 699.00,  0.00,   NULL,                      'Customer changed plans.');

INSERT INTO Payment (Payment_ID, Booking_ID, Payment_Date, Amount, Payment_Method, Payment_Status, Transaction_Reference) VALUES
(1, 1, '2026-09-12 11:30:00', 349.00,  'UPI',         'Successful', 'UPI2026091211300001'),
(2, 2, '2026-09-22 17:00:00', 498.00,  'Cash',        'Successful', NULL),
(3, 3, '2026-10-05 13:45:00', 1999.00, 'Card',        'Successful', 'CARD202610051345'),
(4, 4, '2026-11-12 11:30:00', 399.00,  'Net Banking', 'Pending',    'NB2026111211300004');

INSERT INTO Review (Review_ID, Booking_ID, Customer_ID, Helper_ID, Rating, Review_Text, Review_Date) VALUES
(1, 1, 1, 1, 5, 'Quick and neat work. Leak fixed in one visit.', '2026-09-13'),
(2, 2, 1, 2, 4, 'Good work, arrived a little late.',             '2026-09-23'),
(3, 3, 2, 3, 5, 'The house looked brand new.',                   '2026-10-06');

INSERT INTO Subscription (Subscription_ID, Customer_ID, Plan_Name, Start_Date, End_Date, Subscription_Fee, Subscription_Status) VALUES
(1, 1, 'Home Care Quarterly',   '2026-10-01', '2026-12-31', 2499.00, 'Active'),
(2, 2, 'Cleaning Plus Monthly', '2026-08-01', '2026-08-31', 799.00,  'Expired'),
(3, 4, 'Home Care Quarterly',   '2026-11-01', '2027-01-31', 2499.00, 'Active');

-- ============================================================================
-- SECTION 4: PHASE 4 STORED PROGRAMS (CURSORS, PROCEDURES, FUNCTIONS, TRIGGERS)
-- ============================================================================

DELIMITER $$

-- ----------------------------------------------------------------------------
-- CURSOR 1: sp_expire_overdue_subscriptions
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_expire_overdue_subscriptions (
    IN  p_check_date    DATE,
    OUT p_expired_count INT,
    OUT p_status_msg    VARCHAR(150)
)
BEGIN
    DECLARE v_done       INT DEFAULT 0;
    DECLARE v_sub_id     INT;
    DECLARE v_cust_id    INT;
    DECLARE v_cust_name  VARCHAR(105);
    DECLARE v_plan_name  VARCHAR(50);
    DECLARE v_end_date   DATE;
    DECLARE v_err_msg    VARCHAR(120);

    DECLARE cur_overdue CURSOR FOR
        SELECT s.Subscription_ID,
               s.Customer_ID,
               CONCAT(c.First_Name, ' ', COALESCE(c.Last_Name, '')) AS Customer_Name,
               s.Plan_Name,
               s.End_Date
        FROM   Subscription s
        JOIN   Customer c ON c.Customer_ID = s.Customer_ID
        WHERE  s.Subscription_Status = 'Active'
          AND  s.End_Date < p_check_date
        ORDER  BY s.Subscription_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        ROLLBACK;
        DROP TEMPORARY TABLE IF EXISTS tmp_expired_log;
        SET p_expired_count = 0;
        SET p_status_msg = CONCAT('Error: ', v_err_msg);
    END;

    SET p_expired_count = 0;

    IF p_check_date IS NULL THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'p_check_date cannot be NULL.';
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_expired_log;
    CREATE TEMPORARY TABLE tmp_expired_log (
        Subscription_ID INT,
        Customer_ID     INT,
        Customer_Name   VARCHAR(105),
        Plan_Name       VARCHAR(50),
        End_Date        DATE,
        Action_Taken    VARCHAR(30)
    );

    START TRANSACTION;
    OPEN cur_overdue;

    read_loop: LOOP
        FETCH cur_overdue INTO v_sub_id, v_cust_id, v_cust_name, v_plan_name, v_end_date;
        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        UPDATE Subscription
        SET    Subscription_Status = 'Expired'
        WHERE  Subscription_ID = v_sub_id;

        INSERT INTO tmp_expired_log
        VALUES (v_sub_id, v_cust_id, v_cust_name, v_plan_name, v_end_date, 'Active -> Expired');

        SET p_expired_count = p_expired_count + 1;
    END LOOP;

    CLOSE cur_overdue;
    COMMIT;

    SELECT * FROM tmp_expired_log;
    DROP TEMPORARY TABLE IF EXISTS tmp_expired_log;
    SET p_status_msg = CONCAT('Processed successfully: ', p_expired_count, ' subscription(s) expired.');
END$$

-- ----------------------------------------------------------------------------
-- CURSOR 2: sp_generate_helper_payout_report
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_generate_helper_payout_report (
    IN  p_commission_pct  DECIMAL(5,2),
    OUT p_helpers_count   INT,
    OUT p_report_status   VARCHAR(150)
)
BEGIN
    DECLARE v_done       INT DEFAULT 0;
    DECLARE v_helper_id  INT;
    DECLARE v_name       VARCHAR(105);
    DECLARE v_jobs       INT;
    DECLARE v_gross      DECIMAL(10,2);
    DECLARE v_fee        DECIMAL(10,2);
    DECLARE v_net        DECIMAL(10,2);
    DECLARE v_tier       VARCHAR(20);
    DECLARE v_err_msg    VARCHAR(120);

    DECLARE cur_helpers CURSOR FOR
        SELECT h.Helper_ID,
               CONCAT(h.First_Name, ' ', COALESCE(h.Last_Name, '')) AS Helper_Name,
               COUNT(p.Payment_ID)                                  AS Completed_Jobs,
               COALESCE(SUM(p.Amount), 0.00)                        AS Gross_Earnings
        FROM   Helper h
        LEFT   JOIN Booking b ON b.Helper_ID = h.Helper_ID AND b.Booking_Status = 'Completed'
        LEFT   JOIN Payment p ON p.Booking_ID = b.Booking_ID AND p.Payment_Status = 'Successful'
        GROUP  BY h.Helper_ID, h.First_Name, h.Last_Name
        ORDER  BY h.Helper_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        DROP TEMPORARY TABLE IF EXISTS tmp_helper_payout;
        SET p_helpers_count = 0;
        SET p_report_status = CONCAT('Error: ', v_err_msg);
    END;

    SET p_helpers_count = 0;

    IF p_commission_pct IS NULL OR p_commission_pct < 0 OR p_commission_pct > 50 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Commission rate must be between 0 and 50 percent.';
    END IF;

    DROP TEMPORARY TABLE IF EXISTS tmp_helper_payout;
    CREATE TEMPORARY TABLE tmp_helper_payout (
        Helper_ID      INT,
        Helper_Name    VARCHAR(105),
        Completed_Jobs INT,
        Gross_Earnings DECIMAL(10,2),
        Platform_Fee   DECIMAL(10,2),
        Net_Payout     DECIMAL(10,2),
        Payout_Tier    VARCHAR(20)
    );

    OPEN cur_helpers;

    payout_loop: LOOP
        FETCH cur_helpers INTO v_helper_id, v_name, v_jobs, v_gross;
        IF v_done = 1 THEN
            LEAVE payout_loop;
        END IF;

        SET v_fee = ROUND(v_gross * (p_commission_pct / 100.00), 2);
        SET v_net = v_gross - v_fee;

        IF v_jobs = 0 THEN
            SET v_tier = 'No Activity';
        ELSEIF v_gross >= 1500.00 THEN
            SET v_tier = 'Gold';
        ELSEIF v_gross >= 750.00 THEN
            SET v_tier = 'Silver';
        ELSE
            SET v_tier = 'Standard';
        END IF;

        INSERT INTO tmp_helper_payout
        VALUES (v_helper_id, v_name, v_jobs, v_gross, v_fee, v_net, v_tier);

        SET p_helpers_count = p_helpers_count + 1;
    END LOOP;

    CLOSE cur_helpers;

    SELECT * FROM tmp_helper_payout ORDER BY Helper_ID;
    DROP TEMPORARY TABLE IF EXISTS tmp_helper_payout;
    SET p_report_status = 'Payout report generated successfully.';
END$$

-- ----------------------------------------------------------------------------
-- STORED PROCEDURE 1: sp_create_booking
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_create_booking (
    IN  p_address_id           INT,
    IN  p_service_id           INT,
    IN  p_requested_date       DATE,
    IN  p_requested_time       TIME,
    IN  p_quantity             SMALLINT UNSIGNED,
    IN  p_is_urgent            BOOLEAN,
    IN  p_special_instructions VARCHAR(255),
    OUT p_booking_id           INT,
    OUT p_total_amount         DECIMAL(10,2),
    OUT p_status_msg           VARCHAR(150)
)
BEGIN
    DECLARE v_cust_status   VARCHAR(10);
    DECLARE v_svc_status    VARCHAR(10);
    DECLARE v_base_price    DECIMAL(10,2);
    DECLARE v_urgent_ok     BOOLEAN;
    DECLARE v_base_amount   DECIMAL(10,2);
    DECLARE v_urgent_charge DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_not_found     INT DEFAULT 0;
    DECLARE v_err_msg       VARCHAR(120);

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_not_found = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_booking_id   = NULL;
        SET p_total_amount = NULL;
        SET p_status_msg   = CONCAT('Error: ', v_err_msg);
    END;

    SET p_booking_id   = NULL;
    SET p_total_amount = NULL;

    IF p_quantity IS NULL OR p_quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Quantity must be greater than zero.';
    END IF;

    SET v_not_found = 0;
    SELECT c.Account_Status
    INTO   v_cust_status
    FROM   Address a
    JOIN   Customer c ON c.Customer_ID = a.Customer_ID
    WHERE  a.Address_ID = p_address_id;

    IF v_not_found = 1 OR v_cust_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Address not found or customer account is not active.';
    END IF;

    SET v_not_found = 0;
    SELECT Service_Status, Base_Price, Urgent_Available
    INTO   v_svc_status, v_base_price, v_urgent_ok
    FROM   Service
    WHERE  Service_ID = p_service_id;

    IF v_not_found = 1 OR v_svc_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Service not found or currently inactive.';
    END IF;

    IF p_is_urgent = TRUE AND v_urgent_ok = FALSE THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Urgent booking is not available for the selected service.';
    END IF;

    SET v_base_amount   = v_base_price * p_quantity;
    SET v_urgent_charge = IF(p_is_urgent = TRUE, 100.00, 0.00);

    START TRANSACTION;
    INSERT INTO Booking (
        Address_ID, Service_ID, Helper_ID, Requested_Date, Requested_Time,
        Booking_Status, Quantity, Base_Amount, Urgent_Charge, Special_Instructions
    )
    VALUES (
        p_address_id, p_service_id, NULL, p_requested_date, p_requested_time,
        'Requested', p_quantity, v_base_amount, v_urgent_charge, p_special_instructions
    );

    SET p_booking_id   = LAST_INSERT_ID();
    SET p_total_amount = v_base_amount + v_urgent_charge;
    COMMIT;

    SET p_status_msg = 'Booking created successfully.';
END$$

-- ----------------------------------------------------------------------------
-- STORED PROCEDURE 2: sp_complete_booking_and_pay
-- ----------------------------------------------------------------------------
CREATE PROCEDURE sp_complete_booking_and_pay (
    IN    p_booking_id     INT,
    IN    p_payment_method VARCHAR(15),
    IN    p_txn_ref        VARCHAR(50),
    INOUT p_payment_status VARCHAR(10),
    OUT   p_message        VARCHAR(150)
)
BEGIN
    DECLARE v_status      VARCHAR(12);
    DECLARE v_helper_id   INT;
    DECLARE v_total       DECIMAL(10,2);
    DECLARE v_pay_exists  INT DEFAULT 0;
    DECLARE v_not_found   INT DEFAULT 0;
    DECLARE v_err_msg     VARCHAR(120);

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_not_found = 1;

    DECLARE EXIT HANDLER FOR 1062
    BEGIN
        ROLLBACK;
        SET p_payment_status = 'Failed';
        SET p_message = 'Error: Duplicate payment or Transaction_Reference already exists.';
    END;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 v_err_msg = MESSAGE_TEXT;
        ROLLBACK;
        SET p_payment_status = 'Failed';
        SET p_message = CONCAT('Error: ', v_err_msg);
    END;

    SELECT Booking_Status, Helper_ID, (Base_Amount + Urgent_Charge)
    INTO   v_status, v_helper_id, v_total
    FROM   Booking
    WHERE  Booking_ID = p_booking_id;

    IF v_not_found = 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Booking ID does not exist.';
    END IF;

    IF v_status NOT IN ('Assigned', 'In Progress') OR v_helper_id IS NULL THEN
        SET v_err_msg = CONCAT('Booking ', p_booking_id, ' cannot be completed from status ''', v_status, '''.');
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = v_err_msg;
    END IF;

    START TRANSACTION;

    UPDATE Booking
    SET    Booking_Status  = 'Completed',
           Completion_Time = NOW()
    WHERE  Booking_ID = p_booking_id;

    SELECT COUNT(*) INTO v_pay_exists
    FROM   Payment
    WHERE  Booking_ID = p_booking_id;

    IF v_pay_exists > 0 THEN
        UPDATE Payment
        SET    Payment_Date          = NOW(),
               Amount                = v_total,
               Payment_Method        = p_payment_method,
               Payment_Status        = 'Successful',
               Transaction_Reference = p_txn_ref
        WHERE  Booking_ID = p_booking_id;
    ELSE
        INSERT INTO Payment (Booking_ID, Payment_Date, Amount, Payment_Method, Payment_Status, Transaction_Reference)
        VALUES (p_booking_id, NOW(), v_total, p_payment_method, 'Successful', p_txn_ref);
    END IF;

    COMMIT;

    SET p_payment_status = 'Successful';
    SET p_message = CONCAT('Booking ', p_booking_id, ' completed and payment of ', v_total, ' recorded successfully.');
END$$

-- ----------------------------------------------------------------------------
-- FUNCTION 1: fn_calculate_booking_total
-- ----------------------------------------------------------------------------
CREATE FUNCTION fn_calculate_booking_total (
    p_booking_id INT
)
RETURNS DECIMAL(10,2)
READS SQL DATA
BEGIN
    DECLARE v_total     DECIMAL(10,2) DEFAULT 0.00;
    DECLARE v_not_found INT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_not_found = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN NULL;

    IF p_booking_id IS NULL OR p_booking_id <= 0 THEN
        RETURN -1.00;
    END IF;

    SELECT (Base_Amount + Urgent_Charge)
    INTO   v_total
    FROM   Booking
    WHERE  Booking_ID = p_booking_id;

    IF v_not_found = 1 THEN
        RETURN -1.00;
    END IF;

    RETURN v_total;
END$$

-- ----------------------------------------------------------------------------
-- FUNCTION 2: fn_get_helper_tier
-- ----------------------------------------------------------------------------
CREATE FUNCTION fn_get_helper_tier (
    p_helper_id INT
)
RETURNS VARCHAR(30)
READS SQL DATA
BEGIN
    DECLARE v_verif      VARCHAR(10);
    DECLARE v_exp        TINYINT UNSIGNED;
    DECLARE v_avg_rating DECIMAL(3,2) DEFAULT 0.00;
    DECLARE v_not_found  INT DEFAULT 0;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_not_found = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN 'Error';

    IF p_helper_id IS NULL OR p_helper_id <= 0 THEN
        RETURN 'Not Found';
    END IF;

    SELECT Verification_Status, Experience_Years
    INTO   v_verif, v_exp
    FROM   Helper
    WHERE  Helper_ID = p_helper_id;

    IF v_not_found = 1 THEN
        RETURN 'Not Found';
    END IF;

    IF v_verif <> 'Verified' THEN
        RETURN 'Unverified';
    END IF;

    SELECT COALESCE(ROUND(AVG(Rating), 2), 0.00)
    INTO   v_avg_rating
    FROM   Review
    WHERE  Helper_ID = p_helper_id;

    IF v_avg_rating >= 4.50 AND v_exp >= 5 THEN
        RETURN 'Top Rated Pro';
    ELSEIF v_exp >= 5 OR v_avg_rating >= 4.00 THEN
        RETURN 'Experienced';
    ELSE
        RETURN 'Standard';
    END IF;
END$$

-- ----------------------------------------------------------------------------
-- TRIGGER 1: trg_review_validate_before_insert (Enforces Business Rule 15)
-- ----------------------------------------------------------------------------
CREATE TRIGGER trg_review_validate_before_insert
BEFORE INSERT ON Review
FOR EACH ROW
BEGIN
    DECLARE v_status    VARCHAR(12);
    DECLARE v_cust_id   INT;
    DECLARE v_helper_id INT;

    SELECT b.Booking_Status, a.Customer_ID, b.Helper_ID
    INTO   v_status, v_cust_id, v_helper_id
    FROM   Booking b
    JOIN   Address a ON a.Address_ID = b.Address_ID
    WHERE  b.Booking_ID = NEW.Booking_ID;

    IF v_status IS NULL OR v_status <> 'Completed' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Review denied: booking must be Completed before submitting a review.';
    END IF;

    IF NEW.Customer_ID <> v_cust_id OR NEW.Helper_ID <> v_helper_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Review denied: Customer_ID or Helper_ID does not match the booking.';
    END IF;
END$$

-- ----------------------------------------------------------------------------
-- TRIGGER 2: trg_booking_before_update_guard_audit (Lifecycle Guard + Audit)
-- ----------------------------------------------------------------------------
CREATE TRIGGER trg_booking_before_update_guard_audit
BEFORE UPDATE ON Booking
FOR EACH ROW
BEGIN
    IF OLD.Booking_Status IN ('Completed', 'Cancelled') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Update denied: Completed or Cancelled bookings cannot be modified.';
    END IF;

    IF OLD.Booking_Status <> NEW.Booking_Status OR NOT (OLD.Helper_ID <=> NEW.Helper_ID) THEN
        INSERT INTO Booking_Audit_Log (
            Booking_ID, Old_Status, New_Status, Old_Helper_ID, New_Helper_ID, Changed_At, Changed_By
        )
        VALUES (
            OLD.Booking_ID, OLD.Booking_Status, NEW.Booking_Status,
            OLD.Helper_ID, NEW.Helper_ID, NOW(), CURRENT_USER()
        );
    END IF;
END$$

DELIMITER ;

-- ============================================================================
-- SECTION 5: QUICK VERIFICATION (RUNS AUTOMATICALLY WITH SCRIPT)
-- ============================================================================
SHOW TABLES;

SELECT ROUTINE_NAME, ROUTINE_TYPE, DATA_TYPE AS Return_Type
FROM   information_schema.ROUTINES
WHERE  ROUTINE_SCHEMA = 'helpnest_db'
ORDER  BY ROUTINE_TYPE, ROUTINE_NAME;

SELECT TRIGGER_NAME, EVENT_MANIPULATION AS Event, EVENT_OBJECT_TABLE AS Table_Name, ACTION_TIMING AS Timing
FROM   information_schema.TRIGGERS
WHERE  TRIGGER_SCHEMA = 'helpnest_db'
ORDER  BY TRIGGER_NAME;

-- ============================================================================
-- SECTION 6: LIVE VIVA DEMO QUERIES (Highlight any block + Ctrl+Enter)
-- ============================================================================

/* --- A. 6-TABLE JOIN & NORMALIZATION PROOF (BCNF + Lossless Join) ---
SELECT b.Booking_ID,
       CONCAT(c.First_Name, ' ', c.Last_Name) AS Customer,
       s.Service_Name, sc.Category_Name,
       CONCAT(h.First_Name, ' ', h.Last_Name) AS Helper,
       b.Booking_Status,
       fn_calculate_booking_total(b.Booking_ID) AS Total_Amount
FROM   Booking b
JOIN   Address          a  ON a.Address_ID   = b.Address_ID
JOIN   Customer         c  ON c.Customer_ID  = a.Customer_ID
JOIN   Service          s  ON s.Service_ID   = b.Service_ID
JOIN   Service_Category sc ON sc.Category_ID = s.Category_ID
LEFT   JOIN Helper      h  ON h.Helper_ID    = b.Helper_ID
ORDER  BY b.Booking_ID;
*/

/* --- B. FUNCTIONS DEMO (Function 1 & Function 2 + NOT FOUND Handler) ---
SELECT Helper_ID, CONCAT(First_Name, ' ', Last_Name) AS Helper_Name,
       Experience_Years, Verification_Status,
       fn_get_helper_tier(Helper_ID) AS Helper_Tier
FROM   Helper;

SELECT fn_calculate_booking_total(999) AS Missing_Booking_Test,
       fn_get_helper_tier(999)         AS Missing_Helper_Test;
*/

/* --- C. CURSOR 1 DEMO: Expire Overdue Subscriptions + NULL Exception ---
CALL sp_expire_overdue_subscriptions('2027-01-15', @exp_cnt, @exp_msg);
SELECT @exp_cnt AS Expired_Count, @exp_msg AS Status_Message;

CALL sp_expire_overdue_subscriptions(NULL, @exp_cnt, @exp_msg);
SELECT @exp_cnt AS Expired_Count, @exp_msg AS Status_Message;
*/

/* --- D. CURSOR 2 DEMO: Helper Payout Report + Invalid Commission Exception ---
CALL sp_generate_helper_payout_report(15.00, @h_cnt, @rep_msg);
SELECT @h_cnt AS Helpers_Processed, @rep_msg AS Report_Status;

CALL sp_generate_helper_payout_report(65.00, @h_cnt, @rep_msg);
SELECT @h_cnt AS Helpers_Processed, @rep_msg AS Report_Status;
*/

/* --- E. PROCEDURE 1 DEMO: Create Urgent Booking + Validation Exception ---
CALL sp_create_booking(1, 1, '2026-12-18', '11:00:00', 1, TRUE,
                       'Urgent bathroom pipe leak', @new_bid, @new_tot, @b_msg);
SELECT @new_bid AS Booking_ID, @new_tot AS Total_Amount, @b_msg AS Status_Message;

CALL sp_create_booking(5, 5, '2026-12-19', '09:30:00', 1, TRUE,
                       'Not urgent-eligible', @new_bid, @new_tot, @b_msg);
SELECT @new_bid AS Booking_ID, @new_tot AS Total_Amount, @b_msg AS Status_Message;
*/

/* --- F. PROCEDURE 2 DEMO: Atomic Complete + Pay (Booking 4) ---
SET @pay_stat = 'Pending';
CALL sp_complete_booking_and_pay(4, 'Net Banking', 'NB2026111211300004', @pay_stat, @p_msg);
SELECT @pay_stat AS Payment_Status, @p_msg AS Result_Message;
*/

/* --- G. TRIGGER 1 DEMO: Block Invalid Review (Rule 15) ---
-- Expected ERROR 1644: Booking 5 is Requested, not Completed
INSERT INTO Review (Booking_ID, Customer_ID, Helper_ID, Rating, Review_Text)
VALUES (5, 4, 1, 5, 'Trying to review before completion.');
*/

/* --- H. TRIGGER 2 DEMO: Audit Log + Block Completed Booking Update ---
UPDATE Booking SET Helper_ID = 1, Booking_Status = 'Assigned' WHERE Booking_ID = 5;
SELECT * FROM Booking_Audit_Log;

-- Expected ERROR 1644: Cannot modify Completed Booking 1
UPDATE Booking SET Booking_Status = 'Requested' WHERE Booking_ID = 1;
*/