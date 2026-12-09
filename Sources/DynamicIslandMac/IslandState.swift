import Foundation
import Combine
import SwiftUI
import AppKit
import IOBluetooth
import ServiceManagement

public enum IslandMode: Equatable {
    case compact
    case expanded
}

public enum IslandTab: String, CaseIterable {
    case stats = "System"
    case music = "Music"
    case timer = "Timer"
    case notes = "Reminders"
    case calendar = "Calendar"
    case devices = "Devices"
    case shelf = "Shelf"
}

public struct CalendarDaySlot: Equatable {
    public let date: Date
    public let isCurrentMonth: Bool

    public init(date: Date, isCurrentMonth: Bool) {
        self.date = date
        self.isCurrentMonth = isCurrentMonth
    }
}

public struct QuickCalendarEvent: Identifiable, Codable, Equatable {
    public let id: UUID
    public var title: String
    public var dateString: String
    public var timeString: String
    public var isDone: Bool
    
    public init(id: UUID = UUID(), title: String, dateString: String = "", timeString: String = "", isDone: Bool = false) {
        self.id = id
        self.title = title
        self.dateString = dateString
        self.timeString = timeString
        self.isDone = isDone
    }
    
    enum CodingKeys: String, CodingKey {
        case id, title, dateString, timeString, isDone
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        dateString = try container.decodeIfPresent(String.self, forKey: .dateString) ?? ""
        timeString = try container.decodeIfPresent(String.self, forKey: .timeString) ?? ""
        isDone = try container.decodeIfPresent(Bool.self, forKey: .isDone) ?? false
    }
}

public enum TabTransitionDirection: Equatable {
    case forward
    case backward
    case none
}

public enum IdleLeadingIconStyle: String, CaseIterable, Identifiable {
    case mascot = "Living Mascot"
    case battery = "Battery Ring"
    case none = "Clock Only"
    
    public var id: String { rawValue }
    
    public var shortName: String {
        switch self {
        case .mascot: return "Mascot"
        case .battery: return "Battery"
        case .none: return "Clock Only"
        }
    }
}

public enum ChatApp: String, CaseIterable, Identifiable {
    case whatsapp = "WhatsApp"
    case telegram = "Telegram"
    case imessage = "Messages"
    case discord = "Discord"
    case slack = "Slack"
    case mail = "Mail"
    case other = "Notification"
    
    public var id: String { rawValue }
    
    public var iconName: String {
        switch self {
        case .whatsapp: return "message.fill"
        case .telegram: return "paperplane.fill"
        case .imessage: return "message.fill"
        case .discord: return "bubble.left.and.bubble.right.fill"
        case .slack: return "number"
        case .mail: return "envelope.fill"
        case .other: return "bell.fill"
        }
    }
    
    public var badgeColor: Color {
        switch self {
        case .whatsapp: return Color(red: 0.15, green: 0.80, blue: 0.38)
        case .telegram: return Color(red: 0.18, green: 0.65, blue: 0.95)
        case .imessage: return Color(red: 0.20, green: 0.82, blue: 0.40)
        case .discord: return Color(red: 0.35, green: 0.40, blue: 0.95)
        case .slack: return Color(red: 0.88, green: 0.20, blue: 0.45)
        case .mail: return Color(red: 0.10, green: 0.50, blue: 0.95)
        case .other: return Color(red: 0.45, green: 0.45, blue: 0.50)
        }
    }
    
    public var bundleIdentifier: String {
        switch self {
        case .whatsapp: return "net.whatsapp.WhatsApp"
        case .telegram: return "ru.keepcoder.Telegram"
        case .imessage: return "com.apple.MobileSMS"
        case .discord: return "com.hnc.Discord"
        case .slack: return "com.tinyspeck.slackmacgap"
        case .mail: return "com.apple.mail"
        case .other: return ""
        }
    }
    
    private static var iconCache: [ChatApp: NSImage] = [:]
    
    public var appIcon: NSImage? {
        if let cached = ChatApp.iconCache[self] {
            return cached
        }
        let icon: NSImage? = {
            if self == .whatsapp {
                if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "net.whatsapp.WhatsApp") ?? NSWorkspace.shared.urlForApplication(withBundleIdentifier: "net.whatsapp.whatsapp") {
                    return NSWorkspace.shared.icon(forFile: url.path)
                }
                if FileManager.default.fileExists(atPath: "/Applications/WhatsApp.app") {
                    return NSWorkspace.shared.icon(forFile: "/Applications/WhatsApp.app")
                }
            }
            if !bundleIdentifier.isEmpty, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) {
                return NSWorkspace.shared.icon(forFile: url.path)
            }
            return nil
        }()
        if let icon = icon {
            ChatApp.iconCache[self] = icon
        }
        return icon
    }
}

public struct ChatNotification: Identifiable, Equatable {
    public let id = UUID()
    public let sender: String
    public let message: String
    public let app: ChatApp
    public let timestamp: String
    public let avatarImage: NSImage?
    public let isCustomAvatar: Bool
    public let customBundleIdentifier: String?
    
    public init(
        sender: String,
        message: String,
        app: ChatApp = .whatsapp,
        timestamp: String = "now",
        avatarImage: NSImage? = nil,
        isCustomAvatar: Bool = false,
        customBundleIdentifier: String? = nil
    ) {
        self.sender = sender
        self.message = message
        self.app = app
        self.timestamp = timestamp
        self.avatarImage = avatarImage
        self.isCustomAvatar = isCustomAvatar
        self.customBundleIdentifier = customBundleIdentifier
    }
    
    public static func == (lhs: ChatNotification, rhs: ChatNotification) -> Bool {
        lhs.id == rhs.id
    }
}

public enum CallState: Equatable {
    case incoming
    case active(durationSeconds: Int)
}

public struct CallNotification: Identifiable, Equatable {
    public let id = UUID()
    public let callerName: String
    public let subtitle: String
    public let callType: String
    public var state: CallState
    public let avatarImage: NSImage?
    
    public init(
        callerName: String,
        subtitle: String = "from iPhone",
        callType: String = "WhatsApp Audio",
        state: CallState = .incoming,
        avatarImage: NSImage? = nil
    ) {
        self.callerName = callerName
        self.subtitle = subtitle
        self.callType = callType
        self.state = state
        self.avatarImage = avatarImage
    }
    
    public static func == (lhs: CallNotification, rhs: CallNotification) -> Bool {
        lhs.id == rhs.id && lhs.state == rhs.state
    }
}

public enum AirDropPhase: Equatable {
    case transferring(progress: Double?, bytesText: String?)
    case completed(fileName: String, fileURL: URL?)
}

public enum FileTransferType: String, Equatable {
    case airdrop = "AirDrop"
    case download = "Download"
}

public struct AirDropNotification: Identifiable, Equatable {
    public let id = UUID()
    public let senderName: String
    public var phase: AirDropPhase
    public var transferType: FileTransferType
    
    public init(senderName: String = "Ferrel", phase: AirDropPhase, transferType: FileTransferType = .airdrop) {
        self.senderName = senderName
        self.phase = phase
        self.transferType = transferType
    }
    
    public static func == (lhs: AirDropNotification, rhs: AirDropNotification) -> Bool {
        lhs.id == rhs.id && lhs.phase == rhs.phase && lhs.transferType == rhs.transferType
    }
}

public enum AnimationStyle: String, CaseIterable, Identifiable {
    case bouncy = "Bouncy"
    case smooth = "Smooth"
    case snappy = "Snappy"
    
    public var id: String { rawValue }
    
    public var springAnimation: Animation {
        switch self {
        case .bouncy:
            return .spring(response: 0.38, dampingFraction: 0.68)
        case .smooth:
            return .spring(response: 0.35, dampingFraction: 0.82)
        case .snappy:
            return .spring(response: 0.26, dampingFraction: 0.85)
        }
    }
}

public enum DismissMode: String, CaseIterable, Identifiable {
    case cursorAway = "Cursor Away"
    case clickOnly = "Click Only"
    
    public var id: String { rawValue }
}

public struct ConnectedDevice: Identifiable, Equatable {
    public let id = UUID()
    public let name: String
    public let batteryLevel: Int
    public let iconName: String
    public let isCharging: Bool
    public let isConnected: Bool
    public let subtitle: String
    
    public init(name: String, batteryLevel: Int, iconName: String, isCharging: Bool, isConnected: Bool = true, subtitle: String) {
        self.name = name
        self.batteryLevel = batteryLevel
        self.iconName = iconName
        self.isCharging = isCharging
        self.isConnected = isConnected
        self.subtitle = subtitle
    }
}

public struct TodoItem: Identifiable, Codable, Equatable {
    public var id = UUID()
    public var text: String
    public var isDone: Bool = false
    public var createdAt: Date = Date()
    
    public init(id: UUID = UUID(), text: String, isDone: Bool = false, createdAt: Date = Date()) {
        self.id = id
        self.text = text
        self.isDone = isDone
        self.createdAt = createdAt
    }
}

public class IslandState: ObservableObject {
    public static let shared = IslandState()
    
    // UI State: Saran 1 (Klik untuk Buka, Klik di Luar untuk Tutup)
    public var onModeChangedToExpanded: (() -> Void)?
    @Published public var mode: IslandMode = .compact {
        didSet {
            updateWaveformTimer()
            if mode == .expanded {
                onModeChangedToExpanded?()
            } else if isCameraMirrorActive {
                stopCameraMirror()
            }
        }
    }
    @Published public var activeTab: IslandTab = .stats {
        didSet {
            updateWaveformTimer()
            if activeTab != .stats && isCameraMirrorActive {
                stopCameraMirror()
            }
            if activeTab == .devices {
                refreshConnectedDevices()
            } else if activeTab == .shelf {
                ensureAirDropMonitoring()
            } else if activeTab == .stats && mode == .expanded {
                startSystemStatsTimer()
            } else {
                stopSystemStatsTimer()
            }
        }
    }
    @Published public var tabTransitionDirection: TabTransitionDirection = .none
    
    // Hover Peek & Fullscreen Auto-Hide Mode
    @Published public var isHoverPeekEnabled: Bool = true
    public var onHoverRevealed: (() -> Void)?
    @Published public var isHoverRevealed: Bool = false {
        didSet {
            if isHoverRevealed {
                onHoverRevealed?()
            }
        }
    }
    @Published public var isFullScreenAppActive: Bool = false
    private let hoverPeekStorageKey = "DynamicIsland_HoverPeekEnabled"
    
    // Notch Dismiss Mode (Cursor Away vs Click Only)
    @Published public var dismissMode: DismissMode = .cursorAway
    private let dismissModeStorageKey = "DynamicIsland_DismissMode"
    
    // Seamless Black Menu Bar (Match Notch)
    @Published public var isSeamlessMenuBarEnabled: Bool = false
    private let seamlessMenuBarStorageKey = "DynamicIsland_SeamlessMenuBarEnabled"
    
    public var isIslandVisible: Bool {
        if activeChatNotification != nil || activeCallNotification != nil || activeAirDropNotification != nil { return true }
        if mascotModel.isGreetingActive { return true }
        if mode == .expanded { return true }
        if isShowingPillHUD || isShowingCapsLockHUD { return true }
        
        // Auto-Hide when an app is Fullscreen (only reveal on hover peek)
        if isFullScreenAppActive {
            return isHoverRevealed
        }
        
        // When not in fullscreen (Desktop / Windowed), always present as idle standby!
        return true
    }
    
    public var isTallNotificationActive: Bool {
        if let call = activeCallNotification {
            return mode == .expanded || call.state == .incoming
        }
        if let airdrop = activeAirDropNotification, case .completed = airdrop.phase {
            return true
        }
        return false
    }
    
    // MARK: - Dynamic Adaptive Dimensions for Physical NSWindow Frame
    public var currentDimensions: (width: CGFloat, height: CGFloat) {
        if !isIslandVisible {
            return (width: 48, height: 4)
        }
        if activeChatNotification != nil {
            return (width: 360, height: 42)
        }
        if let call = activeCallNotification {
            switch call.state {
            case .incoming:
                return (width: 396, height: 74)
            case .active:
                if mode == .compact {
                    return (width: 180, height: 30)
                }
                return (width: 396, height: 74)
            }
        }
        if let airdrop = activeAirDropNotification {
            switch airdrop.phase {
            case .completed:
                return (width: 396, height: 98)
            case .transferring(_, let bytesText):
                return (width: bytesText != nil ? 248 : 228, height: 32)
            }
        }
        switch mode {
        case .compact:
            return compactDimensions
        case .expanded:
            return expandedDimensions
        }
    }
    
