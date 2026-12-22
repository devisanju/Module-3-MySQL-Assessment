USE ecomm;
SET SQL_SAFE_UPDATES = 0;
-- 1. DATA CLEANING
-- A. Impute MEAN (rounded to nearest integer) for missing values

SET @avg_wth = (SELECT ROUND(AVG(WarehouseToHome)) FROM customer_churn WHERE WarehouseToHome IS NOT NULL);
SET @avg_hours = (SELECT ROUND(AVG(HourSpendOnApp)) FROM customer_churn WHERE HourSpendOnApp IS NOT NULL);
SET @avg_hike = (SELECT ROUND(AVG(OrderAmountHikeFromlastYear)) FROM customer_churn WHERE OrderAmountHikeFromlastYear IS NOT NULL);
SET @avg_days = (SELECT ROUND(AVG(DaySinceLastOrder)) FROM customer_churn WHERE DaySinceLastOrder IS NOT NULL);

UPDATE customer_churn SET WarehouseToHome = @avg_wth WHERE WarehouseToHome IS NULL;
UPDATE customer_churn SET HourSpendOnApp = @avg_hours WHERE HourSpendOnApp IS NULL;
UPDATE customer_churn SET OrderAmountHikeFromlastYear = @avg_hike WHERE OrderAmountHikeFromlastYear IS NULL;
UPDATE customer_churn SET DaySinceLastOrder = @avg_days WHERE DaySinceLastOrder IS NULL;

-- B. Impute MODE (most frequent value) for missing values

SET @mode_tenure = (
    SELECT Tenure FROM customer_churn 
    WHERE Tenure IS NOT NULL 
    GROUP BY Tenure ORDER BY COUNT(*) DESC LIMIT 1
);
SET @mode_coupon = (
    SELECT CouponUsed FROM customer_churn 
    WHERE CouponUsed IS NOT NULL 
    GROUP BY CouponUsed ORDER BY COUNT(*) DESC LIMIT 1
);
SET @mode_orders = (
    SELECT OrderCount FROM customer_churn 
    WHERE OrderCount IS NOT NULL 
    GROUP BY OrderCount ORDER BY COUNT(*) DESC LIMIT 1
);

UPDATE customer_churn SET Tenure = @mode_tenure WHERE Tenure IS NULL;
UPDATE customer_churn SET CouponUsed = @mode_coupon WHERE CouponUsed IS NULL;
UPDATE customer_churn SET OrderCount = @mode_orders WHERE OrderCount IS NULL;

-- C. Handle outliers in WarehouseToHome (> 100)

DELETE FROM customer_churn
WHERE WarehouseToHome > 100;

-- D. Dealing with Inconsistencies

UPDATE customer_churn
SET PreferredLoginDevice = 'Mobile Phone'
WHERE PreferredLoginDevice = 'Phone';

UPDATE customer_churn
SET PreferedOrderCat = 'Mobile Phone'
WHERE PreferedOrderCat = 'Mobile';

UPDATE customer_churn
SET PreferredPaymentMode = 'Cash on Delivery'
WHERE PreferredPaymentMode = 'COD';

UPDATE customer_churn
SET PreferredPaymentMode = 'Credit Card'
WHERE PreferredPaymentMode = 'CC';

 2. DATA TRANSFORMATION
 
 -- A. Column Renaming (MySQL 8.0+)
 
ALTER TABLE customer_churn RENAME COLUMN PreferedOrderCat TO PreferredOrderCat;
ALTER TABLE customer_churn RENAME COLUMN HourSpendOnApp TO HoursSpentOnApp;

-- B. Creating New Columns

ALTER TABLE customer_churn ADD COLUMN ComplaintReceived VARCHAR(5);
UPDATE customer_churn
SET ComplaintReceived = CASE 
    WHEN Complain = 1 THEN 'Yes' 
    ELSE 'No' 
END;

ALTER TABLE customer_churn ADD COLUMN ChurnStatus VARCHAR(10);
UPDATE customer_churn
SET ChurnStatus = CASE 
    WHEN Churn = 1 THEN 'Churned' 
    ELSE 'Active' 
END;

-- C. Column Dropping

ALTER TABLE customer_churn DROP COLUMN Churn;

-- 3. DATA EXPLORATION & ANALYSIS

-- 1. Count of churned and active customers

SELECT ChurnStatus, COUNT(*) AS CustomerCount
FROM customer_churn
GROUP BY ChurnStatus;

-- 2. Average tenure and total cashback amount of churned customers

SELECT 
    ROUND(AVG(Tenure), 2) AS AvgTenure,
    ROUND(SUM(CashbackAmount), 2) AS TotalCashback
FROM customer_churn
WHERE ChurnStatus = 'Churned';

-- 3. Percentage of churned customers who complained

SELECT 
    ROUND(
        (SUM(CASE WHEN ComplaintReceived = 'Yes' THEN 1 ELSE 0 END) * 100.0) / COUNT(*), 
        2
    ) AS ChurnedComplainedPercentage
FROM customer_churn
WHERE ChurnStatus = 'Churned';

-- 4. City tier with the highest number of churned customers preferring 'Laptop & Accessory'

