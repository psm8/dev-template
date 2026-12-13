# Design Patterns

## What Are Design Patterns?

Reusable solutions to common design problems. A shared vocabulary for discussing design.

## WARNING: Don't Force Patterns

> "Let patterns emerge from refactoring, don't force them upfront."

Patterns should solve problems you HAVE, not problems you MIGHT have.

## When to Use Patterns

1. **You recognize the problem** - You've seen it before
2. **The pattern fits** - Not forcing it
3. **It simplifies** - Doesn't add unnecessary complexity
4. **Team understands it** - Shared knowledge

---

## Creational Patterns

### Singleton

**Purpose:** Ensure only one instance exists.

**When to use:** Global configuration, connection pools, logging.

**Warning:** Often overused. Consider dependency injection instead.

```
class Logger
  private static instance
  
  private constructor()
  
  static function getInstance()
    if Logger.instance is null
      Logger.instance = new Logger()
    return Logger.instance
  
  function log(message)
    // log message
```

### Factory

**Purpose:** Create objects without specifying exact class.

**When to use:** Object creation logic is complex, or varies by type.

```
interface Notification
  function send(message)

class EmailNotification implements Notification
  // implementation

class SMSNotification implements Notification
  // implementation

class PushNotification implements Notification
  // implementation

class NotificationFactory
  function create(type) returns Notification
    switch type
      case 'email': return new EmailNotification()
      case 'sms': return new SMSNotification()
      case 'push': return new PushNotification()
```

### Builder

**Purpose:** Construct complex objects step by step.

**When to use:** Objects with many optional parameters, test data creation.

```
class UserBuilder
  private user = empty object
  
  function withName(name) returns UserBuilder
    this.user.name = name
    return this
  
  function withEmail(email) returns UserBuilder
    this.user.email = email
    return this
  
  function withAge(age) returns UserBuilder
    this.user.age = age
    return this
  
  function build() returns User
    return new User(this.user.name, this.user.email, this.user.age)

// Usage
user = new UserBuilder()
  .withName('Alice')
  .withEmail('alice@example.com')
  .build()
```

### Prototype

**Purpose:** Create new objects by cloning existing ones.

**When to use:** Object creation is expensive, or you need copies with slight variations.

```
interface Prototype
  function clone() returns Prototype

class Document implements Prototype
  constructor(title, content, metadata)
    this.title = title
    this.content = content
    this.metadata = metadata
  
  function clone() returns Document
    return new Document(
      this.title,
      this.content,
      copy(this.metadata)
    )
```

---

## Structural Patterns

### Adapter

**Purpose:** Make incompatible interfaces work together.

**When to use:** Integrating third-party libraries, legacy code.

```
// Third-party library with different interface
class OldPaymentAPI
  function makePayment(cents) returns boolean
    // implementation

// Our interface
interface PaymentGateway
  function charge(amount) returns ChargeResult

// Adapter
class OldPaymentAdapter implements PaymentGateway
  constructor(oldAPI)
    this.oldAPI = oldAPI
  
  function charge(amount) returns ChargeResult
    cents = amount.toCents()
    success = this.oldAPI.makePayment(cents)
    return success ? ChargeResult.success() : ChargeResult.failed()
```

### Decorator

**Purpose:** Add behavior to objects dynamically.

**When to use:** Adding features without modifying existing code.

```
interface Notifier
  function send(message)

class EmailNotifier implements Notifier
  function send(message)
    print('Email: ' + message)

// Decorators
class SMSDecorator implements Notifier
  constructor(wrapped)
    this.wrapped = wrapped
  
  function send(message)
    this.wrapped.send(message)
    print('SMS: ' + message)

class SlackDecorator implements Notifier
  constructor(wrapped)
    this.wrapped = wrapped
  
  function send(message)
    this.wrapped.send(message)
    print('Slack: ' + message)

// Usage - compose behaviors
notifier = new SlackDecorator(
  new SMSDecorator(
    new EmailNotifier()
  )
)
notifier.send('Alert!')  // Sends to all three
```

### Proxy

**Purpose:** Control access to an object.

**When to use:** Lazy loading, access control, logging, caching.

```
interface Image
  function display()

class RealImage implements Image
  constructor(filename)
    this.filename = filename
    this.loadFromDisk()  // Expensive
  
  private function loadFromDisk()
    // load from disk
  
  function display()
    // display image

// Lazy loading proxy
class ImageProxy implements Image
  private realImage = null
  
  constructor(filename)
    this.filename = filename
  
  function display()
    if this.realImage is null
      this.realImage = new RealImage(this.filename)
    this.realImage.display()
```

