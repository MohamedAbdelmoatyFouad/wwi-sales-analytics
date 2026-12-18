# WWI Sales Analytics

A four-page Power BI dashboard over the Wide World Importers sample database,
plus the SQL that builds it and the write-up that explains what it found.

The question behind it: **where does this business actually make money, and
where is it leaking?** Three numbers answer most of it.

| | |
|---|---|
| Revenue incl. tax (2013 – May 2016) | **$22.86M** |
| Profit ÷ revenue excl. tax | **49.92%** |
| Revenue with no identifiable customer | **34.05%** |

**Full write-up:** [WWI_Sales_Analytics_Case_Study.pdf](WWI_Sales_Analytics_Case_Study.pdf)

![Executive overview](Images/01_executive_overview.jpeg)

## What the data says

**A third of the revenue has no customer attached.** $7.78M of $22.86M carries
`Customer_Key = 0`. Named-customer and buying-group breakdowns describe only the
$15.07M tied to named customers. The extract does not establish why
`Customer_Key = 0` was assigned; investigate customer capture first.

**Revenue is concentrated in a handful of stock items.** The top 68 of 227 items account for 80.4% of revenue, the first point above 80%, and the top ten alone are 32.8%. Nine of the ten are packaging consumables: eight bubble wrap SKUs and one void-fill bag. The tenth, and the largest item overall, is the air cushion machine at $1.38M on a 40.0% margin. The third-largest item, 20 mm double-sided bubble wrap, earns $909K at 85.2% margin. The wrap's margin is 2.13× as high, and it earns more gross profit ($673,440 vs $478,929). The scatter on page 2 plots every item against the 49.92% constant line for the full extract so that gap is visible rather than buried in a table.

**The footprint is 75 cities across 6 states**, and it is western. Akhiok, Alaska is the top city at $623,650.80, and California alone leads at $10.15M (44.4%). The top ten city-state pairs account for 17.74% of revenue, so this is not a concentration story at the city level; it is a reach story.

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

**`DimCity` holds 13,028 rows for 3,594 distinct city-state pairs.** The extract contains multiple city versions, so `City_Key` identifies a version, not a unique place.
City-level analysis must group on `City + State_Province`, and the counting
measures need `CALCULATETABLE` to push the fact-table filter through:

```dax
Cities Sold In =
COUNTROWS (
    CALCULATETABLE (
        SUMMARIZE ( DimCity, DimCity[City], DimCity[State_Province] ),
        FactSale
    )
)                                                                     -- 75
```

A distinct count of city names across `DimCity` returns 3,396 (names, not
city-state pairs); dimension tables do not auto-filter from the fact table,
which is why the measure pushes the fact filter through.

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

The six CSV extracts are staged as text, one table per extract, every staging
column `nvarchar`. Four files carry a standard header on row 1;
`DimCustomer.csv` and `DimStockItem.csv` have a leading title row with the
header on row 2, so remove the title rows in local copies or skip them
explicitly, then promote headers and map columns to the `stg` definitions. Text
staging avoids early type inference, not malformed-file or import errors. From
there the script does the work:

1. **Section 1** is the staging DDL that import produces. Run it once, before loading, to create the database and the staging tables.
2. **Section 2** casts to typed tables and adds the primary keys and the five foreign keys on `FactSale`.
3. **Section 3** creates `vw_DimCity_Unique`, the de-duplicated city view.
4. **Section 4** validates the load: row counts per table and an orphan check on every join key.
5. **Section 5** is the analysis: ten business queries, one question each.

After loading, run Sections 2–5 only. Do not run Section 1 again after import:
it drops and recreates the staging tables.

The six extracts are in `01_Row_Data/`. `DimCustomer.csv` and `DimStockItem.csv`
carry the junk title row that the `FIRSTROW = 3` note refers to. Date/time
values in those two dimensions were excluded when the extract was taken, so this
is an extract, not the entire WWI database. Load all six into `stg.*`, run
Sections 2–5, and the analysis runs.

## What I would do next

1. Fix customer capture so `Customer_Key = 0` stops growing. A third of revenue
is invisible to every customer insight here.
2. Add a margin band view (Healthy / Low / Loss-making) so pricing reviews start
from a short list instead of a scatter plot.
3. Roll the 227 stock items into product families, so colour and size variants
stop competing with each other on the top-ten chart.
4. Add year-over-year with an explicit partial-year flag. 2016 stops in May and
is currently compared against full years.