SELECT CityTier, COUNT(*) AS ChurnedCount
FROM customer_churn
WHERE ChurnStatus = 'Churned' 
  AND PreferredOrderCat = 'Laptop & Accessory'
GROUP BY CityTier
ORDER BY ChurnedCount DESC
LIMIT 1;

-- 5. Most preferred payment mode among active customers

SELECT PreferredPaymentMode, COUNT(*) AS UsageCount
FROM customer_churn
WHERE ChurnStatus = 'Active'
GROUP BY PreferredPaymentMode
ORDER BY UsageCount DESC
LIMIT 1;

-- 6. Total order amount hike from last year for single customers preferring mobile phones

SELECT SUM(OrderAmountHikeFromlastYear) AS TotalOrderAmountHike
FROM customer_churn
WHERE MaritalStatus = 'Single' 
  AND PreferredOrderCat = 'Mobile Phone';

-- 7. Average number of devices registered among customers using UPI

SELECT ROUND(AVG(NumberOfDeviceRegistered), 2) AS AvgDevicesRegistered
FROM customer_churn
WHERE PreferredPaymentMode = 'UPI';

-- 8. City tier with the highest number of customers

SELECT CityTier, COUNT(*) AS TotalCustomers
FROM customer_churn
GROUP BY CityTier
ORDER BY TotalCustomers DESC
LIMIT 1;

-- 9. Gender that utilized the highest number of coupons

SELECT Gender, SUM(CouponUsed) AS TotalCouponsUsed
FROM customer_churn
GROUP BY Gender
ORDER BY TotalCouponsUsed DESC
LIMIT 1;

-- 10. Number of customers and max hours spent on app in each preferred order category

SELECT 
    PreferredOrderCat, 
    COUNT(*) AS CustomerCount, 
    MAX(HoursSpentOnApp) AS MaxHoursSpent
FROM customer_churn
GROUP BY PreferredOrderCat;

-- 11. Total order count for credit card users with the maximum satisfaction score

SELECT SUM(OrderCount) AS TotalOrderCount
FROM customer_churn
WHERE PreferredPaymentMode = 'Credit Card'
  AND SatisfactionScore = (SELECT MAX(SatisfactionScore) FROM customer_churn);

-- 12. Average satisfaction score of customers who have complained

SELECT ROUND(AVG(SatisfactionScore), 2) AS AvgSatisfactionScore
FROM customer_churn
WHERE ComplaintReceived = 'Yes';

-- 13. Preferred order category among customers who used more than 5 coupons

SELECT DISTINCT PreferredOrderCat
FROM customer_churn
WHERE CouponUsed > 5;

-- 14. Top 3 preferred order categories with the highest average cashback amount

SELECT 
    PreferredOrderCat, 
    ROUND(AVG(CashbackAmount), 2) AS AvgCashback
FROM customer_churn
GROUP BY PreferredOrderCat
ORDER BY AvgCashback DESC
LIMIT 3;

-- 15. Preferred payment modes of customers with average tenure = 10 and > 500 orders

SELECT 
    PreferredPaymentMode, 
    AVG(Tenure) AS AvgTenure, 
    SUM(OrderCount) AS TotalOrders
FROM customer_churn
GROUP BY PreferredPaymentMode
HAVING ROUND(AVG(Tenure)) = 10 AND SUM(OrderCount) > 500;

-- 16. Distance category and churn status breakdown

SELECT 
    CASE 
        WHEN WarehouseToHome <= 5 THEN 'Very Close Distance'
        WHEN WarehouseToHome <= 10 THEN 'Close Distance'
        WHEN WarehouseToHome <= 15 THEN 'Moderate Distance'
        ELSE 'Far Distance'
    END AS DistanceCategory,
    ChurnStatus,
    COUNT(*) AS CustomerCount
FROM customer_churn
GROUP BY DistanceCategory, ChurnStatus
ORDER BY DistanceCategory, ChurnStatus;

-- 17. Married, City Tier-1 customers with order count above average

SELECT *
FROM customer_churn
WHERE MaritalStatus = 'Married'
  AND CityTier = 1
  AND OrderCount > (SELECT AVG(OrderCount) FROM customer_churn);

-- 18(a). Create customer_returns table and insert data

CREATE TABLE customer_returns (
    ReturnID INT PRIMARY KEY,
    CustomerID INT,
    ReturnDate DATE,
    RefundAmount DECIMAL(10, 2)
);

INSERT INTO customer_returns (ReturnID, CustomerID, ReturnDate, RefundAmount) VALUES
(1001, 50022, '2023-01-01', 2130),
(1002, 50316, '2023-01-23', 2000),
(1003, 51099, '2023-02-14', 2290),
(1004, 52321, '2023-03-08', 2510),
(1005, 52928, '2023-03-20', 3000),
(1006, 53749, '2023-04-17', 1740),
(1007, 54206, '2023-04-21', 3250),
(1008, 54838, '2023-04-30', 1990);

-- 18(b). Return details + customer details for churned customers who complained

SELECT r.*, c.*
FROM customer_returns r
INNER JOIN customer_churn c ON r.CustomerID = c.CustomerID
WHERE c.ChurnStatus = 'Churned' 
  AND c.ComplaintReceived = 'Yes';
SET SQL_SAFE_UPDATES = 1;