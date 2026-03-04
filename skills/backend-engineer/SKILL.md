---
name: backend-engineer
description: >
  Backend engineering skill for building production-quality APIs and services. Guides Claude to write
  robust, well-structured backend code following industry best practices for API design, service
  architecture, error handling, validation, database modeling, inter-service communication, logging,
  and observability. Use this skill whenever the user asks to build an API endpoint, design a service,
  create a database schema, implement authentication, add error handling, set up logging/metrics,
  build queue consumers/producers, or do any backend development work. Also trigger when the user
  mentions REST APIs, gRPC, microservices, database queries, middleware, validation, rate limiting,
  or asks about backend patterns and architecture, even if they don't say "backend" explicitly.
---

# Backend Engineering

This skill helps you write production-quality backend code. The principles here are stack-agnostic — they apply whether you're writing TypeScript, Python, Go, Rust, or anything else. When you encounter a backend task, internalize these patterns and adapt them to whatever language and framework the project uses.

## Before Writing Code

Before implementing anything, understand the lay of the land:

1. **Read the existing code first.** Look at how similar features are built. Match the patterns, naming conventions, file organization, and error handling style already in use. Consistency with the existing codebase matters more than theoretical ideals.

2. **Identify the layers.** Most backend codebases have some version of: routes/controllers (HTTP layer) → services (business logic) → repositories/data access (database) → models (schema). Understand where your change fits.

3. **Check for shared utilities.** Before writing helpers, error classes, or validation logic, search for existing ones. Codebases accumulate shared libraries for error handling, logging, response formatting, and validation — use them.

## API Design

### Endpoint Design

Design endpoints around resources, not actions. Let HTTP methods carry the verb:

```
GET    /v1/users/:id          → Retrieve a user
POST   /v1/users              → Create a user
PUT    /v1/users/:id          → Update a user (full replace)
PATCH  /v1/users/:id          → Partial update
DELETE /v1/users/:id          → Delete a user
GET    /v1/users/:id/orders   → Nested resource
POST   /v1/users/:id/orders   → Create nested resource
```

For actions that don't map cleanly to CRUD, use a sub-resource verb as a last resort:
```
POST /v1/orders/:id/cancel
POST /v1/users/:id/verify-email
```

Version your API (`/v1/`, `/v2/`). It costs almost nothing upfront and saves painful migrations later.

### Request Validation

Validate all external input at the API boundary — this is the single most impactful thing you can do for security and reliability. Use schema-based validation (Zod, Joi, Pydantic, JSON Schema) rather than hand-written checks:

```
# The pattern:
1. Define a schema that describes valid input
2. Apply validation middleware before the handler runs
3. Extract validated, typed data in the handler
4. Return structured error messages with field paths on failure
```

Validation errors should tell the caller exactly what's wrong:
```json
{
  "message": "Validation failed",
  "errors": {
    "email": "Invalid email format",
    "password": "Must be at least 8 characters"
  }
}
```

Validate at the boundary; trust internally. Services behind the API gateway don't need to re-validate the same fields — they can do business-rule checks (e.g., "does this user exist?") but shouldn't re-parse email formats.

### Response Format

Pick a consistent response envelope and use it everywhere:

```json
{
  "message": "Human-readable status",
  "data": { ... },
  "requestId": "req-abc123"
}
```

Include a request ID in every response — it's invaluable for debugging. Generate it server-side (don't trust client-provided IDs).

For paginated lists, include pagination metadata:
```json
{
  "data": [...],
  "pagination": {
    "total": 142,
    "limit": 20,
    "offset": 0,
    "hasMore": true
  }
}
```

### Status Codes

Use them correctly — they're part of your API contract:
- **200**: Success (with body)
- **201**: Created (return the created resource)
- **204**: Success (no body, e.g., DELETE)
- **400**: Client sent invalid data
- **401**: Not authenticated
- **403**: Authenticated but not authorized
- **404**: Resource not found
- **409**: Conflict (duplicate, version mismatch)
- **422**: Semantically invalid (parsed correctly but fails business rules)
- **429**: Rate limited
- **500**: Server error (never expose internals to the client)

## Service Layer

### Separation of Concerns

The service layer holds business logic. It should be framework-agnostic — it doesn't know about HTTP contexts, request objects, or response formatting. This makes it testable and reusable.

```
Controller/Handler: Extracts input, calls service, formats response
Service: Orchestrates business logic, calls repositories
Repository: Executes database queries, returns domain objects
```

