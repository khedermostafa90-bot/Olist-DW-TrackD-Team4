USE OlistDW_Project;
GO

CREATE TABLE dw.DimDate (
    DateKey INT PRIMARY KEY,
    DateValue DATE NULL,
    Day INT NULL,
    Month INT NULL,
    Quarter INT NULL,
    Year INT NULL,
    MonthStartDate DATE NULL
);
INSERT INTO dw.DimDate VALUES (0, NULL, NULL, NULL, NULL, NULL, NULL);

WITH Dates AS (
    SELECT CAST('2016-01-01' AS DATE) AS d
    UNION ALL
    SELECT DATEADD(DAY, 1, d) FROM Dates WHERE d < '2019-12-31'
)
INSERT INTO dw.DimDate (DateKey, DateValue, Day, Month, Quarter, Year, MonthStartDate)
SELECT 
    CAST(FORMAT(d, 'yyyyMMdd') AS INT),
    d,
    DAY(d),
    MONTH(d),
    DATEPART(QUARTER, d),
    YEAR(d),
    DATEFROMPARTS(YEAR(d), MONTH(d), 1)
FROM Dates
OPTION (MAXRECURSION 2000);
GO

CREATE TABLE dw.DimProduct (
    ProductKey INT IDENTITY(1,1) PRIMARY KEY,
    ProductID VARCHAR(64) NOT NULL UNIQUE,
    CategoryCode VARCHAR(100) NULL,
    CategoryEnglishLabel VARCHAR(100) NULL,
    WeightG INT NULL,
    LengthCM INT NULL,
    HeightCM INT NULL,
    WidthCM INT NULL
);
SET IDENTITY_INSERT dw.DimProduct ON;
INSERT INTO dw.DimProduct (ProductKey, ProductID, CategoryCode, CategoryEnglishLabel)
VALUES (0, 'UNKNOWN', 'unknown', 'Unknown');
SET IDENTITY_INSERT dw.DimProduct OFF;
GO

CREATE TABLE dw.DimCustomer (
    CustomerKey INT IDENTITY(1,1) PRIMARY KEY,
    BusinessCustomerID VARCHAR(64) NOT NULL UNIQUE
);
SET IDENTITY_INSERT dw.DimCustomer ON;
INSERT INTO dw.DimCustomer (CustomerKey, BusinessCustomerID) VALUES (0, 'UNKNOWN');
SET IDENTITY_INSERT dw.DimCustomer OFF;
GO

CREATE TABLE dw.DimSeller (
    SellerKey INT IDENTITY(1,1) PRIMARY KEY,
    SellerID VARCHAR(64) NOT NULL,
    City VARCHAR(100) NULL,
    State VARCHAR(5) NULL,
    OriginalSellerState VARCHAR(5) NULL,
    ValidFrom DATETIME2 NOT NULL,
    ValidTo DATETIME2 NOT NULL,
    IsCurrent BIT NOT NULL,
    CONSTRAINT CK_DimSeller_ValidPeriod CHECK (ValidFrom < ValidTo)
);
CREATE UNIQUE INDEX UX_DimSeller_Current ON dw.DimSeller(SellerID) WHERE IsCurrent = 1;
SET IDENTITY_INSERT dw.DimSeller ON;
INSERT INTO dw.DimSeller (SellerKey, SellerID, City, State, OriginalSellerState, ValidFrom, ValidTo, IsCurrent)
VALUES (0, 'UNKNOWN', 'unknown', 'NA', 'NA', '1900-01-01', '9999-12-31', 1);
SET IDENTITY_INSERT dw.DimSeller OFF;
GO

CREATE TABLE dw.DimDeliveryLocation (
    DeliveryLocationKey INT IDENTITY(1,1) PRIMARY KEY,
    City VARCHAR(100) NOT NULL,
    State VARCHAR(5) NOT NULL,
    CONSTRAINT UQ_DimDeliveryLocation UNIQUE (City, State)
);
SET IDENTITY_INSERT dw.DimDeliveryLocation ON;
INSERT INTO dw.DimDeliveryLocation (DeliveryLocationKey, City, State) VALUES (0, 'unknown', 'NA');
SET IDENTITY_INSERT dw.DimDeliveryLocation OFF;
GO

