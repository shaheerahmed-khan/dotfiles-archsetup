---
name: dotnet-patterns
description: "Use for C#/.NET code review, refactoring, or best practices. Trigger on 'C#', '.NET', 'dotnet', 'EF Core', 'minimal API', 'dependency injection'."
---

# .NET / C# Patterns

Modern C# and ASP.NET Core idioms.

## C# Modern Features

```csharp
// Use primary constructors (C# 12)
public class UserService(DatabaseContext db, ICacheService cache)
{
    public async Task<User?> GetUserAsync(string id)
    {
        return await cache.GetOrCreateAsync($"user:{id}", 
            () => db.Users.FindAsync(id));
    }
}

// File-scoped namespaces
namespace MyApp.Services;

// Record types for immutable data
public record UserDto(string Id, string Name, string Email);
public record CreateUserDto(string Name, string Email);

// Pattern matching
public string GetDiscount(User user) => user switch
{
    { Role: Role.Admin } => "30%",
    { Membership: Membership.Premium, OrderCount: > 10 } => "15%",
    { OrderCount: > 5 } => "10%",
    _ => "5%"
};

// Null-conditional with null-coalescing
var name = user?.Profile?.DisplayName ?? "Anonymous";
```

## Dependency Injection

```csharp
// Register services in Program.cs
builder.Services.AddScoped<IUserService, UserService>();
builder.Services.AddSingleton<ICacheService, RedisCacheService>();

// Use constructor injection
public class OrderService(
    IOrderRepository orderRepo,
    IUserService userService,
    ILogger<OrderService> logger)
{
    public async Task<Order> CreateOrderAsync(CreateOrderDto dto)
    {
        var user = await userService.GetUserAsync(dto.UserId)
            ?? throw new NotFoundException("User", dto.UserId);
        
        logger.LogInformation("Creating order for {UserId}", dto.UserId);
        
        return await orderRepo.CreateAsync(new Order
        {
            UserId = dto.UserId,
            Items = dto.Items,
            CreatedAt = DateTime.UtcNow
        });
    }
}
```

## Minimal APIs

```csharp
var app = builder.Build();

// Group endpoints
var users = app.MapGroup("/api/users")
    .WithTags("Users")
    .RequireAuthorization();

users.MapGet("/", async (IUserService service) =>
    await service.GetAllAsync())
    .Produces<List<UserDto>>();

users.MapGet("/{id}", async (string id, IUserService service) =>
    await service.GetByIdAsync(id) is User user
        ? Results.Ok(user)
        : Results.NotFound())
    .Produces<UserDto>()
    .Produces(404);

users.MapPost("/", async (CreateUserDto dto, IUserService service) =>
{
    var user = await service.CreateAsync(dto);
    return Results.Created($"/api/users/{user.Id}", user);
})
    .Validate<CreateUserDto>()
    .Produces<UserDto>(201);

// Filters for cross-cutting concerns
app.MapControllers()
    .AddFilter<LoggingFilter>()
    .AddFilter<ValidationFilter>();
```

## EF Core Patterns

```csharp
// Configure with Fluent API
public class UserConfiguration : IEntityTypeConfiguration<User>
{
    public void Configure(EntityTypeBuilder<User> builder)
    {
        builder.HasKey(u => u.Id);
        builder.Property(u => u.Email).HasMaxLength(256).IsRequired();
        builder.HasIndex(u => u.Email).IsUnique();
        
        builder.HasOne(u => u.Profile)
            .WithOne(p => p.User)
            .HasForeignKey<Profile>(p => p.UserId);
    }
}

// Repository pattern with specification
public class UserRepository : Repository<User>, IUserRepository
{
    public async Task<User?> GetByEmailAsync(string email)
    {
        return await Context.Users
            .FirstOrDefaultAsync(u => u.Email == email);
    }
}

// Use AsNoTracking for read-only queries
var users = await db.Users
    .AsNoTracking()
    .Where(u => u.IsActive)
    .ToListAsync();
```

## Async Patterns

```csharp
// Always use CancellationToken
public async Task<User> GetUserAsync(
    string id, 
    CancellationToken cancellationToken = default)
{
    return await db.Users
        .FindAsync(new object[] { id }, cancellationToken)
        ?? throw new NotFoundException("User", id);
}

// ConfigureAwait(false) in library code
public async Task ProcessAsync()
{
    var data = await _httpClient.GetStringAsync(url)
        .ConfigureAwait(false);  // don't capture context
    
    await ProcessDataAsync(data)
        .ConfigureAwait(false);
}
```

## Anti-Patterns

```csharp
// Bad: synchronous I/O
var users = db.Users.Where(u => u.IsActive).ToList();

// Good: async
var users = await db.Users
    .Where(u => u.IsActive)
    .ToListAsync();

// Bad: string concatenation
var query = "SELECT * FROM Users WHERE Name = '" + name + "'";

// Good: parameterized (EF handles this)
var users = await db.Users
    .Where(u => u.Name == name)
    .ToListAsync();

// Bad: swallowing exceptions
try { ... } catch { }

// Good: specific handling or rethrow
try { ... } 
catch (NotFoundException) { throw; }
catch (Exception ex) 
{ 
    logger.LogError(ex, "Error"); 
    throw new ServiceException("Failed", ex);
}
```