    public var compactDimensions: (width: CGFloat, height: CGFloat) {
        if activeChatNotification != nil {
            return (width: 360, height: 42)
        }
        if isShowingPillHUD {
            return (width: 315, height: 42)
        }
        if isShowingCapsLockHUD {
            return (width: 240, height: 38)
        }
        if let airdrop = activeAirDropNotification, case .transferring(_, let bytesText) = airdrop.phase {
            return (width: bytesText != nil ? 248 : 228, height: 32)
        }
        if let call = activeCallNotification, case .active = call.state {
            return (width: 180, height: 30)
        }
        if isTimerRunning {
            return (width: 170, height: 30)
        } else if isPlaying {
            let titleLen = CGFloat(trackTitle.count)
            return (width: max(185, min(270, 155 + titleLen * 3.4)), height: 30)
        } else if isNextMeetingPillEnabled, let meeting = upcomingMeeting {
            let joinExtra: CGFloat = meeting.event.meetingURL != nil ? 44 : 0
            return (width: max(210, min(305, 130 + CGFloat(meeting.event.title.count) * 5.2 + joinExtra)), height: 30)
        } else {
            let hasLeadingIcon = (idleLeadingIcon == .mascot && isMascotEnabled) || idleLeadingIcon == .battery
            let micExtra: CGFloat = isMicActiveInUse ? 12 : 0
            if hasLeadingIcon {
                return (width: (idleLeadingIcon == .battery ? 132 : 142) + micExtra, height: 28) // Sleek Apple compact notch with comfortable horizontal breathing room
            } else {
                return (width: 108 + micExtra, height: 28) // Minimalist stealth digital clock notch
            }
        }
    }
    
    public var expandedDimensions: (width: CGFloat, height: CGFloat) {
        if activeTab == .music && isLyricsEnabled {
            return (width: 720, height: 230) // Spacious Responsive Split View for Apple Music Lyrics
        }
        switch activeTab {
        case .stats:
            return (width: 520, height: 242) // Asymmetric vitals + 2x3 Control Center split layout
        case .timer:
            return (width: 480, height: 230)
        case .devices:
            return (width: 480, height: 230)
        case .music:
            return (width: 480, height: 230)
        case .calendar:
            return (width: 560, height: 264) // Spacious calendar grid + unclipped day/date agenda header
        case .notes:
            return (width: 480, height: 230)
        case .shelf:
            return (width: 480, height: 230)
        }
    }
    
    // Volume & Mute HUD overlay
    @Published public var isShowingVolumeHUD: Bool = false
    @Published public var currentVolume: Int = 50
    @Published public var isMuted: Bool = false
    private var volumeHUDWorkItem: DispatchWorkItem?
    
    // Display Brightness & Keyboard Backlight HUD overlay
    @Published public var isShowingBrightnessHUD: Bool = false
    @Published public var brightnessHUDKind: BrightnessKind = .display
    @Published public var currentDisplayBrightness: Int = 75
    @Published public var currentKeyboardBrightness: Int = 50
    private var brightnessHUDWorkItem: DispatchWorkItem?
    
    // Color Picker Copied HUD overlay
    @Published public var isShowingColorHUD: Bool = false
    @Published public var pickedColorHex: String = ""
    @Published public var pickedColorPreview: Color = .white
    private var colorHUDWorkItem: DispatchWorkItem?
    
    // Battery & MagSafe HUD overlay
    @Published public var isShowingBatteryHUD: Bool = false
    @Published public var batteryLevel: Int = 100
    @Published public var isBatteryCharging: Bool = false
    @Published public var isPowerPlugged: Bool = false
    private var batteryHUDWorkItem: DispatchWorkItem?
    
    // Wi-Fi HUD overlay
    @Published public var isShowingWifiHUD: Bool = false
    @Published public var wifiHUDSubtitle: String = ""
    private var wifiHUDWorkItem: DispatchWorkItem?
    
    // Bluetooth & AirPods HUD overlay
    @Published public var isShowingBluetoothHUD: Bool = false
    @Published public var bluetoothHUDSubtitle: String = ""
    @Published public var bluetoothDeviceName: String = ""
    @Published public var bluetoothDeviceIcon: String = "antenna.radiowaves.left.and.right"
    @Published public var bluetoothDeviceBattery: Int? = nil
    private var bluetoothHUDWorkItem: DispatchWorkItem?
    
    // Bluetooth Device Connection Monitor
    private var lastKnownConnectedAddresses: Set<String> = []
    private var hasInitializedBluetoothDevices: Bool = false
    private var bluetoothWatcherTimer: Timer?
    
    // Caps Lock HUD overlay
    @Published public var isShowingCapsLockHUD: Bool = false
    @Published public var isCapsLockOn: Bool = false
    private var capsLockHUDWorkItem: DispatchWorkItem?
    
    // Timer Completion HUD overlay
    @Published public var isShowingTimerDoneHUD: Bool = false
    private var timerDoneHUDWorkItem: DispatchWorkItem?
    
    // Microphone Mute HUD overlay
    @Published public var isShowingMicHUD: Bool = false
    private var micHUDWorkItem: DispatchWorkItem?
    
    public var isShowingPillHUD: Bool {
        isShowingVolumeHUD || isShowingBrightnessHUD || isShowingColorHUD || isShowingMicHUD || isShowingBatteryHUD || isShowingWifiHUD || isShowingBluetoothHUD || isShowingTimerDoneHUD
    }
    
    // Control Center Status
    @Published public var isWifiOn: Bool = true
    @Published public var wifiSSID: String = "Wi-Fi"
    @Published public var isBluetoothOn: Bool = true
    @Published public var isMicMuted: Bool = false
    @Published public var isMicActiveInUse: Bool = false
    @Published public var isCameraMirrorActive: Bool = false
    @Published public var isDarkMode: Bool = false
    @Published public var isDNDOn: Bool = false
    @Published public var isCaffeinated: Bool = false
    
    // Connected Devices & Accessories Battery Hub
    @Published public var connectedDevices: [ConnectedDevice] = []
    
    // System Hardware Stats (CPU & RAM)
    @Published public var cpuUsage: Int = 10
    @Published public var ramUsageGB: Double = 5.0
    @Published public var ramTotalGB: Double = 8.0
    @Published public var ramPercent: Int = 60
    
    // Media / Universal Now Playing
    @Published public var trackTitle: String = "No Media Playing"
    @Published public var artistName: String = "Play music or video from any app"
    @Published public var albumName: String = ""
    @Published public var currentTrackToken: String = ""
    @Published public var isPlaying: Bool = false {
        didSet {
            mascotModel.setHappy(isPlaying)
        }
    }
    // Not @Published: the scrubber draws per frame from livePlaybackFraction; publishing these every 0.2s re-rendered the whole island.
    public var playbackProgress: Double = 0.0
    @Published public var currentTime: String = "0:00"
    @Published public var totalDuration: String = "0:00"
    @Published public var remainingTime: String = "-0:00"
    @Published public var artworkImage: NSImage? = nil {
        didSet {
            updateArtworkDominantColor()
        }
    }
    @Published public var artworkDominantColor: Color? = nil
    public var currentPositionSeconds: Double = 0.0
    @Published public var totalDurationSeconds: Double = 0.0
    private var lastArtworkData: Data?
    private var artworkRetryWork: DispatchWorkItem?
    private var artworkAttempt = 0
    
    // Apple Music Style Synchronized Lyrics
    @Published public var isLyricsEnabled: Bool = false {
        didSet { updateWaveformTimer() }
    }
    @Published public var lyricsLines: [LyricLine] = []
    @Published public var isLyricsSynced: Bool = true
    @Published public var currentLyricIndex: Int? = nil
    @Published public var isLoadingLyrics: Bool = false
    @Published public var lyricsErrorMessage: String? = nil
    public let lyricSyncLeadSeconds: Double = 0.5
    private var lastLoadedLyricsTrack: String = ""
    private var lastLoadedLyricsDuration: Double = 0
    private var lastLoadedLyricsAlbum: String = ""
    private var lyricsRequestID = UUID()
    private var lyricsDebounce: DispatchWorkItem?
    
