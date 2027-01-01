import Foundation
import MoteCore

final class SystemMonitor {
    struct Sample {
        let memory: MemorySnapshot?
        let temperature: TemperatureSnapshot
    }

    var onSample: ((Sample) -> Void)?

    private let queue = DispatchQueue(label: "app.mote.system-monitor", qos: .utility)
    private let temperatureReader = AppleSiliconTemperatureReader()
    private var timer: DispatchSourceTimer?
    private var lastTemperatureRead = Date.distantPast
    private var lastTemperature = TemperatureSnapshot(samples: [], message: "正在读取温度…")

    func start() {
        guard timer == nil else { return }
        let timer = DispatchSource.makeTimerSource(flags: [], queue: queue)
        timer.schedule(deadline: .now(), repeating: 3.0, leeway: .milliseconds(600))
        timer.setEventHandler { [weak self] in self?.readSample() }
        self.timer = timer
        timer.resume()
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }

    private func readSample() {
        let memory = MemoryProbe.read()
        let now = Date()
        if now.timeIntervalSince(lastTemperatureRead) >= 9 {
            do {
                lastTemperature = try temperatureReader.read()
            } catch {
                lastTemperature = TemperatureSnapshot(samples: [], message: error.localizedDescription)
            }
            lastTemperatureRead = now
        }
        onSample?(Sample(memory: memory, temperature: lastTemperature))
    }

    deinit { stop() }
}
