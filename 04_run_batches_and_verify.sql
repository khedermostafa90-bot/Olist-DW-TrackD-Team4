USE OlistDW_Project;
GO

EXEC etl.usp_StageBatch 'B1';
EXEC etl.usp_ProcessBatch 'B1';
GO

EXEC etl.usp_StageBatch 'B2';
EXEC etl.usp_ProcessBatch 'B2';
GO

EXEC etl.usp_StageBatch 'B3';
EXEC etl.usp_ProcessBatch 'B3';
GO

EXEC etl.usp_ProcessBatch 'B3';
GO

SELECT RunID, BatchID, Status, RowsInserted, RowsRejected, StartTime, EndTime
FROM etl.LoadLog
ORDER BY RunID;

SELECT IsTestData, COUNT(*) AS FactSalesRows, SUM(ItemSalesAmount) AS TotalSales, SUM(FreightAmount) AS TotalFreight
FROM dw.FactSales
GROUP BY IsTestData;

SELECT SellerKey, SellerID, City, State, OriginalSellerState, ValidFrom, ValidTo, IsCurrent
FROM dw.DimSeller
WHERE SellerID = 'LAB_SELLER_01'
ORDER BY ValidFrom;

SELECT dp.ProductKey, dp.ProductID, dp.CategoryCode, dp.CategoryEnglishLabel, sc.CategoryEnglishLabel AS SnowflakeLabel
FROM dw.DimProduct dp
JOIN sf.DimProduct sp ON dp.ProductKey = sp.ProductKey
JOIN sf.DimCategory sc ON sp.CategoryKey = sc.CategoryKey
WHERE dp.ProductID LIKE 'LAB_PRODUCT%';

SELECT 
    f.OrderID, f.OrderItemID, f.PurchaseDateKey,
    dp.ProductID, ds.SellerKey, ds.State AS SellerStateAtPurchase, ds.OriginalSellerState,
    f.ItemSalesAmount, f.FreightAmount, f.BatchID
FROM dw.FactSales f
JOIN dw.DimProduct dp ON f.ProductKey = dp.ProductKey
JOIN dw.DimSeller ds ON f.SellerKey = ds.SellerKey
WHERE f.IsTestData = 1
ORDER BY f.OrderID;