    private func setIfChanged<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<IslandState, T>, _ value: T) {
        if self[keyPath: keyPath] != value {
            self[keyPath: keyPath] = value
        }
    }
    
    // Waveform simulation
    @Published public var waveHeights: [CGFloat] = [0.2, 0.5, 0.3, 0.7, 0.4, 0.6, 0.3]
    private var waveformCancellable: AnyCancellable?
    private var playbackTickerCancellable: AnyCancellable?
    private var playbackAnchorPosition: Double = 0.0
    private var playbackAnchorTime: Date = Date()
    private var lastSeekTimestamp: Date = .distantPast
    private var isSeekPending = false

    /// Playback position extrapolated to `date` (drives the lyric fill without per-tick publishing).
    public func livePosition(at date: Date) -> Double {
        let dur = totalDurationSeconds.isFinite && totalDurationSeconds > 0 ? totalDurationSeconds : .greatestFiniteMagnitude
        return PlaybackSync.position(anchor: playbackAnchorPosition, anchorTime: playbackAnchorTime,
                                     now: date, isPlaying: isPlaying, duration: dur)
    }

    /// Smooth per-frame playback fraction for the scrubber (the 0.2s ticker only drives the labels).
    public func livePlaybackFraction(at date: Date) -> Double {
        guard totalDurationSeconds.isFinite, totalDurationSeconds > 0 else { return 0 }
        let pos = PlaybackSync.position(anchor: playbackAnchorPosition, anchorTime: playbackAnchorTime,
                                        now: date, isPlaying: isPlaying, duration: totalDurationSeconds)
        return max(0, min(1, pos / totalDurationSeconds))
    }
    
    // Focus / Pomodoro Timer
    @Published public var timerRemainingSeconds: Int = 25 * 60
    @Published public var timerTotalSeconds: Int = 25 * 60
    @Published public var timerSelectedMinutes: Int = 25
    @Published public var isTimerRunning: Bool = false
    private var timerCancellable: AnyCancellable?
    
    // Chat Notification
    @Published public var activeChatNotification: ChatNotification?
    private var chatDismissWorkItem: DispatchWorkItem?
    
    // Incoming & Active Call Notification
    @Published public var activeCallNotification: CallNotification?
    private var callTimerCancellable: AnyCancellable?
    private var callDismissWorkItem: DispatchWorkItem?
    
    // AirDrop Notification
    @Published public var activeAirDropNotification: AirDropNotification?
    private var airDropDismissWorkItem: DispatchWorkItem?
    
    // Quick Notes & To-Do List (Persistent)
    @Published public var todos: [TodoItem] = []
    @Published public var newTodoText: String = ""
    private let todosStorageKey = "DynamicIsland_SavedTodos"
    
    // File Shelf & Clipboard History
    @Published public var shelfSegment: Int = 0 // 0: Files, 1: Clipboard
    @Published public var shelfFiles: [URL] = []
    @Published public var autoAddDownloadsToShelf: Bool = true
    private let autoAddDownloadsStorageKey = "notchflow_auto_shelf_downloads"
    @Published public var clipboardHistory: [String] = []
    @Published public var copiedClipIndex: Int? = nil
    private var copyFeedbackWorkItem: DispatchWorkItem?
    
    // Settings & Customization
    @Published public var isShowingSettings: Bool = false {
        didSet { updateWaveformTimer() }
    }
    @Published public var animationStyle: AnimationStyle = .bouncy
    private let animStyleStorageKey = "notchflow_anim_style"
    
    // Live Customizable Numerical Animation Physics
    @Published public var customBounciness: Double = 0.82 // Damping fraction: 0.45 (bouncy) .. 1.00 (rigid)
    @Published public var customDuration: Double = 0.35   // Response duration: 0.20s (snappy) .. 0.55s (slow)
    private let customBouncinessKey = "notchflow_custom_bounciness"
    private let customDurationKey = "notchflow_custom_duration"
    
    // Mascot Glow Intensity Customization (0.0 Off to 1.0 Vibrant)
    @Published public var mascotGlowIntensity: Double = 0.85
    private let mascotGlowKey = "notchflow_mascot_glow"
    
    // Notch Idle Leading Icon Style (Living Mascot, Battery Ring, Clock Only)
    @Published public var idleLeadingIcon: IdleLeadingIconStyle = .mascot
    private let idleLeadingIconKey = "notchflow_idle_leading_icon"
    
    // Living Mascot Configuration & Customization
    @Published public var isMascotEnabled: Bool = true
    private let mascotEnabledKey = "notchflow_mascot_enabled"
    @Published public var mascotTheme: MascotTheme = .sunlight
    private let mascotThemeKey = "notchflow_mascot_theme"
    @Published public var mascotEyeStyle: MascotEyeStyle = .classic
    private let mascotEyeStyleKey = "notchflow_mascot_eye_style"
    
    // Settings Tab Selection
    @Published public var selectedSettingsTab: SettingsTab = .general
    private let settingsTabKey = "notchflow_settings_tab"
    
    // System Integration & Haptics
    @Published public var isHapticEnabled: Bool = true
    @Published public var isLaunchAtLoginEnabled: Bool = false
    private let hapticStorageKey = "notchflow_haptic_enabled"
    
    // Mascot Launch Greeting Animation
    @Published public var isLaunchGreetingEnabled: Bool = true
    private let greetingStorageKey = "notchflow_greeting_enabled"
    
    // Living Mascot Model
    public let mascotModel = MascotModel()
    private var cancellables = Set<AnyCancellable>()
    
    public var activeSpringAnimation: Animation {
        return .spring(response: customDuration, dampingFraction: customBounciness)
    }
    
    public init() {
        loadTodos()
        loadQuickCalendarEvents()
        
        mascotModel.objectWillChange.sink { [weak self] _ in
            self?.objectWillChange.send()
        }.store(in: &cancellables)
        
        if let savedAnim = UserDefaults.standard.string(forKey: animStyleStorageKey),
           let style = AnimationStyle(rawValue: savedAnim) {
            self.animationStyle = style
        }
        
        if UserDefaults.standard.object(forKey: customBouncinessKey) != nil {
            let val = UserDefaults.standard.double(forKey: customBouncinessKey)
            if val >= 0.45 && val <= 1.00 { self.customBounciness = val }
        }
        if UserDefaults.standard.object(forKey: customDurationKey) != nil {
            let val = UserDefaults.standard.double(forKey: customDurationKey)
            if val >= 0.20 && val <= 0.55 { self.customDuration = val }
        }
        
        if UserDefaults.standard.object(forKey: mascotGlowKey) != nil {
            let val = UserDefaults.standard.double(forKey: mascotGlowKey)
            self.mascotGlowIntensity = max(0.0, min(1.0, val))
        }
        
        if UserDefaults.standard.object(forKey: mascotEnabledKey) != nil {
            self.isMascotEnabled = UserDefaults.standard.bool(forKey: mascotEnabledKey)
        }
        if let rawIcon = UserDefaults.standard.string(forKey: idleLeadingIconKey),
           let icon = IdleLeadingIconStyle(rawValue: rawIcon) {
            self.idleLeadingIcon = icon
        }
        if let rawTheme = UserDefaults.standard.string(forKey: mascotThemeKey),
           let theme = MascotTheme(rawValue: rawTheme) {
            self.mascotTheme = theme
        }
        if let rawEye = UserDefaults.standard.string(forKey: mascotEyeStyleKey),
           let eye = MascotEyeStyle(rawValue: rawEye) {
            self.mascotEyeStyle = eye
        }
        
        if let rawTab = UserDefaults.standard.string(forKey: settingsTabKey),
           let tab = SettingsTab(rawValue: rawTab) {
            self.selectedSettingsTab = tab
        }
        
        if let rawDismiss = UserDefaults.standard.string(forKey: dismissModeStorageKey),
           let mode = DismissMode(rawValue: rawDismiss) {
            self.dismissMode = mode
        } else {
            self.dismissMode = .cursorAway
        }
        
        self.isHoverPeekEnabled = true
        
        if UserDefaults.standard.object(forKey: seamlessMenuBarStorageKey) != nil {
            self.isSeamlessMenuBarEnabled = UserDefaults.standard.bool(forKey: seamlessMenuBarStorageKey)
        } else {
            self.isSeamlessMenuBarEnabled = MenuBarTintService.shared.isSeamlessActive
        }
        
        if UserDefaults.standard.object(forKey: hapticStorageKey) != nil {
            self.isHapticEnabled = UserDefaults.standard.bool(forKey: hapticStorageKey)
        } else {
            self.isHapticEnabled = true
        }
        
        if UserDefaults.standard.object(forKey: greetingStorageKey) != nil {
            self.isLaunchGreetingEnabled = UserDefaults.standard.bool(forKey: greetingStorageKey)
        } else {
            self.isLaunchGreetingEnabled = true
        }
        if UserDefaults.standard.object(forKey: autoAddDownloadsStorageKey) != nil {
            self.autoAddDownloadsToShelf = UserDefaults.standard.bool(forKey: autoAddDownloadsStorageKey)
        } else {
            self.autoAddDownloadsToShelf = true
        }
        if UserDefaults.standard.object(forKey: nextMeetingPillStorageKey) != nil {
            self.isNextMeetingPillEnabled = UserDefaults.standard.bool(forKey: nextMeetingPillStorageKey)
        } else {
            self.isNextMeetingPillEnabled = true
        }
        if CalendarSyncService.shared.isAuthorized {
            startCalendarSyncRuntime()
        }
        checkLaunchAtLoginStatus()
        
        // Zero-flash launch greeting setup: prepare centered Notchy and hide clock from initial frame
        if self.isMascotEnabled && self.isLaunchGreetingEnabled && self.idleLeadingIcon == .mascot {
            self.mascotModel.prepareForInstantGreeting()
        }
        
        // Launch Greeting Animation: Trigger smoothly on app start after window is mounted
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self = self else { return }
            if self.isMascotEnabled && self.isLaunchGreetingEnabled && self.idleLeadingIcon == .mascot && !self.isPlaying && !self.isTimerRunning && self.mode == .compact {
                self.mascotModel.triggerGreetingSequence()
            }
        }
        
        DispatchQueue.main.async { [weak self] in
            if let audio = AudioService.shared.getSystemAudioState() {
                self?.currentVolume = audio.volume
                self?.isMuted = audio.isMuted
            }
            self?.isMicMuted = AudioService.shared.isMicMuted()
            self?.refreshControlStatus()
        }
        
        // Monitoring Media Universal otomatis
        MediaService.shared.startMonitoring { [weak self] info in
            guard let self = self else { return }
            
            // Sticky Music Session: protect existing music session from transient social feed audio (IG Reels, TikTok, etc.)
            let hasActiveMusic = !self.trackTitle.isEmpty && self.trackTitle != "No Media Playing"
            if info.isTransientSocial && hasActiveMusic {
                // Ignore transient audio overtaking the music session
                return
            }
            
            // Graceful retention: if no media is playing, keep the last known track in paused state rather than wiping it immediately
            if info.title == "No Media Playing" && hasActiveMusic {
                if self.isPlaying {
                    self.setIfChanged(\.isPlaying, false)
                    self.updateWaveformTimer()
                    self.updatePlaybackTicker()
                }
                return
            }
            
            let wasPlaying = self.isPlaying
            let trackChanged = (self.trackTitle != info.title || self.artistName != info.artist)
            let durationChanged = abs(self.totalDurationSeconds - info.duration) > 1.0 && info.duration > 0
            let albumChanged = self.albumName != info.album && !info.album.isEmpty
            
            self.setIfChanged(\.isPlaying, info.isPlaying)
            self.setIfChanged(\.trackTitle, info.title)
            self.setIfChanged(\.artistName, info.artist)
            self.setIfChanged(\.albumName, info.album)
            self.setIfChanged(\.totalDurationSeconds, info.duration)
            
            let token = "\(info.title)_\(info.artist)"
            self.setIfChanged(\.currentTrackToken, token)
            
            if trackChanged {
                self.artworkRetryWork?.cancel()
                self.artworkRetryWork = nil
                self.artworkAttempt = 0
                self.lastArtworkData = nil
                self.artworkImage = nil
                
                self.lyricsRequestID = UUID()
                self.lyricsDebounce?.cancel()
                self.lyricsDebounce = nil
                self.lyricsLines = []
                self.isLyricsSynced = true
                self.currentLyricIndex = nil
                self.lyricsErrorMessage = nil
                self.isLoadingLyrics = false
                self.lastLoadedLyricsTrack = ""
                self.lastLoadedLyricsDuration = 0
                self.lastLoadedLyricsAlbum = ""
            }
            
            if let artData = info.artworkData, !artData.isEmpty {
                if artData != self.lastArtworkData {
                    self.lastArtworkData = artData
                    if let img = NSImage(data: artData) {
                        self.artworkImage = img
                    }
                }
            } else if trackChanged || self.artworkImage == nil {
                self.scheduleArtworkLookup(token: token, title: info.title, artist: info.artist, album: info.album, delay: 0.15)
            }
            
            // Sync anchor if track changed, stopped, or drifted; after a manual seek, hold our position
            // until the player reports something near it (stale in-flight reports caused snap-back glitches)
            let currentEstimated = self.playbackAnchorPosition + (self.isPlaying ? Date().timeIntervalSince(self.playbackAnchorTime) : 0)
            let sync = PlaybackSync.decide(
                estimated: currentEstimated, reported: info.position,
                sinceSeek: Date().timeIntervalSince(self.lastSeekTimestamp),
                seekPending: self.isSeekPending, trackChanged: trackChanged, isPlaying: self.isPlaying)
            self.isSeekPending = sync.seekStillPending
            if sync.resyncAnchor {
                self.playbackAnchorPosition = info.position
                self.playbackAnchorTime = Date()
                self.currentPositionSeconds = info.position
            }
            
            if self.totalDurationSeconds.isFinite && !self.totalDurationSeconds.isNaN && self.totalDurationSeconds > 0 {
                let dur = max(0.1, self.totalDurationSeconds)
                let pos = max(0, min(dur, (self.currentPositionSeconds.isFinite && !self.currentPositionSeconds.isNaN) ? self.currentPositionSeconds : 0))
                self.playbackProgress = max(0, min(1.0, pos / dur))
                self.setIfChanged(\.currentTime, self.formatTime(self.safeSeconds(pos)))
                self.setIfChanged(\.totalDuration, self.formatTime(self.safeSeconds(dur)))
                let rem = max(0, dur - pos)
                self.setIfChanged(\.remainingTime, "-\(self.formatTime(self.safeSeconds(rem)))")
            } else {
                self.playbackProgress = 0
                self.setIfChanged(\.currentTime, "0:00")
                self.setIfChanged(\.totalDuration, "0:00")
                self.setIfChanged(\.remainingTime, "-0:00")
            }
            
            if self.isPlaying != wasPlaying {
                if self.isPlaying && !self.isSeekPending {
                    self.playbackAnchorPosition = info.position
                    self.playbackAnchorTime = Date()
                }
                self.updateWaveformTimer()
                self.updatePlaybackTicker()
            }
            
            if (trackChanged
                || (durationChanged && (self.lyricsLines.isEmpty || self.lastLoadedLyricsDuration <= 0))
                || (albumChanged && self.lyricsLines.isEmpty)) && self.isLyricsEnabled {
                self.scheduleLoadLyrics()
            }
        }
        
        // Monitoring Volume & Mute HUD otomatis
        AudioService.shared.startMonitoring { [weak self] newVolume, isMuted in
            self?.triggerVolumeHUD(level: newVolume, isMuted: isMuted)
        }
        
        // Monitoring Live Microphone State (Muted & Active Input)
        AudioService.shared.startMicMonitoring { [weak self] isMuted, isInUse in
            self?.isMicMuted = isMuted
            self?.isMicActiveInUse = isInUse
        }
        
        // Monitoring Display Brightness & Keyboard Backlight HUD otomatis
        BrightnessService.shared.startMonitoring { [weak self] kind, level in
            self?.triggerBrightnessHUD(kind: kind, level: level)
        }
        
        // Monitoring Bluetooth Device Connections (AirPods & Accessories)
        startBluetoothDeviceMonitoring()
        
        // Monitoring Battery & MagSafe Status
        let initialBattery = BatteryService.shared.getStatus()
        self.batteryLevel = initialBattery.level
        self.isBatteryCharging = initialBattery.isCharging
        self.isPowerPlugged = initialBattery.isPlugged
        refreshConnectedDevices()
        
        BatteryService.shared.startMonitoring { [weak self] status, powerChanged in
            guard let self = self else { return }
            self.batteryLevel = status.level
            self.isBatteryCharging = status.isCharging
            self.isPowerPlugged = status.isPlugged
            self.refreshConnectedDevices()
            
            if powerChanged {
                self.triggerBatteryHUD()
                if status.isPlugged || status.isCharging {
                    self.mascotModel.triggerPulse()
                }
            }
        }
        
        // Monitoring Caps Lock State
        CapsLockService.shared.startMonitoring { [weak self] isOn in
            self?.triggerCapsLockHUD(isOn: isOn)
        }
        
        // Monitoring Clipboard History
        if let initialClip = ClipboardService.shared.getCurrentClipboard() {
            self.clipboardHistory.append(initialClip)
        }
        ClipboardService.shared.startMonitoring { [weak self] newText in
            self?.recordClipboardItem(newText)
        }
    }
    
    // MARK: - Toggle Expand & Minimize (Bouncy Elastic Spring Physics)
    public func toggleExpand() {
        if isShowingVolumeHUD {
            isShowingVolumeHUD = false
        }
        if isShowingBrightnessHUD {
            isShowingBrightnessHUD = false
        }
        if isShowingColorHUD {
            isShowingColorHUD = false
        }
        if isShowingMicHUD {
            isShowingMicHUD = false
        }
        if isShowingTimerDoneHUD {
            dismissTimerDoneHUD(resetRemaining: false)
        }
        refreshControlStatus()
        
        let willExpand = (mode == .compact)
        if willExpand {
            isHoverRevealed = true
            mascotModel.cancelGreeting()
            
            // Smart Dynamic Context: Contextual Routing matching active Compact Live Activity
            if isTimerRunning {
                activeTab = .timer
            } else if isPlaying {
                activeTab = .music
            } else if isNextMeetingPillEnabled && upcomingMeeting != nil {
                activeTab = .calendar
            }
            
            onModeChangedToExpanded?()
        }
        withAnimation(activeSpringAnimation) {
            if willExpand {
                mode = .expanded
                if activeTab == .stats {
                    startSystemStatsTimer()
                }
            } else {
                mode = .compact
                isShowingSettings = false
                stopSystemStatsTimer()
                stopCameraMirror()
            }
        }
        triggerHaptic(.generic)
    }
    
    public func minimize() {
        stopSystemStatsTimer()
        stopCameraMirror()
        withAnimation(activeSpringAnimation) {
            self.mode = .compact
            self.isShowingSettings = false
        }
        triggerHaptic(.generic)
    }
    
    // MARK: - Swift Swipe Navigation (Next & Previous Tab with Snappy Pure Crossfade)
    public func switchToTab(_ targetTab: IslandTab) {
        guard targetTab != activeTab else { return }
        let all = IslandTab.allCases
        if let currentIdx = all.firstIndex(of: activeTab),
           let targetIdx = all.firstIndex(of: targetTab) {
            tabTransitionDirection = (targetIdx > currentIdx) ? .forward : .backward
        }
        withAnimation(.easeInOut(duration: 0.16)) {
            isShowingSettings = false
            activeTab = targetTab
        }
    }
    
    public func nextTab() {
        let all = IslandTab.allCases
        guard let idx = all.firstIndex(of: activeTab) else { return }
        let nextIdx = (idx + 1) % all.count
        tabTransitionDirection = .forward
        withAnimation(.easeInOut(duration: 0.16)) {
            isShowingSettings = false
            activeTab = all[nextIdx]
        }
    }
    
    public func previousTab() {
        let all = IslandTab.allCases
        guard let idx = all.firstIndex(of: activeTab) else { return }
        let prevIdx = (idx - 1 + all.count) % all.count
        tabTransitionDirection = .backward
        withAnimation(.easeInOut(duration: 0.16)) {
            isShowingSettings = false
            activeTab = all[prevIdx]
        }
    }
    
    public func setAnimationStyle(_ style: AnimationStyle) {
        self.animationStyle = style
        switch style {
        case .bouncy:
            setCustomBounciness(0.65)
            setCustomDuration(0.38)
        case .smooth:
            setCustomBounciness(0.82)
            setCustomDuration(0.35)
        case .snappy:
            setCustomBounciness(0.86)
            setCustomDuration(0.25)
        }
        UserDefaults.standard.set(style.rawValue, forKey: animStyleStorageKey)
    }
    
    public func setCustomBounciness(_ value: Double) {
        customBounciness = max(0.45, min(1.00, value))
        UserDefaults.standard.set(customBounciness, forKey: customBouncinessKey)
    }
    
    public func setCustomDuration(_ value: Double) {
        customDuration = max(0.20, min(0.55, value))
        UserDefaults.standard.set(customDuration, forKey: customDurationKey)
    }
    
    public func setMascotGlowIntensity(_ value: Double) {
        mascotGlowIntensity = max(0.0, min(1.0, value))
        UserDefaults.standard.set(mascotGlowIntensity, forKey: mascotGlowKey)
    }
    
    public func setMascotEnabled(_ enabled: Bool) {
        isMascotEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: mascotEnabledKey)
    }
    
    public func setIdleLeadingIcon(_ style: IdleLeadingIconStyle) {
        if style != .mascot {
            mascotModel.cancelGreeting()
        }
        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
            idleLeadingIcon = style
        }
        UserDefaults.standard.set(style.rawValue, forKey: idleLeadingIconKey)
    }
    
    public func setMascotTheme(_ theme: MascotTheme) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
            mascotTheme = theme
        }
        UserDefaults.standard.set(theme.rawValue, forKey: mascotThemeKey)
    }
    
    public func setMascotEyeStyle(_ style: MascotEyeStyle) {
        withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
            mascotEyeStyle = style
        }
        UserDefaults.standard.set(style.rawValue, forKey: mascotEyeStyleKey)
    }
    
    public func setSettingsTab(_ tab: SettingsTab) {
        selectedSettingsTab = tab
        UserDefaults.standard.set(tab.rawValue, forKey: settingsTabKey)
    }
    
    public func setLaunchGreetingEnabled(_ enabled: Bool) {
        isLaunchGreetingEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: greetingStorageKey)
    }
    
    public func replayGreeting() {
        guard isMascotEnabled else { return }
        guard mode == .compact else { return }
        mascotModel.triggerGreetingSequence()
        triggerHaptic(.generic)
    }
    
    public func resetAnimationDefaults() {
        setCustomBounciness(0.82)
        setCustomDuration(0.35)
        self.animationStyle = .bouncy
        UserDefaults.standard.set(animationStyle.rawValue, forKey: animStyleStorageKey)
    }
    
    // MARK: - Notch Dismiss Mode Action
    public func setDismissMode(_ mode: DismissMode) {
        withAnimation(.easeInOut(duration: 0.18)) {
            dismissMode = mode
        }
        UserDefaults.standard.set(mode.rawValue, forKey: dismissModeStorageKey)
    }
    
    // MARK: - Hover Peek Mode Action
    public func toggleHoverPeek() {
        withAnimation(.easeInOut(duration: 0.20)) {
            isHoverPeekEnabled.toggle()
        }
        UserDefaults.standard.set(isHoverPeekEnabled, forKey: hoverPeekStorageKey)
        if !isHoverPeekEnabled {
            isHoverRevealed = true
        }
    }
    
    // MARK: - Native Haptic Feedback Performer
    public func setHapticEnabled(_ enabled: Bool) {
        self.isHapticEnabled = enabled
        UserDefaults.standard.set(enabled, forKey: hapticStorageKey)
    }
    
    public func triggerHaptic(_ type: NSHapticFeedbackManager.FeedbackPattern = .generic) {
        guard isHapticEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(type, performanceTime: .now)
    }
    
    // MARK: - Launch at Login (SMAppService on macOS 13+ with macOS 12 LaunchAgent Fallback)
    public func checkLaunchAtLoginStatus() {
        if #available(macOS 13.0, *) {
            self.isLaunchAtLoginEnabled = (SMAppService.mainApp.status == .enabled)
        } else {
            let plistPath = ("~/Library/LaunchAgents/com.ferrel.notchflow.plist" as NSString).expandingTildeInPath
            self.isLaunchAtLoginEnabled = FileManager.default.fileExists(atPath: plistPath)
        }
    }
    
    public func setLaunchAtLogin(enabled: Bool) {
        if #available(macOS 13.0, *) {
            let service = SMAppService.mainApp
            do {
                if enabled {
                    try service.register()
                } else {
                    try service.unregister()
                }
            } catch {
                NSLog("[NotchFlow] SMAppService error: %@", error.localizedDescription)
            }
            self.isLaunchAtLoginEnabled = (service.status == .enabled)
        } else {
            let plistPath = ("~/Library/LaunchAgents/com.ferrel.notchflow.plist" as NSString).expandingTildeInPath
            let fm = FileManager.default
            if enabled {
                let launchAgentsDir = ("~/Library/LaunchAgents" as NSString).expandingTildeInPath
                try? fm.createDirectory(atPath: launchAgentsDir, withIntermediateDirectories: true)
                let appPath = Bundle.main.bundlePath
                let plistContent = """
                <?xml version="1.0" encoding="UTF-8"?>
                <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
                <plist version="1.0">
                <dict>
                    <key>Label</key>
                    <string>com.ferrel.notchflow</string>
                    <key>ProgramArguments</key>
                    <array>
                        <string>/usr/bin/open</string>
                        <string>-a</string>
                        <string>\(appPath)</string>
                    </array>
                    <key>RunAtLoad</key>
                    <true/>
                </dict>
                </plist>
                """
                try? plistContent.write(toFile: plistPath, atomically: true, encoding: .utf8)
                self.isLaunchAtLoginEnabled = fm.fileExists(atPath: plistPath)
            } else {
                try? fm.removeItem(atPath: plistPath)
                self.isLaunchAtLoginEnabled = false
            }
        }
    }
    
    public func toggleLaunchAtLogin() {
        setLaunchAtLogin(enabled: !isLaunchAtLoginEnabled)
    }
    
    // MARK: - Permissions Status
    public var hasNotificationAccess: Bool {
        return NotificationListenerService.shared.checkDatabaseAccessibility()
    }
    
    // MARK: - Control Center Actions
    public func refreshControlStatus() {
        self.isDarkMode = SystemControlService.shared.getDarkModeState()
        SystemControlService.shared.getWifiStatus { [weak self] isEnabled, ssid in
            self?.isWifiOn = isEnabled
            self?.wifiSSID = ssid
        }
        
        self.isMicMuted = AudioService.shared.isMicMuted()
        self.isMicActiveInUse = AudioService.shared.isMicrophoneInUse()
        let stats = SystemStatsService.shared.getStats()
        self.cpuUsage = stats.cpuPercent
        self.ramUsageGB = stats.ramUsedGB
        self.ramTotalGB = stats.ramTotalGB
        self.ramPercent = stats.ramPercent
    }
    
    public func toggleWifi() {
        SystemControlService.shared.toggleWifi(currentlyEnabled: isWifiOn) { [weak self] newState in
            self?.isWifiOn = newState
            self?.refreshControlStatus()
            self?.triggerWifiHUD(connected: newState)
        }
    }
    
    public func toggleBluetooth() {
        SystemControlService.shared.toggleBluetooth(currentlyEnabled: isBluetoothOn) { [weak self] newState in
            self?.isBluetoothOn = newState
            self?.triggerBluetoothHUD(connected: newState)
        }
    }
    
    public func toggleDarkMode() {
        triggerHaptic(.alignment)
        isDarkMode.toggle()
        SystemControlService.shared.toggleDarkMode { [weak self] isDark in
            self?.isDarkMode = isDark
        }
    }
    
    public func toggleMicMute() {
        let muted = AudioService.shared.toggleMicrophoneMute()
        self.isMicMuted = muted
        triggerHaptic(.alignment)
        if mode == .compact {
            triggerMicHUD(isMuted: muted)
        }
    }
    
    public func triggerMicHUD(isMuted: Bool) {
        guard mode != .expanded else { return }
        micHUDWorkItem?.cancel()
        
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingMicHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingMicHUD = false
            }
        }
        micHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }
    
    public func toggleCameraMirror() {
        if isCameraMirrorActive {
            stopCameraMirror()
        } else {
            withAnimation(.easeInOut(duration: 0.18)) {
                isCameraMirrorActive = true
            }
            CameraMirrorService.shared.startMirror()
            triggerHaptic(.alignment)
        }
    }
    
    public func stopCameraMirror() {
        guard isCameraMirrorActive || CameraMirrorService.shared.isSessionActive else { return }
        withAnimation(.easeInOut(duration: 0.16)) {
            isCameraMirrorActive = false
        }
        CameraMirrorService.shared.stopMirror()
    }
    
    public func toggleDND() {
        SystemControlService.shared.toggleDoNotDisturb(currentlyEnabled: isDNDOn) { [weak self] newState in
            self?.isDNDOn = newState
        }
        triggerHaptic(.alignment)
    }
    
    public func lockScreen() {
        triggerHaptic(.generic)
        minimize()
        SystemControlService.shared.lockScreen()
    }
    
    public func toggleCaffeinate() {
        self.isCaffeinated = SystemControlService.shared.toggleCaffeinate()
        triggerHaptic(.alignment)
    }
    
    public func updateVolume(_ newVol: Int) {
        currentVolume = newVol
        AudioService.shared.setSystemVolume(newVol)
    }
    
    // MARK: - To-Do & Notes Actions
    public func addTodo() {
        let trimmed = newTodoText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let item = TodoItem(text: trimmed)
        todos.insert(item, at: 0)
        newTodoText = ""
        saveTodos()
    }
    
    public func toggleTodo(id: UUID) {
        withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
            if let idx = todos.firstIndex(where: { $0.id == id }) {
                todos[idx].isDone.toggle()
                saveTodos()
            }
        }
        triggerHaptic(.alignment)
    }
    
    public func deleteTodo(id: UUID) {
        withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
            todos.removeAll { $0.id == id }
            saveTodos()
        }
        triggerHaptic(.alignment)
    }
    
    public func clearCompletedTodos() {
        withAnimation(.spring(response: 0.22, dampingFraction: 0.75)) {
            todos.removeAll { $0.isDone }
            saveTodos()
        }
        triggerHaptic(.alignment)
    }
    
    private func saveTodos() {
        if let encoded = try? JSONEncoder().encode(todos) {
            UserDefaults.standard.set(encoded, forKey: todosStorageKey)
        }
    }
    
    private func loadTodos() {
        if let data = UserDefaults.standard.data(forKey: todosStorageKey),
           let decoded = try? JSONDecoder().decode([TodoItem].self, from: data) {
            self.todos = decoded
        } else {
            self.todos = [
                TodoItem(text: "Explore Dynamic Island on Mac", isDone: true),
                TodoItem(text: "Play a song on Spotify or YouTube", isDone: false)
            ]
        }
    }
    
    // MARK: - Volume & Mute HUD Trigger
    public func triggerVolumeHUD(level: Int, isMuted: Bool = false) {
        currentVolume = level
        self.isMuted = isMuted
        
        // Root cause fix: If notch is expanded, update volume/mute in background without hijacking the view!
        guard mode != .expanded else { return }
        
        volumeHUDWorkItem?.cancel()
        
        withAnimation(.easeInOut(duration: 0.18)) {
            isShowingVolumeHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingVolumeHUD = false
            }
        }
        volumeHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }
    
    public func triggerVolumeHUD(_ level: Int) {
        triggerVolumeHUD(level: level, isMuted: self.isMuted)
    }
    
    // MARK: - Display Brightness & Keyboard Backlight HUD Trigger
    public func triggerBrightnessHUD(kind: BrightnessKind, level: Int) {
        let clamped = max(0, min(100, level))
        switch kind {
        case .display:
            currentDisplayBrightness = clamped
        case .keyboard:
            currentKeyboardBrightness = clamped
        }
        brightnessHUDKind = kind
        
        guard mode != .expanded else { return }
        
        brightnessHUDWorkItem?.cancel()
        
        withAnimation(.easeInOut(duration: 0.18)) {
            isShowingBrightnessHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingBrightnessHUD = false
            }
        }
        brightnessHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8, execute: work)
    }
    
    // MARK: - Battery & MagSafe HUD Trigger (Option 2: 3-Column Pill)
    public func triggerBatteryHUD() {
        guard mode != .expanded else { return }
        batteryHUDWorkItem?.cancel()
        
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingBatteryHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingBatteryHUD = false
            }
        }
        batteryHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }
    
    // MARK: - Wi-Fi Connection HUD Trigger
    public func triggerWifiHUD(connected: Bool, ssid: String? = nil) {
        guard mode != .expanded else { return }
        wifiHUDWorkItem?.cancel()
        isWifiOn = connected
        if let s = ssid, !s.isEmpty {
            wifiSSID = s
        }
        wifiHUDSubtitle = connected ? (wifiSSID.isEmpty ? "Connected" : "Connected • \(wifiSSID)") : "Disconnected"
        
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingWifiHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingWifiHUD = false
            }
        }
        wifiHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }
    
    // MARK: - Bluetooth & AirPods Connection HUD Trigger
    public func triggerBluetoothHUD(connected: Bool, device: String? = nil, icon: String = "antenna.radiowaves.left.and.right", battery: Int? = nil) {
        guard mode != .expanded else { return }
        bluetoothHUDWorkItem?.cancel()
        isBluetoothOn = connected
        if let d = device, !d.isEmpty {
            bluetoothDeviceName = d
            bluetoothDeviceIcon = icon
            bluetoothDeviceBattery = battery
        } else {
            bluetoothDeviceName = ""
            bluetoothDeviceIcon = "antenna.radiowaves.left.and.right"
            bluetoothDeviceBattery = nil
        }
        bluetoothHUDSubtitle = connected ? (bluetoothDeviceName.isEmpty ? "Connected" : "Connected • \(bluetoothDeviceName)") : "Disconnected"
        
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingBluetoothHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingBluetoothHUD = false
            }
        }
        bluetoothHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: work)
    }
    
    // MARK: - Bluetooth Device Connection Monitoring
    private func startBluetoothDeviceMonitoring() {
        if let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] {
            let connected = paired.filter { $0.isConnected() }
            for dev in connected {
                if let addr = dev.addressString {
                    lastKnownConnectedAddresses.insert(addr)
                }
            }
            hasInitializedBluetoothDevices = true
        }
        
        DispatchQueue.main.async { [weak self] in
            self?.bluetoothWatcherTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                self?.checkBluetoothDeviceConnections()
            }
        }
    }
    
    private func checkBluetoothDeviceConnections() {
        guard let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else { return }
        let connected = paired.filter { $0.isConnected() }
        let currentAddrs = Set(connected.compactMap { $0.addressString })
        
        guard hasInitializedBluetoothDevices else {
            lastKnownConnectedAddresses = currentAddrs
            hasInitializedBluetoothDevices = true
            return
        }
        
        let newlyConnected = connected.filter { dev in
            guard let addr = dev.addressString else { return false }
            return !lastKnownConnectedAddresses.contains(addr)
        }
        
        if let newDev = newlyConnected.first {
            let name = newDev.nameOrAddress ?? newDev.name ?? "Bluetooth Device"
            let lower = name.lowercased()
            let minor = Int(newDev.deviceClassMinor)
            
            let icon: String
            if lower.contains("airpod") || lower.contains("bud") {
                icon = "airpodspro"
            } else if lower.contains("mouse") || minor == 32 {
                icon = "magicmouse"
            } else if lower.contains("keyboard") {
                icon = "keyboard"
            } else if lower.contains("trackpad") {
                icon = "computermouse"
            } else if lower.contains("bean") || lower.contains("speaker") || minor == 1 || minor == 16 {
                icon = "headphones"
            } else {
                icon = "antenna.radiowaves.left.and.right"
            }
            
            let hidMap = getHIDBatteryLevels()
            let airPodsBattery = getAirPodsBatteryLevel()
            var batt: Int? = nil
            if let matched = hidMap[lower] {
                batt = matched
            } else if lower.contains("airpod"), let ap = airPodsBattery {
                batt = ap
            }
            
            triggerBluetoothHUD(connected: true, device: name, icon: icon, battery: batt)
            refreshConnectedDevices()
        } else if currentAddrs != lastKnownConnectedAddresses {
            refreshConnectedDevices()
        }
        
        lastKnownConnectedAddresses = currentAddrs
    }
    
    // MARK: - Caps Lock HUD Trigger
    public func triggerCapsLockHUD(isOn: Bool) {
        guard mode != .expanded else { return }
        isCapsLockOn = isOn
        capsLockHUDWorkItem?.cancel()
        
        withAnimation(.easeInOut(duration: 0.18)) {
            isShowingCapsLockHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingCapsLockHUD = false
            }
        }
        capsLockHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: work)
    }
    
    // MARK: - Media Controls Universal
    public func togglePlayPause() {
        MediaService.shared.togglePlayPause()
    }
    
    public func nextTrack() {
        MediaService.shared.nextTrack()
    }
    
    public func previousTrack() {
        MediaService.shared.previousTrack()
    }
    
    public func seekTo(_ seconds: Double) {
        guard seconds.isFinite && !seconds.isNaN else { return }
        let validDuration = (totalDurationSeconds.isFinite && !totalDurationSeconds.isNaN && totalDurationSeconds > 0) ? totalDurationSeconds : 0
        currentPositionSeconds = max(0, min(validDuration > 0 ? validDuration : seconds, seconds))
        playbackAnchorPosition = currentPositionSeconds
        playbackAnchorTime = Date()
        lastSeekTimestamp = Date()
        isSeekPending = true
        
        if validDuration > 0 {
            playbackProgress = max(0, min(1.0, currentPositionSeconds / validDuration))
            currentTime = formatTime(safeSeconds(currentPositionSeconds))
            let rem = max(0, validDuration - currentPositionSeconds)
            remainingTime = "-\(formatTime(safeSeconds(rem)))"
        }
        updateActiveLyricIndex(for: currentPositionSeconds)
        MediaService.shared.seek(to: currentPositionSeconds)
    }
    
    // MARK: - Synchronized Lyrics Engine
    public func toggleLyrics() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
            isLyricsEnabled.toggle()
        }
        if isLyricsEnabled {
            // Slight deferral so network request/loading state doesn't hitch the opening spring animation frame
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
                self?.loadLyrics()
            }
        }
    }
    
    private func scheduleArtworkLookup(token: String, title: String, artist: String, album: String, delay: Double) {
        self.artworkRetryWork?.cancel()
        guard !title.isEmpty, title != "No Media Playing", self.artworkAttempt < 2 else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.currentTrackToken == token, self.artworkImage == nil else { return }
            let isRetry = self.artworkAttempt > 0
            self.artworkAttempt += 1
            MediaService.shared.fetchOnlineArtwork(
                title: title,
                artist: artist,
                album: album,
                duration: self.totalDurationSeconds,
                ignoreMissCache: isRetry
            ) { [weak self] data in
                guard let self = self, self.currentTrackToken == token else { return }
                if let data = data, let img = NSImage(data: data) {
                    self.artworkImage = img
                } else if self.artworkAttempt < 2 {
                    self.scheduleArtworkLookup(token: token, title: title, artist: artist, album: album, delay: 2.0)
                }
            }
        }
        self.artworkRetryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func scheduleLoadLyrics() {
        self.lyricsDebounce?.cancel()
        self.isLoadingLyrics = true
        let work = DispatchWorkItem { [weak self] in
            self?.loadLyrics(force: true)
        }
        self.lyricsDebounce = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8, execute: work)
    }

    public func loadLyrics(force: Bool = false) {
        guard !trackTitle.isEmpty && trackTitle != "No Media Playing" else { return }
        let currentTrackKey = LyricsService.trackKey(title: trackTitle, artist: artistName, album: albumName, duration: totalDurationSeconds)
        if !force && lastLoadedLyricsTrack == currentTrackKey && !lyricsLines.isEmpty { return }
        
        lastLoadedLyricsTrack = currentTrackKey
        lastLoadedLyricsDuration = totalDurationSeconds
        lastLoadedLyricsAlbum = albumName
        isLoadingLyrics = true
        lyricsErrorMessage = nil
        let requestID = UUID()
        self.lyricsRequestID = requestID
        
        LyricsService.shared.fetchLyrics(title: trackTitle, artist: artistName, album: albumName, duration: totalDurationSeconds) { [weak self] result in
            DispatchQueue.main.async {
                guard let self = self, self.lyricsRequestID == requestID else { return }
                self.isLoadingLyrics = false
                switch result {
                case .success(let res):
                    self.lyricsLines = res.lines
                    self.isLyricsSynced = res.isSynced
                    self.lyricsErrorMessage = nil
                    if res.isSynced {
                        self.updateActiveLyricIndex(for: self.currentPositionSeconds)
                    } else {
                        self.currentLyricIndex = nil
                    }
                case .failure:
                    self.lyricsLines = []
                    self.isLyricsSynced = true
                    self.lyricsErrorMessage = "No lyrics found for this track"
                }
            }
        }
    }
    
    public func updateActiveLyricIndex(for position: Double) {
        guard isLyricsSynced, !lyricsLines.isEmpty else {
            if currentLyricIndex != nil { currentLyricIndex = nil }
            return
        }
        let target = position + lyricSyncLeadSeconds
        let idx = lyricsLines.lastIndex(where: { $0.timestamp <= target })
        if currentLyricIndex != idx {
            currentLyricIndex = idx
        }
    }
    
    private func updateArtworkDominantColor() {
        guard let img = artworkImage else {
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.40)) {
                    self.artworkDominantColor = nil
                }
            }
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let extracted = img.extractDominantColor()
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.45)) {
                    if let nsColor = extracted {
                        self?.artworkDominantColor = Color(nsColor)
                    } else {
                        self?.artworkDominantColor = nil
                    }
                }
            }
        }
    }
    
    // Physical Multi-Band Equalizer State (7 Bands: Sub-Bass, Bass, Low-Mid, Mid, Upper-Mid, Presence, Brilliance)
    private var currentBandEnergies: [Double] = Array(repeating: 0.20, count: 7)

    public var isCallActive: Bool {
        if let call = activeCallNotification, case .active = call.state {
            return true
        }
        return false
    }

    private var isWaveformVisible: Bool {
        if mode == .compact { return true }
        return activeTab == .music && !isLyricsEnabled
    }

    // MARK: - On-Demand Physical Multi-Band Equalizer (Attack-Decay Inertia, Zero CPU Idle when Paused)
    public func updateWaveformTimer() {
        let shouldAnimate = isCallActive || (isPlaying && isWaveformVisible)
        if shouldAnimate {
            if waveformCancellable == nil {
                waveformCancellable = Timer.publish(every: 0.05, on: .main, in: .common)
                    .autoconnect()
                    .sink { [weak self] _ in
                        guard let self = self, self.isCallActive || (self.isPlaying && self.isWaveformVisible) else {
                            self?.waveformCancellable?.cancel()
                            self?.waveformCancellable = nil
                            return
                        }
                        let t = Date().timeIntervalSinceReferenceDate
                        
                        // Tempo beat clock (~124 BPM typical tempo = ~2.07 Hz)
                        let beatPhase = (t * 2.07).truncatingRemainder(dividingBy: 1.0)
                        let kickImpulse = exp(-beatPhase * 6.0) // sharp transient spike at each beat
                        let snareImpulse = exp(-((beatPhase + 0.5).truncatingRemainder(dividingBy: 1.0)) * 7.0) // off-beat backbeat
                        
                        // Multi-band acoustic targets
                        let targets: [Double] = [
                            0.20 + 0.70 * kickImpulse + 0.15 * sin(t * 4.2), // Sub-bass: heavy kick
                            0.25 + 0.60 * kickImpulse + 0.20 * cos(t * 5.1), // Bass
                            0.30 + 0.40 * sin(t * 8.4) + 0.25 * cos(t * 3.3), // Low-mid
                            0.35 + 0.45 * sin(t * 11.2) + 0.20 * sin(t * 6.5), // Vocal body
                            0.30 + 0.50 * snareImpulse + 0.30 * sin(t * 14.1), // Vocal presence & snare
                            0.25 + 0.45 * snareImpulse + 0.25 * cos(t * 16.7), // Treble / Hi-hat
                            0.20 + 0.35 * abs(sin(t * 19.3)) + 0.15 * cos(t * 9.8) // Air & shimmer
                        ]
                        
                        // Physics update: fast attack (0.04s) and exponential decay (0.18s)
                        for i in 0..<7 {
                            let target = max(0.18, min(1.0, targets[i]))
                            if target > self.currentBandEnergies[i] {
                                // Fast attack
                                self.currentBandEnergies[i] += (target - self.currentBandEnergies[i]) * 0.55
                            } else {
                                // Smooth natural decay
                                self.currentBandEnergies[i] += (target - self.currentBandEnergies[i]) * 0.22
                            }
                        }
                        
                        self.waveHeights = self.currentBandEnergies.map { CGFloat($0) }
                    }
            }
        } else {
            waveformCancellable?.cancel()
            waveformCancellable = nil
            self.currentBandEnergies = Array(repeating: 0.20, count: 7)
            withAnimation(.easeInOut(duration: 0.25)) {
                self.waveHeights = Array(repeating: 0.20, count: 7)
            }
        }
    }
    
    // MARK: - High-Precision Sub-Second Playback Ticker (0.2s Smooth Interpolation, Zero CPU Idle when Paused)
    private func updatePlaybackTicker() {
        if isPlaying {
            if playbackTickerCancellable == nil {
                playbackTickerCancellable = Timer.publish(every: 0.2, on: .main, in: .common)
                    .autoconnect()
                    .sink { [weak self] _ in
                        guard let self = self, self.isPlaying else { return }
                        let elapsed = Date().timeIntervalSince(self.playbackAnchorTime)
                        let exactPos = self.playbackAnchorPosition + elapsed
                        let dur = max(0.1, self.totalDurationSeconds)
                        let clampedPos = max(0, min(dur, exactPos))
                        
                        self.currentPositionSeconds = clampedPos
                        self.playbackProgress = max(0, min(1.0, clampedPos / dur))
                        // Labels change once a second; only publish when the text actually changes.
                        self.setIfChanged(\.currentTime, self.formatTime(self.safeSeconds(clampedPos)))
                        let rem = max(0, dur - clampedPos)
                        self.setIfChanged(\.remainingTime, "-\(self.formatTime(self.safeSeconds(rem)))")
                        
                        if self.isLyricsEnabled {
                            self.updateActiveLyricIndex(for: clampedPos)
                        }
                    }
            }
        } else {
            playbackTickerCancellable?.cancel()
            playbackTickerCancellable = nil
        }
    }
    
    // MARK: - Timer Controls (Zero CPU Idle when Paused)
    public var timerFormattedString: String {
        let mins = timerRemainingSeconds / 60
        let secs = timerRemainingSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }
    
    public var timerProgress: Double {
        guard timerTotalSeconds > 0 else { return 0 }
        return Double(timerRemainingSeconds) / Double(timerTotalSeconds)
    }
    
    public func toggleTimer() {
        if isShowingTimerDoneHUD {
            dismissTimerDoneHUD(resetRemaining: false)
        }
        if !isTimerRunning && timerRemainingSeconds == 0 {
            timerRemainingSeconds = timerSelectedMinutes * 60
            timerTotalSeconds = timerSelectedMinutes * 60
        }
        isTimerRunning.toggle()
        updateTimerRunner()
    }
    
    public func setTimerPreset(minutes: Int) {
        setTimerMinutes(minutes)
    }
    
    public func setTimerMinutes(_ minutes: Int) {
        let clamped = max(1, min(180, minutes))
        timerSelectedMinutes = clamped
        if !isTimerRunning {
            timerTotalSeconds = clamped * 60
            timerRemainingSeconds = clamped * 60
        }
    }
    
    public func resetTimer() {
        if isShowingTimerDoneHUD {
            dismissTimerDoneHUD(resetRemaining: false)
        }
        isTimerRunning = false
        updateTimerRunner()
        timerTotalSeconds = timerSelectedMinutes * 60
        timerRemainingSeconds = timerSelectedMinutes * 60
    }
    
    public func triggerTimerDoneHUD() {
        timerDoneHUDWorkItem?.cancel()
        if mode == .expanded {
            stopSystemStatsTimer()
            mode = .compact
            isShowingSettings = false
        }
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingTimerDoneHUD = true
        }
        let work = DispatchWorkItem { [weak self] in
            self?.dismissTimerDoneHUD()
        }
        timerDoneHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 7.0, execute: work)
    }
    
    public func dismissTimerDoneHUD(resetRemaining: Bool = true) {
        timerDoneHUDWorkItem?.cancel()
        timerDoneHUDWorkItem = nil
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingTimerDoneHUD = false
        }
        if resetRemaining && !isTimerRunning && timerRemainingSeconds == 0 {
            timerTotalSeconds = timerSelectedMinutes * 60
            timerRemainingSeconds = timerSelectedMinutes * 60
        }
    }
    
    public func restartTimerFromHUD() {
        timerDoneHUDWorkItem?.cancel()
        timerDoneHUDWorkItem = nil
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingTimerDoneHUD = false
        }
        timerTotalSeconds = timerSelectedMinutes * 60
        timerRemainingSeconds = timerSelectedMinutes * 60
        isTimerRunning = true
        updateTimerRunner()
        triggerHaptic(.alignment)
    }
    
    private func updateTimerRunner() {
        if isTimerRunning {
            if timerCancellable == nil {
                timerCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
                    .autoconnect()
                    .sink { [weak self] _ in
                        guard let self = self, self.isTimerRunning else { return }
                        if self.timerRemainingSeconds > 0 {
                            self.timerRemainingSeconds -= 1
                        } else {
                            self.isTimerRunning = false
                            self.updateTimerRunner()
                            NSSound.beep()
                            self.triggerHaptic(.levelChange)
                            self.triggerTimerDoneHUD()
                        }
                    }
            }
        } else {
            timerCancellable?.cancel()
            timerCancellable = nil
        }
    }
    
    // MARK: - Chat Notification Controls
    public func triggerChatNotification(
        sender: String = "Liam Patterson",
        message: String = "Hey, are we still on for coffee later?\nI might be 10–15 minutes late, traffic looks...",
        app: ChatApp = .whatsapp,
        avatar: NSImage? = nil,
        isCustomAvatar: Bool = false,
        customBundleIdentifier: String? = nil
    ) {
        chatDismissWorkItem?.cancel()
        withAnimation(.easeInOut(duration: 0.20)) {
            self.activeChatNotification = ChatNotification(
                sender: sender,
                message: message,
                app: app,
                timestamp: "now",
                avatarImage: avatar,
                isCustomAvatar: isCustomAvatar,
                customBundleIdentifier: customBundleIdentifier
            )
        }
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.activeChatNotification = nil
            }
        }
        chatDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 4.5, execute: work)
    }
    
    public func dismissChatNotification() {
        chatDismissWorkItem?.cancel()
        chatDismissWorkItem = nil
        withAnimation(.easeInOut(duration: 0.20)) {
            self.activeChatNotification = nil
        }
    }
    
    // MARK: - Incoming & Active Call Notification Controls
    public func triggerCallNotification(
        callerName: String = "Wesley Tingey",
        subtitle: String = "WhatsApp Audio...",
        avatar: NSImage? = nil
    ) {
        callTimerCancellable?.cancel()
        callDismissWorkItem?.cancel()
        
        let lower = subtitle.lowercased()
        let callType: String
        if lower.contains("whatsapp") {
            callType = "WhatsApp Audio"
        } else if lower.contains("facetime") {
            callType = "FaceTime Audio"
        } else if lower.contains("iphone") {
            callType = "iPhone"
        } else {
            callType = "Audio Call"
        }
        
        withAnimation(animationStyle.springAnimation) {
            self.activeCallNotification = CallNotification(
                callerName: callerName,
                subtitle: subtitle,
                callType: callType,
                state: .incoming,
                avatarImage: avatar
            )
        }
        
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, let notif = self.activeCallNotification, case .incoming = notif.state else { return }
            self.declineCall()
        }
        callDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 25.0, execute: work)
    }
    
    public func acceptCall() {
        guard let current = activeCallNotification else { return }
        callDismissWorkItem?.cancel()
        callDismissWorkItem = nil
        callTimerCancellable?.cancel()
        var seconds = 0
        let type = current.callType
        withAnimation(animationStyle.springAnimation) {
            self.mode = .compact
            self.activeCallNotification = CallNotification(
                callerName: current.callerName,
                subtitle: "00:00",
                callType: type,
                state: .active(durationSeconds: 0),
                avatarImage: current.avatarImage
            )
        }
        updateWaveformTimer()
        callTimerCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self = self, let notif = self.activeCallNotification, case .active(let dur) = notif.state else { return }
                seconds = dur + 1
                self.activeCallNotification = CallNotification(
                    callerName: notif.callerName,
                    subtitle: self.formatCallDuration(seconds),
                    callType: notif.callType,
                    state: .active(durationSeconds: seconds),
                    avatarImage: notif.avatarImage
                )
            }
    }
    
    public func declineCall() {
        callDismissWorkItem?.cancel()
        callDismissWorkItem = nil
        callTimerCancellable?.cancel()
        callTimerCancellable = nil
        withAnimation(animationStyle.springAnimation) {
            self.activeCallNotification = nil
        }
        updateWaveformTimer()
    }
    
    public func endCall() {
        declineCall()
    }
    
    public func formatCallDuration(_ totalSeconds: Int) -> String {
        let mins = totalSeconds / 60
        let secs = totalSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }
    
    // MARK: - AirDrop & Download Notifications Controls
    public func triggerAirDropTransfer(senderName: String = "Ferrel", progress: Double? = 0.65, bytesText: String? = nil, transferType: FileTransferType = .airdrop) {
        airDropDismissWorkItem?.cancel()
        withAnimation(animationStyle.springAnimation) {
            self.activeAirDropNotification = AirDropNotification(
                senderName: senderName,
                phase: .transferring(progress: progress, bytesText: bytesText),
                transferType: transferType
            )
        }
    }
    
    public func triggerAirDropComplete(senderName: String = "AirDrop", fileName: String = "Icon-Composer.dmg", fileURL: URL? = nil, transferType: FileTransferType = .airdrop) {
        airDropDismissWorkItem?.cancel()
        withAnimation(animationStyle.springAnimation) {
            self.activeAirDropNotification = AirDropNotification(senderName: senderName, phase: .completed(fileName: fileName, fileURL: fileURL), transferType: transferType)
        }
        
        // Auto-dismiss after 6.0s so it doesn't block the notch indefinitely
        let workItem = DispatchWorkItem { [weak self] in
            self?.dismissAirDrop()
        }
        airDropDismissWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + 6.0, execute: workItem)
    }
    
    public func dismissAirDrop() {
        airDropDismissWorkItem?.cancel()
        airDropDismissWorkItem = nil
        withAnimation(animationStyle.springAnimation) {
            self.activeAirDropNotification = nil
        }
    }
    
    // MARK: - AirDrop & Downloads Real-time Folder Monitor (Zero CPU, Event-Driven GCD DispatchSource)
    public func setAutoAddDownloadsToShelf(_ enabled: Bool) {
        autoAddDownloadsToShelf = enabled
        UserDefaults.standard.set(enabled, forKey: autoAddDownloadsStorageKey)
    }
    
    public func ensureAirDropMonitoring() {
        DownloadsWatcherService.shared.startMonitoring(
            onTransferUpdate: { [weak self] fileName, progress, bytesText in
                self?.triggerAirDropTransfer(senderName: fileName, progress: progress, bytesText: bytesText, transferType: .download)
            },
            onTransferCleared: { [weak self] in
                guard let self = self,
                      let current = self.activeAirDropNotification,
                      case .transferring = current.phase else { return }
                self.dismissAirDrop()
            },
            onFileCompleted: { [weak self] sourceName, fileName, fileURL, isAirDrop in
                guard let self = self else { return }
                if self.autoAddDownloadsToShelf && FileManager.default.fileExists(atPath: fileURL.path) {
                    self.addFiles([fileURL])
                }
                let type: FileTransferType = isAirDrop ? .airdrop : .download
                self.triggerAirDropComplete(senderName: sourceName, fileName: fileName, fileURL: fileURL, transferType: type)
            }
        )
    }
    
    // MARK: - File Shelf Controls (Max 10 items)
    public func addFiles(_ urls: [URL]) {
        for url in urls {
            if !shelfFiles.contains(url) {
                if shelfFiles.count >= 10 {
                    shelfFiles.removeFirst()
                }
                shelfFiles.append(url)
            }
        }
    }
    
    public func removeFile(at index: Int) {
        guard shelfFiles.indices.contains(index) else { return }
        shelfFiles.remove(at: index)
    }
    
    public func clearShelf() {
        shelfFiles.removeAll()
    }
    
    // MARK: - Clipboard History Controls
    public func copyClip(at index: Int) {
        guard clipboardHistory.indices.contains(index) else { return }
        let text = clipboardHistory[index]
        ClipboardService.shared.copyToClipboard(text)
        triggerHaptic(.alignment)
        
        copyFeedbackWorkItem?.cancel()
        copiedClipIndex = index
        let work = DispatchWorkItem { [weak self] in
            self?.copiedClipIndex = nil
        }
        copyFeedbackWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: work)
    }
    
    public func clearClipboard() {
        clipboardHistory.removeAll()
    }
    
    public func recordClipboardItem(_ text: String) {
        if clipboardHistory.first != text {
            clipboardHistory.insert(text, at: 0)
            if clipboardHistory.count > 20 {
                clipboardHistory.removeLast()
            }
        }
    }
    
    // MARK: - Native Screen Color Picker (NSColorSampler)
    public func pickScreenColor() {
        if mode == .expanded {
            minimize()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            ColorPickerService.shared.pickColor { [weak self] hex, nsColor in
                guard let self = self else { return }
                ClipboardService.shared.copyToClipboard(hex)
                self.recordClipboardItem(hex)
                self.triggerColorCopiedHUD(hex: hex, color: Color(nsColor))
                self.triggerHaptic(.alignment)
            }
        }
    }
    
    public func triggerColorCopiedHUD(hex: String, color: Color) {
        pickedColorHex = hex
        pickedColorPreview = color
        guard mode != .expanded else { return }
        colorHUDWorkItem?.cancel()
        
        withAnimation(.easeInOut(duration: 0.20)) {
            isShowingColorHUD = true
        }
        
        let work = DispatchWorkItem { [weak self] in
            withAnimation(.easeInOut(duration: 0.20)) {
                self?.isShowingColorHUD = false
            }
        }
        colorHUDWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }
    
    // MARK: - Seamless Menu Bar Control
    public func toggleSeamlessMenuBar() {
        if isSeamlessMenuBarEnabled {
            let success = MenuBarTintService.shared.restoreOriginalWallpaper()
            if success {
                isSeamlessMenuBarEnabled = false
                UserDefaults.standard.set(false, forKey: seamlessMenuBarStorageKey)
            }
        } else {
            let success = MenuBarTintService.shared.applySeamlessMenuBar()
            if success {
                isSeamlessMenuBarEnabled = true
                UserDefaults.standard.set(true, forKey: seamlessMenuBarStorageKey)
            }
        }
    }
    
    public func restoreOriginalWallpaper() {
        let success = MenuBarTintService.shared.restoreOriginalWallpaper()
        if success {
            isSeamlessMenuBarEnabled = false
            UserDefaults.standard.set(false, forKey: seamlessMenuBarStorageKey)
        }
    }
    
    // MARK: - Connected Devices Battery Hub (Native macOS Real Hardware Detection)
    public func refreshConnectedDevices() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            var list: [ConnectedDevice] = []
            
            // 1. MacBook Pro Internal Battery (Real hardware via BatteryService / IOPowerSources)
            let mbStatus = BatteryService.shared.getStatus()
            list.append(ConnectedDevice(
                name: "MacBook Pro",
                batteryLevel: mbStatus.level,
                iconName: "laptopcomputer",
                isCharging: mbStatus.isCharging || mbStatus.isPlugged,
                isConnected: true,
                subtitle: mbStatus.isCharging ? "Charging" : (mbStatus.isPlugged ? "Power Adapter" : "Battery")
            ))
            
            // 2. Query Real Paired Bluetooth Accessories via IOBluetooth
            let hidMap = self.getHIDBatteryLevels()
            let airPodsBattery = self.getAirPodsBatteryLevel()
            
            if let paired = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] {
                var connectedList: [IOBluetoothDevice] = []
                var disconnectedList: [IOBluetoothDevice] = []
                for dev in paired {
                    if dev.isConnected() {
                        connectedList.append(dev)
                    } else {
                        disconnectedList.append(dev)
                    }
                }
                
                // Prioritize user accessories (mouse, airpods, headphones) over generic serial tags
                disconnectedList.sort { d1, d2 in
                    let n1 = (d1.nameOrAddress ?? "").lowercased()
                    let n2 = (d2.nameOrAddress ?? "").lowercased()
                    let s1 = (n1.contains("mouse") || n1.contains("airpod")) ? 1 : 0
                    let s2 = (n2.contains("mouse") || n2.contains("airpod")) ? 1 : 0
                    return s1 > s2
                }
                
                let targetList = connectedList + disconnectedList
                for dev in targetList.prefix(3) {
                    let name = dev.nameOrAddress ?? dev.name ?? "Bluetooth Device"
                    let lower = name.lowercased()
                    let minor = Int(dev.deviceClassMinor)
                    let isConn = dev.isConnected()
                    
                    let icon: String
                    if lower.contains("airpod") || lower.contains("bud") {
                        icon = "airpodspro"
                    } else if lower.contains("mouse") || minor == 32 {
                        icon = "magicmouse"
                    } else if lower.contains("keyboard") {
                        icon = "keyboard"
                    } else if lower.contains("trackpad") {
                        icon = "computermouse"
                    } else if lower.contains("bean") || lower.contains("speaker") || minor == 1 || minor == 16 {
                        icon = "headphones"
                    } else {
                        icon = "wave.3.right"
                    }
                    
                    var level: Int = 0
                    if isConn {
                        if let matched = hidMap[lower] {
                            level = matched
                        } else if lower.contains("mouse"), let m = hidMap.first(where: { $0.key.contains("mouse") }) {
                            level = m.value
                        } else if lower.contains("airpod"), let ap = airPodsBattery {
                            level = ap
                        } else {
                            level = -1 // Connected, hardware doesn't report battery via HID
                        }
                    }
                    
                    list.append(ConnectedDevice(
                        name: name,
                        batteryLevel: level,
                        iconName: icon,
                        isCharging: false,
                        isConnected: isConn,
                        subtitle: isConn ? "Connected" : "Disconnected"
                    ))
                }
            }
            
            DispatchQueue.main.async {
                self.connectedDevices = list
            }
        }
    }
    
    private func getHIDBatteryLevels() -> [String: Int] {
        var map: [String: Int] = [:]
        let task = Process()
        let pipe = Pipe()
        task.launchPath = "/usr/sbin/ioreg"
        task.arguments = ["-c", "AppleDeviceManagementHIDEventService", "-r", "-l"]
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            task.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                let chunks = output.components(separatedBy: "+-o AppleDeviceManagementHIDEventService")
                for chunk in chunks {
                    var prod = ""
                    var pct = -1
                    for line in chunk.components(separatedBy: "\n") {
                        let trimmed = line.trimmingCharacters(in: .whitespaces)
                        if trimmed.hasPrefix("\"Product\" = ") {
                            prod = trimmed.replacingOccurrences(of: "\"Product\" = \"", with: "").replacingOccurrences(of: "\"", with: "")
                        }
                        if trimmed.hasPrefix("\"BatteryPercent\" = ") {
                            let valStr = trimmed.replacingOccurrences(of: "\"BatteryPercent\" = ", with: "")
                            if let val = Int(valStr) {
                                pct = val
                            }
                        }
                    }
                    if !prod.isEmpty && pct >= 0 {
                        map[prod.lowercased()] = pct
                    }
                }
            }
        } catch {}
        return map
    }
    
    private func getAirPodsBatteryLevel() -> Int? {
        let task = Process()
        let pipe = Pipe()
        task.launchPath = "/usr/sbin/ioreg"
        task.arguments = ["-r", "-k", "BatteryPercentCombined"]
        task.standardOutput = pipe
        task.standardError = Pipe()
        do {
            try task.run()
            task.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            if let output = String(data: data, encoding: .utf8) {
                for line in output.components(separatedBy: "\n") {
                    let trimmed = line.trimmingCharacters(in: .whitespaces)
                    if trimmed.hasPrefix("\"BatteryPercentCombined\" = ") {
                        let valStr = trimmed.replacingOccurrences(of: "\"BatteryPercentCombined\" = ", with: "")
                        return Int(valStr)
                    }
                }
            }
        } catch {}
        return nil
    }
    
    public func safeSeconds(_ val: Double) -> Int {
        guard val.isFinite, !val.isNaN, val >= 0 else { return 0 }
        if val > 86400 * 365 { return 0 } // Clamp to reasonable duration
        return Int(val)
    }
    
    public func formatTime(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let m = s / 60
        let sec = s % 60
        return String(format: "%d:%02d", m, sec)
    }
    
    // MARK: - System Stats Tab State
    @Published public var currentSystemStats: SystemStats = SystemStatsService.shared.getStats()
    private var systemStatsTimer: Timer?
    
    public func startSystemStatsTimer() {
        stopSystemStatsTimer()
        currentSystemStats = SystemStatsService.shared.getStats()
        systemStatsTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self, self.activeTab == .stats && self.mode == .expanded else { return }
            self.currentSystemStats = SystemStatsService.shared.getStats()
        }
    }
    
    public func stopSystemStatsTimer() {
        systemStatsTimer?.invalidate()
        systemStatsTimer = nil
    }
    
    // MARK: - Calendar & Agenda Tab State
    @Published public var calendarSelectedDate: Date = Date()
    @Published public var calendarDisplayedMonth: Date = Date()
    @Published public var quickCalendarEvents: [QuickCalendarEvent] = []
    @Published public var newCalendarEventTitle: String = ""
    @Published public var newCalendarEventTime: String = ""
    private let calendarEventsStorageKey = "DynamicIsland_QuickCalendarEvents"
    
    // Apple Calendar (EventKit) Sync & Next Meeting Pill
    @Published public var isCalendarAuthorized: Bool = CalendarSyncService.shared.isAuthorized
    @Published public var isNextMeetingPillEnabled: Bool = true
    @Published public var syncedCalendarEvents: [SyncedCalendarEvent] = []
    @Published public var upcomingMeeting: UpcomingMeetingAlert? = nil
    private let nextMeetingPillStorageKey = "notchflow_next_meeting_pill"
    private var calendarRefreshTimer: Timer?
    
    private static let yyyyMMddFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    
    public var selectedDateString: String {
        Self.yyyyMMddFormatter.string(from: calendarSelectedDate)
    }
    
    public var eventsForSelectedDate: [QuickCalendarEvent] {
        let target = selectedDateString
        let todayStr = Self.yyyyMMddFormatter.string(from: Date())
        return quickCalendarEvents.filter { ev in
            if ev.dateString.isEmpty {
                return target == todayStr
            }
            return ev.dateString == target
        }
    }
    
    public var syncedEventsForSelectedDate: [SyncedCalendarEvent] {
        let target = selectedDateString
        return syncedCalendarEvents
            .filter { $0.dateString == target }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay {
                    return lhs.isAllDay
                }
                return lhs.startDate < rhs.startDate
            }
    }
    
    public func hasEvents(on date: Date) -> Bool {
        let dStr = Self.yyyyMMddFormatter.string(from: date)
        if quickCalendarEvents.contains(where: { $0.dateString == dStr }) {
            return true
        }
        return syncedCalendarEvents.contains(where: { $0.dateString == dStr })
    }
    
    public func setNextMeetingPillEnabled(_ enabled: Bool) {
        withAnimation(.easeInOut(duration: 0.18)) {
            isNextMeetingPillEnabled = enabled
        }
        UserDefaults.standard.set(enabled, forKey: nextMeetingPillStorageKey)
    }
    
    public func requestCalendarSyncAccess() {
        CalendarSyncService.shared.requestAccess { [weak self] granted in
            guard let self = self else { return }
            self.isCalendarAuthorized = CalendarSyncService.shared.isAuthorized
            if granted && self.isCalendarAuthorized {
                self.startCalendarSyncRuntime()
            }
        }
    }
    
    private func startCalendarSyncRuntime() {
        isCalendarAuthorized = true
        refreshSyncedCalendarEvents()
        CalendarSyncService.shared.startObservingChanges { [weak self] in
            self?.refreshSyncedCalendarEvents()
        }
        if calendarRefreshTimer == nil {
            calendarRefreshTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { [weak self] _ in
                guard let self = self else { return }
                self.upcomingMeeting = CalendarSyncHelper.upcomingMeeting(from: self.syncedCalendarEvents)
            }
        }
    }
    
    public func refreshSyncedCalendarEvents() {
        isCalendarAuthorized = CalendarSyncService.shared.isAuthorized
        guard isCalendarAuthorized else {
            syncedCalendarEvents = []
            upcomingMeeting = nil
            return
        }
        let targetMonth = calendarDisplayedMonth
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let events = CalendarSyncService.shared.fetchEvents(around: targetMonth)
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.syncedCalendarEvents = events
                self.upcomingMeeting = CalendarSyncHelper.upcomingMeeting(from: events)
            }
        }
    }
    
    public func joinMeeting(_ url: URL) {
        NSWorkspace.shared.open(url)
        triggerHaptic(.alignment)
    }
    
    public func loadQuickCalendarEvents() {
        if let data = UserDefaults.standard.data(forKey: calendarEventsStorageKey),
           let events = try? JSONDecoder().decode([QuickCalendarEvent].self, from: data) {
            self.quickCalendarEvents = events
        } else {
            let todayStr = Self.yyyyMMddFormatter.string(from: Date())
            self.quickCalendarEvents = [
                QuickCalendarEvent(title: "NotchFlow v1.4 Review", dateString: todayStr, timeString: "19:00", isDone: false)
            ]
        }
    }
    
    public func saveQuickCalendarEvents() {
        if let data = try? JSONEncoder().encode(quickCalendarEvents) {
            UserDefaults.standard.set(data, forKey: calendarEventsStorageKey)
        }
    }
    
    public func addQuickCalendarEvent() {
        let trimmed = newCalendarEventTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let timeTrimmed = newCalendarEventTime.trimmingCharacters(in: .whitespacesAndNewlines)
        let event = QuickCalendarEvent(
            title: trimmed,
            dateString: selectedDateString,
            timeString: timeTrimmed.isEmpty ? "All Day" : timeTrimmed,
            isDone: false
        )
        quickCalendarEvents.insert(event, at: 0)
        newCalendarEventTitle = ""
        newCalendarEventTime = ""
        saveQuickCalendarEvents()
        triggerHaptic(.generic)
    }
    
    public func toggleQuickCalendarEvent(id: UUID) {
        if let idx = quickCalendarEvents.firstIndex(where: { $0.id == id }) {
            quickCalendarEvents[idx].isDone.toggle()
            saveQuickCalendarEvents()
            triggerHaptic(.alignment)
        }
    }
    
    public func deleteQuickCalendarEvent(id: UUID) {
        quickCalendarEvents.removeAll(where: { $0.id == id })
        saveQuickCalendarEvents()
        triggerHaptic(.generic)
    }
    
    public func selectCalendarDate(_ date: Date) {
        calendarSelectedDate = date
        if !Calendar.current.isDate(date, equalTo: calendarDisplayedMonth, toGranularity: .month) {
            calendarDisplayedMonth = date
            if isCalendarAuthorized { refreshSyncedCalendarEvents() }
        }
        triggerHaptic(.generic)
    }

    public func jumpToTodayCalendar() {
        let now = Date()
        calendarDisplayedMonth = now
        calendarSelectedDate = now
        if isCalendarAuthorized { refreshSyncedCalendarEvents() }
        triggerHaptic(.generic)
    }

    public func nextCalendarMonth() {
        if let next = Calendar.current.date(byAdding: .month, value: 1, to: calendarDisplayedMonth) {
            calendarDisplayedMonth = next
            if isCalendarAuthorized { refreshSyncedCalendarEvents() }
        }
    }
    
    public func previousCalendarMonth() {
        if let prev = Calendar.current.date(byAdding: .month, value: -1, to: calendarDisplayedMonth) {
            calendarDisplayedMonth = prev
            if isCalendarAuthorized { refreshSyncedCalendarEvents() }
        }
    }

    /// Generates a standardized 6-week (42-day) Monday-first grid including dimmed adjacent-month dates.
    public static func calendarDays(for monthDate: Date, calendar: Calendar = .current) -> [CalendarDaySlot] {
        guard let monthInterval = calendar.dateInterval(of: .month, for: monthDate) else {
            return []
        }
        let firstDay = monthInterval.start
        let weekday = calendar.component(.weekday, from: firstDay)
        let mondayOffset = (weekday + 5) % 7
        guard let gridStart = calendar.date(byAdding: .day, value: -mondayOffset, to: firstDay) else {
            return []
        }

        return (0..<42).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: gridStart) else { return nil }
            let isCurrentMonth = calendar.isDate(date, equalTo: firstDay, toGranularity: .month)
            return CalendarDaySlot(date: date, isCurrentMonth: isCurrentMonth)
        }
    }
}

