# StartupKit

A lightweight, async-first command pattern framework for organizing iOS app initialization.

## Features

- Async/await support for modern Swift concurrency
- Priority-based command execution (critical, high, normal, background)
- Sequential execution guarantees command dependencies
- Critical failure detection halts startup immediately
- Non-critical failures continue execution with detailed reporting
- Zero external dependencies
- Full unit test coverage

## Installation

### Swift Package Manager

Add StartupKit to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/Marquis103/StartupKit", branch: "main")
]
```

Then add StartupKit to your target dependencies:

```swift
.target(
    name: "YourApp",
    dependencies: ["StartupKit"]
)
```

> **Note**: This is a private repository. Ensure you have access configured.

## Usage

### Basic Setup

```swift
import StartupKit

// In your AppDelegate or App initialization
@main
struct MyApp: App {
    init() {
        Task {
            do {
                let result = try await StartupCommandBuilder()
                    .add(ConfigureLoggingCommand())
                    .add(ConfigureAnalyticsCommand())
                    .add(ConfigureNetworkingCommand())
                    .execute()

                if result.isSuccess {
                    print("Startup completed in \(result.duration)s")
                }
            } catch {
                print("Startup failed: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

### Creating Commands

Implement the `StartupCommand` protocol:

```swift
import StartupKit

struct ConfigureLoggingCommand: StartupCommand {
    let identifier = "configure-logging"
    let priority = StartupPriority.critical

    func execute() async throws {
        #if DEBUG
        Logger.shared.logLevel = .debug
        #else
        Logger.shared.logLevel = .info
        #endif
    }
}

struct ConfigureAnalyticsCommand: StartupCommand {
    let identifier = "configure-analytics"
    let priority = StartupPriority.high

    func execute() async throws {
        await AnalyticsService.shared.initialize()
    }
}
```

### Priority Levels

Commands are sorted and executed by priority:

| Priority | Use Case | Failure Behavior |
|----------|----------|------------------|
| `.critical` | Logging, crash reporting, security | Halts startup |
| `.high` | Database, networking, DI container | Continues |
| `.normal` | Analytics, appearance, preferences | Continues |
| `.background` | Remote config, prefetch, A/B testing | Continues |

```swift
try await StartupCommandBuilder()
    .add(BackgroundCommand())     // Runs 4th (priority: .background)
    .add(CriticalCommand())       // Runs 1st (priority: .critical)
    .add(NormalCommand())         // Runs 3rd (priority: .normal)
    .add(HighCommand())           // Runs 2nd (priority: .high)
    .execute()
```

### Conditional Commands

```swift
try await StartupCommandBuilder()
    .add(ConfigureLoggingCommand())
    .addIf(FeatureFlags.analyticsEnabled, ConfigureAnalyticsCommand())
    .addIf(Environment.isProduction, ConfigureCrashReportingCommand())
    .execute()
```

### Timeout Support

```swift
let result = try await StartupCommandBuilder()
    .add(commands)
    .execute(timeout: 10.0) // 10 second timeout
```

### Handling Results

```swift
let result = try await builder.execute()

// Check overall success
if result.isSuccess {
    print("All commands succeeded")
}

// Inspect individual results
for commandResult in result.results {
    switch commandResult {
    case .success(let identifier):
        print("\(identifier) succeeded")
    case .failure(let identifier, let error):
        print("\(identifier) failed: \(error)")
    }
}

// Get lists of successes/failures
print("Succeeded: \(result.successfulCommands)")
print("Failed: \(result.failedCommands.map { $0.command })")
print("Duration: \(result.duration)s")
```

### Error Handling

Critical command failures throw `StartupError.criticalFailure`:

```swift
do {
    try await builder.execute()
} catch let error as StartupError {
    switch error {
    case .criticalFailure(let command, let underlying):
        // Handle critical failure - app may not function correctly
        fatalError("Critical startup command '\(command)' failed: \(underlying)")
    case .timeout(let command, let duration):
        // Handle timeout
        print("Startup timed out after \(duration)s")
    case .cancelled:
        // Handle cancellation
        break
    }
}
```

## Testing

Mock commands for unit testing:

```swift
struct MockCommand: StartupCommand {
    let identifier: String
    let priority: StartupPriority
    let shouldFail: Bool

    func execute() async throws {
        if shouldFail {
            throw TestError.commandFailed
        }
    }
}

func testStartupSequence() async throws {
    let result = try await StartupCommandBuilder()
        .add(MockCommand(identifier: "test", priority: .normal, shouldFail: false))
        .execute()

    XCTAssertTrue(result.isSuccess)
}
```

## Integration with DI

StartupKit is dependency-injection agnostic. Pass dependencies via initializers:

```swift
struct ConfigureLoggingCommand: StartupCommand {
    let identifier = "configure-logging"
    let priority = StartupPriority.critical
    let logger: Logger

    init(logger: Logger) {
        self.logger = logger
    }

    func execute() async throws {
        logger.configure()
    }
}

// Usage with DIKit or any DI framework
let logger = DI.container.resolve(\.logger)
try await StartupCommandBuilder()
    .add(ConfigureLoggingCommand(logger: logger))
    .execute()
```

## Requirements

- iOS 15.0+
- macOS 12.0+
- tvOS 15.0+
- watchOS 8.0+
- Swift 5.9+

## License

Copyright © 2025 StartupKit. All rights reserved.
