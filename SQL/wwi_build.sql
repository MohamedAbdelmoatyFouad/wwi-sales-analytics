/* =====================================================================
   WWI Analytics  |  Project 2  |  Data Analyst Portfolio
   Author : Mezo
   Source : Wide World Importers  (6 CSV exports)

   ---------------------------------------------------------------------
   DATA SCOPE  (read before using any number)
   ---------------------------------------------------------------------
   1. The FactSale extract holds 26,397 invoice lines.
      Every figure in this project describes those 26,397 rows only.
   2. DimCustomer Valid From / Valid To were destroyed in the CSV export
      (Excel artifacts). The customer dimension is therefore treated as
      Type 1 (current state). Credit Limit is recoverable and is cleaned.
   3. DimCity holds 13,028 rows for 3,594 distinct city-state pairs. The
      extract contains multiple city versions, so City Key identifies a
      version, not a unique place. City-level analysis must group on
      City + State_Province, never on City Key alone.
   4. DimCustomer and DimStockItem CSVs carry a junk title row before the
      real header. FIRSTROW = 3 is a BULK INSERT option for those two
      files, not a switch implemented in this script; prefer removing the
      title rows from local copies before import.
   ===================================================================== */

IF DB_ID('WWI_Analytics') IS NULL
    CREATE DATABASE WWI_Analytics;
GO
USE WWI_Analytics;
GO

/* =====================================================================
   SECTION 1  |  STAGING  (everything lands as text, nothing can fail)
   ===================================================================== */
IF SCHEMA_ID('stg') IS NULL EXEC('CREATE SCHEMA stg');
GO

DROP TABLE IF EXISTS stg.FactSale, stg.DimCity, stg.DimCustomer,
                     stg.DimDate, stg.DimEmployee, stg.DimStockItem;
GO

CREATE TABLE stg.DimCity (
    City_Key                   nvarchar(50),
    City                       nvarchar(200),
    State_Province             nvarchar(200),
    Country                    nvarchar(200),
    Sales_Territory            nvarchar(200),
    Location                   nvarchar(400),
    Latest_Recorded_Population nvarchar(50)
);

CREATE TABLE stg.DimCustomer (
    Customer_Key     nvarchar(50),
    WWI_Customer_ID  nvarchar(50),
    Customer         nvarchar(300),
    Bill_To_Customer nvarchar(300),
    Category         nvarchar(100),
    Buying_Group     nvarchar(100),
    Primary_Contact  nvarchar(200),
    Postal_Code      nvarchar(50),
    Credit_Limit     nvarchar(100),
    Valid_From       nvarchar(100),
    Valid_To         nvarchar(400),
    Lineage_Key      nvarchar(50)
);

CREATE TABLE stg.DimDate (
    [Date]                 nvarchar(50),
    Day_Number             nvarchar(50),
    [Day]                  nvarchar(50),
    [Month]                nvarchar(50),
    Short_Month            nvarchar(50),
    Calendar_Month_Number  nvarchar(50),
    Calendar_Month_Label   nvarchar(100),
    Calendar_Year          nvarchar(50),
    Calendar_Year_Label    nvarchar(100),
    Fiscal_Month_Number    nvarchar(50),
    Fiscal_Month_Label     nvarchar(100),
    Fiscal_Year            nvarchar(50),
    Fiscal_Year_Label      nvarchar(100),
    ISO_Week_Number        nvarchar(50)
);

CREATE TABLE stg.DimEmployee (
    Employee_Key     nvarchar(50),
    WWI_Employee_ID  nvarchar(50),
    Employee         nvarchar(300),
    Preferred_Name   nvarchar(200),
    Is_Salesperson   nvarchar(10),
    Photo            nvarchar(50),
    Valid_From       nvarchar(100),
    Valid_To         nvarchar(400),
    Lineage_Key      nvarchar(50)
);

CREATE TABLE stg.DimStockItem (
    Stock_Item_Key           nvarchar(50),
    WWI_Stock_Item_ID        nvarchar(50),
    Stock_Item               nvarchar(400),
    Color                    nvarchar(100),
    Selling_Package          nvarchar(100),
    Buying_Package           nvarchar(100),
    Brand                    nvarchar(100),
    Size                     nvarchar(100),
    Lead_Time_Days           nvarchar(50),
    Quantity_Per_Outer       nvarchar(50),
    Is_Chiller_Stock         nvarchar(10),
    Barcode                  nvarchar(100),
    Tax_Rate                 nvarchar(50),
    Unit_Price               nvarchar(50),
    Recommended_Retail_Price nvarchar(50),
    Typical_Weight_Per_Unit  nvarchar(50),
    Photo                    nvarchar(50),
    Discount                 nvarchar(50),
    Valid_From               nvarchar(100),
    Valid_To                 nvarchar(400),
    Lineage_Key              nvarchar(50)
);

