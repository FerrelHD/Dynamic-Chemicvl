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

public class CameraMirrorService: ObservableObject {
    public static let shared = CameraMirrorService()

    @Published public private(set) var status: CameraMirrorStatus = .idle

    public let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.notchflow.camera.mirror", qos: .userInitiated)
    private var isConfigured = false
    private var isStarting = false

    private init() {}

    public var authorizationStatus: AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .video)
    }

    public func startMirror() {
        let auth = authorizationStatus
        switch auth {
        case .authorized:
            configureAndStartOnSessionQueue()
        case .notDetermined:
            isStarting = true
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if granted && self.isStarting {
                        self.configureAndStartOnSessionQueue()
                    } else if !granted {
                        self.isStarting = false
                        self.status = .permissionDenied
                    }
                }
            }
        case .denied, .restricted:
            status = .permissionDenied
        @unknown default:
            status = .permissionDenied
        }
    }

    public func stopMirror() {
        isStarting = false
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            DispatchQueue.main.async {
                if self.status == .running {
                    self.status = .idle
                } else if case .error = self.status {
                    self.status = .idle
                }
            }
        }
    }

    private func configureAndStartOnSessionQueue() {
        isStarting = true
        sessionQueue.async { [weak self] in
            guard let self = self, self.isStarting else { return }

            if !self.isConfigured {
                guard let device = AVCaptureDevice.default(for: .video) else {
                    DispatchQueue.main.async {
                        self.isStarting = false
                        self.status = .noCamera
                    }
                    return
                }

                do {
                    let input = try AVCaptureDeviceInput(device: device)
                    self.session.beginConfiguration()
                    if self.session.canSetSessionPreset(.vga640x480) {
                        self.session.sessionPreset = .vga640x480
                    }
                    if self.session.canAddInput(input) {
                        self.session.addInput(input)
                    }
                    self.session.commitConfiguration()
                    self.isConfigured = true
                } catch {
                    self.session.commitConfiguration()
                    DispatchQueue.main.async {
                        self.isStarting = false
                        self.status = .error(error.localizedDescription)
                    }
                    return
                }
            }

            if !self.session.isRunning && self.isStarting {
                self.session.startRunning()
            }

            DispatchQueue.main.async {
                self.status = self.session.isRunning ? .running : .idle
            }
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
