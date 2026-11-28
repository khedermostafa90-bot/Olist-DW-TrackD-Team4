USE OlistDW_Project;
GO

-- 1. OLAP ROLL-UP
SELECT d.Year, d.Quarter, d.Month, COUNT(f.OrderID) AS TotalItems, SUM(f.ItemSalesAmount) AS TotalSales
FROM dw.FactSales f WITH (NOLOCK)
JOIN dw.DimDate d WITH (NOLOCK) ON f.PurchaseDateKey = d.DateKey
WHERE f.IsTestData = 0
GROUP BY ROLLUP (d.Year, d.Quarter, d.Month)
ORDER BY d.Year, d.Quarter, d.Month;

-- 2. OLAP SLICE (Year = 2017)
SELECT TOP 10 p.CategoryEnglishLabel, COUNT(f.OrderID) AS Items2017, SUM(f.ItemSalesAmount) AS Sales2017
FROM dw.FactSales f WITH (NOLOCK)
JOIN dw.DimDate d WITH (NOLOCK) ON f.PurchaseDateKey = d.DateKey
JOIN dw.DimProduct p WITH (NOLOCK) ON f.ProductKey = p.ProductKey
WHERE f.IsTestData = 0 AND d.Year = 2017
GROUP BY p.CategoryEnglishLabel
ORDER BY Sales2017 DESC;

-- 3. OLAP DICE (SP, RJ, MG in Q4 2017)
SELECT TOP 10 dl.State, p.CategoryEnglishLabel, SUM(f.ItemSalesAmount) AS Q4_2017_Sales
FROM dw.FactSales f WITH (NOLOCK)
JOIN dw.DimDate d WITH (NOLOCK) ON f.PurchaseDateKey = d.DateKey
JOIN dw.DimDeliveryLocation dl WITH (NOLOCK) ON f.DeliveryLocationKey = dl.DeliveryLocationKey
JOIN dw.DimProduct p WITH (NOLOCK) ON f.ProductKey = p.ProductKey
WHERE f.IsTestData = 0 AND d.Year = 2017 AND d.Quarter = 4 AND dl.State IN ('SP', 'RJ', 'MG')
GROUP BY dl.State, p.CategoryEnglishLabel
ORDER BY dl.State, Q4_2017_Sales DESC;

-- 4. OLAP PIVOT (2017 vs 2018 by Quarter)
SELECT 
    d.Year,
    SUM(CASE WHEN d.Quarter = 1 THEN f.ItemSalesAmount ELSE 0 END) AS Q1,
    SUM(CASE WHEN d.Quarter = 2 THEN f.ItemSalesAmount ELSE 0 END) AS Q2,
    SUM(CASE WHEN d.Quarter = 3 THEN f.ItemSalesAmount ELSE 0 END) AS Q3,
    SUM(CASE WHEN d.Quarter = 4 THEN f.ItemSalesAmount ELSE 0 END) AS Q4
FROM dw.FactSales f WITH (NOLOCK)
JOIN dw.DimDate d WITH (NOLOCK) ON f.PurchaseDateKey = d.DateKey
WHERE f.IsTestData = 0
GROUP BY d.Year
ORDER BY d.Year;