import AVFoundation
import CallKit
import Foundation
import PushKit
import TwilioVoice

/// Central call state machine. Bridges CallKit (native call UI), PushKit
/// (VoIP push wake-ups) and the Twilio Voice SDK (actual SIP/media signaling).
/// API calls here match Twilio's official voice-quickstart-ios sample.
final class CallManager: NSObject, ObservableObject {
    static let shared = CallManager()

    enum ActiveCallState: Equatable {
        case idle
        case outgoingRinging(String)
        case incomingRinging(String, uuid: UUID)
        case connected(String)
    }

    @Published private(set) var activeCallState: ActiveCallState = .idle
    @Published private(set) var recents: [CallRecord] = CallHistoryStore.shared.load()

    private var voipRegistry: PKPushRegistry!
    private var callKitProvider: CXProvider!
    private let callKitController = CXCallController()

    private var activeCallInvites: [String: CallInvite] = [:]
    private var activeCalls: [String: Call] = [:]
    /// Twilio's `Call` has no direction property, so we track it ourselves,
    /// keyed by call UUID, from the moment we place/accept the call.
    private var callDirections: [String: CallRecord.Direction] = [:]
    private var callKitCompletionCallback: ((Bool) -> Void)?
    private var deviceToken: Data?

    private override init() {
        super.init()
    }

    // MARK: - Setup (called once from AppDelegate at launch)

    func setUpCallKit() {
        let configuration = CXProviderConfiguration()
        configuration.maximumCallGroups = 1
        configuration.maximumCallsPerCallGroup = 1
        configuration.supportsVideo = false
        configuration.supportedHandleTypes = [.generic, .phoneNumber]
        callKitProvider = CXProvider(configuration: configuration)
        callKitProvider.setDelegate(self, queue: nil)
    }

    func setUpPushKit() {
        voipRegistry = PKPushRegistry(queue: .main)
        voipRegistry.delegate = self
        voipRegistry.desiredPushTypes = [.voIP]
    }

    // MARK: - Outgoing calls (driven by the UI)

    func startCall(to number: String) {
        let uuid = UUID()
        let handle = CXHandle(type: .phoneNumber, value: number)
        let startCallAction = CXStartCallAction(call: uuid, handle: handle)
        let transaction = CXTransaction(action: startCallAction)
        callKitController.request(transaction) { error in
            if let error {
                print("StartCallAction failed: \(error)")
            }
        }
    }

    func answerActiveCall() {
        guard case .incomingRinging(_, let uuid) = activeCallState else { return }
        let answerAction = CXAnswerCallAction(call: uuid)
        callKitController.request(CXTransaction(action: answerAction)) { error in
            if let error {
                print("AnswerCallAction failed: \(error)")
            }
        }
    }

    func endActiveCall() {
        guard let uuid = currentCallUUID else { return }
        callKitController.request(CXTransaction(action: CXEndCallAction(call: uuid))) { error in
            if let error {
                print("EndCallAction failed: \(error)")
            }
        }
    }

    func setMuted(_ muted: Bool) {
        currentCall?.isMuted = muted
    }

    func setSpeaker(_ enabled: Bool) {
        let session = AVAudioSession.sharedInstance()
        try? session.overrideOutputAudioPort(enabled ? .speaker : .none)
    }

    var currentCallDisplayName: String {
        switch activeCallState {
        case .idle: return ""
        case .outgoingRinging(let number), .incomingRinging(let number, _), .connected(let number): return number
        }
    }

    var callStatusText: String {
        switch activeCallState {
        case .idle: return ""
        case .outgoingRinging: return "Calling…"
        case .incomingRinging: return "Incoming Call"
        case .connected: return "Connected"
        }
    }

    private var currentCallUUID: UUID? {
        if case .incomingRinging(_, let uuid) = activeCallState { return uuid }
        return activeCalls.values.first?.uuid
    }

    private var currentCall: Call? {
        activeCalls.values.first
    }

    // MARK: - Twilio connect/accept (only reachable via CXProviderDelegate below)

    private func performVoiceCall(uuid: UUID, to number: String, completion: @escaping (Bool) -> Void) {
        TokenService.shared.fetchAccessToken { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                print("Token fetch failed: \(error)")
                completion(false)
            case .success(let token):
                let connectOptions = ConnectOptions(accessToken: token) { builder in
                    builder.params = ["To": number]
                    builder.uuid = uuid
                }
                let call = TwilioVoiceSDK.connect(options: connectOptions, delegate: self)
                self.activeCalls[uuid.uuidString] = call
                self.callDirections[uuid.uuidString] = .outgoing
                self.callKitCompletionCallback = completion
                DispatchQueue.main.async {
                    self.activeCallState = .outgoingRinging(number)
                }
            }
        }
    }

    private func performAnswerVoiceCall(uuid: UUID, completion: @escaping (Bool) -> Void) {
        guard let callInvite = activeCallInvites[uuid.uuidString] else {
            completion(false)
            return
        }
        let acceptOptions = AcceptOptions(callInvite: callInvite) { builder in
            builder.uuid = callInvite.uuid
        }
        let call = callInvite.accept(options: acceptOptions, delegate: self)
        activeCalls[uuid.uuidString] = call
        callDirections[uuid.uuidString] = .incoming
        activeCallInvites.removeValue(forKey: uuid.uuidString)
        callKitCompletionCallback = completion
    }

    private func reportIncomingCall(from: String, uuid: UUID) {
        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: .generic, value: from)
        update.hasVideo = false
        callKitProvider.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
            guard let self else { return }
            if let error {
                print("reportNewIncomingCall failed: \(error)")
                return
            }
            DispatchQueue.main.async {
                self.activeCallState = .incomingRinging(from, uuid: uuid)
            }
        }
    }

    private func logAndReset(number: String, direction: CallRecord.Direction, outcome: CallRecord.Outcome) {
        let updated = CallHistoryStore.shared.record(number: number, direction: direction, outcome: outcome)
        DispatchQueue.main.async {
            self.recents = updated
            self.activeCallState = .idle
        }
    }
}

