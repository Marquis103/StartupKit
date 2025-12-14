//
//  StartupKitTests.swift
//
//  Copyright © 2025 StartupKit. All rights reserved.
//

import XCTest
@testable import StartupKit

// MARK: - Mock Commands

struct MockCommand: StartupCommand {
    let identifier: String
    let priority: StartupPriority
    let shouldFail: Bool
    let executionDelay: TimeInterval
    let onExecute: (() -> Void)?

    init(
        identifier: String = "mock-command",
        priority: StartupPriority = .normal,
        shouldFail: Bool = false,
        executionDelay: TimeInterval = 0,
        onExecute: (() -> Void)? = nil
    ) {
        self.identifier = identifier
        self.priority = priority
        self.shouldFail = shouldFail
        self.executionDelay = executionDelay
        self.onExecute = onExecute
    }

    func execute() async throws {
        if executionDelay > 0 {
            try await Task.sleep(nanoseconds: UInt64(executionDelay * 1_000_000_000))
        }
        onExecute?()
        if shouldFail {
            throw TestError.commandFailed
        }
    }
}

enum TestError: Error {
    case commandFailed
}

// MARK: - StartupPriority Tests

final class StartupPriorityTests: XCTestCase {

    func testPriorityOrdering() {
        XCTAssertTrue(StartupPriority.critical < StartupPriority.high)
        XCTAssertTrue(StartupPriority.high < StartupPriority.normal)
        XCTAssertTrue(StartupPriority.normal < StartupPriority.background)
    }

    func testPriorityRawValues() {
        XCTAssertEqual(StartupPriority.critical.rawValue, 0)
        XCTAssertEqual(StartupPriority.high.rawValue, 1)
        XCTAssertEqual(StartupPriority.normal.rawValue, 2)
        XCTAssertEqual(StartupPriority.background.rawValue, 3)
    }

    func testAllCases() {
        XCTAssertEqual(StartupPriority.allCases.count, 4)
    }
}

// MARK: - StartupCommand Tests

final class StartupCommandTests: XCTestCase {

    func testDefaultPriority() {
        struct DefaultPriorityCommand: StartupCommand {
            let identifier = "default"
            func execute() async throws {}
        }

        let command = DefaultPriorityCommand()
        XCTAssertEqual(command.priority, .normal)
    }

    func testCustomPriority() {
        let command = MockCommand(priority: .critical)
        XCTAssertEqual(command.priority, .critical)
    }
}

// MARK: - StartupCommandBuilder Tests

@MainActor
final class StartupCommandBuilderTests: XCTestCase {