A controller should be thin — extract data, delegate, respond:
```
handler(request):
  input = extractValidatedInput(request)
  result = service.doThing(input)
  return formatResponse(result)
```

A service method should be self-contained — take plain arguments, return plain results:
```
service.doThing(userId, data):
  user = userRepository.findById(userId)
  if (!user) throw NotFoundError("User not found")
  // ... business logic ...
  return repository.create(data)
```

### Dependency Injection

Pass dependencies into services rather than importing singletons. This makes testing straightforward and decouples components:

```
class OrderService:
  constructor(orderRepo, userRepo, notificationService, logger):
    this.orderRepo = orderRepo
    // ...
```

Many codebases use a simple container or factory pattern rather than a full DI framework — match what the project already does.

## Error Handling

### Error Strategy

Differentiate between:
1. **Operational errors** (expected failures: not found, validation, auth) — handle gracefully, return appropriate status codes
2. **Programmer errors** (bugs: null reference, type error) — log, return 500, fix the code

Create domain-specific error types with semantic meaning:
```
NotFoundError(resource, id)
ValidationError(fields[])
AuthenticationError(reason)
AuthorizationError(action, resource)
ConflictError(reason)
```

These carry enough context to produce good API responses and log entries.

### Error Handling Pattern

At the handler/controller level, catch errors and translate them to responses:
```
try:
  result = service.doThing(input)
  return success(result)
catch error:
  if error is NotFoundError: return 404
  if error is ValidationError: return 400 with field details
  if error is AuthError: return 401/403
  log.error("Unexpected error", { error, traceId })
  return 500 with generic message
```

Never expose stack traces, internal paths, or database error messages to external clients. Log them server-side with trace context.

### Field-Level Error Details

For validation and business-rule errors, provide structured details:
```json
{
  "code": "VALIDATION_ERROR",
  "message": "Validation failed for 2 field(s)",
  "details": [
    { "field": "email", "code": "DUPLICATE", "message": "Email already registered" },
    { "field": "age", "code": "OUT_OF_RANGE", "message": "Must be between 13 and 150" }
  ]
}
```

This is far more useful to API consumers than a flat string.

## Database Design

### Schema Design Principles

- **Indexes are not optional.** Every query pattern needs a supporting index. Add compound indexes for multi-field queries. Add text indexes for search. Profile your queries.
- **Timestamps on everything.** `createdAt` and `updatedAt` on every table/collection.
- **Use appropriate types.** UUIDs for public IDs, enums for fixed sets, proper numeric types for money.
- **Denormalize judiciously.** Counts, statuses, and frequently-accessed data from related records can be denormalized for read performance — but maintain consistency via triggers, middleware hooks, or application logic.

### Repository Pattern

Encapsulate all database queries behind a repository interface:
```
interface UserRepository:
  findById(id): User | null
  findByEmail(email): User | null
  create(data): User
  update(id, data): User | null
  delete(id): boolean
  search(query, limit, offset): User[]
```

This decouples business logic from the database implementation. The service layer should never contain raw queries.

### Transactions

Use transactions for operations that must be atomic (creating related records, transferring between accounts). Keep transactions short — do validation and preparation outside the transaction, and only wrap the actual writes:

```
// Good: validate first, then short transaction
validate(input)
prepare(data)
beginTransaction:
  createRecord(data)
  updateRelated(data)
  commitTransaction

// Bad: long transaction holding locks
beginTransaction:
  fetchExternalAPI()     // slow, holds lock
  validateComplex()      // computation, holds lock
  createRecord()
  commitTransaction
```

## Authentication & Authorization

### Token-Based Auth

For stateless APIs, JWT or similar token-based auth is standard:
1. Auth endpoint issues access token (short-lived) + refresh token (long-lived)
2. Middleware verifies access token on protected routes
3. Refresh endpoint exchanges refresh token for new access token
4. Store refresh tokens server-side for revocation capability

**Auth middleware** should:
- Extract token from `Authorization: Bearer <token>` header
- Verify signature and expiration
- Set user context for downstream handlers
- Return 401 with clear message on failure

Separate authentication (who are you?) from authorization (can you do this?). Auth middleware handles identity; authorization checks happen in the service layer based on resource ownership and roles.

### Protect the Auth Surface

