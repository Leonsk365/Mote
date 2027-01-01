import CoreFoundation
import Darwin
import Foundation

public struct TemperatureSample: Equatable, Sendable {
    public let name: String
    public let celsius: Double

    public init(name: String, celsius: Double) {
        self.name = name
        self.celsius = celsius
    }

    public var isPlausible: Bool {
        celsius.isFinite && celsius > 0 && celsius < 130
    }
}

public struct TemperatureSnapshot: Equatable, Sendable {
    public let samples: [TemperatureSample]
    public let message: String?

    public init(samples: [TemperatureSample], message: String? = nil) {
        self.samples = samples
        self.message = message
    }

    public var hottest: TemperatureSample? {
        samples.filter(\.isPlausible).max(by: { $0.celsius < $1.celsius })
    }
}

public enum TemperatureReaderError: LocalizedError {
    case frameworkUnavailable
    case symbolUnavailable(String)
    case clientUnavailable
    case noSensors

    public var errorDescription: String? {
        switch self {
        case .frameworkUnavailable:
            return "无法加载系统温度接口"
        case .symbolUnavailable(let symbol):
            return "当前 macOS 缺少温度接口：\(symbol)"
        case .clientUnavailable:
            return "无法连接系统温度传感器"
        case .noSensors:
            return "未发现可读取的温度传感器"
        }
    }
}

/// Reads Apple Silicon thermal HID sensors without sudo, helper processes,
/// powermetrics, or third-party libraries. The undocumented IOKit entry points
/// are resolved at runtime so an OS change produces a visible fallback rather
/// than a crash or fabricated value.
public final class AppleSiliconTemperatureReader {
    private typealias CreateClient = @convention(c) (CFAllocator?) -> UnsafeMutableRawPointer?
    private typealias SetMatching = @convention(c) (UnsafeMutableRawPointer, CFDictionary?) -> Void
    private typealias CopyServices = @convention(c) (UnsafeMutableRawPointer) -> Unmanaged<CFArray>?
    private typealias CopyEvent = @convention(c) (UnsafeMutableRawPointer, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetFloatValue = @convention(c) (CFTypeRef, UInt32) -> Double
    private typealias CopyProperty = @convention(c) (UnsafeMutableRawPointer, CFString) -> Unmanaged<CFTypeRef>?

    private let framework: UnsafeMutableRawPointer?

    public init() {
        framework = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_LAZY | RTLD_LOCAL)
    }

    public func read() throws -> TemperatureSnapshot {
        guard let framework else { throw TemperatureReaderError.frameworkUnavailable }

        let createClient: CreateClient = try symbol("IOHIDEventSystemClientCreate", in: framework)
        let setMatching: SetMatching = try symbol("IOHIDEventSystemClientSetMatching", in: framework)
        let copyServices: CopyServices = try symbol("IOHIDEventSystemClientCopyServices", in: framework)
        let copyEvent: CopyEvent = try symbol("IOHIDServiceClientCopyEvent", in: framework)
        let getFloatValue: GetFloatValue = try symbol("IOHIDEventGetFloatValue", in: framework)
        let copyProperty: CopyProperty = try symbol("IOHIDServiceClientCopyProperty", in: framework)

        guard let client = createClient(kCFAllocatorDefault) else {
            throw TemperatureReaderError.clientUnavailable
        }
        defer { Unmanaged<CFTypeRef>.fromOpaque(client).release() }

        let matching = [
            "PrimaryUsagePage": NSNumber(value: 0xFF00),
            "PrimaryUsage": NSNumber(value: 5)
        ] as NSDictionary
        setMatching(client, matching)

        guard let retainedServices = copyServices(client) else {
            throw TemperatureReaderError.noSensors
        }
        let services = retainedServices.takeRetainedValue()
        let count = CFArrayGetCount(services)
        guard count > 0 else { throw TemperatureReaderError.noSensors }

        let temperatureEventType = 15
        let temperatureField = UInt32(temperatureEventType << 16)
        var samples: [TemperatureSample] = []

        for index in 0..<count {
            guard let rawService = CFArrayGetValueAtIndex(services, index) else { continue }
            let service = UnsafeMutableRawPointer(mutating: rawService)
            guard let retainedEvent = copyEvent(service, Int64(temperatureEventType), 0, 0) else { continue }
            let event = retainedEvent.takeRetainedValue()
            let value = getFloatValue(event, temperatureField)
            guard value.isFinite else { continue }

            let name: String
            if let retainedName = copyProperty(service, "Product" as CFString),
               let productName = retainedName.takeRetainedValue() as? String,
               !productName.isEmpty {
                name = productName
            } else {
                name = "Thermal sensor \(index + 1)"
            }
            let sample = TemperatureSample(name: name, celsius: value)
            if sample.isPlausible { samples.append(sample) }
        }

        if samples.isEmpty {
            return TemperatureSnapshot(samples: [], message: "此机型暂未暴露可读取的温度传感器")
        }
        return TemperatureSnapshot(samples: samples)
    }

    private func symbol<T>(_ name: String, in framework: UnsafeMutableRawPointer) throws -> T {
        guard let pointer = dlsym(framework, name) else {
            throw TemperatureReaderError.symbolUnavailable(name)
        }
        return unsafeBitCast(pointer, to: T.self)
    }
}