    func testEmptyBuilder() async throws {
        let builder = StartupCommandBuilder()
        XCTAssertEqual(builder.commandCount, 0)

        let result = try await builder.execute()
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.results.count, 0)
    }

    func testSingleCommand() async throws {
        var executed = false
        let command = MockCommand(
            identifier: "test-command",
            onExecute: { executed = true }
        )

        let result = try await StartupCommandBuilder()
            .add(command)
            .execute()

        XCTAssertTrue(executed)
        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.successfulCommands, ["test-command"])
    }

    func testMultipleCommands() async throws {
        var executionOrder: [String] = []

        let commands = [
            MockCommand(identifier: "cmd-1", onExecute: { executionOrder.append("cmd-1") }),
            MockCommand(identifier: "cmd-2", onExecute: { executionOrder.append("cmd-2") }),
            MockCommand(identifier: "cmd-3", onExecute: { executionOrder.append("cmd-3") }),
        ]

        let result = try await StartupCommandBuilder()
            .add(commands)
            .execute()

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(executionOrder, ["cmd-1", "cmd-2", "cmd-3"])
    }

    func testPriorityOrdering() async throws {
        var executionOrder: [String] = []

        let result = try await StartupCommandBuilder()
            .add(MockCommand(identifier: "background", priority: .background, onExecute: { executionOrder.append("background") }))
            .add(MockCommand(identifier: "critical", priority: .critical, onExecute: { executionOrder.append("critical") }))
            .add(MockCommand(identifier: "normal", priority: .normal, onExecute: { executionOrder.append("normal") }))
            .add(MockCommand(identifier: "high", priority: .high, onExecute: { executionOrder.append("high") }))
            .execute()

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(executionOrder, ["critical", "high", "normal", "background"])
    }

    func testCriticalFailureHaltsExecution() async {
        var executionOrder: [String] = []

        let builder = StartupCommandBuilder()
            .add(MockCommand(identifier: "before", priority: .critical, onExecute: { executionOrder.append("before") }))
            .add(MockCommand(identifier: "failing", priority: .critical, shouldFail: true, onExecute: { executionOrder.append("failing") }))
            .add(MockCommand(identifier: "after", priority: .critical, onExecute: { executionOrder.append("after") }))

        do {
            _ = try await builder.execute()
            XCTFail("Expected criticalFailure error")
        } catch let error as StartupError {
            if case .criticalFailure(let command, _) = error {
                XCTAssertEqual(command, "failing")
            } else {
                XCTFail("Expected criticalFailure error")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }

        // "after" should not have executed
        XCTAssertEqual(executionOrder, ["before", "failing"])
    }

    func testNonCriticalFailureContinues() async throws {
        var executionOrder: [String] = []

        let result = try await StartupCommandBuilder()
            .add(MockCommand(identifier: "before", onExecute: { executionOrder.append("before") }))
            .add(MockCommand(identifier: "failing", shouldFail: true, onExecute: { executionOrder.append("failing") }))
            .add(MockCommand(identifier: "after", onExecute: { executionOrder.append("after") }))
            .execute()

        XCTAssertFalse(result.isSuccess)
        XCTAssertEqual(result.successfulCommands, ["before", "after"])
        XCTAssertEqual(result.failedCommands.count, 1)
        XCTAssertEqual(result.failedCommands.first?.command, "failing")
        XCTAssertEqual(executionOrder, ["before", "failing", "after"])
    }

    func testConditionalAdd() async throws {
        var executed: [String] = []
        let shouldAddSecond = false

        let result = try await StartupCommandBuilder()
            .add(MockCommand(identifier: "first", onExecute: { executed.append("first") }))
            .addIf(shouldAddSecond, MockCommand(identifier: "second", onExecute: { executed.append("second") }))
            .add(MockCommand(identifier: "third", onExecute: { executed.append("third") }))
            .execute()

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(executed, ["first", "third"])
    }

    func testReset() {
        let builder = StartupCommandBuilder()
            .add(MockCommand(identifier: "cmd-1"))
            .add(MockCommand(identifier: "cmd-2"))

        XCTAssertEqual(builder.commandCount, 2)

        builder.reset()
        XCTAssertEqual(builder.commandCount, 0)
    }

    func testResultDuration() async throws {
        let result = try await StartupCommandBuilder()
            .add(MockCommand(identifier: "fast", executionDelay: 0.1))
            .execute()

        XCTAssertGreaterThanOrEqual(result.duration, 0.1)
    }

    func testMethodChaining() async throws {
        let result = try await StartupCommandBuilder()
            .add(MockCommand(identifier: "a"))
            .add(MockCommand(identifier: "b"))
            .add([MockCommand(identifier: "c"), MockCommand(identifier: "d")])
            .addIf(true, MockCommand(identifier: "e"))
            .execute()

        XCTAssertEqual(result.successfulCommands.count, 5)
    }
}

// MARK: - StartupResult Tests

final class StartupResultTests: XCTestCase {

    func testSuccessfulResult() {
        let result = StartupResult(
            results: [.success("cmd-1"), .success("cmd-2")],
            duration: 1.0
        )

        XCTAssertTrue(result.isSuccess)
        XCTAssertEqual(result.successfulCommands, ["cmd-1", "cmd-2"])
        XCTAssertTrue(result.failedCommands.isEmpty)
    }

    func testFailedResult() {
        let result = StartupResult(
            results: [
                .success("cmd-1"),
                .failure("cmd-2", TestError.commandFailed),
                .success("cmd-3")
            ],
            duration: 1.0
        )

        XCTAssertFalse(result.isSuccess)
        XCTAssertEqual(result.successfulCommands, ["cmd-1", "cmd-3"])
        XCTAssertEqual(result.failedCommands.count, 1)
        XCTAssertEqual(result.failedCommands.first?.command, "cmd-2")
    }
}

// MARK: - CommandResult Tests

final class CommandResultTests: XCTestCase {

    func testSuccessResult() {
        let result = CommandResult.success("test-cmd")
        XCTAssertEqual(result.identifier, "test-cmd")
        XCTAssertTrue(result.isSuccess)
    }

    func testFailureResult() {
        let result = CommandResult.failure("test-cmd", TestError.commandFailed)
        XCTAssertEqual(result.identifier, "test-cmd")
        XCTAssertFalse(result.isSuccess)
    }
}

// MARK: - StartupError Tests

final class StartupErrorTests: XCTestCase {

    func testCriticalFailureDescription() {
        let error = StartupError.criticalFailure(
            command: "test-cmd",
            underlyingError: TestError.commandFailed
        )
        XCTAssertTrue(error.errorDescription?.contains("test-cmd") ?? false)
        XCTAssertTrue(error.errorDescription?.contains("Critical") ?? false)
    }

    func testCancelledDescription() {
        let error = StartupError.cancelled
        XCTAssertTrue(error.errorDescription?.contains("cancelled") ?? false)
    }

    func testTimeoutDescription() {
        let error = StartupError.timeout(command: "test-cmd", duration: 5.0)
        XCTAssertTrue(error.errorDescription?.contains("test-cmd") ?? false)
        XCTAssertTrue(error.errorDescription?.contains("5") ?? false)
    }
}
