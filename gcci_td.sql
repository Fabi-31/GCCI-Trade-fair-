-- Load the original dataset
SELECT * FROM `GCCI`.`gcci_trade_fair`;

-- Create a working copy
CREATE TABLE TD LIKE gcci_trade_fair; 
SELECT * FROM TD; 
INSERT TD 
SELECT * FROM gcci_trade_fair; 

-- Remove duplicates

SELECT GROUP_CONCAT(COLUMN_NAME SEPARATOR ', ')
FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_SCHEMA = 'GCCI'
  AND TABLE_NAME = 'TD';

SHOW COLUMNS FROM TD;

SET SQL_SAFE_UPDATES = 0;

WITH duplicate_cte AS (
    SELECT *,
        ROW_NUMBER() OVER (
            PARTITION BY approved, approvedBy, banks, branchOffices, businessActivity,
            businessEmail, businessName, businessReg_date, businessReg_number,
            cityOrTown, contactPerson_email, contactPerson_firstName,
            contactPerson_lastName, contactPerson_mobile, contactPerson_title,
            createdAt_date, createdBy, dateEstablished_date, dateEstablished_numberLong,
            gcciRegistrationNumber, id, legalStatus_name, legalStatus_slug,
            managementCount, manufacturing, membershipCategory, mobile, otherBusiness,
            otherStaffCount, ownerOrManager, phoneNumber_1, phoneNumber_2, phoneNumbers_0,
            phoneNumbers_3, poBox, proprietors, reviewed, reviewedBy, sectorId, services,
            streetAddress, tin_number, totalEmployees, trading, updatedAt_date,
            website, yearRegisteredWithChamber
        ) AS rn
    FROM TD
)
DELETE FROM TD
WHERE businessName IN (
    SELECT businessName FROM duplicate_cte WHERE rn > 1
);

-- Clean missing values

SELECT * FROM TD
WHERE 
    businessName IS NULL OR TRIM(businessName) = ''
    OR businessEmail IS NULL OR TRIM(businessEmail) = ''
    OR mobile IS NULL OR TRIM(mobile) = '';

UPDATE TD
SET businessEmail = 'unknown@gcci.gm'
WHERE businessEmail IS NULL OR TRIM(businessEmail) = '';

UPDATE TD
SET mobile = 'N/A'
WHERE mobile IS NULL OR TRIM(mobile) = '';

DELETE FROM TD
WHERE 
    businessName IS NULL OR TRIM(businessName) = ''
    OR businessEmail IS NULL OR TRIM(businessEmail) = '';

-- EDA (Exploratory Data Analysis)

SELECT * FROM TD;

-- Analysis by city: how many businesses per city participated in the trade fair

SELECT cityOrTown, COUNT(*) AS business_count
FROM TD
GROUP BY cityOrTown
ORDER BY business_count DESC;

-- Serrekunda has the highest number of businesses (377)

-- Many cities only have one business that participated in the fair

SELECT COUNT(*) AS single_business_cities
FROM (
    SELECT cityOrTown
    FROM TD
    GROUP BY cityOrTown
    HAVING COUNT(*) = 1
) AS sub;

-- 69 cities have only one registered business

SELECT COUNT(*) AS small_city_count
FROM (
    SELECT cityOrTown
    FROM TD
    GROUP BY cityOrTown
    HAVING COUNT(*) < 10
) AS sub;

-- 108 cities have fewer than 10 businesses

SELECT COUNT(*) AS mid_city_count
FROM (
    SELECT cityOrTown
    FROM TD
    GROUP BY cityOrTown
    HAVING COUNT(*) > 10 AND COUNT(*) < 50
) AS sub;

-- 130 cities have between 10 and 50 businesses

SELECT COUNT(*) AS large_city_count
FROM (
    SELECT cityOrTown
    FROM TD
    GROUP BY cityOrTown
    HAVING COUNT(*) > 50
) AS sub;

-- Only 8 cities have more than 50 businesses