// MARK: - Native Artwork Dominant Color Extraction (CoreGraphics / Quantized Color Bucketing)
extension NSImage {
    public func extractDominantColor() -> NSColor? {
        var proposed = CGRect(origin: .zero, size: self.size)
        guard let cgImage = self.cgImage(forProposedRect: &proposed, context: nil, hints: nil)
                ?? self.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        
        let width = 32
        let height = 32
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var rawData = [UInt8](repeating: 0, count: width * height * 4)
        
        guard let context = CGContext(
            data: &rawData,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else { return nil }
        
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))
        
        struct HueBucket {
            var count: Int = 0
            var totalR: CGFloat = 0
            var totalG: CGFloat = 0
            var totalB: CGFloat = 0
            var totalSat: CGFloat = 0
            var totalBri: CGFloat = 0
        }
        
        let numBins = 24
        var buckets = [HueBucket](repeating: HueBucket(), count: numBins)
        var fallbackR: CGFloat = 0
        var fallbackG: CGFloat = 0
        var fallbackB: CGFloat = 0
        var totalSamples: CGFloat = 0
        
        for i in 0..<(width * height) {
            let offset = i * 4
            let a = CGFloat(rawData[offset + 3]) / 255.0
            guard a > 0.5 else { continue }
            
            let r = CGFloat(rawData[offset]) / 255.0
            let g = CGFloat(rawData[offset + 1]) / 255.0
            let b = CGFloat(rawData[offset + 2]) / 255.0
            
            fallbackR += r
            fallbackG += g
            fallbackB += b
            totalSamples += 1
            
            let color = NSColor(red: r, green: g, blue: b, alpha: 1.0)
            let sat = color.saturationComponent
            let bri = color.brightnessComponent
            
            // Filter extreme black noise (< 0.08) and pure washed-out white (< 0.08 sat at > 0.94 bri)
            if bri < 0.08 || (sat < 0.08 && bri > 0.94) { continue }
            
            // Only bucket pixels that possess authentic chromatic hue (saturation >= 0.12)
            // Neutral / monochrome pixels contribute to fallback average but must not pollute hue bins with false tints
            guard sat >= 0.12 else { continue }
            
            let hue = color.hueComponent
            let bin = min(numBins - 1, max(0, Int(hue * CGFloat(numBins))))
            buckets[bin].count += 1
            buckets[bin].totalR += r
            buckets[bin].totalG += g
            buckets[bin].totalB += b
            buckets[bin].totalSat += sat
            buckets[bin].totalBri += bri
        }
        
