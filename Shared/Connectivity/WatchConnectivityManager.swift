import Combine
import Foundation

#if canImport(WatchConnectivity)
import WatchConnectivity

@MainActor
public final class WatchConnectivityManager: NSObject, ObservableObject {
    @Published public private(set) var isSupported: Bool = WCSession.isSupported()
    @Published public private(set) var isReachable: Bool = false
    @Published public private(set) var isCounterpartInstalled: Bool = false
    @Published public private(set) var lastSyncDate: Date?

    public var onReceiveEnvelope: ((SyncEnvelope) -> Void)?

    private let session: WCSession?
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    public override init() {
        self.session = WCSession.isSupported() ? WCSession.default : nil

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        super.init()

        if let session {
            session.delegate = self
            session.activate()
        }
    }

    public func sendState(_ envelope: SyncEnvelope) {
        guard let session,
              session.activationState == .activated,
              let payloadData = try? encoder.encode(envelope) else {
            return
        }

        let dict: [String: Any] = ["envelope": payloadData]
        try? session.updateApplicationContext(dict)

        if session.isReachable {
            session.sendMessage(dict, replyHandler: nil, errorHandler: nil)
        }
    }

    public func sendCommand(_ command: RemoteCommand) {
        let envelope = SyncEnvelope(command: command, sentAt: Date())
        guard let session,
              session.activationState == .activated,
              let payloadData = try? encoder.encode(envelope) else {
            return
        }

        let dict: [String: Any] = ["envelope": payloadData]
        if session.isReachable {
            session.sendMessage(dict, replyHandler: nil, errorHandler: { [weak self] _ in
                self?.session?.transferUserInfo(dict)
            })
        } else {
            session.transferUserInfo(dict)
        }
    }

    private func handleIncomingDictionary(_ dictionary: [String: Any]) {
        guard let data = dictionary["envelope"] as? Data,
              let envelope = try? decoder.decode(SyncEnvelope.self, from: data) else {
            return
        }
        Task { @MainActor in
            self.lastSyncDate = Date()
            self.onReceiveEnvelope?(envelope)
        }
    }

    private func refreshSessionFlags(_ session: WCSession) {
        Task { @MainActor in
            self.isReachable = session.isReachable
            #if os(iOS)
            self.isCounterpartInstalled = session.isPaired && session.isWatchAppInstalled
            #elseif os(watchOS)
            self.isCounterpartInstalled = session.isCompanionAppInstalled
            #endif
        }
    }
}

extension WatchConnectivityManager: WCSessionDelegate {
    nonisolated public func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        Task { @MainActor in
            self.refreshSessionFlags(session)
        }
    }

    nonisolated public func sessionReachabilityDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.refreshSessionFlags(session)
        }
    }

    nonisolated public func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        Task { @MainActor in
            self.handleIncomingDictionary(applicationContext)
        }
    }

    nonisolated public func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        Task { @MainActor in
            self.handleIncomingDictionary(message)
        }
    }

    nonisolated public func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        Task { @MainActor in
            self.handleIncomingDictionary(userInfo)
        }
    }

    #if os(iOS)
    nonisolated public func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated public func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }

    nonisolated public func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in
            self.refreshSessionFlags(session)
        }
    }
    #endif
}
#else
@MainActor
public final class WatchConnectivityManager: ObservableObject {
    @Published public private(set) var isSupported: Bool = false
    @Published public private(set) var isReachable: Bool = false
    @Published public private(set) var isCounterpartInstalled: Bool = false
    @Published public private(set) var lastSyncDate: Date?

    public var onReceiveEnvelope: ((SyncEnvelope) -> Void)?

    public init() {}
    public func sendState(_ envelope: SyncEnvelope) {}
    public func sendCommand(_ command: RemoteCommand) {}
}
#endif
