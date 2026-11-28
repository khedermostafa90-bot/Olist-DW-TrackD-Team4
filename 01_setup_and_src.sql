USE master;
GO
DROP DATABASE IF EXISTS OlistDW_Project;
GO
CREATE DATABASE OlistDW_Project;
GO
USE OlistDW_Project;
GO

-- 1. Create Required Schemas
CREATE SCHEMA src;
GO
CREATE SCHEMA stg;
GO
CREATE SCHEMA dw;
GO
CREATE SCHEMA sf;
GO
CREATE SCHEMA mart;
GO
CREATE SCHEMA etl;
GO

-- 2. Copy Raw Data from Olist_BI into src schema (Unchanged Source Layer)
SELECT * INTO src.olist_customers FROM Olist_BI.dbo.olist_customers;
SELECT * INTO src.olist_sellers FROM Olist_BI.dbo.olist_sellers;
SELECT * INTO src.olist_products FROM Olist_BI.dbo.olist_products;
SELECT * INTO src.product_category_name_translation FROM Olist_BI.dbo.product_category_name_translation;
SELECT * INTO src.olist_orders FROM Olist_BI.dbo.olist_orders;
SELECT * INTO src.olist_order_items FROM Olist_BI.dbo.olist_order_items;
SELECT * INTO src.olist_order_payments FROM Olist_BI.dbo.olist_order_payments;
SELECT * INTO src.olist_order_reviews FROM Olist_BI.dbo.olist_order_reviews;
GO

-- 3. Create ETL Control & Audit Tables
CREATE TABLE etl.LoadLog (
    RunID INT IDENTITY(1,1) PRIMARY KEY,
    BatchID VARCHAR(20) NOT NULL,
    StartTime DATETIME2 NOT NULL DEFAULT SYSDATETIME(),
    EndTime DATETIME2 NULL,
    Status VARCHAR(20) NOT NULL,
    RowsInserted INT DEFAULT 0,
    RowsUpdated INT DEFAULT 0,
    RowsRejected INT DEFAULT 0,
    ErrorMessage NVARCHAR(MAX) NULL
);

CREATE TABLE etl.BatchWatermark (
    ID INT PRIMARY KEY CHECK (ID = 1),
    LastSuccessfulBatch VARCHAR(20) NULL,
    UpdatedAt DATETIME2 DEFAULT SYSDATETIME()
);
INSERT INTO etl.BatchWatermark (ID, LastSuccessfulBatch) VALUES (1, NULL);

CREATE TABLE etl.RejectedRecords (
    RejectID INT IDENTITY(1,1) PRIMARY KEY,
    BatchID VARCHAR(20),
    TableName VARCHAR(50),
    SourceKey VARCHAR(100),
    RejectReason VARCHAR(255),
    RejectedAt DATETIME2 DEFAULT SYSDATETIME()
);
GO

-- 4. Create Staging Tables (stg) with BatchID and ChangeSeq
CREATE TABLE stg.Orders (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    order_id VARCHAR(64),
    customer_id VARCHAR(64),
    order_status VARCHAR(30),
    order_purchase_timestamp DATETIME2,
    order_approved_at DATETIME2,
    order_delivered_carrier_date DATETIME2,
    order_delivered_customer_date DATETIME2,
    order_estimated_delivery_date DATETIME2,
    IsTestData BIT DEFAULT 0
);

CREATE TABLE stg.OrderItems (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    order_id VARCHAR(64),
    order_item_id INT,
    product_id VARCHAR(64),
    seller_id VARCHAR(64),
    shipping_limit_date DATETIME2,
    price DECIMAL(18,2),
    freight_value DECIMAL(18,2),
    IsTestData BIT DEFAULT 0
);

CREATE TABLE stg.Customers (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    customer_id VARCHAR(64),
    customer_unique_id VARCHAR(64),
    customer_zip_code_prefix VARCHAR(10),
    customer_city VARCHAR(100),
    customer_state VARCHAR(5),
    IsTestData BIT DEFAULT 0
);

CREATE TABLE stg.Products (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    product_id VARCHAR(64),
    product_category_name VARCHAR(100),
    category_english_override VARCHAR(100) NULL,
    product_weight_g INT,
    product_length_cm INT,
    product_height_cm INT,
    product_width_cm INT,
    IsTestData BIT DEFAULT 0
);

CREATE TABLE stg.Sellers (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    seller_id VARCHAR(64),
    seller_city VARCHAR(100),
    seller_state VARCHAR(5),
    OriginalSellerState VARCHAR(5),
    EffectiveFrom DATETIME2,
    IsTestData BIT DEFAULT 0
);

CREATE TABLE stg.Payments (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    order_id VARCHAR(64),
    payment_sequential INT,
    payment_type VARCHAR(30),
    payment_installments INT,
    payment_value DECIMAL(18,2),
    IsTestData BIT DEFAULT 0
);

CREATE TABLE stg.Reviews (
    BatchID VARCHAR(20),
    ChangeSeq INT,
    review_id VARCHAR(64),
    order_id VARCHAR(64),
    review_score INT,
    review_creation_date DATETIME2,
    review_answer_timestamp DATETIME2,
    IsTestData BIT DEFAULT 0
);
GO

SELECT 'Setup Complete' AS Status, (SELECT COUNT(*) FROM src.olist_orders) AS SrcOrdersCount;