//
//  StartupError.swift
//
//  Copyright © 2025 StartupKit. All rights reserved.
//

import Foundation

/// Errors that can occur during startup command execution.
public enum StartupError: Error, LocalizedError, Sendable {
    /// A critical command failed, halting startup.
    case criticalFailure(command: String, underlyingError: Error)

    /// The startup sequence was cancelled.
    case cancelled

    /// A command timed out.
    case timeout(command: String, duration: TimeInterval)

    public var errorDescription: String? {
        switch self {
        case .criticalFailure(let command, let error):
            return "Critical startup command '\(command)' failed: \(error.localizedDescription)"
        case .cancelled:
            return "Startup sequence was cancelled"
        case .timeout(let command, let duration):
            return "Command '\(command)' timed out after \(duration) seconds"
        }
    }
}

/// Result of a single command execution.
public enum CommandResult: Sendable {
    /// The command executed successfully.
    case success(String)

    /// The command failed with an error.
    case failure(String, Error)

    /// The command identifier.
    public var identifier: String {
        switch self {
        case .success(let id), .failure(let id, _):
            return id
        }
    }

    /// Whether the command succeeded.
    public var isSuccess: Bool {
        if case .success = self { return true }
        return false
    }
}

/// Result of the entire startup sequence.
public struct StartupResult: Sendable {
    /// Individual command results in execution order.
    public let results: [CommandResult]

    /// Total execution duration.
    public let duration: TimeInterval

    /// Commands that executed successfully.
    public var successfulCommands: [String] {
        results.compactMap { result in
            if case .success(let id) = result { return id }
            return nil
        }
    }

    /// Commands that failed.
    public var failedCommands: [(command: String, error: Error)] {
        results.compactMap { result in
            if case .failure(let id, let error) = result {
                return (id, error)
            }
            return nil
        }
    }

    /// Whether all commands succeeded.
    public var isSuccess: Bool {
        failedCommands.isEmpty
    }

    /// Creates a new startup result.
    public init(results: [CommandResult], duration: TimeInterval) {
        self.results = results
        self.duration = duration
    }
}