// MARK: - PKPushRegistryDelegate

extension CallManager: PKPushRegistryDelegate {
    func pushRegistry(_ registry: PKPushRegistry, didUpdate pushCredentials: PKPushCredentials, for type: PKPushType) {
        guard type == .voIP else { return }
        deviceToken = pushCredentials.token
        TokenService.shared.fetchAccessToken { [weak self] result in
            guard let self, let deviceToken = self.deviceToken, case .success(let token) = result else { return }
            TwilioVoiceSDK.register(accessToken: token, deviceToken: deviceToken) { error in
                if let error {
                    print("VoIP push registration failed: \(error)")
                }
            }
        }
    }

    func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
        guard type == .voIP, let deviceToken, let token = TokenService.shared.cachedAccessToken else { return }
        TwilioVoiceSDK.unregister(accessToken: token, deviceToken: deviceToken) { _ in }
        self.deviceToken = nil
    }

    func pushRegistry(
        _ registry: PKPushRegistry,
        didReceiveIncomingPushWith payload: PKPushPayload,
        for type: PKPushType,
        completion: @escaping () -> Void
    ) {
        guard type == .voIP else {
            completion()
            return
        }
        TwilioVoiceSDK.handleNotification(payload.dictionaryPayload, delegate: self, delegateQueue: nil)
        completion()
    }
}

// MARK: - NotificationDelegate (incoming call invites arrive here)

extension CallManager: NotificationDelegate {
    func callInviteReceived(callInvite: CallInvite) {
        let from = callInvite.from ?? "Unknown"
        activeCallInvites[callInvite.uuid.uuidString] = callInvite
        reportIncomingCall(from: from, uuid: callInvite.uuid)
    }

    func cancelledCallInviteReceived(cancelledCallInvite: CancelledCallInvite, error: Error) {
        guard let callInvite = activeCallInvites.values.first(where: { $0.callSid == cancelledCallInvite.callSid }) else {
            return
        }
        callKitProvider.reportCall(with: callInvite.uuid, endedAt: Date(), reason: .unanswered)
        activeCallInvites.removeValue(forKey: callInvite.uuid.uuidString)
        logAndReset(number: callInvite.from ?? "Unknown", direction: .incoming, outcome: .missed)
    }
}

// MARK: - CallDelegate (state of an active Twilio Call)

extension CallManager: CallDelegate {
    func callDidConnect(call: Call) {
        callKitCompletionCallback?(true)
        callKitCompletionCallback = nil
        let number = call.from ?? call.to ?? "Unknown"
        DispatchQueue.main.async {
            self.activeCallState = .connected(number)
        }
    }

    func callDidFailToConnect(call: Call, error: Error) {
        callKitCompletionCallback?(false)
        callKitCompletionCallback = nil
        let direction = call.uuid.flatMap { callDirections[$0.uuidString] } ?? .outgoing
        if let uuid = call.uuid {
            callKitProvider.reportCall(with: uuid, endedAt: Date(), reason: .failed)
            activeCalls.removeValue(forKey: uuid.uuidString)
            callDirections.removeValue(forKey: uuid.uuidString)
        }
        logAndReset(number: call.from ?? call.to ?? "Unknown", direction: direction, outcome: .failed)
    }

    func callDidDisconnect(call: Call, error: Error?) {
        let direction = call.uuid.flatMap { callDirections[$0.uuidString] } ?? .outgoing
        if let uuid = call.uuid {
            callKitProvider.reportCall(with: uuid, endedAt: Date(), reason: error == nil ? .remoteEnded : .failed)
            activeCalls.removeValue(forKey: uuid.uuidString)
            callDirections.removeValue(forKey: uuid.uuidString)
        }
        logAndReset(number: call.from ?? call.to ?? "Unknown", direction: direction, outcome: error == nil ? .completed : .failed)
    }
}

// MARK: - CXProviderDelegate (CallKit tells us what the system/user did)

extension CallManager: CXProviderDelegate {
    func providerDidReset(_ provider: CXProvider) {
        activeCalls.removeAll()
        activeCallInvites.removeAll()
        callDirections.removeAll()
    }

    func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
        provider.reportOutgoingCall(with: action.callUUID, startedConnectingAt: Date())
        performVoiceCall(uuid: action.callUUID, to: action.handle.value) { success in
            if success {
                provider.reportOutgoingCall(with: action.callUUID, connectedAt: Date())
            }
        }
        action.fulfill()
    }

    func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        performAnswerVoiceCall(uuid: action.callUUID) { _ in }
        action.fulfill()
    }

    func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        if let invite = activeCallInvites[action.callUUID.uuidString] {
            invite.reject()
            activeCallInvites.removeValue(forKey: action.callUUID.uuidString)
            logAndReset(number: invite.from ?? "Unknown", direction: .incoming, outcome: .missed)
        } else if let call = activeCalls[action.callUUID.uuidString] {
            call.disconnect()
        }
        action.fulfill()
    }

    func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        activeCalls[action.callUUID.uuidString]?.isMuted = action.isMuted
        action.fulfill()
    }
}
