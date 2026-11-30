import Foundation

/// A fixed-size ring of the most recent mic samples. The audio thread writes; the detection loop
/// reads the newest window. Guarded by a lock (writes are tiny and infrequent per render cycle).
final class SampleRing: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [Float]
    private var writeIndex = 0
    private var filled = 0
    /// Total samples ever written, so readers can tell whether new audio arrived.
    private(set) var totalWritten: UInt64 = 0

    init(capacity: Int) {
        storage = [Float](repeating: 0, count: capacity)
    }

    func write(_ samples: UnsafePointer<Float>, count: Int) {
        lock.lock(); defer { lock.unlock() }
        let capacity = storage.count
        for i in 0..<count {
            storage[writeIndex] = samples[i]
            writeIndex = (writeIndex + 1) % capacity
        }
        filled = min(filled + count, capacity)
        totalWritten &+= UInt64(count)
    }

    /// The newest `count` samples in time order, or nil if not enough audio has arrived yet.
    func latest(_ count: Int) -> [Float]? {
        lock.lock(); defer { lock.unlock() }
        guard count <= filled else { return nil }
        let capacity = storage.count
        var out = [Float](repeating: 0, count: count)
        var index = (writeIndex - count + capacity) % capacity
        for i in 0..<count {
            out[i] = storage[index]
            index = (index + 1) % capacity
        }
        return out
    }

    var written: UInt64 {
        lock.lock(); defer { lock.unlock() }
        return totalWritten
    }
}
