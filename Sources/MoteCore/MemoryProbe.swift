import Darwin
import Foundation

/// A compact, immutable sample. No history is retained by the app.
public struct MemorySnapshot: Equatable, Sendable {
    public let totalBytes: UInt64
    public let usedBytes: UInt64
    public let availableBytes: UInt64
    public let appMemoryBytes: UInt64
    public let wiredBytes: UInt64
    public let compressedBytes: UInt64
    public let freeBytes: UInt64
    public let processFootprintBytes: UInt64

    public var usedPercentage: Double {
        guard totalBytes > 0 else { return 0 }
        return min(100, max(0, Double(usedBytes) / Double(totalBytes) * 100))
    }

    public init(
        totalBytes: UInt64,
        pageSize: UInt64,
        internalPages: UInt64,
        purgeablePages: UInt64,
        wiredPages: UInt64,
        compressorPages: UInt64,
        freePages: UInt64,
        processFootprintBytes: UInt64
    ) {
        self.totalBytes = totalBytes
        let applicationPages = internalPages > purgeablePages ? internalPages - purgeablePages : 0
        self.appMemoryBytes = applicationPages.multipliedReportingOverflow(by: pageSize).overflow ? totalBytes : applicationPages * pageSize
        self.wiredBytes = wiredPages.multipliedReportingOverflow(by: pageSize).overflow ? totalBytes : wiredPages * pageSize
        self.compressedBytes = compressorPages.multipliedReportingOverflow(by: pageSize).overflow ? totalBytes : compressorPages * pageSize
        self.freeBytes = freePages.multipliedReportingOverflow(by: pageSize).overflow ? 0 : freePages * pageSize

        let appAndWired = appMemoryBytes.addingReportingOverflow(wiredBytes)
        let allUsed = appAndWired.partialValue.addingReportingOverflow(compressedBytes)
        let calculatedUsed = appAndWired.overflow || allUsed.overflow ? totalBytes : allUsed.partialValue
        self.usedBytes = min(calculatedUsed, totalBytes)
        self.availableBytes = totalBytes > usedBytes ? totalBytes - usedBytes : 0
        self.processFootprintBytes = processFootprintBytes
    }
}

public enum MemoryProbe {
    /// Routine system-memory sampling does not inspect Mote itself. The process
    /// footprint is opt-in for the one-shot probe or an explicitly opened UI.
    public static func read(includeProcessFootprint: Bool = false) -> MemorySnapshot? {
        var pageSize: vm_size_t = 0
        guard host_page_size(mach_host_self(), &pageSize) == KERN_SUCCESS else { return nil }

        var totalBytes: UInt64 = 0
        var totalSize = MemoryLayout<UInt64>.stride
        guard sysctlbyname("hw.memsize", &totalBytes, &totalSize, nil, 0) == 0 else { return nil }

        var statistics = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        return MemorySnapshot(
            totalBytes: totalBytes,
            pageSize: UInt64(pageSize),
            internalPages: UInt64(statistics.internal_page_count),
            purgeablePages: UInt64(statistics.purgeable_count),
            wiredPages: UInt64(statistics.wire_count),
            compressorPages: UInt64(statistics.compressor_page_count),
            freePages: UInt64(statistics.free_count),
            processFootprintBytes: includeProcessFootprint ? currentProcessFootprint() : 0
        )
    }

    public static func currentProcessFootprint() -> UInt64 {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
            }
        }
        return result == KERN_SUCCESS ? info.phys_footprint : 0
    }
}

public enum ByteFormatting {
    public static func string(_ bytes: UInt64, fractionDigits: Int = 1) -> String {
        let digits = min(3, max(0, fractionDigits))
        let gib = Double(1 << 30)
        let mib = Double(1 << 20)
        if bytes >= (1 << 30) {
            return String(format: "%.\(digits)f GB", Double(bytes) / gib)
        }
        return String(format: "%.\(digits)f MB", Double(bytes) / mib)
    }
}