CREATE TABLE stg.FactSale (
    Sale_Key             nvarchar(50),
    City_Key             nvarchar(50),
    Customer_Key         nvarchar(50),
    Bill_To_Customer_Key nvarchar(50),
    Stock_Item_Key       nvarchar(50),
    Invoice_Date_Key     nvarchar(50),
    Delivery_Date_Key    nvarchar(50),
    Salesperson_Key      nvarchar(50),
    WWI_Invoice_ID       nvarchar(50),
    [Description]        nvarchar(400),
    Package              nvarchar(100),
    Quantity             nvarchar(50),
    Unit_Price           nvarchar(50),
    Tax_Rate             nvarchar(50),
    Total_Excluding_Tax  nvarchar(50),
    Tax_Amount           nvarchar(50),
    Profit               nvarchar(50),
    Total_Including_Tax  nvarchar(50),
    Total_Dry_Items      nvarchar(50),
    Total_Chiller_Items  nvarchar(50),
    Lineage_Key          nvarchar(50)
);
GO


/* ---------------------------------------------------------------------
   HOW THIS DATABASE WAS BUILT
   ---------------------------------------------------------------------
   1. The six CSV extracts were imported into stg.* with SSMS Import Flat
      File, one table per extract. Every staging column is nvarchar. Text
      staging avoids early type inference, not malformed-file or import
      errors. Run Section 1 once, before loading, to create the database
      and the staging tables. The DDL in Section 1 below is the shape that
      import produced; you can let the wizard make it.
   2. Section 2 casts staging into typed dbo.* tables and adds the
      primary keys and the five foreign keys on FactSale.
   3. Section 3 creates vw_DimCity_Unique, the de-duplicated city view.
   4. Section 4 validates the load before anything is trusted.
   5. Section 5 is the analysis: ten business queries, one question each.

   The six extracts are in 01_Row_Data/. DimCustomer.csv and DimStockItem.csv
   carry the junk title row the FIRSTROW = 3 note refers to. Load them into
   stg.* and run from Section 2. Do not run Section 1 again after import:
   it drops and recreates the staging tables.
   --------------------------------------------------------------------- */
/* =====================================================================
   SECTION 2  |  TYPED TABLES  (staging -> clean, with keys)
   ===================================================================== */
DROP TABLE IF EXISTS dbo.FactSale, dbo.DimCity, dbo.DimCustomer,
                     dbo.DimDate, dbo.DimEmployee, dbo.DimStockItem;
GO

CREATE TABLE dbo.DimDate (
    [Date] date NOT NULL CONSTRAINT PK_DimDate PRIMARY KEY,
    Day_Number int NULL, [Day] int NULL, [Month] nvarchar(20) NULL, Short_Month nvarchar(10) NULL,
    Calendar_Month_Number int NULL, Calendar_Month_Label nvarchar(50) NULL,
    Calendar_Year int NULL, Calendar_Year_Label nvarchar(50) NULL,
    Fiscal_Month_Number int NULL, Fiscal_Month_Label nvarchar(50) NULL,
    Fiscal_Year int NULL, Fiscal_Year_Label nvarchar(50) NULL, ISO_Week_Number int NULL
);

CREATE TABLE dbo.DimCity (
    City_Key int NOT NULL CONSTRAINT PK_DimCity PRIMARY KEY,
    City nvarchar(50) NOT NULL, State_Province nvarchar(50) NOT NULL,
    Country nvarchar(50) NOT NULL, Sales_Territory nvarchar(50) NOT NULL,
    Location nvarchar(100) NOT NULL, Latest_Recorded_Population int NULL
);

