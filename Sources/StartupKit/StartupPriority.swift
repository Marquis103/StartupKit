//
//  StartupPriority.swift
//
//  Copyright © 2025 StartupKit. All rights reserved.
//

import Foundation

/// Defines execution priority for startup commands.
///
/// Commands are executed in priority order (critical first, then high, normal, background).
/// Within the same priority level, commands execute in the order they were added.
///
/// ## Priority Levels
///
/// - `critical`: Essential commands that must succeed for the app to function.
///   Examples: Logging setup, crash reporting, security initialization.
///   If a critical command fails, startup stops immediately.
///
/// - `high`: Important commands that should complete early.
///   Examples: Database setup, network configuration, DI container.
///
/// - `normal`: Standard priority for typical initialization tasks.
///   Examples: Analytics, appearance, user preferences.
///
/// - `background`: Low-priority commands that can run later.
///   Examples: Remote config, content prefetch, A/B testing.
///
public enum StartupPriority: Int, Comparable, Sendable, CaseIterable {
    /// Essential commands that must succeed. Failure stops startup.
    case critical = 0

    /// Important commands that should complete early.
    case high = 1

    /// Standard priority for typical initialization.
    case normal = 2

    /// Low-priority commands that can run later.
    case background = 3

    public static func < (lhs: StartupPriority, rhs: StartupPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}
