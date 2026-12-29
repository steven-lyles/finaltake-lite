#if DEBUG
import Foundation
import MachO

/// Debug-only measurements of one generation run for Milestone 5: how long it took and the most memory the
/// app used while it ran. It exists in debug builds only.
final class RunMeasurement {
  private let photoCount: Int
  private let startedAt = ContinuousClock.now
  private let startingBytes = RunMeasurement.footprintBytes()
  private var peakBytes: UInt64 = 0
  private var sampler: Task<Void, Never>?

  /// Starts sampling memory every 100 ms until `summary()` is called.
  init(photoCount: Int) {
    self.photoCount = photoCount
    sampler = Task { [weak self] in
      while !Task.isCancelled {
        self?.sample()
        try? await Task.sleep(for: .milliseconds(100))
      }
    }
  }

  /// Stops sampling and describes the run, for example `photos=6 elapsed=4.2s memory start=80MB peak=612MB`.
  func summary() -> String {
    sampler?.cancel()
    sample()
    let seconds = startedAt.duration(to: .now).components
    let elapsed = Double(seconds.seconds) + Double(seconds.attoseconds) / 1e18
    return String(format: "photos=%d elapsed=%.1fs memory start=%.0fMB peak=%.0fMB", photoCount, elapsed,
                  Self.megabytes(startingBytes), Self.megabytes(peakBytes))
  }

  private func sample() {
    peakBytes = max(peakBytes, Self.footprintBytes())
  }

  private static func megabytes(_ bytes: UInt64) -> Double { Double(bytes) / 1_048_576 }

  /// The app's memory footprint, the number iOS uses when it decides to end an app.
  static func footprintBytes() -> UInt64 {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) { pointer in
      pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
        task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
      }
    }
    return result == KERN_SUCCESS ? info.phys_footprint : 0
  }
}
#endif