CREATE TABLE dw.FactSales (
    SalesKey BIGINT IDENTITY(1,1) PRIMARY KEY,
    OrderID VARCHAR(64) NOT NULL,
    OrderItemID INT NOT NULL,
    PurchaseDateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    ProductKey INT NOT NULL REFERENCES dw.DimProduct(ProductKey),
    CustomerKey INT NOT NULL REFERENCES dw.DimCustomer(CustomerKey),
    SellerKey INT NOT NULL REFERENCES dw.DimSeller(SellerKey),
    DeliveryLocationKey INT NOT NULL REFERENCES dw.DimDeliveryLocation(DeliveryLocationKey),
    ItemSalesAmount DECIMAL(18,2) NOT NULL,
    FreightAmount DECIMAL(18,2) NOT NULL,
    Quantity INT NOT NULL DEFAULT 1,
    IsTestData BIT NOT NULL DEFAULT 0,
    BatchID VARCHAR(20) NOT NULL,
    LoadedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT UQ_FactSales_SourcePair UNIQUE (OrderID, OrderItemID)
);
GO

CREATE TABLE sf.DimCategory (
    CategoryKey INT IDENTITY(1,1) PRIMARY KEY,
    CategoryCode VARCHAR(100) NOT NULL UNIQUE,
    CategoryEnglishLabel VARCHAR(100) NOT NULL
);
SET IDENTITY_INSERT sf.DimCategory ON;
INSERT INTO sf.DimCategory (CategoryKey, CategoryCode, CategoryEnglishLabel) VALUES (0, 'unknown', 'Unknown');
SET IDENTITY_INSERT sf.DimCategory OFF;

CREATE TABLE sf.DimProduct (
    ProductKey INT PRIMARY KEY,
    ProductID VARCHAR(64) NOT NULL UNIQUE,
    CategoryKey INT NOT NULL REFERENCES sf.DimCategory(CategoryKey),
    WeightG INT NULL,
    LengthCM INT NULL,
    HeightCM INT NULL,
    WidthCM INT NULL
);
GO

CREATE VIEW sf.vwFactSalesSnowflake AS
SELECT 
    f.SalesKey, f.OrderID, f.OrderItemID, f.PurchaseDateKey,
    f.ProductKey, p.CategoryKey, f.CustomerKey, f.SellerKey, f.DeliveryLocationKey,
    f.ItemSalesAmount, f.FreightAmount, f.Quantity, f.IsTestData
FROM dw.FactSales f
JOIN sf.DimProduct p ON f.ProductKey = p.ProductKey;
GO

CREATE TABLE dw.FactOrderBasket (
    OrderID VARCHAR(64) PRIMARY KEY,
    PurchaseDateKey INT NOT NULL REFERENCES dw.DimDate(DateKey),
    CustomerKey INT NOT NULL REFERENCES dw.DimCustomer(CustomerKey),
    DeliveryLocationKey INT NOT NULL REFERENCES dw.DimDeliveryLocation(DeliveryLocationKey),
    IsTestData BIT NOT NULL DEFAULT 0,
    SalesAmount DECIMAL(18,2) NOT NULL,
    FreightAmount DECIMAL(18,2) NOT NULL,
    ItemCount INT NOT NULL,
    DistinctProductCount INT NOT NULL,
    DistinctCategoryCount INT NOT NULL,
    DistinctSellerCount INT NOT NULL,
    BatchID VARCHAR(20) NOT NULL,
    UpdatedAt DATETIME2 NOT NULL DEFAULT SYSDATETIME()
);

CREATE TABLE dw.BridgeOrderProduct (
    OrderID VARCHAR(64) NOT NULL REFERENCES dw.FactOrderBasket(OrderID),
    ProductKey INT NOT NULL REFERENCES dw.DimProduct(ProductKey),
    ItemCount INT NOT NULL,
    IsTestData BIT NOT NULL DEFAULT 0,
    PRIMARY KEY (OrderID, ProductKey)
);
GO

SELECT 'DW & Track D Tables Created Successfully' AS Status;