CREATE TABLE dbo.DimCustomer (
    Customer_Key int NOT NULL CONSTRAINT PK_DimCustomer PRIMARY KEY,
    WWI_Customer_ID int NULL, Customer nvarchar(100) NOT NULL, Bill_To_Customer nvarchar(100) NULL,
    Category nvarchar(50) NULL, Buying_Group nvarchar(50) NULL, Primary_Contact nvarchar(50) NULL,
    Postal_Code nvarchar(20) NULL, Credit_Limit decimal(18,2) NULL, Lineage_Key int NULL
    -- Valid From / Valid To intentionally omitted: destroyed in the export
);

CREATE TABLE dbo.DimEmployee (
    Employee_Key int NOT NULL CONSTRAINT PK_DimEmployee PRIMARY KEY,
    WWI_Employee_ID int NULL, Employee nvarchar(100) NOT NULL, Preferred_Name nvarchar(50) NULL,
    Is_Salesperson bit NOT NULL, Lineage_Key int NULL
);

CREATE TABLE dbo.DimStockItem (
    Stock_Item_Key int NOT NULL CONSTRAINT PK_DimStockItem PRIMARY KEY,
    WWI_Stock_Item_ID int NULL, Stock_Item nvarchar(200) NOT NULL, Color nvarchar(50) NULL,
    Selling_Package nvarchar(50) NULL, Buying_Package nvarchar(50) NULL, Brand nvarchar(50) NULL,
    Size nvarchar(50) NULL, Lead_Time_Days int NULL, Quantity_Per_Outer int NULL,
    Is_Chiller_Stock bit NULL, Barcode nvarchar(50) NULL, Tax_Rate decimal(18,4) NULL,
    Unit_Price decimal(18,4) NULL, Recommended_Retail_Price decimal(18,4) NULL,
    Typical_Weight_Per_Unit decimal(18,4) NULL, Discount decimal(18,4) NULL, Lineage_Key int NULL
);

CREATE TABLE dbo.FactSale (
    Sale_Key int NOT NULL CONSTRAINT PK_FactSale PRIMARY KEY,
    City_Key int NULL, Customer_Key int NULL, Bill_To_Customer_Key int NULL,
    Stock_Item_Key int NULL, Invoice_Date_Key date NULL, Delivery_Date_Key date NULL,
    Salesperson_Key int NULL, WWI_Invoice_ID int NULL, [Description] nvarchar(200) NULL,
    Package nvarchar(50) NULL, Quantity int NULL, Unit_Price decimal(18,4) NULL,
    Tax_Rate decimal(18,4) NULL, Total_Excluding_Tax decimal(18,4) NULL,
    Tax_Amount decimal(18,4) NULL, Profit decimal(18,4) NULL,
    Total_Including_Tax decimal(18,4) NULL, Total_Dry_Items int NULL,
    Total_Chiller_Items int NULL, Lineage_Key int NULL
);
GO

INSERT dbo.DimDate
SELECT TRY_CONVERT(date,[Date],101), TRY_CONVERT(int,Day_Number), TRY_CONVERT(int,[Day]),
       [Month], Short_Month, TRY_CONVERT(int,Calendar_Month_Number), Calendar_Month_Label,
       TRY_CONVERT(int,Calendar_Year), Calendar_Year_Label, TRY_CONVERT(int,Fiscal_Month_Number),
       Fiscal_Month_Label, TRY_CONVERT(int,Fiscal_Year), Fiscal_Year_Label, TRY_CONVERT(int,ISO_Week_Number)
FROM stg.DimDate;

INSERT dbo.DimCity
SELECT TRY_CONVERT(int,City_Key), City, State_Province, Country, Sales_Territory, Location,
       TRY_CONVERT(int,Latest_Recorded_Population)
FROM stg.DimCity;

INSERT dbo.DimCustomer
SELECT TRY_CONVERT(int,Customer_Key), TRY_CONVERT(int,WWI_Customer_ID), Customer, Bill_To_Customer,
       NULLIF(Category,'N/A'), NULLIF(Buying_Group,'N/A'), NULLIF(Primary_Contact,'N/A'),
       NULLIF(Postal_Code,'N/A'),
       TRY_CONVERT(decimal(18,2), REPLACE(REPLACE(REPLACE(ISNULL(Credit_Limit,''),'?',''),',',''),' ','')),
       TRY_CONVERT(int,Lineage_Key)
FROM stg.DimCustomer;

INSERT dbo.DimEmployee
SELECT TRY_CONVERT(int,Employee_Key), TRY_CONVERT(int,WWI_Employee_ID), Employee, Preferred_Name,
       CASE WHEN TRY_CONVERT(int,Is_Salesperson)=1 THEN 1 ELSE 0 END, TRY_CONVERT(int,Lineage_Key)
