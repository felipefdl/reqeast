//
//  ProcessWideOverrideIsolation.swift
//  ReqeastTests
//

import Testing

/// Runs one test at a time across every suite that swaps process-wide test hooks
/// (`SpecImportService.specsRootDirectoryOverride`, `SafeFetchService.shared`).
///
/// `.serialized` only orders tests inside one suite. Suites still run in parallel, so a test
/// that awaits (spec hydration, fetches) could see another suite's specs root or fetch service
/// and write or read files under the wrong directory.
struct ProcessWideOverrideIsolation: SuiteTrait, TestTrait, TestScoping {
    var isRecursive: Bool { true }

    @concurrent func provideScope(
        for test: Test,
        testCase: Test.Case?,
        performing function: @concurrent @Sendable () async throws -> Void
    ) async throws {
        // Lock per test case only: a suite or test-function scope holding the lock would
        // deadlock against its own cases.
        guard testCase != nil else {
            try await function()
            return
        }
        await ProcessWideOverrideLock.shared.acquire()
        do {
            try await function()
        } catch {
            await ProcessWideOverrideLock.shared.release()
            throw error
        }
        await ProcessWideOverrideLock.shared.release()
    }
}

extension Trait where Self == ProcessWideOverrideIsolation {
    static var processWideOverrides: Self { Self() }
}

private actor ProcessWideOverrideLock {
    static let shared = ProcessWideOverrideLock()

    private var isHeld = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func acquire() async {
        guard isHeld else {
            isHeld = true
            return
        }
        await withCheckedContinuation { waiters.append($0) }
    }

    func release() {
        if waiters.isEmpty {
            isHeld = false
        } else {
            waiters.removeFirst().resume()
        }
    }
}
