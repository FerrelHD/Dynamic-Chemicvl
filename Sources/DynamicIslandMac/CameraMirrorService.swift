import AppKit
import AVFoundation
import SwiftUI

public enum CameraMirrorStatus: Equatable {
    case idle
    case running
    case permissionDenied
    case noCamera
    case error(String)
}

public final class CameraMirrorTokenGuard {
    private let lock = NSLock()
    private var currentToken: Int = 0

    public init() {}

    @discardableResult
    public func advance() -> Int {
        lock.lock()
        defer { lock.unlock() }
        currentToken += 1
        return currentToken
    }

    public func isCurrent(_ token: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return currentToken == token
    }
}

public class CameraMirrorService: ObservableObject {
    public static let shared = CameraMirrorService()

    @Published public private(set) var status: CameraMirrorStatus = .idle
    @Published public private(set) var activeSession: AVCaptureSession? = nil
    @Published public private(set) var sessionID: UUID = UUID()

    private let sessionQueue = DispatchQueue(label: "com.notchflow.camera.mirror", qos: .userInitiated)
    private let tokenGuard = CameraMirrorTokenGuard()
    private var runningSession: AVCaptureSession? = nil

    private init() {}

    public var authorizationStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    public var isSessionActive: Bool {
        activeSession != nil || status == .running
    }

    public func startMirror() {
        let token = tokenGuard.advance()
        let auth = authorizationStatus
        switch auth {
        case .authorized:
            status = .idle
            launchFreshSession(token: token)
        case .notDetermined:
            status = .idle
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self = self, self.tokenGuard.isCurrent(token) else { return }
                    if granted {
                        self.launchFreshSession(token: token)
                    } else {
                        self.activeSession = nil
                        self.status = .permissionDenied
                    }
                }
            }
        case .denied, .restricted:
            activeSession = nil
            status = .permissionDenied
        @unknown default:
            activeSession = nil
            status = .permissionDenied
        }
    }

    public func stopMirror() {
        _ = tokenGuard.advance()
        activeSession = nil
        if status != .permissionDenied {
            status = .idle
        }
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if let old = self.runningSession {
                self.tearDown(old)
                self.runningSession = nil
            }
        }
    }

    private func launchFreshSession(token: Int) {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if let old = self.runningSession {
                self.tearDown(old)
                self.runningSession = nil
            }

            guard self.tokenGuard.isCurrent(token) else { return }

            guard let device = AVCaptureDevice.default(for: .video) else {
                DispatchQueue.main.async {
                    guard self.tokenGuard.isCurrent(token) else { return }
                    self.activeSession = nil
                    self.status = .noCamera
                }
                return
            }

            let freshSession = AVCaptureSession()
            do {
                let input = try AVCaptureDeviceInput(device: device)
                freshSession.beginConfiguration()
                if freshSession.canSetSessionPreset(.vga640x480) {
                    freshSession.sessionPreset = .vga640x480
                }
                if freshSession.canAddInput(input) {
                    freshSession.addInput(input)
                }
                freshSession.commitConfiguration()
            } catch {
                freshSession.commitConfiguration()
                DispatchQueue.main.async {
                    guard self.tokenGuard.isCurrent(token) else { return }
                    self.activeSession = nil
                    self.status = .error(error.localizedDescription)
                }
                return
            }

            guard self.tokenGuard.isCurrent(token) else {
                self.tearDown(freshSession)
                return
            }

            self.runningSession = freshSession
            freshSession.startRunning()

            guard self.tokenGuard.isCurrent(token) else {
                self.tearDown(freshSession)
                self.runningSession = nil
                return
            }

            let isRunning = freshSession.isRunning
            let newID = UUID()
            DispatchQueue.main.async {
                guard self.tokenGuard.isCurrent(token) else { return }
                self.activeSession = isRunning ? freshSession : nil
                self.sessionID = newID
                self.status = isRunning ? .running : .idle
            }
        }
    }

    private func tearDown(_ session: AVCaptureSession) {
        if session.isRunning {
            session.stopRunning()
        }
        for input in session.inputs {
            session.removeInput(input)
        }
        for output in session.outputs {
            session.removeOutput(output)
        }
    }
}

private final class CameraPreviewContainerNSView: NSView {
    let previewLayer: AVCaptureVideoPreviewLayer

    init(session: AVCaptureSession?) {
        self.previewLayer = AVCaptureVideoPreviewLayer()
        super.init(frame: .zero)
        // Set layer before wantsLayer = true so AppKit treats this as a layer-hosting view.
        previewLayer.videoGravity = .resizeAspectFill
        previewLayer.session = session
        self.layer = previewLayer
        self.wantsLayer = true
        applyMirroring()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyMirroring()
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        previewLayer.frame = bounds
        CATransaction.commit()
        applyMirroring()
    }

    func setSession(_ session: AVCaptureSession?) {
        if previewLayer.session !== session {
            previewLayer.session = session
            applyMirroring()
        }
    }

    func detachSession() {
        previewLayer.session = nil
    }

    private func applyMirroring() {
        if let conn = previewLayer.connection, conn.isVideoMirroringSupported {
            previewLayer.setAffineTransform(.identity)
            conn.automaticallyAdjustsVideoMirroring = false
            conn.isVideoMirrored = true
        } else {
            previewLayer.setAffineTransform(CGAffineTransform(scaleX: -1, y: 1))
        }
    }
}

public struct CameraPreviewView: NSViewRepresentable {
    public let session: AVCaptureSession?

    public init(session: AVCaptureSession?) {
        self.session = session
    }

    public func makeNSView(context: Context) -> NSView {
        CameraPreviewContainerNSView(session: session)
    }

    public func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? CameraPreviewContainerNSView)?.setSession(session)
    }

    public static func dismantleNSView(_ nsView: NSView, coordinator: ()) {
        (nsView as? CameraPreviewContainerNSView)?.detachSession()
    }
}