FROM stg.DimEmployee;

INSERT dbo.DimStockItem
SELECT TRY_CONVERT(int,Stock_Item_Key), TRY_CONVERT(int,WWI_Stock_Item_ID), Stock_Item, Color,
       Selling_Package, Buying_Package, Brand, Size, TRY_CONVERT(int,Lead_Time_Days),
       TRY_CONVERT(int,Quantity_Per_Outer),
       CASE WHEN TRY_CONVERT(int,Is_Chiller_Stock)=1 THEN 1 ELSE 0 END,
       NULLIF(Barcode,'N/A'), TRY_CONVERT(decimal(18,4),Tax_Rate), TRY_CONVERT(decimal(18,4),Unit_Price),
       TRY_CONVERT(decimal(18,4),REPLACE(REPLACE(REPLACE(Recommended_Retail_Price,'?',''),',',''),' ','')), TRY_CONVERT(decimal(18,4),Typical_Weight_Per_Unit),
       TRY_CONVERT(decimal(18,4),Discount), TRY_CONVERT(int,Lineage_Key)
FROM stg.DimStockItem;

INSERT dbo.FactSale
SELECT TRY_CONVERT(int,Sale_Key), TRY_CONVERT(int,City_Key), TRY_CONVERT(int,Customer_Key),
       TRY_CONVERT(int,Bill_To_Customer_Key), TRY_CONVERT(int,Stock_Item_Key),
       TRY_CONVERT(date,Invoice_Date_Key,101), TRY_CONVERT(date,Delivery_Date_Key,101),
       TRY_CONVERT(int,Salesperson_Key), TRY_CONVERT(int,WWI_Invoice_ID), [Description], Package,
       TRY_CONVERT(int,Quantity), TRY_CONVERT(decimal(18,4),Unit_Price), TRY_CONVERT(decimal(18,4),Tax_Rate),
       TRY_CONVERT(decimal(18,4),Total_Excluding_Tax), TRY_CONVERT(decimal(18,4),Tax_Amount),
       TRY_CONVERT(decimal(18,4),Profit), TRY_CONVERT(decimal(18,4),Total_Including_Tax),
       TRY_CONVERT(int,Total_Dry_Items), TRY_CONVERT(int,Total_Chiller_Items), TRY_CONVERT(int,Lineage_Key)
FROM stg.FactSale;
GO

ALTER TABLE dbo.FactSale ADD CONSTRAINT FK_FactSale_City
    FOREIGN KEY (City_Key) REFERENCES dbo.DimCity(City_Key);
ALTER TABLE dbo.FactSale ADD CONSTRAINT FK_FactSale_Customer
    FOREIGN KEY (Customer_Key) REFERENCES dbo.DimCustomer(Customer_Key);
ALTER TABLE dbo.FactSale ADD CONSTRAINT FK_FactSale_StockItem
    FOREIGN KEY (Stock_Item_Key) REFERENCES dbo.DimStockItem(Stock_Item_Key);
ALTER TABLE dbo.FactSale ADD CONSTRAINT FK_FactSale_InvoiceDate
    FOREIGN KEY (Invoice_Date_Key) REFERENCES dbo.DimDate([Date]);
ALTER TABLE dbo.FactSale ADD CONSTRAINT FK_FactSale_Salesperson
    FOREIGN KEY (Salesperson_Key) REFERENCES dbo.DimEmployee(Employee_Key);
GO

/* =====================================================================
   SECTION 3  |  VIEWS
   ===================================================================== */

/* One row per city/state/country/territory: ROW_NUMBER keeps the highest
   City Key as a representative version. The CSV carries no validity dates,
   so there is no way to prove that version is current. This view is for
   describing / counting places, NOT for joining the fact table: invoices
   point at older versions, so join FactSale on the original City Key. */
CREATE OR ALTER VIEW dbo.vw_DimCity_Unique AS
WITH Ranked AS (
    SELECT City_Key, City, State_Province, Country, Sales_Territory, Location,
           Latest_Recorded_Population,
           ROW_NUMBER() OVER (PARTITION BY City, State_Province, Country, Sales_Territory
                              ORDER BY City_Key DESC) AS rn,
           COUNT(*)     OVER (PARTITION BY City, State_Province, Country, Sales_Territory) AS VersionCount
    FROM dbo.DimCity
)
SELECT City_Key, City, State_Province, Country, Sales_Territory, Location,
       Latest_Recorded_Population, VersionCount
