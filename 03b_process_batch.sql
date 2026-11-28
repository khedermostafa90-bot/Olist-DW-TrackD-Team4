USE OlistDW_Project;
GO

CREATE INDEX IX_src_cust_id ON src.olist_customers(customer_id) INCLUDE (customer_unique_id);
CREATE INDEX IX_dw_cust_biz ON dw.DimCustomer(BusinessCustomerID);
GO

CREATE OR ALTER PROCEDURE etl.usp_ProcessBatch
    @BatchID VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @RunID INT, @RowsIns INT = 0, @RowsRej INT = 0;

    INSERT INTO etl.LoadLog (BatchID, Status) VALUES (@BatchID, 'RUNNING');
    SET @RunID = SCOPE_IDENTITY();

    BEGIN TRY
        BEGIN TRANSACTION;

        EXEC etl.usp_LoadDimensions @BatchID;

        INSERT INTO etl.RejectedRecords (BatchID, TableName, SourceKey, RejectReason)
        SELECT 
            @BatchID,
            'stg.OrderItems',
            oi.order_id + '-' + CAST(oi.order_item_id AS VARCHAR),
            'Invalid amount or missing parent order'
        FROM stg.OrderItems oi
        LEFT JOIN stg.Orders o ON oi.order_id = o.order_id AND o.BatchID = @BatchID
        WHERE oi.BatchID = @BatchID AND (o.order_id IS NULL OR oi.price IS NULL OR oi.price < 0);
        SET @RowsRej = @@ROWCOUNT;

        SELECT 
            oi.order_id AS OrderID,
            oi.order_item_id AS OrderItemID,
            CAST(FORMAT(o.order_purchase_timestamp, 'yyyyMMdd') AS INT) AS PurchaseDateKey,
            COALESCE(dp.ProductKey, 0) AS ProductKey,
            COALESCE(dc.CustomerKey, 0) AS CustomerKey,
            COALESCE(ds.SellerKey, 0) AS SellerKey,
            COALESCE(dl.DeliveryLocationKey, 0) AS DeliveryLocationKey,
            oi.price AS ItemSalesAmount,
            oi.freight_value AS FreightAmount,
            oi.IsTestData
        INTO #StagedSales
        FROM stg.OrderItems oi
        JOIN stg.Orders o ON oi.order_id = o.order_id AND o.BatchID = @BatchID
        LEFT JOIN dw.DimProduct dp ON oi.product_id = dp.ProductID
        LEFT JOIN stg.Customers sc ON o.customer_id = sc.customer_id AND sc.BatchID = @BatchID
        LEFT JOIN dw.DimCustomer dc ON LTRIM(RTRIM(sc.customer_unique_id)) = dc.BusinessCustomerID
        LEFT JOIN dw.DimDeliveryLocation dl ON LOWER(LTRIM(RTRIM(sc.customer_city))) = dl.City AND UPPER(LTRIM(RTRIM(sc.customer_state))) = dl.State
        LEFT JOIN dw.DimSeller ds ON oi.seller_id = ds.SellerID AND ds.ValidFrom <= o.order_purchase_timestamp AND o.order_purchase_timestamp < ds.ValidTo
        WHERE oi.BatchID = @BatchID
          AND o.order_status = 'delivered'
          AND oi.price >= 0;

        UPDATE tgt
        SET tgt.ItemSalesAmount = srcS.ItemSalesAmount,
            tgt.FreightAmount = srcS.FreightAmount,
            tgt.BatchID = @BatchID,
            tgt.LoadedAt = SYSDATETIME()
        FROM dw.FactSales tgt
        JOIN #StagedSales srcS ON tgt.OrderID = srcS.OrderID AND tgt.OrderItemID = srcS.OrderItemID
        WHERE tgt.ItemSalesAmount <> srcS.ItemSalesAmount OR tgt.FreightAmount <> srcS.FreightAmount;

        INSERT INTO dw.FactSales (
            OrderID, OrderItemID, PurchaseDateKey, ProductKey,
            CustomerKey, SellerKey, DeliveryLocationKey,
            ItemSalesAmount, FreightAmount, Quantity, IsTestData, BatchID
        )
        SELECT 
            srcS.OrderID, srcS.OrderItemID, srcS.PurchaseDateKey, srcS.ProductKey,
            srcS.CustomerKey, srcS.SellerKey, srcS.DeliveryLocationKey,
            srcS.ItemSalesAmount, srcS.FreightAmount, 1, srcS.IsTestData, @BatchID
        FROM #StagedSales srcS
        WHERE NOT EXISTS (
            SELECT 1 FROM dw.FactSales tgt WHERE tgt.OrderID = srcS.OrderID AND tgt.OrderItemID = srcS.OrderItemID
        );

        SET @RowsIns = @@ROWCOUNT;
        DROP TABLE #StagedSales;

        SELECT DISTINCT OrderID INTO #AffectedOrders FROM dw.FactSales WHERE BatchID = @BatchID;

        DELETE bp FROM dw.BridgeOrderProduct bp JOIN #AffectedOrders ao ON bp.OrderID = ao.OrderID;
        DELETE fb FROM dw.FactOrderBasket fb JOIN #AffectedOrders ao ON fb.OrderID = ao.OrderID;

        INSERT INTO dw.FactOrderBasket (
            OrderID, PurchaseDateKey, CustomerKey, DeliveryLocationKey,
            IsTestData, SalesAmount, FreightAmount, ItemCount,
            DistinctProductCount, DistinctCategoryCount, DistinctSellerCount, BatchID
        )
        SELECT 
            f.OrderID,
            MIN(f.PurchaseDateKey),
            MIN(f.CustomerKey),
            MIN(f.DeliveryLocationKey),
            MAX(CAST(f.IsTestData AS INT)),
            SUM(f.ItemSalesAmount),
            SUM(f.FreightAmount),
            SUM(f.Quantity),
            COUNT(DISTINCT f.ProductKey),
            COUNT(DISTINCT dp.CategoryCode),
            COUNT(DISTINCT ds.SellerID),
            @BatchID
        FROM dw.FactSales f
        JOIN #AffectedOrders ao ON f.OrderID = ao.OrderID
        JOIN dw.DimProduct dp ON f.ProductKey = dp.ProductKey
        JOIN dw.DimSeller ds ON f.SellerKey = ds.SellerKey
        GROUP BY f.OrderID;

        INSERT INTO dw.BridgeOrderProduct (OrderID, ProductKey, ItemCount, IsTestData)
        SELECT 
            f.OrderID,
            f.ProductKey,
            SUM(f.Quantity),
            MAX(CAST(f.IsTestData AS INT))
        FROM dw.FactSales f
        JOIN #AffectedOrders ao ON f.OrderID = ao.OrderID
        GROUP BY f.OrderID, f.ProductKey;

        DROP TABLE #AffectedOrders;

        UPDATE etl.LoadLog 
        SET EndTime = SYSDATETIME(), Status = 'SUCCESS', RowsInserted = @RowsIns, RowsRejected = @RowsRej 
        WHERE RunID = @RunID;

        UPDATE etl.BatchWatermark SET LastSuccessfulBatch = @BatchID, UpdatedAt = SYSDATETIME() WHERE ID = 1;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
        UPDATE etl.LoadLog SET EndTime = SYSDATETIME(), Status = 'FAILED', ErrorMessage = ERROR_MESSAGE() WHERE RunID = @RunID;
        THROW;
    END CATCH
END;
GO