### Composite

**Purpose:** Treat individual objects and compositions uniformly.

**When to use:** Tree structures, hierarchies (files/folders, UI components).

```
interface Component
  function getPrice() returns number

class Product implements Component
  constructor(price)
    this.price = price
  
  function getPrice() returns number
    return this.price

class Box implements Component
  private children = []
  
  function add(component)
    this.children.push(component)
  
  function getPrice() returns number
    sum = 0
    for each child in this.children
      sum = sum + child.getPrice()
    return sum

// Usage
smallBox = new Box()
smallBox.add(new Product(10))
smallBox.add(new Product(20))

bigBox = new Box()
bigBox.add(smallBox)
bigBox.add(new Product(50))

print(bigBox.getPrice())  // 80
```

---

## Behavioral Patterns

### Strategy

**Purpose:** Define a family of algorithms, make them interchangeable.

**When to use:** Multiple ways to do something, switchable at runtime.

```
interface PricingStrategy
  function calculate(basePrice) returns number

class RegularPricing implements PricingStrategy
  function calculate(basePrice) returns number
    return basePrice

class PremiumDiscount implements PricingStrategy
  function calculate(basePrice) returns number
    return basePrice * 0.8  // 20% off

class BlackFriday implements PricingStrategy
  function calculate(basePrice) returns number
    return basePrice * 0.5  // 50% off

class ShoppingCart
  constructor(pricing)
    this.pricing = pricing
  
  function calculateTotal(items) returns number
    base = 0
    for each item in items
      base = base + item.price
    return this.pricing.calculate(base)
```

### Observer

**Purpose:** Notify multiple objects about state changes.

**When to use:** Event systems, pub/sub, reactive updates.

```
interface Observer
  function update(event)

class EventEmitter
  private observers = []
  
  function subscribe(observer)
    this.observers.push(observer)
  
  function unsubscribe(observer)
    this.observers = filter(this.observers, o => o not equals observer)
  
  function notify(event)
    for each observer in this.observers
      observer.update(event)

// Usage
class OrderService extends EventEmitter
  function placeOrder(order)
    // Process order...
    this.notify({ type: 'ORDER_PLACED', order: order })

class EmailService implements Observer
  function update(event)
    if event.type equals 'ORDER_PLACED'
      this.sendConfirmation(event.order)
```

### Template Method

**Purpose:** Define algorithm skeleton, let subclasses override steps.

**When to use:** Common algorithm with varying steps.

```
abstract class DataExporter
  // Template method - defines the algorithm
  function export(data)
    this.validate(data)
    formatted = this.format(data)
    this.write(formatted)
    this.notify()
  
  // Common steps
  private function validate(data)
    // validation logic
  
  private function notify()
    // notify logic
  
  // Steps to override
  protected abstract function format(data) returns string
  protected abstract function write(content)

class CSVExporter extends DataExporter
  protected function format(data) returns string
    return join(map(data, d => d.toCSV()), '\n')
  
  protected function write(content)
    writeFile('export.csv', content)

class JSONExporter extends DataExporter
  protected function format(data) returns string
    return toJSON(data)
  
  protected function write(content)
    writeFile('export.json', content)
```

### Command

**Purpose:** Encapsulate a request as an object.

**When to use:** Undo/redo, queuing, logging actions.

```
interface Command
  function execute()
  function undo()

class AddItemCommand implements Command
  constructor(cart, item)
    this.cart = cart
    this.item = item
  
  function execute()
    this.cart.add(this.item)
  
  function undo()
    this.cart.remove(this.item)

class CommandHistory
  private history = []
  
  function execute(command)
    command.execute()
    this.history.push(command)
  
  function undo()
    command = this.history.pop()
    if command is not null
      command.undo()
```

---

## Pattern Awareness

### The Four-Dimensional Lens

When analyzing new code/libraries, ask:

1. **What problem does it solve?** (Creational, Structural, Behavioral)
2. **What scope?** (Object-level, Class-level, System-level)
3. **When is it applied?** (Compile-time, Runtime)
4. **How coupled?** (Tight, Loose)

This helps recognize patterns even in unfamiliar code.

---

## Anti-Patterns to Avoid

| Anti-Pattern | Problem | Solution |
|--------------|---------|----------|
| **God Object** | Class does everything | Split by responsibility |
| **Spaghetti Code** | Tangled, no structure | Refactor to layers |
| **Golden Hammer** | Using one pattern for everything | Match pattern to problem |
| **Premature Optimization** | Optimizing before needed | YAGNI, profile first |
| **Copy-Paste Programming** | Duplication | Extract, Rule of Three |