FROM Ranked
WHERE rn = 1;
GO

/* =====================================================================
   SECTION 4  |  VALIDATION  (run these before trusting any analysis)
   ===================================================================== */
SELECT 'DimCity' AS tbl, COUNT(*) AS rows_loaded FROM dbo.DimCity
UNION ALL SELECT 'DimCustomer', COUNT(*) FROM dbo.DimCustomer
UNION ALL SELECT 'DimDate',     COUNT(*) FROM dbo.DimDate
UNION ALL SELECT 'DimEmployee', COUNT(*) FROM dbo.DimEmployee
UNION ALL SELECT 'DimStockItem',COUNT(*) FROM dbo.DimStockItem
UNION ALL SELECT 'FactSale',    COUNT(*) FROM dbo.FactSale;
-- expected: 13028 / 402 / 1460 / 212 / 672 / 26397

-- orphan check: every FK value must exist in its dimension
SELECT 'city' AS fk, COUNT(*) AS orphans FROM dbo.FactSale f
LEFT JOIN dbo.DimCity d ON d.City_Key = f.City_Key WHERE d.City_Key IS NULL
UNION ALL
SELECT 'customer', COUNT(*) FROM dbo.FactSale f
LEFT JOIN dbo.DimCustomer d ON d.Customer_Key = f.Customer_Key WHERE d.Customer_Key IS NULL
UNION ALL
SELECT 'stockitem', COUNT(*) FROM dbo.FactSale f
LEFT JOIN dbo.DimStockItem d ON d.Stock_Item_Key = f.Stock_Item_Key WHERE d.Stock_Item_Key IS NULL
UNION ALL
SELECT 'invoicedate', COUNT(*) FROM dbo.FactSale f
LEFT JOIN dbo.DimDate d ON d.[Date] = f.Invoice_Date_Key WHERE d.[Date] IS NULL
UNION ALL
SELECT 'salesperson', COUNT(*) FROM dbo.FactSale f
LEFT JOIN dbo.DimEmployee d ON d.Employee_Key = f.Salesperson_Key WHERE d.Employee_Key IS NULL;

/* =====================================================================
   SECTION 5  |  BUSINESS ANALYSIS
   Every query below answers one business question. Expected results
   are noted from the current dataset so the numbers can be re-checked.
   ===================================================================== */

-- Q1  How big is the business? (revenue, profit, margin)
--     Expected: 22,855,077.65 / 19,879,592.80 / 9,923,891.70 / 49.92%
SELECT
    SUM(Total_Including_Tax)                                   AS Revenue_Incl_Tax,
    SUM(Total_Excluding_Tax)                                   AS Revenue_Excl_Tax,
    SUM(Profit)                                                AS Profit,
    CAST(SUM(Profit) / NULLIF(SUM(Total_Excluding_Tax),0)*100 AS decimal(6,2)) AS Profit_Margin_Pct,
    SUM(Quantity)                                              AS Units_Sold,
    COUNT(DISTINCT WWI_Invoice_ID)                             AS Invoices,
    CAST(SUM(Total_Including_Tax)/NULLIF(COUNT(DISTINCT WWI_Invoice_ID),0) AS decimal(18,2)) AS Avg_Invoice_Value
FROM dbo.FactSale;

-- Q2  Is the business growing? (yearly, and 2016 is a PARTIAL year)
--     Expected: 2013 6.05M | 2014 6.72M | 2015 7.30M | 2016 2.79M (Jan-May)
SELECT d.Calendar_Year,
       SUM(f.Total_Including_Tax) AS Revenue,
       SUM(f.Profit)              AS Profit,
       COUNT(DISTINCT f.WWI_Invoice_ID) AS Invoices
FROM dbo.FactSale f
JOIN dbo.DimDate d ON d.[Date] = f.Invoice_Date_Key
GROUP BY d.Calendar_Year
ORDER BY d.Calendar_Year;

-- Q3  Which products carry the business? (top 10 by revenue)
--     Expected #1: Air cushion machine (Blue) 1,378,009
SELECT TOP 10
       s.Stock_Item,
       SUM(f.Total_Including_Tax) AS Revenue,
       SUM(f.Profit)              AS Profit,
       SUM(f.Quantity)            AS Units,
       CAST(SUM(f.Profit)/NULLIF(SUM(f.Total_Excluding_Tax),0)*100 AS decimal(6,2)) AS Margin_Pct