SELECT DISTINCT cityOrTown
FROM TD
GROUP BY cityOrTown
HAVING COUNT(*) > 50;

-- List of cities with the highest business count

-- Email domain analysis
SELECT COUNT(*) AS corporate_emails
FROM TD
WHERE businessEmail NOT LIKE '%gmail.com%'
  AND businessEmail NOT LIKE '%yahoo.com%'
  AND businessEmail IS NOT NULL;

-- 423 businesses have corporate emails

SELECT COUNT(*) AS gmail_users
FROM TD
WHERE businessEmail LIKE '%gmail.com%';

-- 1263 businesses use Gmail

SELECT COUNT(*) AS personal_emails
FROM TD
WHERE businessEmail REGEXP 'gmail\\.com|yahoo\\.com|hotmail\\.com';

-- 1640 businesses use personal email domains

-- Repeated owners or managers
SELECT ownerOrManager, COUNT(*) AS business_count
FROM TD
GROUP BY ownerOrManager
HAVING COUNT(*) > 1
ORDER BY business_count DESC;

-- Many owners or managers are repeated, especially Abdoulie Jallow (18 times)

-- Check same owner with same phone number
SELECT ownerOrManager, mobile, COUNT(*) AS count
FROM TD
GROUP BY ownerOrManager, mobile
HAVING COUNT(*) > 1
ORDER BY count DESC;

-- 64 people manage or own at least two businesses

-- Normalize names
UPDATE TD
SET ownerOrManager = TRIM(LOWER(REPLACE(ownerOrManager, 'mr. ', '')));

-- List duplicate owners with same phone number
SELECT ownerOrManager, mobile, businessName, cityOrTown
FROM TD
WHERE (ownerOrManager, mobile) IN (
    SELECT ownerOrManager, mobile
    FROM TD
    GROUP BY ownerOrManager, mobile
    HAVING COUNT(*) > 1
)
ORDER BY ownerOrManager, mobile;

-- Useful to onboard multiple businesses through one contact

-- Business sector distribution
SELECT businessActivity, COUNT(*) AS count
FROM TD
GROUP BY businessActivity
ORDER BY count DESC;

-- General trading, general goods, and general merchandise are the most common business activities

-- Size classification by employee count
SELECT 
  businessName,
  totalEmployees,
  CASE 
    WHEN totalEmployees >= 50 THEN 'Large'
    WHEN totalEmployees >= 10 THEN 'Medium'
    ELSE 'Small'
  END AS business_size
FROM TD;

-- Most companies are small-sized

-- List of large businesses
SELECT 
  businessName,
  totalEmployees,
  'Large' AS business_size
FROM TD
WHERE totalEmployees >= 50;

-- Business approval status
SELECT approved, COUNT(*) AS count
FROM TD
GROUP BY approved;

-- 1606 companies are approved, 220 are not, and 145 have unknown status

-- Check phone number presence
SELECT COUNT(*) AS with_phone 
FROM TD
WHERE phoneNumbers_0 IS NOT NULL AND TRIM(phoneNumbers_0) <> '';

-- 1952 businesses have phone numbers

-- Check 1970 date issue
SELECT businessName, businessReg_date
FROM TD
WHERE businessReg_date LIKE 'Thu Jan 01 1970%';

-- 85 companies share the same registration date, likely due to a data import bug

SELECT businessReg_date, COUNT(*) as count
FROM TD
GROUP BY businessReg_date
ORDER BY count DESC;

-- Fix 1970 dates
UPDATE TD
SET businessReg_date = NULL
WHERE businessReg_date LIKE 'Thu Jan 01 1970%';

-- Chamber registration year analysis
SELECT yearRegisteredWithChamber, COUNT(*) AS count
FROM TD
GROUP BY yearRegisteredWithChamber
ORDER BY yearRegisteredWithChamber;

-- Registration increased after 2006, peaked in 2020

-- Businesses created after 2015
SELECT businessName, dateEstablished_date
FROM TD
WHERE dateEstablished_date >= '2015-01-01';

-- 88 businesses were established after 2015

