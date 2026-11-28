USE OlistDW_Project;
GO

CREATE OR ALTER PROCEDURE etl.usp_LoadDimensions
    @BatchID VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dw.DimCustomer (BusinessCustomerID)
    SELECT DISTINCT LTRIM(RTRIM(customer_unique_id))
    FROM stg.Customers c
    WHERE c.BatchID = @BatchID
      AND c.customer_unique_id IS NOT NULL
      AND NOT EXISTS (
          SELECT 1 FROM dw.DimCustomer dc
          WHERE dc.BusinessCustomerID = LTRIM(RTRIM(c.customer_unique_id))
      );

    INSERT INTO dw.DimDeliveryLocation (City, State)
    SELECT DISTINCT LOWER(LTRIM(RTRIM(customer_city))), UPPER(LTRIM(RTRIM(customer_state)))
    FROM stg.Customers c
    WHERE c.BatchID = @BatchID
      AND c.customer_city IS NOT NULL AND c.customer_state IS NOT NULL
      AND NOT EXISTS (
          SELECT 1 FROM dw.DimDeliveryLocation dl 
          WHERE dl.City = LOWER(LTRIM(RTRIM(c.customer_city))) 
            AND dl.State = UPPER(LTRIM(RTRIM(c.customer_state)))
      );

    SELECT DISTINCT
        p.product_id,
        COALESCE(NULLIF(LTRIM(RTRIM(p.product_category_name)), ''), 'unknown') AS cat_code,
        COALESCE(
            p.category_english_override,
            t.product_category_name_english,
            NULLIF(LTRIM(RTRIM(p.product_category_name)), ''),
            'Unknown'
        ) AS cat_en,
        p.product_weight_g,
        p.product_length_cm,
        p.product_height_cm,
        p.product_width_cm
    INTO #CleanProd
    FROM stg.Products p
    LEFT JOIN src.product_category_name_translation t
        ON LTRIM(RTRIM(p.product_category_name)) = LTRIM(RTRIM(t.product_category_name))
    WHERE p.BatchID = @BatchID AND p.product_id IS NOT NULL;

    UPDATE tgt
    SET tgt.CategoryEnglishLabel = srcP.cat_en
    FROM dw.DimProduct tgt
    JOIN #CleanProd srcP ON tgt.ProductID = srcP.product_id
    WHERE ISNULL(tgt.CategoryEnglishLabel, '') <> ISNULL(srcP.cat_en, '');

    INSERT INTO dw.DimProduct (
        ProductID, CategoryCode, CategoryEnglishLabel,
        WeightG, LengthCM, HeightCM, WidthCM
    )
    SELECT 
        srcP.product_id, srcP.cat_code, srcP.cat_en,
        srcP.product_weight_g, srcP.product_length_cm, srcP.product_height_cm, srcP.product_width_cm
    FROM #CleanProd srcP
    WHERE NOT EXISTS (
        SELECT 1 FROM dw.DimProduct tgt WHERE tgt.ProductID = srcP.product_id
    );

    DROP TABLE #CleanProd;

    UPDATE tgt
    SET tgt.CategoryEnglishLabel = dp.CategoryEnglishLabel
    FROM sf.DimCategory tgt
    JOIN dw.DimProduct dp ON tgt.CategoryCode = dp.CategoryCode
    WHERE tgt.CategoryEnglishLabel <> dp.CategoryEnglishLabel;

    INSERT INTO sf.DimCategory (CategoryCode, CategoryEnglishLabel)
    SELECT DISTINCT CategoryCode, CategoryEnglishLabel
    FROM dw.DimProduct dp
    WHERE dp.ProductKey > 0
      AND NOT EXISTS (
          SELECT 1 FROM sf.DimCategory sc WHERE sc.CategoryCode = dp.CategoryCode
      );

    UPDATE tgt
    SET tgt.CategoryKey = sc.CategoryKey
    FROM sf.DimProduct tgt
    JOIN dw.DimProduct dp ON tgt.ProductKey = dp.ProductKey
    JOIN sf.DimCategory sc ON dp.CategoryCode = sc.CategoryCode
    WHERE tgt.CategoryKey <> sc.CategoryKey;

    INSERT INTO sf.DimProduct (
        ProductKey, ProductID, CategoryKey,
        WeightG, LengthCM, HeightCM, WidthCM
    )
    SELECT 
        dp.ProductKey, dp.ProductID, sc.CategoryKey,
        dp.WeightG, dp.LengthCM, dp.HeightCM, dp.WidthCM
    FROM dw.DimProduct dp
    JOIN sf.DimCategory sc ON dp.CategoryCode = sc.CategoryCode
    WHERE dp.ProductKey > 0
      AND NOT EXISTS (
          SELECT 1 FROM sf.DimProduct sp WHERE sp.ProductKey = dp.ProductKey
      );

    INSERT INTO etl.RejectedRecords (BatchID, TableName, SourceKey, RejectReason)
    SELECT 
        @BatchID, 'dw.DimSeller', s.seller_id,
        'SCD Type 0: Attempt to overwrite OriginalSellerState ignored'
    FROM stg.Sellers s
    JOIN dw.DimSeller ds ON s.seller_id = ds.SellerID AND ds.IsCurrent = 1
    WHERE s.BatchID = @BatchID
      AND UPPER(LTRIM(RTRIM(s.OriginalSellerState))) <> ds.OriginalSellerState;

    UPDATE ds
    SET ds.ValidTo = s.EffectiveFrom,
        ds.IsCurrent = 0
    FROM dw.DimSeller ds
    JOIN stg.Sellers s ON ds.SellerID = s.seller_id
    WHERE s.BatchID = @BatchID
      AND ds.IsCurrent = 1
      AND ds.ValidFrom < s.EffectiveFrom
      AND (
          LOWER(LTRIM(RTRIM(ds.City))) <> LOWER(LTRIM(RTRIM(s.seller_city)))
          OR UPPER(LTRIM(RTRIM(ds.State))) <> UPPER(LTRIM(RTRIM(s.seller_state)))
      );

    INSERT INTO dw.DimSeller (
        SellerID, City, State, OriginalSellerState,
        ValidFrom, ValidTo, IsCurrent
    )
    SELECT DISTINCT
        s.seller_id,
        LOWER(LTRIM(RTRIM(s.seller_city))),
        UPPER(LTRIM(RTRIM(s.seller_state))),
        COALESCE(
            (SELECT TOP 1 OriginalSellerState FROM dw.DimSeller old WHERE old.SellerID = s.seller_id ORDER BY ValidFrom ASC),
            UPPER(LTRIM(RTRIM(s.OriginalSellerState)))
        ),
        s.EffectiveFrom,
        '9999-12-31 00:00:00',
        1
    FROM stg.Sellers s
    WHERE s.BatchID = @BatchID
      AND NOT EXISTS (
          SELECT 1 FROM dw.DimSeller ds WHERE ds.SellerID = s.seller_id AND ds.IsCurrent = 1
      );
END;
GO