# WWI Sales Analytics

A four-page Power BI dashboard over the Wide World Importers sample database,
plus the SQL that builds it and the write-up that explains what it found.

The question behind it: **where does this business actually make money, and
where is it leaking?** Three numbers answer most of it.

| | |
|---|---|
| Revenue (2013 – May 2016) | **$22.86M** |
| Profit margin | **49.92%** |
| Revenue with no identifiable customer | **34.05%** |

**Full write-up:** [WWI_Sales_Analytics_Case_Study.pdf](WWI_Sales_Analytics_Case_Study.pdf)

![Executive overview](Images/01_executive_overview.jpeg)

## What the data says

**A third of the revenue has no customer attached.** $7.78M of $22.86M carries
`Customer_Key = 0`. Every customer-level insight in this report describes the
other two thirds. This is a data capture problem before it is an analysis
problem, and it is the single most valuable fix available.

**Revenue is concentrated in a handful of stock items.** 68 of 227 items generate 80% of revenue, and the top ten alone are 32.8%. Nine of the ten are packaging consumables: eight bubble wrap SKUs and one void-fill bag. The tenth, and the largest item overall, is the air cushion machine at $1.38M on a 40.0% margin. The third-largest item, 20 mm double-sided bubble wrap, earns $909K at 85.2% margin. Same revenue scale, twice the profitability. The scatter on page 2 plots every item against the 49.92% line so that gap is visible rather than buried in a table.

**The footprint is 75 cities across 6 states**, and it is western. Akhiok,
Alaska is the top city at $624K. The top ten cities are 15.6% of revenue, so
this is not a concentration story at the city level; it is a reach story.

**48 named customers, and the top ten are 25% of their revenue.** Tailspin Toys
is 61.5% of named revenue against Wingtip Toys at 38.5%. Two buying groups, one
of them carrying the relationship.

## The four pages

| Page | Question it answers |
|---|---|
| [Executive Overview](Images/01_executive_overview.jpeg) | How big is the business and what is the trend? |
| [Products](Images/02_products.jpeg) | Which stock items make money, and which lose it? |
| [Customers](Images/03_customers.jpeg) | Who buys, and how much of it do we not know? |
| [Geography](Images/04_geography.jpeg) | Where is the revenue, and how far does it reach? |

All four share two synced slicers, `Calendar_Year` and `State_Province`.

## The model

A star schema, built twice. `FactSale` at 26,397 invoice lines, with `DimDate`,
`DimCustomer`, `DimStockItem`, `DimCity` and `DimEmployee` around it. In SQL
Server the typed tables carry the primary keys and the five foreign keys on
`FactSale`. In Power BI the same star is rebuilt with single-direction
relationships and one shared date table driving every time-based visual.

Two things in this dataset will break naive analysis:

**`DimCity` holds 13,028 rows for 3,594 real cities.** Every load creates a new
`City_Key` for the same city, so `City_Key` identifies a version, not a city.
City-level analysis must group on `City + State_Province`, and the counting
measures need `CALCULATETABLE` to push the fact-table filter through:

```dax
Cities Sold In =
COUNTROWS ( CALCULATETABLE ( VALUES ( DimCity[City] ), FactSale ) )   -- 75
```

The obvious version, `COUNTROWS ( VALUES ( DimCity[City] ) )`, returns 3,396,
because dimension tables do not auto-filter from the fact table.

**The analysis covers the supplied extract, not the whole sample database.**
`FactSale` holds 26,397 invoice lines. Every figure here describes those 26,397
rows and nothing wider.

Full DAX is in [`DAX/measures.md`](DAX/measures.md).

## Repository

```
SQL/wwi_build.sql       staging, typed tables, keys, the city view, validation, the ten queries
DAX/measures.md         every measure, with the two that are easy to get wrong
Images/                 the four dashboard pages
01_Row_Data/            the six CSV extracts
WWI_Sales_Analytics_Case_Study.pdf   the write-up
WWI_Sales_Analytics.pbix  the Power BI file behind the four dashboard pages
```

The six CSV extracts went into `stg.*` through SSMS Import Flat File, one table
per extract, every staging column `nvarchar` so nothing can fail on load. From
there the script does the work:

1. **Section 1** is the staging DDL that import produces.
2. **Section 2** casts to typed tables and adds the primary keys and the five foreign keys on `FactSale`.
3. **Section 3** creates `vw_DimCity_Unique`, the de-duplicated city view.
4. **Section 4** validates the load: row counts per table and an orphan check on every join key.
5. **Section 5** is the analysis: ten business queries, one question each.

The six extracts are in `01_Row_Data/`. `FactSale.csv` and the four small dimensions are clean CSVs; `DimCustomer.csv` and `DimStockItem.csv` carry the junk title row that the `FIRSTROW = 3` note refers to. Load them into `stg.*` through SSMS Import Flat File and everything from Section 2 runs

## What I would do next

1. Fix customer capture so `Customer_Key = 0` stops growing. A third of revenue
   is invisible to every customer insight here.
2. Add a margin band view (Healthy / Low / Loss-making) so pricing reviews start
   from a short list instead of a scatter plot.
3. Roll the 227 stock items into product families, so colour and size variants
   stop competing with each other on the top-ten chart.
4. Add year-over-year with an explicit partial-year flag. 2016 stops in May and
   is currently compared against full years.