-- Check if services are listed
SELECT businessName, services
FROM TD
WHERE services IS NOT NULL AND TRIM(services) <> '';

-- Membership category breakdown
SELECT membershipCategory, COUNT(*) AS count
FROM TD
GROUP BY membershipCategory
ORDER BY count DESC;

-- Sector vs City
SELECT cityOrTown, businessActivity, COUNT(*) AS count
FROM TD
GROUP BY cityOrTown, businessActivity
ORDER BY count DESC;

-- Correlation between cities and business activities

-- Show which sectors are present in each city
SELECT 
  TRIM(cityOrTown) AS city,
  GROUP_CONCAT(DISTINCT TRIM(businessActivity) ORDER BY businessActivity SEPARATOR ', ') AS sectors_present
FROM TD
WHERE 
  cityOrTown IS NOT NULL AND TRIM(cityOrTown) <> ''
  AND businessActivity IS NOT NULL AND TRIM(businessActivity) <> ''
GROUP BY city
ORDER BY city;

-- Approval and data completeness
SELECT 
  approved,
  COUNT(*) AS total,
  SUM(CASE WHEN businessEmail IS NOT NULL THEN 1 ELSE 0 END) AS with_email,
  SUM(CASE WHEN phoneNumbers_0 IS NOT NULL THEN 1 ELSE 0 END) AS with_phone
FROM TD
GROUP BY approved;

-- Company typology: size, location, activity
SELECT 
  cityOrTown,
  CASE 
    WHEN totalEmployees >= 50 THEN 'Large'
    WHEN totalEmployees >= 10 THEN 'Medium'
    ELSE 'Small'
  END AS size,
  businessActivity,
  COUNT(*) AS count
FROM TD
GROUP BY cityOrTown, size, businessActivity;

-- Are some sectors more often approved than others?
SELECT 
  businessActivity,
  COUNT(*) AS total,
  SUM(CASE WHEN approved = 'true' THEN 1 ELSE 0 END) AS approved_count,
  ROUND(SUM(CASE WHEN approved = 'true' THEN 1 ELSE 0 END) / COUNT(*) * 100, 2) AS approval_rate
FROM TD
WHERE businessActivity IS NOT NULL AND TRIM(businessActivity) <> ''
GROUP BY businessActivity
ORDER BY approval_rate DESC;

-- Do companies with corporate emails tend to be larger?
SELECT 
  CASE 
    WHEN businessEmail LIKE '%gmail.com%' OR businessEmail LIKE '%yahoo.com%' OR businessEmail LIKE '%hotmail.com%' THEN 'Personal Email'
    ELSE 'Corporate Email'
  END AS email_type,
  COUNT(*) AS company_count,
  AVG(totalEmployees) AS avg_employees
FROM TD
WHERE businessEmail IS NOT NULL AND TRIM(businessEmail) <> ''
GROUP BY email_type;

-- Corporate emails = higher avg employees → indicator of formality / scale

-- Can informality be inferred from missing contact info?
SELECT 
  CASE 
    WHEN (businessEmail IS NULL OR TRIM(businessEmail) = '') 
      AND (phoneNumbers_0 IS NULL OR TRIM(phoneNumbers_0) = '') 
    THEN 'Missing Email & Phone'
    
    WHEN (businessEmail IS NULL OR TRIM(businessEmail) = '') 
    THEN 'Missing Email'
    
    WHEN (phoneNumbers_0 IS NULL OR TRIM(phoneNumbers_0) = '') 
    THEN 'Missing Phone'
    
    ELSE 'Has Both'
  END AS contact_info_status,
  COUNT(*) AS company_count,
  ROUND(AVG(totalEmployees), 1) AS avg_employees,
  SUM(CASE WHEN approved = 'true' THEN 1 ELSE 0 END) AS approved_count
FROM TD
GROUP BY contact_info_status
ORDER BY company_count DESC;

-- Yes, absence of phone/email reveals likely informality. 
-- 19 businesses have neither, and have 0 average employees & 0 approved status.
