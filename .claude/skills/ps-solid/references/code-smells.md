# Code Smells & Anti-Patterns

## What Are Code Smells?

Indicators that something MAY be wrong. Not bugs, but design problems that make code hard to understand, change, or test.

## The Five Categories

### 1. Bloaters
Code that has grown too large.

| Smell | Symptom | Refactoring |
|-------|---------|-------------|
| **Long Method** | > 10 lines | Extract Method |
| **Large Class** | > 50 lines, multiple responsibilities | Extract Class |
| **Long Parameter List** | > 3 parameters | Introduce Parameter Object |
| **Data Clumps** | Same group of variables appear together | Extract Class |
| **Primitive Obsession** | Primitives instead of small objects | Wrap in Value Object |

### 2. Object-Orientation Abusers
Misuse of OO principles.

| Smell | Symptom | Refactoring |
|-------|---------|-------------|
| **Switch Statements** | Type checking, large switch/if-else | Replace with Polymorphism |
| **Parallel Inheritance** | Adding subclass requires adding another | Merge Hierarchies |
| **Refused Bequest** | Subclass doesn't use parent methods | Replace Inheritance with Delegation |
| **Alternative Classes** | Different interfaces, same concept | Rename, Extract Superclass |

### 3. Change Preventers
Code that makes changes difficult.

| Smell | Symptom | Refactoring |
|-------|---------|-------------|
| **Divergent Change** | One class changed for many reasons | Extract Class (SRP) |
| **Shotgun Surgery** | One change touches many classes | Move Method/Field together |
| **Parallel Inheritance** | (see above) | Merge Hierarchies |

### 4. Dispensables
Code that can be removed.

| Smell | Symptom | Refactoring |
|-------|---------|-------------|
| **Comments** | Explaining bad code | Rename, Extract Method |
| **Duplicate Code** | Copy-paste | Extract Method, Pull Up Method |
| **Dead Code** | Unreachable code | Delete |
| **Speculative Generality** | "Just in case" code | Delete (YAGNI) |
| **Lazy Class** | Class that does almost nothing | Inline Class |

### 5. Couplers
Excessive coupling between classes.

| Smell | Symptom | Refactoring |
|-------|---------|-------------|
| **Feature Envy** | Method uses another class's data extensively | Move Method |
| **Inappropriate Intimacy** | Classes know too much about each other | Move Method, Extract Class |
| **Message Chains** | `a.getB().getC().getD()` | Hide Delegate |
| **Middle Man** | Class only delegates | Inline Class |

---

## The Seven Most Common Code Smells

### 1. Long Method

**Symptom:** Method > 10 lines, doing multiple things.

```
// SMELL
function processOrder(order: Order) {
  // Validate
  if (order.items.isEmpty()) throw Error('Empty')
  if (!order.customer) throw Error('No customer')

  // Calculate
  total = 0
  for (item in order.items) {
    total += item.price * item.quantity
    if (item.discount) {
      total -= item.discount
    }
  }

  // Apply tax
  taxRate = getTaxRate(order.customer.state)
  total = total * (1 + taxRate)

  // Save
  db.orders.insert(order, total)

  // Notify
  emailService.send(order.customer.email, 'Order confirmed')
}

// REFACTORED
function processOrder(order: Order) {
  validateOrder(order)
  total = calculateTotal(order)
  saveOrder(order, total)
  notifyCustomer(order)
}
```

### 2. Large Class

**Symptom:** Class with many responsibilities, > 50 lines.

```
// SMELL: God class
class User {
  // User data
  name: String
  email: String

  // Authentication
  login(): Void { }
  logout(): Void { }
  resetPassword(): Void { }

  // Preferences
  setTheme(): Void { }
  setLanguage(): Void { }

  // Notifications
  sendEmail(): Void { }
  sendSMS(): Void { }

  // Billing
  charge(): Void { }
  refund(): Void { }
}

// REFACTORED: Separate classes
class User {
  name: String
  email: String
}
class AuthService {
  login(): Void { }
  logout(): Void { }
  resetPassword(): Void { }
}
class UserPreferences {
  setTheme(): Void { }
  setLanguage(): Void { }
}
class NotificationService {
  sendEmail(): Void { }
  sendSMS(): Void { }
}
class BillingService {
  charge(): Void { }
  refund(): Void { }
}
```

### 3. Feature Envy

**Symptom:** Method uses another class's data more than its own.

