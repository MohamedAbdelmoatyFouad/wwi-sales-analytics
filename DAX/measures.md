# DAX measures

The measures below live on the `_Measures` table so the field list stays
readable. Some human-facing labels differ from the internal names: the Products
page shows `Margin %`, the Customers page shows `Unknown Customer %2`.

```dax
Revenue            = SUM ( FactSale[Total_Including_Tax] )
Revenue Excl Tax   = SUM ( FactSale[Total_Excluding_Tax] )
Profit             = SUM ( FactSale[Profit] )

Margin %           = DIVIDE ( [Profit], [Revenue Excl Tax] )
```

Margin is divided by revenue **excluding** tax, because profit is computed on
the ex-tax price: tax is a pass-through in this data, not part of profit.
Dividing by revenue including tax understates margin by 6.5 points (49.92%
against 43.42%).

```dax
Invoices           = DISTINCTCOUNT ( FactSale[WWI_Invoice_ID] )
Avg Invoice        = DIVIDE ( [Revenue], [Invoices] )
Stock Items Sold   = DISTINCTCOUNT ( FactSale[Stock_Item_Key] )   -- 227 distinct items, not units
Units Sold         = SUM ( FactSale[Quantity] )                   -- 1,028,670

Unknown Customer %2 =
VAR UnknownRev = CALCULATE ( [Revenue], DimCustomer[Customer_Key] = 0 )
RETURN DIVIDE ( UnknownRev, [Revenue] )
```

## The two that are easy to get wrong

`DimCity` has 13,028 rows for 3,594 distinct city-state pairs. `City_Key`
identifies a version, not a unique place, so the naive measures return nonsense:

```dax
-- WRONG: returns 3,396 distinct names, not places
Cities Sold In = COUNTROWS ( VALUES ( DimCity[City] ) )
```

Dimension tables do not auto-filter from the fact table, so `VALUES` returns
every city in the dimension. `CALCULATETABLE` forces the filter through the
relationship:

```dax
-- RIGHT: returns 75
Cities Sold In =
COUNTROWS (
    CALCULATETABLE (
        SUMMARIZE ( DimCity, DimCity[City], DimCity[State_Province] ),
        FactSale
    )
)

-- RIGHT: returns 6
States Sold In =
COUNTROWS ( CALCULATETABLE ( VALUES ( DimCity[State_Province] ), FactSale ) )
```

## Why there is a constant line at 49.92%

The Products page scatters every item on revenue against margin and draws a
reference line at the company-wide 49.92%. The line is fixed at the full-extract
margin, so it does not move with the slicers. Above the line means above the
full-extract margin; use revenue and margin together to prioritize review.
Without the line the chart is just dots.
