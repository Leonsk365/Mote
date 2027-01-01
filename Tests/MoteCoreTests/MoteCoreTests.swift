import XCTest
@testable import MoteCore

final class ScrollEventTransformerTests: XCTestCase {
    func testDiscreteWheelIsHandled() {
        XCTAssertTrue(ScrollEventTransformer.shouldHandle(isContinuous: 0))
    }

    func testContinuousDevicesAreUntouched() {
        XCTAssertFalse(ScrollEventTransformer.shouldHandle(isContinuous: 1))
        XCTAssertFalse(ScrollEventTransformer.shouldHandle(isContinuous: -1))
    }

    func testNegation() {
        XCTAssertEqual(ScrollEventTransformer.negated(3), -3)
        XCTAssertEqual(ScrollEventTransformer.negated(-12), 12)
        XCTAssertEqual(ScrollEventTransformer.negated(0), 0)
        XCTAssertEqual(ScrollEventTransformer.negated(Int64.min), Int64.max)
    }
}

final class MemorySnapshotTests: XCTestCase {
    func testActivityMonitorStyleUsedMemory() {
        let snapshot = MemorySnapshot(
            totalBytes: 1_000_000,
            pageSize: 1_000,
            internalPages: 500,
            purgeablePages: 50,
            wiredPages: 100,
            compressorPages: 50,
            freePages: 200,
            processFootprintBytes: 1_200
        )
        XCTAssertEqual(snapshot.appMemoryBytes, 450_000)
        XCTAssertEqual(snapshot.wiredBytes, 100_000)
        XCTAssertEqual(snapshot.compressedBytes, 50_000)
        XCTAssertEqual(snapshot.usedBytes, 600_000)
        XCTAssertEqual(snapshot.availableBytes, 400_000)
        XCTAssertEqual(snapshot.usedPercentage, 60, accuracy: 0.001)
        XCTAssertEqual(snapshot.processFootprintBytes, 1_200)
    }

    func testPurgeablePagesCannotUnderflow() {
        let snapshot = MemorySnapshot(
            totalBytes: 10_000,
            pageSize: 1_000,
            internalPages: 1,
            purgeablePages: 2,
            wiredPages: 0,
            compressorPages: 0,
            freePages: 0,
            processFootprintBytes: 0
        )
        XCTAssertEqual(snapshot.appMemoryBytes, 0)
        XCTAssertEqual(snapshot.usedBytes, 0)
    }

    func testUsedMemoryIsClampedToPhysicalTotal() {
        let snapshot = MemorySnapshot(
            totalBytes: 10_000,
            pageSize: 1_000,
            internalPages: 100,
            purgeablePages: 0,
            wiredPages: 100,
            compressorPages: 100,
            freePages: 0,
            processFootprintBytes: 0
        )
        XCTAssertEqual(snapshot.usedBytes, 10_000)
        XCTAssertEqual(snapshot.availableBytes, 0)
        XCTAssertEqual(snapshot.usedPercentage, 100)
    }

    func testRoutineReadDoesNotIncludeProcessFootprint() {
        let snapshot = MemoryProbe.read()
        XCTAssertNotNil(snapshot)
        XCTAssertEqual(snapshot?.processFootprintBytes, 0)
    }
}

final class TemperatureSnapshotTests: XCTestCase {
    func testHottestIgnoresImplausibleValues() {
        let snapshot = TemperatureSnapshot(samples: [
            TemperatureSample(name: "cold", celsius: -1),
            TemperatureSample(name: "CPU", celsius: 48.5),
            TemperatureSample(name: "hot", celsius: 150),
            TemperatureSample(name: "GPU", celsius: 52)
        ])
        XCTAssertEqual(snapshot.hottest?.name, "GPU")
        XCTAssertEqual(snapshot.hottest?.celsius, 52)
    }

    func testNoSensorsReturnsNilSummary() {
        XCTAssertNil(TemperatureSnapshot(samples: []).hottest)
    }
}