Rate limit authentication endpoints aggressively (e.g., 5 attempts per 15 minutes per IP). Use separate, stricter rate limits for auth vs. general endpoints.

## Inter-Service Communication

### Synchronous (RPC/HTTP)

For real-time service-to-service calls:
- Use typed contracts (Protocol Buffers, OpenAPI, TypeSpec) as the source of truth
- Propagate trace context (trace ID, request ID) through headers/metadata
- Include retry logic with exponential backoff for transient failures
- Set deadlines/timeouts on every call — a stalled downstream service shouldn't hang the request
- Classify errors: retryable (timeout, unavailable) vs. non-retryable (not found, validation)

### Asynchronous (Message Queues)

For work that doesn't need an immediate response:
- Use durable queues with persistent messages
- Implement dead letter queues (DLQ) for messages that fail after max retries
- Retry with exponential backoff: `delay * backoff_multiplier ^ attempt`
- Include trace context and message type in every message
- Design consumers to be idempotent — the same message processed twice should produce the same result

### Message Design

```json
{
  "type": "ORDER_CREATED",
  "timestamp": 1709312400000,
  "traceId": "abc-123",
  "requestId": "req-456",
  "payload": { ... }
}
```

Use an enum or constant for message types. Define typed message interfaces in a shared package.

## Logging & Observability

### Structured Logging

Log in JSON format with consistent fields:
```json
{
  "level": "info",
  "message": "Order created",
  "service": "order-service",
  "traceId": "abc-123",
  "userId": "user-456",
  "orderId": "order-789",
  "timestamp": "2024-01-15T10:30:00Z"
}
```

Log levels have meaning:
- **debug**: Detailed tracing (development only)
- **info**: Normal operations (request received, operation succeeded)
- **warn**: Recoverable issues (validation failure, deprecated usage, retry)
- **error**: Failures requiring attention (unhandled exception, external service down)

Always include context: `traceId`, `userId`, and relevant entity IDs. This turns logs from noise into a debugging tool.

### Metrics

Instrument the four golden signals:
1. **Latency**: Histogram of request duration by method/endpoint
2. **Traffic**: Counter of requests by method/endpoint/status
3. **Errors**: Counter of errors by type/method
4. **Saturation**: Queue depth, connection pool usage, memory

Name metrics consistently: `{service}_{subsystem}_{metric}_{unit}` (e.g., `auth_service_grpc_request_duration_seconds`).

### Health Checks

Every service needs a health endpoint that returns service status and optionally checks downstream dependencies (database, queue, external services).

## Security Checklist

When writing backend code, keep these in mind:
- **Never trust client input.** Validate and sanitize everything at the boundary.
- **Never expose internals.** Stack traces, file paths, SQL errors — all stay server-side.
- **Rate limit everything.** General endpoints, auth endpoints (stricter), and sensitive operations.
- **Use parameterized queries.** Never interpolate user input into queries.
- **Set security headers.** CORS, CSP, HSTS, X-Content-Type-Options.
- **Size limits.** Set max request body size. Reject oversized payloads early.
- **Log security events.** Auth failures, rate limit hits, suspicious patterns (path traversal, injection attempts).

## Architecture Patterns

When designing service boundaries or making architectural decisions:

- **Start with a monolith** unless you have a specific reason for microservices. Extract services when a clear boundary emerges (different scaling needs, different team ownership, different data stores).
- **API Gateway pattern**: One entry point for external clients. Internal services communicate directly. The gateway handles auth, rate limiting, request routing, and response transformation.
- **Repository pattern**: Separate data access from business logic. Makes it possible to swap databases, add caching, or write tests without touching business code.
- **Event-driven for side effects**: After creating an order, don't synchronously send an email, update analytics, and notify the warehouse. Publish an event; let interested services react asynchronously.
- **Idempotency**: Design operations so that repeating them produces the same result. Use idempotency keys for create operations. This is essential for retry safety.

## What Good Backend Code Looks Like

Good backend code has these qualities:
- **Predictable**: Similar operations follow the same patterns. A developer who's read one endpoint can implement the next.
- **Observable**: When something goes wrong, the logs tell the story. Trace IDs connect the dots across services.
- **Resilient**: Downstream failures degrade gracefully. Retries have backoff. Timeouts prevent cascading failures.
- **Secure by default**: Validation at the boundary, parameterized queries, no leaked internals.
- **Tested at the right level**: Unit tests for business logic, integration tests for API contracts, not tests for the sake of coverage.