FROM dbo.FactSale f
JOIN dbo.DimStockItem s ON s.Stock_Item_Key = f.Stock_Item_Key
GROUP BY s.Stock_Item
ORDER BY Revenue DESC;

-- Q4  Which cities sell most? Group on City + State, never on City_Key,
--     because one city has several versioned keys.
--     Expected #1: Akhiok, Alaska 623,651
SELECT TOP 10
       c.City, c.State_Province,
       SUM(f.Total_Including_Tax) AS Revenue,
       COUNT(DISTINCT f.WWI_Invoice_ID) AS Invoices
FROM dbo.FactSale f
JOIN dbo.DimCity c ON c.City_Key = f.City_Key
GROUP BY c.City, c.State_Province
ORDER BY Revenue DESC;

-- Q5  How concentrated are sales, and how much sits on "Unknown"?
--     Expected: 34.05% of revenue on Customer_Key 0
SELECT
       CASE WHEN f.Customer_Key = 0 THEN 'Unknown customer' ELSE 'Named customer' END AS Customer_Type,
       COUNT(DISTINCT f.Customer_Key) AS Customers,
       SUM(f.Total_Including_Tax)     AS Revenue,
       CAST(SUM(f.Total_Including_Tax)/SUM(SUM(f.Total_Including_Tax)) OVER()*100 AS decimal(6,2)) AS Revenue_Pct
FROM dbo.FactSale f
GROUP BY CASE WHEN f.Customer_Key = 0 THEN 'Unknown customer' ELSE 'Named customer' END;

-- Q6  Which customer categories drive revenue?
SELECT ISNULL(c.Category,'Unknown') AS Category,
       COUNT(DISTINCT f.Customer_Key) AS Customers,
       SUM(f.Total_Including_Tax) AS Revenue,
       SUM(f.Profit)              AS Profit
FROM dbo.FactSale f
JOIN dbo.DimCustomer c ON c.Customer_Key = f.Customer_Key
GROUP BY c.Category
ORDER BY Revenue DESC;

-- Q7  Dry goods vs chilled goods (chilled is a small tail by units and share)
--     Expected: 1,014,318 dry vs 14,352 chiller units
SELECT SUM(Total_Dry_Items) AS Dry_Units, SUM(Total_Chiller_Items) AS Chiller_Units,
       CAST(SUM(Total_Chiller_Items)*100.0/NULLIF(SUM(Total_Dry_Items)+SUM(Total_Chiller_Items),0) AS decimal(6,2)) AS Chiller_Share_Pct
FROM dbo.FactSale;

-- Q8  Monthly trend, to see seasonality and the 2016 cut-off
SELECT d.Calendar_Year, d.Calendar_Month_Number,
       SUM(f.Total_Including_Tax) AS Revenue
FROM dbo.FactSale f
JOIN dbo.DimDate d ON d.[Date] = f.Invoice_Date_Key
GROUP BY d.Calendar_Year, d.Calendar_Month_Number
ORDER BY d.Calendar_Year, d.Calendar_Month_Number;

-- Q9  Where does margin leak? Products with strong revenue but weak margin
SELECT s.Stock_Item,
       SUM(f.Total_Including_Tax) AS Revenue,
       CAST(SUM(f.Profit)/NULLIF(SUM(f.Total_Excluding_Tax),0)*100 AS decimal(6,2)) AS Margin_Pct
FROM dbo.FactSale f
JOIN dbo.DimStockItem s ON s.Stock_Item_Key = f.Stock_Item_Key
GROUP BY s.Stock_Item
HAVING SUM(f.Total_Including_Tax) > 100000
ORDER BY Margin_Pct ASC;

-- Q10 Salesperson performance (group by employee name; DimEmployee's
--     Valid From/To were lost in the export, so they are not usable)
SELECT e.Employee,
       SUM(f.Total_Including_Tax) AS Revenue,
       SUM(f.Profit)              AS Profit,
       COUNT(DISTINCT f.WWI_Invoice_ID) AS Invoices
FROM dbo.FactSale f
JOIN dbo.DimEmployee e ON e.Employee_Key = f.Salesperson_Key
GROUP BY e.Employee
ORDER BY Revenue DESC;