```
// SMELL: Order envies Customer
class Order {
  calculateShipping(customer: Customer): Number {
    if (customer.country == 'US') {
      if (customer.state == 'CA') return 10
      return 15
    }
    return 25
  }
}

// REFACTORED: Move to Customer
class Customer {
  getShippingCost(): Number {
    if (this.country == 'US') {
      if (this.state == 'CA') return 10
      return 15
    }
    return 25
  }
}

class Order {
  calculateShipping(): Number {
    return this.customer.getShippingCost()
  }
}
```

### 4. Primitive Obsession

**Symptom:** Using primitives for domain concepts.

```
// SMELL
function createUser(email: String, age: Number, zipCode: String) {
  // No validation, easy to pass wrong values
  if (!email.contains('@')) throw Error()
  if (age < 0) throw Error()
}

// REFACTORED: Value objects
class Email {
  private value: String
  
  constructor(value: String) {
    if (!value.contains('@')) throw Error('InvalidEmail')
    this.value = value
  }
}

class Age {
  private value: Number
  
  constructor(value: Number) {
    if (value < 0 || value > 150) throw Error('InvalidAge')
    this.value = value
  }
}

function createUser(email: Email, age: Age, address: Address) {
  // Type system prevents invalid data
}
```

### 5. Switch Statements

**Symptom:** Switching on type, repeated across codebase.

```
// SMELL
function getArea(shape: Shape): Number {
  switch (shape.type) {
    case 'circle': return PI * shape.radius ^ 2
    case 'rectangle': return shape.width * shape.height
    case 'triangle': return 0.5 * shape.base * shape.height
  }
}

function getPerimeter(shape: Shape): Number {
  switch (shape.type) {  // Same switch again!
    case 'circle': return 2 * PI * shape.radius
    // ...
  }
}

// REFACTORED: Polymorphism
interface Shape {
  getArea(): Number
  getPerimeter(): Number
}

class Circle implements Shape {
  private radius: Number
  
  constructor(radius: Number) {
    this.radius = radius
  }
  
  getArea(): Number { return PI * this.radius ^ 2 }
  getPerimeter(): Number { return 2 * PI * this.radius }
}
```

### 6. Inappropriate Intimacy

**Symptom:** Classes know too much about each other's internals.

```
// SMELL
class Order {
  process() {
    inventory = new Inventory()
    // Reaching into inventory's internals
    for (item in this.items) {
      stock = inventory.stockLevels[item.sku]
      if (stock.quantity < item.quantity) {
        throw Error('Out of stock')
      }
      inventory.stockLevels[item.sku].quantity -= item.quantity
    }
  }
}

// REFACTORED: Tell, don't ask
class Inventory {
  reserve(items: List<OrderItem>): ReserveResult {
    // Inventory manages its own state
    for (item in items) {
      if (!this.canReserve(item)) {
        return ReserveResult.outOfStock(item)
      }
    }
    this.deductStock(items)
    return ReserveResult.success()
  }
}

class Order {
  process(inventory: Inventory) {
    result = inventory.reserve(this.items)
    if (!result.isSuccess()) {
      throw Error('OutOfStockError')
    }
  }
}
```

### 7. Speculative Generality

**Symptom:** "Just in case" abstractions that aren't used.

```
// SMELL: Over-engineered for hypothetical needs
interface PaymentProcessor {
  process(): Void
  rollback(): Void
  audit(): Void
  generateReport(): Void
  scheduleRecurring(): Void
}

class StripeProcessor implements PaymentProcessor {
  process() { /* actual code */ }
  rollback() { throw Error('Not implemented') }
  audit() { throw Error('Not implemented') }
  generateReport() { throw Error('Not implemented') }
  scheduleRecurring() { throw Error('Not implemented') }
}

// REFACTORED: YAGNI
interface PaymentProcessor {
  process(): Void
}

class StripeProcessor implements PaymentProcessor {
  process() { /* actual code */ }
}
// Add other methods when actually needed
```

---

## Prevention Strategies

1. **Follow Object Calisthenics** - Rules prevent most smells
2. **Practice TDD** - Tests reveal design problems early
3. **Review in pairs** - Fresh eyes catch smells
4. **Refactor continuously** - Don't let smells accumulate
5. **Apply SOLID** - Prevents structural smells
6. **Use static analysis** - Tools catch common issues

---

## When You Find a Smell

1. **Confirm it's a problem** - Not all smells need fixing
2. **Ensure test coverage** - Before refactoring
3. **Refactor in small steps** - Keep tests passing
4. **Commit frequently** - Easy to revert if needed
