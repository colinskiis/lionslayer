// A private ENet datagram bridge. Each remote player gets its own loopback
// socket. Network.framework handles discovery and Apple peer-to-peer Wi-Fi.
import Foundation
import Network
import CryptoKit
import Security

let queue = DispatchQueue.main
let service = "_lionslayer._tcp"
let parent = getppid()
let hosting = CommandLine.arguments[1] == "host"
let gamePort = NWEndpoint.Port(rawValue: UInt16(CommandLine.arguments[2])!)!
guard let code = readLine(), code.utf8.count == 12 else { exit(1) }
let digest = SHA256.hash(data: Data(("LionSlayer/1/" + code).utf8))
let identity = Data(SHA256.hash(data: Data(digest)))
let room = "Lion-" + identity.prefix(8).map { String(format:"%02x", $0) }.joined()

func report(_ message: String) {
    print(message)
    fflush(stdout)
}

func parameters(_ interface: NWInterface? = nil) -> NWParameters {
    let tls = NWProtocolTLS.Options()
    let options = tls.securityProtocolOptions
    let key = Data(digest).withUnsafeBytes { DispatchData(bytes: $0) }
    let id = Data(room.utf8).withUnsafeBytes { DispatchData(bytes: $0) }
    sec_protocol_options_add_pre_shared_key(options, key as __DispatchData, id as __DispatchData)
    sec_protocol_options_append_tls_ciphersuite(options, tls_ciphersuite_t(rawValue: 0x00A8)!)
    let tcp = NWProtocolTCP.Options()
    tcp.noDelay = true
    tcp.connectionTimeout = 8
    let params = NWParameters(tls: tls, tcp: tcp)
    params.includePeerToPeer = true
    params.requiredInterface = interface
    return params
}

var links = [ObjectIdentifier: Link]()
var browser: NWBrowser?
var listener: NWListener?
var localListener: NWListener?
var selected: Link?

// Length prefix preserves UDP packet boundaries over the encrypted stream.
final class Link {
    let remote: NWConnection
    var local: NWConnection?
    let path: String
    var closed = false

    init(_ connection: NWConnection, path: String = "") {
        self.remote = connection
        self.path = path
    }

    func start() {
        links[ObjectIdentifier(self)] = self
        remote.stateUpdateHandler = { [weak self] state in
            guard let self = self, !self.closed else { return }
            switch state {
            case .ready: self.ready()
            case .failed, .cancelled: self.close()
            default: break
            }
        }
        remote.start(queue: queue)
        queue.asyncAfter(deadline: .now()+12) { [weak self] in
            if self?.local == nil { self?.close() }
        }
    }

    func ready() {
        if hosting {
            attach(NWConnection(host: "127.0.0.1", port: gamePort, using: .udp))
            return
        }
        guard selected == nil else { close(); return }
        selected = self
        browser?.cancel()
        for other in Array(links.values) where other !== self { other.close() }
        let params = NWParameters.udp
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        do {
            let udp = try NWListener(using: params)
            localListener = udp
            udp.newConnectionHandler = { [weak self] local in
                guard let self = self, self.local == nil else { local.cancel(); return }
                self.attach(local)
            }
            udp.stateUpdateHandler = { state in
                switch state {
                case .ready: report(String(udp.port!.rawValue))
                case .failed: exit(2)
                default: break
                }
            }
            udp.start(queue: queue)
        } catch { exit(2) }
    }

    func attach(_ socket: NWConnection) {
        local = socket
        socket.start(queue: queue)
        readPacket()
        readHeader()
    }

    func readPacket() {
        local?.receiveMessage { [weak self] data, _, _, error in
            guard let self = self, !self.closed else { return }
            guard error == nil, let data = data, (1...4096).contains(data.count) else { self.close(); return }
            let header = Data([UInt8(data.count >> 8), UInt8(data.count & 255)])
            self.remote.send(content: header + data, completion: .contentProcessed { [weak self] error in
                if error != nil { self?.close() } else { self?.readPacket() }
            })
        }
    }

    func readHeader() {
        remote.receive(minimumIncompleteLength: 2, maximumLength: 2) { [weak self] data, _, _, error in
            guard let self = self, !self.closed else { return }
            guard error == nil, let data = data, data.count == 2 else { self.close(); return }
            let count = data.reduce(0) { ($0 << 8) + Int($1) }
            guard (1...4096).contains(count) else { self.close(); return }
            self.remote.receive(minimumIncompleteLength: count, maximumLength: count) { [weak self] packet, _, _, error in
                guard let self = self, !self.closed else { return }
                guard error == nil, let packet = packet, packet.count == count else { self.close(); return }
                self.local?.send(content: packet, completion: .contentProcessed { [weak self] error in
                    if error != nil { self?.close() } else { self?.readHeader() }
                })
            }
        }
    }

    func close() {
        if closed { return }
        closed = true
        remote.cancel()
        local?.cancel()
        links.removeValue(forKey: ObjectIdentifier(self))
        if selected === self { exit(0) }
    }
}

if hosting {
    let server = try NWListener(using: parameters())
    listener = server
    server.service = NWListener.Service(name: room, type: service)
    server.newConnectionHandler = { connection in
        guard links.count < 12 else { connection.cancel(); return }
        Link(connection).start()
    }
    server.stateUpdateHandler = { state in
        switch state {
        case .ready: report("0")
        case .failed: exit(2)
        default: break
        }
    }
    server.start(queue: queue)
} else {
    let params = NWParameters()
    params.includePeerToPeer = true
    let search = NWBrowser(for: .bonjour(type: service, domain: nil), using: params)
    browser = search
    search.stateUpdateHandler = { if case .failed = $0 { exit(2) } }
    func connect(_ results: Set<NWBrowser.Result>) {
        guard selected == nil else { return }
        for result in results {
            guard case let .service(name, type, domain, _) = result.endpoint, name == room else { continue }
            // Race the available paths so a broken LAN cannot mask peer-to-peer Wi-Fi.
            for interface in result.interfaces {
                if links.values.contains(where: { $0.path == interface.name }) { continue }
                let endpoint = NWEndpoint.service(name: name, type: type, domain: domain, interface: interface)
                Link(NWConnection(to: endpoint, using: parameters(interface)), path: interface.name).start()
            }
        }
    }
    search.browseResultsChangedHandler = { results, _ in connect(results) }
    // An advertised interface can appear before the service is reachable.
    // Bonjour need not publish another change when a connection fails.
    for delay in [4, 9, 14, 19, 24, 29] {
        queue.asyncAfter(deadline: .now() + .seconds(delay)) {
            if selected == nil { connect(search.browseResults) }
        }
    }
    search.start(queue: queue)
}
let watchdog = DispatchSource.makeTimerSource(queue: queue)
watchdog.schedule(deadline: .now()+2, repeating: 2)
watchdog.setEventHandler { if getppid() != parent || parent == 1 { exit(0) } }
watchdog.resume()
dispatchMain()
