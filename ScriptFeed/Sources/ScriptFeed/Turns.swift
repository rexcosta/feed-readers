import Foundation

/// Lets only so many pieces of work run at the same time. The others wait in line.
package actor Turns {
    private var free: Int
    private var waiting: [(id: UUID, turn: CheckedContinuation<Void, any Error>)] = []

    package init(_ count: Int) { free = count }

    /// Does the work when it is its turn. A task that is cancelled while it waits leaves the line.
    package func take<Value: Sendable>(_ work: @Sendable () async throws -> Value) async throws -> Value {
        try await wait()
        defer { next() }
        return try await work()
    }

    private func wait() async throws {
        guard free == 0 else {
            free -= 1
            return
        }
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { waiting.append((id, $0)) }
        } onCancel: {
            Task { await leave(id) }
        }
    }

    private func leave(_ id: UUID) {
        guard let place = waiting.firstIndex(where: { $0.id == id }) else { return }
        waiting.remove(at: place).turn.resume(throwing: CancellationError())
    }

    private func next() {
        if waiting.isEmpty { free += 1 } else { waiting.removeFirst().turn.resume() }
    }
}
