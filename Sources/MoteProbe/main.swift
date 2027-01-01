import Foundation
import MoteCore

if let memory = MemoryProbe.read(includeProcessFootprint: true) {
    print("Memory: \(ByteFormatting.string(memory.usedBytes)) / \(ByteFormatting.string(memory.totalBytes)) (\(String(format: "%.1f", memory.usedPercentage))%)")
    print("App footprint: \(ByteFormatting.string(memory.processFootprintBytes))")
} else {
    print("Memory: unavailable")
}

do {
    let snapshot = try AppleSiliconTemperatureReader().read()
    if let hottest = snapshot.hottest {
        print("Hottest sensor: \(hottest.name), \(String(format: "%.1f", hottest.celsius)) °C")
    } else {
        print(snapshot.message ?? "Temperature: unavailable")
    }
    for sample in snapshot.samples.sorted(by: { $0.celsius > $1.celsius }) {
        print("  \(sample.name): \(String(format: "%.2f", sample.celsius)) °C")
    }
} catch {
    print("Temperature: \(error.localizedDescription)")
}
