//
//  StartupCommandBuilder.swift
//
//  Copyright © 2025 StartupKit. All rights reserved.
//

import Foundation

/// A builder for constructing and executing startup command sequences.
///
/// `StartupCommandBuilder` uses the Builder pattern to organize app initialization
/// tasks. Commands are added via method chaining and executed sequentially in
/// priority order.
///
/// ## Basic Usage
///
/// ```swift
/// let result = try await StartupCommandBuilder()
///     .add(ConfigureLoggingCommand())
///     .add(ConfigureAnalyticsCommand())
///     .add(ConfigureNetworkingCommand())
///     .execute()
///
/// if result.isSuccess {
///     print("Startup completed in \(result.duration)s")
/// }
/// ```
///
/// ## Priority Ordering
///
/// Commands are automatically sorted by priority before execution:
///
/// ```swift
/// try await StartupCommandBuilder()
///     .add(BackgroundCommand())     // priority: .background
///     .add(CriticalCommand())       // priority: .critical
///     .add(NormalCommand())         // priority: .normal
///     .execute()
///
/// // Execution order: CriticalCommand -> NormalCommand -> BackgroundCommand
/// ```
///
/// ## Error Handling
///
/// - Critical command failures throw `StartupError.criticalFailure`
/// - Non-critical failures are captured in the result but don't halt execution
///
/// ## Thread Safety
///
/// The builder should be used from a single async context. Command execution
/// happens sequentially to ensure proper ordering.
///
@MainActor
public final class StartupCommandBuilder {

    // MARK: - Properties

    private var commands: [any StartupCommand] = []

    // MARK: - Initialization

    /// Creates a new startup command builder.
    public init() {}

    // MARK: - Builder Methods

    /// Adds a command to the execution queue.
    ///
    /// Commands are sorted by priority when `execute()` is called,
    /// so the order of `add()` calls only matters for commands with
    /// the same priority.
    ///
    /// - Parameter command: The command to add.
    /// - Returns: The builder instance for method chaining.
    @discardableResult
    public func add(_ command: any StartupCommand) -> StartupCommandBuilder {
        commands.append(command)
        return self
    }

    /// Adds multiple commands to the execution queue.
    ///
    /// - Parameter commands: An array of commands to add.
    /// - Returns: The builder instance for method chaining.
    @discardableResult
    public func add(_ commands: [any StartupCommand]) -> StartupCommandBuilder {
        self.commands.append(contentsOf: commands)
        return self
    }

    /// Conditionally adds a command to the execution queue.
    ///
    /// - Parameters:
    ///   - condition: A closure that determines if the command should be added.
    ///   - command: The command to add if the condition is true.
    /// - Returns: The builder instance for method chaining.
    @discardableResult
    public func addIf(
        _ condition: @autoclosure () -> Bool,
        _ command: any StartupCommand
    ) -> StartupCommandBuilder {
        if condition() {
            commands.append(command)
        }
        return self
    }

    /// Executes all commands in priority order.
    ///
    /// Commands are sorted by priority (critical first, then high, normal, background).
    /// Within the same priority level, commands execute in the order they were added.
    ///
    /// Execution is sequential - each command awaits completion before the next starts.
    /// This ensures dependent commands have their dependencies ready.
    ///
    /// - Returns: A `StartupResult` containing success/failure information for each command.
    /// - Throws: `StartupError.criticalFailure` if a critical command fails.
    public func execute() async throws -> StartupResult {
        let startTime = Date()
        let sortedCommands = commands.sorted { $0.priority < $1.priority }
        var results: [CommandResult] = []

        for command in sortedCommands {
            do {
                try await command.execute()
                results.append(.success(command.identifier))
            } catch {
                results.append(.failure(command.identifier, error))

                // Critical failures halt startup
                if command.priority == .critical {
                    throw StartupError.criticalFailure(
                        command: command.identifier,
                        underlyingError: error
                    )
                }
            }
        }

        let duration = Date().timeIntervalSince(startTime)
        return StartupResult(results: results, duration: duration)
    }

    /// Executes all commands with a timeout.
    ///
    /// If execution takes longer than the specified timeout, throws `StartupError.timeout`.
    ///
    /// - Parameter timeout: Maximum execution time in seconds.
    /// - Returns: A `StartupResult` containing success/failure information.
    /// - Throws: `StartupError.timeout` if execution exceeds the timeout.
    public func execute(timeout: TimeInterval) async throws -> StartupResult {
        try await withThrowingTaskGroup(of: StartupResult.self) { group in
            group.addTask {
                try await self.execute()
            }

            group.addTask {
                try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                throw StartupError.timeout(command: "startup-sequence", duration: timeout)
            }

            guard let result = try await group.next() else {
                throw StartupError.cancelled
            }

            group.cancelAll()
            return result
        }
    }

    /// Clears all commands from the execution queue.
    public func reset() {
        commands.removeAll()
    }

    /// The number of commands in the queue.
    public var commandCount: Int {
        commands.count
    }
}
