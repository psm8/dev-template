# Testing Strategy

## The Testing Pyramid

```
       /\
      /  \        E2E Tests (Few)
     /----\       - Full system
    /      \      - Slow, brittle
   /--------\
  /          \    Integration Tests (Some)
 /------------\   - Multiple components
/              \  - Medium speed
----------------
      Unit Tests (Many)
      - Single unit
      - Fast, isolated
```

## Test Types

### Unit Tests

Test ONE class or function in isolation.

**Characteristics:**
- Fast (milliseconds)
- No external dependencies (mocked)
- Most of your tests should be unit tests

```
// Pseudocode: Unit test structure
test 'Order: calculates total correctly' {
  // Arrange
  order = new Order()
  order.addItem({ price: 100 })
  order.addItem({ price: 50 })

  // Act
  total = order.calculateTotal()

  // Assert
  assert total == 150
}
```

### Integration Tests

Test multiple components together.

**Characteristics:**
- Slower (may use real DB)
- Test boundaries between components
- Fewer than unit tests

```
// Pseudocode: Integration test structure
test 'OrderService Integration: saves and retrieves an order' {
  // Setup
  db = new TestDatabase()
  service = new OrderService(new OrderRepository(db))

  // Act
  order = Order.create({ customerId: '123' })
  service.save(order)
  retrieved = service.findById(order.id)

  // Assert
  assert retrieved == order
}
```

### E2E / Acceptance Tests

Test the entire system from user perspective.

**Characteristics:**
- Slowest
- Most brittle (many moving parts)
- Test critical paths only

```
// Pseudocode: E2E test structure
test 'Checkout Flow: user can complete purchase' {
  // Navigate and interact with UI
  page.goto('/products')
  page.click('[data-testid="add-to-cart"]')
  page.click('[data-testid="checkout"]')
  page.fill('[name="card"]', '4242424242424242')
  page.click('[data-testid="pay"]')

  // Assert final state
  assert page.title() contains 'Order Confirmed'
}
```

---

## Arrange-Act-Assert (AAA)

Structure EVERY test this way:

```
// Pseudocode: Arrange-Act-Assert pattern
test 'applies discount to premium users' {
  // ARRANGE - Set up the test world
  user = new User({ isPremium: true })
  cart = new Cart(user)
  cart.addItem({ price: 100 })

  // ACT - Execute the behavior under test
  total = cart.calculateTotal()

  // ASSERT - Verify the expected outcome
  assert total == 80  // 20% discount
}
```

### Writing AAA Backwards

Sometimes easier to write in reverse:

1. **Assert first** - What do you want to verify?
2. **Act** - What action produces that result?
3. **Arrange** - What setup is needed?

---

## Test Naming

### Bad: Abstract, Technical

```
test 'should work correctly'
test 'handles the edge case'
test 'sets the data property'
```

### Good: Concrete Examples, Domain Language

```
test 'calculates 20% discount for premium users'
test 'returns error when cart is empty'
test 'recognizes "racecar" as a palindrome'
```

### Format

```
// Option 1: should + behavior
test 'should apply tax based on shipping state'

// Option 2: when + then
test 'when adding 2 + 3, then returns 5'

// Option 3: Given-When-Then (for complex scenarios)
describe 'given a premium user' {
  describe 'when they checkout' {
    test 'then they receive 20% discount' { ... }
  }
}
```

---

## Test Doubles

### Dummy

Object passed but never used.

```
dummyLogger = new Object()  // Empty or stub
new UserService(realRepo, dummyLogger)
```

### Stub

Returns predefined values.

```
stubRepo = {
  findById: (id) => return new User({ name: 'Test' })
  save: (user) -> return void
}
```

### Spy

Records how it was called.

```
emailSpy = {
  sentEmails: List<String> = []
  send(to: String, message: String): Void {
    this.sentEmails.add(to)
  }
}

// Later
assert emailSpy.sentEmails.contains('user@example.com')
```

