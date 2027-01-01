import Foundation

/// mDNS/Bonjour keşfi: "_winosdock._tcp" servislerini bulur ve çözer (FAZ 1 görev 2).
@MainActor
final class MdnsDiscoverer: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    struct Service: Identifiable, Equatable {
        let id: String
        let name: String
        var host: String?
        var port: Int?
    }

    @Published private(set) var services: [Service] = []
    @Published private(set) var isSearching = false

    /// Bir bilgisayarın adresi çözüldüğünde çağrılır: (host, port).
    var onService: ((String, Int) -> Void)?

    private let browser = NetServiceBrowser()
    private var resolvers: [String: NetService] = [:]

    override init() {
        super.init()
        browser.delegate = self
    }

    func start() {
        guard !isSearching else { return }
        services = []
        isSearching = true
        browser.searchForServices(ofType: ProtocolConstants.serviceType + ".", inDomain: "local.")
    }

    func stop() {
        browser.stop()
        resolvers.removeAll()
        isSearching = false
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        let id = service.name
        if !services.contains(where: { $0.id == id }) {
            services.append(Service(id: id, name: service.name, host: nil, port: nil))
        }
        service.delegate = self
        resolvers[id] = service
        service.resolve(withTimeout: 5)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        services.removeAll { $0.id == service.name }
        resolvers.removeValue(forKey: service.name)
    }

    func netServiceBrowserDidStopSearch(_ browser: NetServiceBrowser) {
        isSearching = false
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        isSearching = false
    }

    func netServiceDidResolveAddress(_ sender: NetService) {
        guard let index = services.firstIndex(where: { $0.id == sender.name }) else { return }
        services[index].host = sender.hostName
        services[index].port = sender.port
        if let host = sender.hostName, sender.port > 0 {
            onService?(host, sender.port)
        }
    }

    func netService(_ sender: NetService, didNotResolve errorDict: [String: NSNumber]) {
        resolvers.removeValue(forKey: sender.name)
    }
}