        var bestBucket: HueBucket?
        var bestScore: Double = -1
        
        for b in buckets {
            guard b.count > 0 else { continue }
            let countF = Double(b.count)
            let avgSat = Double(b.totalSat) / countF
            let avgBri = Double(b.totalBri) / countF
            
            // Frequency-weighted score with natural saturation & brightness boost
            let score = countF * (1.0 + sqrt(avgSat) * 1.5) * (0.6 + avgBri * 0.4)
            if score > bestScore {
                bestScore = score
                bestBucket = b
            }
        }
        
        if let winner = bestBucket, winner.count > 0 {
            let avgR = winner.totalR / CGFloat(winner.count)
            let avgG = winner.totalG / CGFloat(winner.count)
            let avgB = winner.totalB / CGFloat(winner.count)
            let rawColor = NSColor(red: avgR, green: avgG, blue: avgB, alpha: 1.0)
            
            // Calibrate for OLED Jet-Black MacBook Notch: keep authentic hue, allow natural brightness & saturation
            let h = rawColor.hueComponent
            let rawSat = rawColor.saturationComponent
            let s: CGFloat
            if rawSat < 0.06 {
                s = 0.0
            } else if rawSat < 0.18 {
                s = rawSat
            } else {
                s = min(0.85, max(0.22, rawSat * 1.05))
            }
            let br = min(0.65, max(0.22, rawColor.brightnessComponent))
            return NSColor(hue: h, saturation: s, brightness: br, alpha: 1.0)
        }
        
        if totalSamples > 0 {
            let fallbackColor = NSColor(
                red: fallbackR / totalSamples,
                green: fallbackG / totalSamples,
                blue: fallbackB / totalSamples,
                alpha: 1.0
            )
            let rawSat = fallbackColor.saturationComponent
            let s: CGFloat
            if rawSat < 0.06 {
                s = 0.0
            } else if rawSat < 0.18 {
                s = rawSat
            } else {
                s = min(0.85, max(0.22, rawSat * 1.05))
            }
            let br = min(0.65, max(0.22, fallbackColor.brightnessComponent))
            return NSColor(hue: fallbackColor.hueComponent, saturation: s, brightness: br, alpha: 1.0)
        }
        
        return nil
    }
}
