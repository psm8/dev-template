# Object-Oriented Design

## Responsibility-Driven Design (RDD)

The key insight: **Objects are defined by their responsibilities, not their data.**

### Finding Objects

Start with:
1. **Nouns** in requirements → candidate objects
2. **Verbs** → candidate methods/behaviors
3. **Domain concepts** → value objects

### Finding Responsibilities

Each object should answer:
- What does this object **know**?
- What does this object **do**?
- What does this object **decide**?

### Object Stereotypes

Every class fits one (or maybe two) stereotypes:

| Stereotype | Purpose | Example |
|------------|---------|---------|
| **Information Holder** | Knows things, holds data | `User`, `Product`, `Address` |
| **Structurer** | Maintains relationships | `OrderItems`, `UserGroup` |
| **Service Provider** | Performs work | `PaymentProcessor`, `EmailSender` |
| **Coordinator** | Orchestrates workflow | `OrderFulfillmentService` |
| **Controller** | Makes decisions, delegates | `CheckoutController` |
| **Interfacer** | Transforms between systems | `UserAPIAdapter`, `DatabaseMapper` |

### The Two Questions

For every class, ask:
1. **"What pattern is this?"** - Which stereotype? Which design pattern?
2. **"Is it doing too much?"** - Check object calisthenics rules

If you can't answer clearly, the class needs refactoring.

---

## Tell, Don't Ask

**Command objects to do work. Don't interrogate them and do the work yourself.**

```
// BAD: Asking, then doing
if (account.getBalance() >= amount)
  account.setBalance(account.getBalance() - amount)
  // more logic here...

// GOOD: Telling
result = account.withdraw(amount)
if (result.isSuccess())
  // ...
```

The object that has the data should have the behavior.

---

## Design by Contract (DbC)

Every method has:
- **Preconditions** - What must be true BEFORE calling
- **Postconditions** - What will be true AFTER calling
- **Invariants** - What is ALWAYS true about the object

```
class BankAccount
  private balance

  // INVARIANT: balance is never negative

  // PRECONDITION: amount > 0
  // POSTCONDITION: balance decreased by amount OR error returned
  withdraw(amount) returns WithdrawResult
    if amount.isNegativeOrZero()
      return WithdrawResult.invalidAmount()

    if this.balance.isLessThan(amount)
      return WithdrawResult.insufficientFunds()

    this.balance = this.balance.minus(amount)
    return WithdrawResult.success(this.balance)
```

---

## Composition Over Inheritance

**Prefer composing objects over extending classes.**

### Why Inheritance is Problematic:
- Tight coupling between parent and child
- Fragile base class problem
- Difficult to change parent without breaking children
- Forces "is-a" relationship that may not fit

### When to Use Inheritance:
- True "is-a" relationship (rare)
- Framework requirements
- Template Method pattern (intentional)

### Prefer Composition:
```
// BAD: Inheritance
class PremiumUser extends User
  getDiscount() returns number
    return 20

// GOOD: Composition
class User
  constructor(discountPolicy)
    this.discountPolicy = discountPolicy

  getDiscount() returns number
    return this.discountPolicy.calculate()

// Now discount behavior is pluggable
new User(new PremiumDiscount())
new User(new StandardDiscount())
new User(new NoDiscount())
```

---

## The Law of Demeter (Principle of Least Knowledge)

**Only talk to your immediate friends.**

A method should only call:
1. Methods on `this`
2. Methods on parameters
3. Methods on objects it creates
4. Methods on its direct components

```
// BAD: Reaching through objects
order.getCustomer().getAddress().getCity()

// GOOD: Ask the immediate friend
order.getShippingCity()
```

This reduces coupling - changes to `Address` don't ripple through all callers.

---

## Encapsulation

**Hide internal details, expose behavior.**

### Levels of Encapsulation:
1. **Data** - private fields, no direct access
2. **Implementation** - how things work internally
3. **Type** - concrete class hidden behind interface
4. **Design** - architectural decisions hidden from clients

```
// BAD: Exposed internals
class Order
  public items = []
  public total = 0

// Client can corrupt state
order.items.push(item)
order.total = -999  // Oops!

// GOOD: Encapsulated
class Order
  private items
  private total

  addItem(item)
    this.items.add(item)
    this.recalculateTotal()

  getTotal() returns Money
    return this.total  // Returns copy or immutable
```

---

## Polymorphism

**Replace conditionals with types.**

```
// BAD: Type checking
function calculateShipping(method, value) returns number
  if method equals 'standard'
    return value < 50 ? 5 : 0
  if method equals 'express'
    return 15
  if method equals 'overnight'
    return 25
  throw Error('Unknown method')

// GOOD: Polymorphism
interface ShippingMethod
  calculateCost(orderValue) returns number

class StandardShipping implements ShippingMethod
  calculateCost(orderValue) returns number
    return orderValue < 50 ? 5 : 0

class ExpressShipping implements ShippingMethod
  calculateCost(orderValue) returns number
    return 15

// Usage - no conditionals
function calculateShipping(method, value) returns number
  return method.calculateCost(value)
```

---

## Value Objects vs Entities

### Value Objects
- Defined by their attributes (no identity)
- Immutable
- Comparable by value
- Examples: `Money`, `Email`, `Address`, `DateRange`

```
class Money
  constructor(amount, currency)
    this.amount = amount
    this.currency = currency

  equals(other) returns boolean
    return this.amount equals other.amount and
           this.currency equals other.currency

  add(other) returns Money
    if this.currency not equals other.currency
      throw CurrencyMismatch()
    return new Money(this.amount + other.amount, this.currency)
```

### Entities
- Have identity (survives attribute changes)
- Usually mutable (via methods)
- Comparable by identity
- Examples: `User`, `Order`, `Product`

```
class User
  constructor(id, email, name)
    this.id = id
    this.email = email
    this.name = name

  equals(other) returns boolean
    return this.id.equals(other.id)  // Identity comparison

  changeEmail(newEmail)
    this.email = newEmail  // Still same user
```

---

## Aggregates

A cluster of objects treated as a single unit for data changes.

- One object is the **aggregate root** (entry point)
- External code only references the root
- Root enforces invariants for the entire cluster

```
// Order is the aggregate root
class Order
  private items = []

  // All access through the root
  addItem(product, quantity)
    item = new OrderItem(product, quantity)
    this.items.push(item)
    this.validateTotal()

  removeItem(itemId)
    this.items = filter(this.items, i => not i.id.equals(itemId))

  // Root enforces invariants
  private validateTotal()
    if this.calculateTotal().exceeds(MAX_ORDER_VALUE)
      throw OrderTotalExceeded()

// BAD: Accessing items directly
order.items.push(new OrderItem(...))  // Bypasses validation!

// GOOD: Through the root
order.addItem(product, 2)  // Validation happens
```
