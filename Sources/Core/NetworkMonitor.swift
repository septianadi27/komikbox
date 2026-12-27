import Foundation
import Network
import Observation

@Observable
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    private(set) var isConnected: Bool = true
    private(set) var reconnectCount: Int = 0

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "id.septianadi27.komikbox.network")
    private var started = false
    private var lastConnected: Bool?

    private init() {}

    func start() {
        guard !started else { return }
        started = true
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            DispatchQueue.main.async {
                guard let self else { return }
                if self.lastConnected == false && connected {
                    self.reconnectCount += 1
                }
                self.lastConnected = connected
                self.isConnected = connected
            }
        }
        monitor.start(queue: queue)
    }
}
