//
//  StartupCommand.swift
//
//  Copyright © 2025 StartupKit. All rights reserved.
//

import Foundation

/// A startup command that executes during app initialization.
///
/// Implement this protocol to create custom startup commands. Commands are
/// executed sequentially in priority order by `StartupCommandBuilder`.
///
/// ## Creating a Command
///
/// ```swift
/// struct ConfigureLoggingCommand: StartupCommand {
///     let identifier = "configure-logging"
///     let priority = StartupPriority.critical
///
///     func execute() async throws {
///         Logger.shared.logLevel = .debug
///     }
/// }
/// ```
///
/// ## Priority Ordering
///
/// Commands are sorted by priority before execution:
/// 1. `critical` - Must succeed for app to function
/// 2. `high` - Important, should complete early
/// 3. `normal` - Standard initialization
/// 4. `background` - Can complete later
///
/// ## Error Handling
///
/// - Critical command failures stop the entire startup sequence
/// - Non-critical failures are logged but don't halt startup
///
public protocol StartupCommand: Sendable {
    /// A unique identifier for this command.
    ///
    /// Used for logging, debugging, and error reporting.
    /// Should be descriptive, e.g., "configure-logging", "setup-database".
    var identifier: String { get }

    /// The execution priority of this command.
    ///
    /// Commands execute in priority order. Defaults to `.normal`.
    var priority: StartupPriority { get }

    /// Executes the startup command.
    ///
    /// This method is called by `StartupCommandBuilder` during app initialization.
    /// Implement your initialization logic here.
    ///
    /// - Throws: Any error that should be reported. Critical command errors halt startup.
    func execute() async throws
}

// MARK: - Default Implementations

public extension StartupCommand {
    /// Default priority is normal.
    var priority: StartupPriority { .normal }
}