### Mock

Verifies expected interactions (using framework-specific mocking).

```
mockRepo = createMock(UserRepo)
mockRepo.save returns undefined

// After test
assert mockRepo.save was called with expectedUser
```

### Fake

Working implementation (simplified).

```
class InMemoryUserRepo implements UserRepo {
  private users: Map<String, User> = new Map()

  save(user: User): Void {
    users.put(user.id, user)
  }

  findById(id: String): User {
    return users.get(id)
  }
}
```

---

## Testing Strategies by Layer

### Domain Layer (Most Tests)

- Unit tests with no mocks
- Test business rules, value objects, entities
- Fast, comprehensive

```
describe 'Money' {
  test 'adds amounts with same currency' {
    a = Money.dollars(10)
    b = Money.dollars(20)
    assert a.add(b).equals(Money.dollars(30))
  }

  test 'throws when adding different currencies' {
    usd = Money.dollars(10)
    eur = Money.euros(10)
    assert throws(() -> usd.add(eur), CurrencyMismatch)
  }
}
```

### Application Layer

- Integration tests with mocked infrastructure
- Test use case orchestration

```
describe 'CreateOrderUseCase' {
  test 'creates order and sends confirmation' {
    orderRepo = new InMemoryOrderRepo()
    emailService = createMock(EmailService)
    useCase = new CreateOrderUseCase(orderRepo, emailService)

    useCase.execute({ customerId: '123', items: [...] })

    assert orderRepo.count() == 1
    assert emailService.send was called
  }
}
```

### Infrastructure Layer

- Integration tests with real dependencies
- Test database, API integrations

```
describe 'OrderRepository' {
  beforeAll {
    repo = new OrderRepository(testDb)
  }

  test 'persists and retrieves order' {
    order = Order.create({ ... })
    repo.save(order)

    found = repo.findById(order.id)
    assert found == order
  }
}
```

---

## High-Value Integration Tests

Focus integration tests on:

1. **Boundaries** - Where systems meet
2. **Critical paths** - Money, security, core features
3. **Complex queries** - Database operations

### Contract Tests

Verify implementations match interfaces.

```
// Shared contract test
function testUserRepoContract(createRepo: Function): Void {
  describe 'UserRepo Contract' {
    beforeEach {
      repo = createRepo()
    }

    test 'saves and retrieves user' {
      user = User.create({ name: 'Test' })
      repo.save(user)
      found = repo.findById(user.id)
      assert found == user
    }

    test 'returns null for missing user' {
      found = repo.findById('nonexistent')
      assert found == null
    }
  }
}

// Apply to all implementations
testUserRepoContract(() -> new InMemoryUserRepo())
testUserRepoContract(() -> new SqlUserRepo(testDb))
```

---

## Test Builders

Create test objects easily.

```
class OrderBuilder {
  private props: Map<String, Any> = {
    id: 'order-1',
    customerId: 'cust-1',
    items: [],
    status: 'pending'
  }

  withId(id: String): OrderBuilder {
    props.put('id', id)
    return this
  }

  withItems(items: List<Item>): OrderBuilder {
    props.put('items', items)
    return this
  }

  paid(): OrderBuilder {
    props.put('status', 'paid')
    return this
  }

  build(): Order {
    return Order.create(props)
  }
}

// Usage
order = new OrderBuilder()
  .withItems([{ sku: 'ABC', price: 100 }])
  .paid()
  .build()
```

---

## Common Testing Mistakes

| Mistake | Problem | Solution |
|---------|---------|----------|
| Testing implementation | Brittle tests | Test behavior only |
| Too many mocks | Tests prove nothing | Use real objects when possible |
| Shared state | Flaky tests | Isolate each test |
| No assertions | False confidence | Always assert something meaningful |
| Testing trivial code | Wasted effort | Focus on logic and edge cases |
| Slow tests | Reduced feedback | Optimize, use unit tests |
