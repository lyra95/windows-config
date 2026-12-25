# General Coding Style

## 1. Prefer standard library features for low-level building blocks

Before implementing a low-level building block, check whether the standard library already provides the behavior you need. Synchronization primitives and queues are common examples. Here, several producers share a single order queue.

### Don’t

```python
import asyncio

capacity = 32
orders = []


async def enqueue(order):
    while len(orders) >= capacity:
        await asyncio.sleep(0.02)
    orders.append(order)
```

### Do

```python
import asyncio

capacity = 32
orders = asyncio.Queue(maxsize=capacity)


async def enqueue(order):
    await orders.put(order)
```

## 2. Parse once and carry the invariant in the type

When several operations depend on the same invariant, enforce it at the input boundary. Have the parser return a type that guarantees the invariant. Every operation that accepts that type can rely on the guarantee.

### Don’t

The pricing and stock checks each validate that the quantity is positive.

```csharp
var quantity = int.Parse(input, CultureInfo.InvariantCulture);
var total = LineTotal(unitPrice, quantity);
var inStock = HasEnoughStock(available, quantity);

static decimal LineTotal(decimal unitPrice, int quantity)
{
    if (quantity <= 0)
    {
        throw new ArgumentOutOfRangeException(nameof(quantity));
    }

    return unitPrice * quantity;
}

static bool HasEnoughStock(int available, int quantity)
{
    if (quantity <= 0)
    {
        throw new ArgumentOutOfRangeException(nameof(quantity));
    }

    return available >= quantity;
}
```

### Do

Parse the order quantity once and pass it to both operations.

```csharp
var quantity = OrderQuantity.Parse(input);
var total = LineTotal(unitPrice, quantity);
var inStock = HasEnoughStock(available, quantity);

static decimal LineTotal(decimal unitPrice, OrderQuantity quantity) =>
    unitPrice * quantity.Value;

static bool HasEnoughStock(int available, OrderQuantity quantity) =>
    available >= quantity.Value;

internal sealed class OrderQuantity
{
    private OrderQuantity(int value)
    {
        Value = value;
    }

    public int Value { get; }

    public static OrderQuantity Parse(string input)
    {
        var value = int.Parse(input, CultureInfo.InvariantCulture);
        if (value <= 0)
        {
            throw new FormatException("An order quantity must be positive.");
        }

        return new OrderQuantity(value);
    }
}
```

## 3. Remove wrappers that no longer serve a purpose

Use a wrapper to centralize a policy or sequence that several callers rely on. When that responsibility goes away, remove the wrapper and update its callers.

### Don’t

The factory still takes a clock that the exporter no longer uses.

```csharp
static CsvExporter CreateExporter(TimeProvider clock, Stream output) => new(output);

var exporter = CreateExporter(TimeProvider.System, output);
```

### Do

```csharp
var exporter = new CsvExporter(output);
```

## 4. Test behavior that callers can observe

Identify the behavior and boundary cases the test should cover. Assert on logs or internal call order when they are part of the contract.

### Don’t

The test calls the shipping calculator and checks a log entry. The shipping fee could be wrong and the test would still pass.

```csharp
calculator.Calculate(subtotal: 50m);

Assert.Single(logger.Entries);
```

### Do

```csharp
[Theory]
[InlineData(49, 5)]
[InlineData(50, 0)]
public void OffersFreeShippingAtFifty(int subtotal, int expectedFee)
{
    var calculator = new ShippingFeeCalculator();

    Assert.Equal((decimal)expectedFee, calculator.Calculate(subtotal));
}
```

## 5. Use types to express the results callers rely on

When callers make decisions based on a result, express the relevant values or states in its return type. Give values such as record counts named members.

### Don’t

```csharp
static (int Written, Dictionary<string, object> Extra) SummarizeExport(int written, int skipped) =>
    (written, new Dictionary<string, object> { ["skipped"] = skipped });
```

### Do

```csharp
static ExportResult SummarizeExport(int written, int skipped) =>
    new(written, skipped);

internal sealed record ExportResult(int Written, int Skipped);
```

## 6. Name operations with familiar domain terms

Use the terms and verbs people already use in the domain. A caller should be able to tell what an operation does from its name.

### Don’t

```csharp
var subscription = renewalOrchestrator.Execute(account, plan);
```

### Do

```csharp
var subscription = subscriptions.Renew(account, plan);
```

## 7. Use names that explain what a value represents

Use abbreviations the team already understands. Spell out other names so readers can tell what each value represents.

### Don’t

```csharp
var rem = flight.Capacity - flight.BookedSeats;
UpdateWaitlist(rem);
```

### Do

```csharp
var remainingSeats = flight.Capacity - flight.BookedSeats;
UpdateWaitlist(remainingSeats);
```

## 8. Use parsers and serializers built for the data format

Read structured data such as JSON with a parser and write it with a serializer. Let those tools handle format-specific escaping for quotes, backslashes, and other characters.

### Don’t

```python
import re

title = re.search(r'"title"\s*:\s*"([^"]*)"', payload).group(1)
output = f'{{"title":"{title}"}}'
```

### Do

```python
import json

title = json.loads(payload)["title"]
output = json.dumps({"title": title})
```

## 9. Give each abstraction a clear responsibility

Extract a function or type when it gives a distinct rule a name or lets several places share behavior. Keep a simple calculation where it is used.

### Don’t

```csharp
Func<decimal, decimal> addServiceFee = amount => amount + serviceFee;
var total = addServiceFee(subtotal);
```

### Do

```csharp
var total = subtotal + serviceFee;
```

## Reference

These rules draw on Ohad Ravid’s article. [The Big List of Slop](https://ohadravid.github.io/posts/2026-11-list-of-slop/)
