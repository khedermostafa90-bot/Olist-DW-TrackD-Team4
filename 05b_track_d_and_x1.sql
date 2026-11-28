USE OlistDW_Project;
GO

-- 1. Track D: Single-Item vs Multi-Item Baskets (Real Data Only: IsTestData = 0)
SELECT 
    CASE WHEN ItemCount = 1 THEN 'Single-Item' ELSE 'Multi-Item (2+)' END AS BasketType,
    COUNT(*) AS OrderCount,
    CAST(AVG(SalesAmount) AS DECIMAL(10,2)) AS AvgSales,
    CAST(AVG(FreightAmount) AS DECIMAL(10,2)) AS AvgFreight,
    CAST(AVG(DistinctCategoryCount * 1.0) AS DECIMAL(5,2)) AS AvgCategories
FROM dw.FactOrderBasket WITH (NOLOCK)
WHERE IsTestData = 0
GROUP BY CASE WHEN ItemCount = 1 THEN 'Single-Item' ELSE 'Multi-Item (2+)' END;

-- 2. Track D: Top 10 Co-Occurring Category Pairs (Using BridgeOrderProduct)
SELECT TOP 10
    p1.CategoryEnglishLabel AS Category1,
    p2.CategoryEnglishLabel AS Category2,
    COUNT(*) AS SharedOrders
FROM dw.FactOrderBasket fb WITH (NOLOCK)
JOIN dw.BridgeOrderProduct b1 WITH (NOLOCK) ON fb.OrderID = b1.OrderID
JOIN dw.BridgeOrderProduct b2 WITH (NOLOCK) ON b1.OrderID = b2.OrderID AND b1.ProductKey < b2.ProductKey
JOIN dw.DimProduct p1 WITH (NOLOCK) ON b1.ProductKey = p1.ProductKey
JOIN dw.DimProduct p2 WITH (NOLOCK) ON b2.ProductKey = p2.ProductKey
WHERE fb.IsTestData = 0 AND fb.DistinctProductCount > 1
GROUP BY p1.CategoryEnglishLabel, p2.CategoryEnglishLabel
ORDER BY SharedOrders DESC;

-- 3. Track D Mandatory Update Test X1 (Add 2nd item to LAB_ORDER_01)
EXEC etl.usp_StageBatch 'X1';
EXEC etl.usp_ProcessBatch 'X1';

-- 4. Verify X1 Result (Must show ItemCount=2, SalesAmount=160.00, FreightAmount=15.00)
SELECT OrderID, SalesAmount, FreightAmount, ItemCount, DistinctProductCount, DistinctCategoryCount, DistinctSellerCount, BatchID
FROM dw.FactOrderBasket
WHERE OrderID = 'LAB_ORDER_01';

SELECT b.OrderID, p.ProductID, b.ItemCount
FROM dw.BridgeOrderProduct b
JOIN dw.DimProduct p ON b.ProductKey = p.ProductKey
WHERE b.OrderID = 'LAB_ORDER_01';