import SwiftUI
import AppKit
import ImageIO

// MARK: - MacBook Hardware Notch Cutout Shape with Quadratic Bézier Ears (Flush with Top Bezel)
public struct NotchShape: Shape {
    public var earRadius: CGFloat = 8
    public var bottomRadius: CGFloat = 14
    
    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(earRadius, bottomRadius) }
        set {
            earRadius = newValue.first
            bottomRadius = newValue.second
        }
    }
    
    public init(earRadius: CGFloat = 8, bottomRadius: CGFloat = 14) {
        self.earRadius = earRadius
        self.bottomRadius = bottomRadius
    }
    
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let e = max(0, min(earRadius, rect.width / 4))
        let b = max(0, min(bottomRadius, min((rect.width - 2 * e) / 2, rect.height)))
        
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: rect.minX + e, y: rect.minY + e),
            control1: CGPoint(x: rect.minX + e * 0.5523, y: rect.minY),
            control2: CGPoint(x: rect.minX + e, y: rect.minY + e * 0.4477)
        )
        path.addLine(to: CGPoint(x: rect.minX + e, y: rect.maxY - b))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + e + b, y: rect.maxY),
            control: CGPoint(x: rect.minX + e, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - e - b, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - e, y: rect.maxY - b),
            control: CGPoint(x: rect.maxX - e, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - e, y: rect.minY + e))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: rect.maxX - e, y: rect.minY + e * 0.4477),
            control2: CGPoint(x: rect.maxX - e * 0.5523, y: rect.minY)
        )
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

public struct NotchOutlineShape: Shape {
    public var earRadius: CGFloat = 8
    public var bottomRadius: CGFloat = 14
    
    public var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(earRadius, bottomRadius) }
        set {
            earRadius = newValue.first
            bottomRadius = newValue.second
        }
    }
    
    public init(earRadius: CGFloat = 8, bottomRadius: CGFloat = 14) {
        self.earRadius = earRadius
        self.bottomRadius = bottomRadius
    }
    
    public func path(in rect: CGRect) -> Path {
        var path = Path()
        let e = max(0, min(earRadius, rect.width / 4))
        let b = max(0, min(bottomRadius, min((rect.width - 2 * e) / 2, rect.height)))
        
        // Top bezel edge remains unstroked to flow out of display bezel
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: rect.minX + e, y: rect.minY + e),
            control1: CGPoint(x: rect.minX + e * 0.5523, y: rect.minY),
            control2: CGPoint(x: rect.minX + e, y: rect.minY + e * 0.4477)
        )
        path.addLine(to: CGPoint(x: rect.minX + e, y: rect.maxY - b))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + e + b, y: rect.maxY),
            control: CGPoint(x: rect.minX + e, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - e - b, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - e, y: rect.maxY - b),
            control: CGPoint(x: rect.maxX - e, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.maxX - e, y: rect.minY + e))
        path.addCurve(
            to: CGPoint(x: rect.maxX, y: rect.minY),
            control1: CGPoint(x: rect.maxX - e, y: rect.minY + e * 0.4477),
            control2: CGPoint(x: rect.maxX - e * 0.5523, y: rect.minY)
        )
        
        return path
    }
}

// MARK: - Fluid Genie Curved Suction Effect (macOS-Style Parabolic Swoosh & Funnel Pinch)
public struct GenieCurvedModifier: AnimatableModifier {
    public var progress: CGFloat // 0.0 (idle) to 1.0 (fully sucked into trash)
    public var targetX: CGFloat
    public var targetY: CGFloat
    public var targetRotation: Double
    public var anchor: UnitPoint
    
    public var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }
    
    public init(
        progress: CGFloat,
        targetX: CGFloat,
        targetY: CGFloat,
        targetRotation: Double = 14.0,
        anchor: UnitPoint = .bottomTrailing
    ) {
        self.progress = progress
        self.targetX = targetX
        self.targetY = targetY
        self.targetRotation = targetRotation
        self.anchor = anchor
    }
    
    public func body(content: Content) -> some View {
        let t: CGFloat = max(0.0, min(1.0, progress))
        let pi: CGFloat = .pi
        let halfPi: CGFloat = .pi * 0.5
        let sinPiT: CGFloat = sin(t * pi)
        let sinHalfPiT: CGFloat = sin(t * halfPi)
        
        let curX: CGFloat = targetX * sinHalfPiT + (targetX * 0.12) * sinPiT
        let curY: CGFloat = targetY * pow(t, 2.2)
        
        let squishX: CGFloat = max(0.01, (1.0 - t * 0.98) * (1.0 - 0.40 * sinPiT))
        let squishY: CGFloat = max(0.01, (1.0 - t * 0.98) * (1.0 + 0.30 * sinPiT))
        
        let rot: Double = targetRotation * Double(sinHalfPiT)
        let op: Double = t > 0.84 ? Double(max(0.0, (1.0 - t) / 0.16)) : 1.0
        
        return content
            .rotationEffect(.degrees(rot), anchor: anchor)
            .scaleEffect(x: squishX, y: squishY, anchor: anchor)
            .offset(x: curX, y: curY)
            .opacity(op)
    }
}

// MARK: - Auto-Wrapping Multiline TextField with Enter-to-Submit (macOS 12+ Compatible)
public struct AutoWrapTextField: NSViewRepresentable {
    public var placeholder: String
    @Binding public var text: String
    public var fontSize: CGFloat = 12
    public var fontWeight: NSFont.Weight = .semibold
    public var maxLines: Int = 2
    public var onCommit: () -> Void

    public init(
        placeholder: String,
        text: Binding<String>,
        fontSize: CGFloat = 12,
        fontWeight: NSFont.Weight = .semibold,
        maxLines: Int = 2,
        onCommit: @escaping () -> Void
    ) {
        self.placeholder = placeholder
        self._text = text
        self.fontSize = fontSize
        self.fontWeight = fontWeight
        self.maxLines = maxLines
        self.onCommit = onCommit
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    public func makeNSView(context: Context) -> NSTextField {
        let tf = NSTextField()
        tf.isBezeled = false
        tf.drawsBackground = false
        tf.focusRingType = .none
        tf.font = .systemFont(ofSize: fontSize, weight: fontWeight)
        tf.textColor = .white
        tf.cell?.wraps = true
        tf.cell?.isScrollable = false
        tf.lineBreakMode = .byWordWrapping
        tf.maximumNumberOfLines = maxLines
        
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: NSColor.white.withAlphaComponent(0.55),
            .font: NSFont.systemFont(ofSize: fontSize, weight: .medium)
        ]
        tf.placeholderAttributedString = NSAttributedString(string: placeholder, attributes: attrs)
        
        tf.delegate = context.coordinator
        tf.target = context.coordinator
        tf.action = #selector(Coordinator.commitAction)
        return tf
    }

    public func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        let attrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: NSColor.white.withAlphaComponent(0.55),
            .font: NSFont.systemFont(ofSize: fontSize, weight: .medium)
        ]
        nsView.placeholderAttributedString = NSAttributedString(string: placeholder, attributes: attrs)
    }

    public class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: AutoWrapTextField

        init(_ parent: AutoWrapTextField) {
            self.parent = parent
        }

        public func controlTextDidChange(_ obj: Notification) {
            if let tf = obj.object as? NSTextField {
                parent.text = tf.stringValue
            }
        }

        @objc func commitAction() {
            parent.onCommit()
        }

        public func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
            if commandSelector == #selector(NSResponder.insertNewline(_:)) {
                parent.onCommit()
                return true
            }
            return false
        }
    }
}

public struct DynamicIslandView: View {
    @ObservedObject var state: IslandState
    @State private var isDropTargeted = false
    @State private var isGenieClearing = false
    @State private var isClearShelfButtonPulsing = false
    @State private var isTrashLidOpenShelf = false
    @State private var isGenieClearingClipboard = false
    @State private var isClearClipboardButtonPulsing = false
    @State private var isTrashLidOpenClipboard = false
    @State private var airPodsSpinAngle: Double = 0.0
    @State private var hoveredTrashId: UUID? = nil
    @State private var hoveredClipIndex: Int? = nil
    @State private var lastUserLyricScroll: Date = Date.distantPast
    @State private var lyricScrollMonitor: Any? = nil
    @State private var isHoveringLyrics: Bool = false
    @State private var lyricUserOffset: CGFloat = 0
    @State private var lyricFrozenFocus: Int? = nil
    @State private var lyricRowHeights: [Int: CGFloat] = [:]
    @State private var showOnlyActiveTodos: Bool = false
    @State private var lastTabSwipeTime: Date = Date.distantPast
    @State private var hoveredDotLabel: String? = nil
    
    public init(state: IslandState = .shared) {
        self.state = state
    }
    
    // MARK: - Dynamic Adaptive Dimensions (Content-Hugging & Responsive)
    private var islandWidth: CGFloat {
        state.currentDimensions.width
    }
    
    private var islandHeight: CGFloat {
        state.currentDimensions.height
    }
    
    private var isTallBanner: Bool {
        state.isTallNotificationActive
    }
    
    private var bottomRadius: CGFloat {
        if state.isShowingPillHUD || state.activeChatNotification != nil {
            return 16
        }
        if state.isShowingCapsLockHUD {
            return 14
        }
        if isTallBanner {
            return 22 // Curvature matching reference notification banners
        }
        switch state.mode {
        case .compact:
            return 14 // Sleek Apple notch corner radius for compact height
        case .expanded:
            return 24 // Refined G2 squircle curvature
        }
    }
    
    private var earRadius: CGFloat {
        if isTallBanner {
            return 13
        }
        if state.mode == .expanded {
            return 15 // Silky smooth Apple G2 concave ear fillets
        }
        if state.isShowingPillHUD || state.activeChatNotification != nil {
            return 11
        }
        return 9 // Sleek, organic concave ears in compact mode
    }
    
    // MARK: - Dynamic Ambient Artwork Glow View (Real Organic Blurred Artwork & KeyNotch Lighting)
    private var ambientGlowView: some View {
        let dominant = state.artworkDominantColor ?? Color(red: 0.16, green: 0.10, blue: 0.28)
        return ZStack(alignment: .bottom) {
            if let art = state.artworkImage {
                // Real Organic Blurred Artwork (iOS Dynamic Island & Apple Music style)
                ZStack {
                    Image(nsImage: art)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .scaleEffect(1.30)
                        .blur(radius: 40)
                        .opacity(0.72)
                    
                    // Contrast gradient overlay for text and control readability
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.30),
                            .init(color: .black.opacity(0.18), location: 0.65),
                            .init(color: .black.opacity(0.38), location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
                .id(state.currentTrackToken)
                .transition(.opacity.animation(.easeInOut(duration: 0.45)))
                .mask(
                    // OLED Black Vignette: keeps notch camera 100% jet-black OLED (zero bleed to camera/menubar)
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: 0.0),
                            .init(color: .clear, location: 0.34),
                            .init(color: .white.opacity(0.40), location: 0.52),
                            .init(color: .white, location: 0.82),
                            .init(color: .white, location: 1.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            } else {
                // Fallback ambient wash
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.38),
                        .init(color: dominant.opacity(0.18), location: 0.55),
                        .init(color: dominant.opacity(0.50), location: 0.78),
                        .init(color: dominant.opacity(0.80), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                
                RadialGradient(
                    colors: [
                        dominant.opacity(0.85),
                        dominant.opacity(0.38),
                        .clear
                    ],
                    center: .bottomTrailing,
                    startRadius: 15,
                    endRadius: 185
                )
                
                RadialGradient(
                    colors: [
                        dominant.opacity(0.75),
                        dominant.opacity(0.32),
                        .clear
                    ],
                    center: .bottomLeading,
                    startRadius: 10,
                    endRadius: 165
                )
            }
        }
        .allowsHitTesting(false)
    }
    
    public var body: some View {
        let isAmbientGlowVisible = state.isIslandVisible 
            && state.mode == .expanded 
            && state.activeTab == .music 
            && state.activeCallNotification == nil
            && state.activeChatNotification == nil
            && state.activeAirDropNotification == nil
            && !state.isTallNotificationActive
        
        VStack(spacing: 0) {
            // MARK: - Notch Shell
            ZStack(alignment: .top) {
                NotchShape(earRadius: earRadius, bottomRadius: bottomRadius)
                    .fill(Color.black)
                    .overlay(
                        ambientGlowView
                            .opacity(isAmbientGlowVisible ? 1.0 : 0.0)
                            .clipShape(NotchShape(earRadius: earRadius, bottomRadius: bottomRadius))
                    )
                    .overlay(
                        NotchOutlineShape(earRadius: earRadius, bottomRadius: bottomRadius)
                            .stroke(
                                isDropTargeted
                                    ? Color.green.opacity(0.85)
                                    : Color.white.opacity(0.14),
                                lineWidth: isDropTargeted ? 1.5 : 0.6
                            )
                    )
                
                if state.isIslandVisible {
                    if state.isShowingVolumeHUD {
                        volumeHUDContent
                            .transition(.opacity)
                    } else if state.isShowingBrightnessHUD {
                        brightnessHUDContent
                            .transition(.opacity)
                    } else if state.isShowingColorHUD {
                        colorHUDContent
                            .transition(.opacity)
                    } else if state.isShowingMicHUD {
                        micHUDContent
                            .transition(.opacity)
                    } else if state.isShowingBatteryHUD {
                        batteryHUDContent
                            .transition(.opacity)
                    } else if state.isShowingWifiHUD {
                        wifiHUDContent
                            .transition(.opacity)
                    } else if state.isShowingBluetoothHUD {
                        bluetoothHUDContent
                            .transition(.opacity)
                    } else if state.isShowingCapsLockHUD {
                        capsLockHUDContent
                            .transition(.opacity)
                    } else if state.isShowingTimerDoneHUD {
                        timerDoneHUDContent
                            .transition(.opacity)
                    } else if let chat = state.activeChatNotification {
                        chatNotificationContent(chat: chat)
                            .transition(.opacity)
                    } else if let call = state.activeCallNotification {
                        if state.mode == .compact, case .active(let dur) = call.state {
                            compactCallContent(call: call, duration: dur)
                                .transition(.opacity)
                        } else {
                            callNotificationContent(call: call)
                                .transition(.opacity)
                        }
                    } else if let airdrop = state.activeAirDropNotification, case .completed = airdrop.phase {
                        airDropCompleteContent(airdrop: airdrop)
                            .transition(.opacity)
                    } else {
                        switch state.mode {
                        case .compact:
                            compactContent
                                .transition(.opacity.animation(.easeInOut(duration: 0.18)))
                        case .expanded:
                            expandedContent
                                .transition(.asymmetric(
                                    insertion: .opacity.animation(.easeInOut(duration: 0.20).delay(0.10)),
                                    removal: .opacity.animation(.easeInOut(duration: 0.08))
                                ))
                        }
                    }
                }
            }
            .frame(width: islandWidth, height: islandHeight, alignment: .top)
            .clipShape(NotchShape(earRadius: earRadius, bottomRadius: bottomRadius))
            .contentShape(NotchShape(earRadius: earRadius, bottomRadius: bottomRadius))
            .scaleEffect(y: state.isIslandVisible ? 1.0 : 0.45, anchor: .top)
            .opacity(state.isIslandVisible ? 1.0 : 0.0)
            .gesture(
                TapGesture().onEnded {
                    if !state.isIslandVisible {
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.80)) {
                            state.isHoverRevealed = true
                        }
                    } else if state.mode == .compact {
                        state.toggleExpand()
                    }
                },
                including: (state.mode == .compact || !state.isIslandVisible) ? .all : .subviews
            )
            
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(state.animationStyle.springAnimation, value: state.isIslandVisible)
        .animation(state.animationStyle.springAnimation, value: state.activeTab)
        .animation(state.animationStyle.springAnimation, value: state.isLyricsEnabled)
        .animation(.easeInOut(duration: 0.18), value: state.isPlaying)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingVolumeHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingBrightnessHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingColorHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingMicHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingBatteryHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingWifiHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingBluetoothHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingCapsLockHUD)
        .animation(.easeInOut(duration: 0.20), value: state.isShowingTimerDoneHUD)
        .animation(.easeInOut(duration: 0.18), value: state.shelfSegment)
        .animation(.easeInOut(duration: 0.20), value: state.activeChatNotification != nil)
        .padding(.top, 0)
        .onDrop(of: ["public.file-url"], isTargeted: $isDropTargeted) { providers in
            handleDroppedFiles(providers)
            return true
        }
        .onChange(of: isDropTargeted) { targeted in
            if targeted && state.mode == .compact {
                state.onModeChangedToExpanded?()
                withAnimation(.easeInOut(duration: 0.22)) {
                    state.activeTab = .shelf
                    state.mode = .expanded
                }
            }
        }
        .preferredColorScheme(.dark)
    }
    
    private func handleDroppedFiles(_ providers: [NSItemProvider]) {
        var loadedUrls: [URL] = []
        let group = DispatchGroup()
        
        for provider in providers {
            group.enter()
            provider.loadItem(forTypeIdentifier: "public.file-url", options: nil) { item, _ in
                defer { group.leave() }
                if let data = item as? Data, let url = URL(dataRepresentation: data, relativeTo: nil) {
                    loadedUrls.append(url)
                } else if let url = item as? URL {
                    loadedUrls.append(url)
                }
            }
        }
        
        group.notify(queue: .main) {
            state.addFiles(loadedUrls)
            state.triggerHaptic(.alignment)
            if state.mode == .compact {
                state.onModeChangedToExpanded?()
                withAnimation(.spring(response: 0.32, dampingFraction: 0.76)) {
                    state.activeTab = .shelf
                    state.mode = .expanded
                }
            }
        }
    }
    
    // MARK: - iOS Volume & Mute HUD (Hardware keys trigger)
    private var volumeHUDContent: some View {
        HStack(spacing: 12) {
            if state.isMuted {
                Image(systemName: "speaker.slash.fill")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                    .frame(width: 18)
                
                Text("Muted")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                
                Spacer()
                
                Text("Silent")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(Color(red: 1.0, green: 0.35, blue: 0.35))
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3.5)
                    .background(Color(red: 1.0, green: 0.35, blue: 0.35).opacity(0.18))
                    .clipShape(Capsule())
            } else {
                hudLevelBarContent(icon: volumeIcon, level: state.currentVolume)
            }
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    private func hudLevelBarContent(icon: String, level: Int) -> some View {
        Group {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 18)
            
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.20))
                        .frame(height: 6)
                    
                    Capsule()
                        .fill(Color.white)
                        .frame(width: max(0, geo.size.width * CGFloat(max(0, min(100, level))) / 100.0), height: 6)
                }
                .frame(height: geo.size.height, alignment: .center)
            }
            .frame(height: 6)
            
            Text("\(level)%")
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundColor(.white)
                .frame(width: 38, alignment: .trailing)
        }
    }
    
    // MARK: - Display Brightness & Keyboard Backlight HUD
    private var brightnessHUDContent: some View {
        let isDisplay = state.brightnessHUDKind == .display
        let level = isDisplay ? state.currentDisplayBrightness : state.currentKeyboardBrightness
        let icon: String = {
            if isDisplay {
                return level > 50 ? "sun.max.fill" : "sun.min.fill"
            } else {
                return level > 0 ? "light.max" : "light.min"
            }
        }()
        return HStack(spacing: 12) {
            hudLevelBarContent(icon: icon, level: level)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - Color Picker Copied HUD
    private var colorHUDContent: some View {
        HStack(spacing: 11) {
            Circle()
                .fill(state.pickedColorPreview)
                .frame(width: 24, height: 24)
                .overlay(
                    Circle()
                        .stroke(Color.white.opacity(0.85), lineWidth: 1.0)
                )
            
            VStack(alignment: .leading, spacing: 1.5) {
                Text("Color Copied")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text("Saved to Clipboard")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
                    .lineLimit(1)
            }
            
            Spacer(minLength: 6)
            
            Text(state.pickedColorHex)
                .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3.5)
                .background(Color(white: 0.16))
                .clipShape(Capsule())
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - Microphone Mute HUD
    private var micHUDContent: some View {
        let muted = state.isMicMuted
        return pillHUDNotificationView(
            ringColor: muted ? Color(red: 0.90, green: 0.22, blue: 0.22) : Color(red: 0.18, green: 0.85, blue: 0.38),
            ringProgress: 1.0,
            iconName: muted ? "mic.slash.fill" : "mic.fill",
            iconColor: .white,
            title: "Microphone",
            subtitle: muted ? "Input muted" : "Input active",
            trailingText: muted ? "Muted" : "Live"
        )
    }
    
    private var volumeIcon: String {
        if state.isMuted || state.currentVolume == 0 { return "speaker.slash.fill" }
        if state.currentVolume < 33 { return "speaker.wave.1.fill" }
        if state.currentVolume < 66 { return "speaker.wave.2.fill" }
        return "speaker.wave.3.fill"
    }
    
    // MARK: - iOS 3-Column Pill HUD Notification Component (Matching Reference)
    private func pillHUDNotificationView(
        ringColor: Color,
        ringProgress: Double,
        iconName: String,
        iconColor: Color = .white,
        title: String,
        subtitle: String,
        trailingText: String,
        is3DSpinning: Bool = false
    ) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.14), lineWidth: 2.8)
                
                Circle()
                    .trim(from: 0, to: CGFloat(max(0.04, min(1.0, ringProgress))))
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 2.8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                
                Image(systemName: iconName)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(iconColor)
                    .rotation3DEffect(.degrees(is3DSpinning ? airPodsSpinAngle : 0), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
            }
            .frame(width: 28, height: 28)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text(subtitle)
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
                    .lineLimit(1)
            }
            
            Spacer(minLength: 6)
            
            Text(trailingText)
                .font(.system(size: 16.5, weight: .semibold, design: .rounded))
                .foregroundColor(.white)
                .lineLimit(1)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - iOS MagSafe Battery HUD (Reference Matching 3-Column Pill)
    private var batteryHUDContent: some View {
        let isCharging = state.isBatteryCharging || state.isPowerPlugged
        let ringColor = isCharging ? Color(red: 0.18, green: 0.85, blue: 0.38) : (state.batteryLevel <= 20 ? Color.red : Color(red: 1.0, green: 0.62, blue: 0.10))
        let icon = isCharging ? "bolt.fill" : "powerplug"
        let title = isCharging ? "Charging" : "On Battery"
        let subtitle = isCharging ? "Charger connected" : "Charger disconnected"
        
        return pillHUDNotificationView(
            ringColor: ringColor,
            ringProgress: Double(state.batteryLevel) / 100.0,
            iconName: icon,
            iconColor: .white,
            title: title,
            subtitle: subtitle,
            trailingText: "\(state.batteryLevel)%"
        )
    }
    
    // MARK: - Wi-Fi HUD Notification (Connected vs Disconnected)
    private var wifiHUDContent: some View {
        let isConnected = state.isWifiOn
        let ringColor = isConnected ? Color(red: 0.10, green: 0.55, blue: 1.0) : Color(white: 0.35)
        let icon = isConnected ? "wifi" : "wifi.slash"
        let title = "Wi-Fi"
        let subtitle = isConnected ? (state.wifiSSID.isEmpty ? "Connected" : "Connected • \(state.wifiSSID)") : "Disconnected"
        let trailing = isConnected ? "On" : "Off"
        
        return pillHUDNotificationView(
            ringColor: ringColor,
            ringProgress: 1.0,
            iconName: icon,
            iconColor: isConnected ? .white : Color.white.opacity(0.60),
            title: title,
            subtitle: subtitle,
            trailingText: trailing
        )
    }
    
    // MARK: - Bluetooth & AirPods HUD Notification (Connected vs Disconnected)
    private var bluetoothHUDContent: some View {
        let isConnected = state.isBluetoothOn
        let hasDevice = !state.bluetoothDeviceName.isEmpty
        let isAirPods = state.bluetoothDeviceIcon.contains("airpod") || state.bluetoothDeviceName.lowercased().contains("airpod") || state.bluetoothDeviceName.lowercased().contains("bud")
        let ringColor = isConnected ? (isAirPods ? Color(red: 0.18, green: 0.85, blue: 0.38) : Color(red: 0.20, green: 0.60, blue: 1.0)) : Color(white: 0.35)
        let icon = isConnected ? (isAirPods ? "airpodspro" : state.bluetoothDeviceIcon) : "antenna.radiowaves.left.and.right.slash"
        let title = hasDevice ? state.bluetoothDeviceName : "Bluetooth"
        let subtitle = isConnected ? (hasDevice ? "Connected" : "On") : "Disconnected"
        
        let trailing: String
        let progress: Double
        if let batt = state.bluetoothDeviceBattery, batt > 0 {
            trailing = "\(batt)%"
            progress = Double(batt) / 100.0
        } else {
            trailing = isConnected ? (isAirPods ? "100%" : "On") : "Off"
            progress = 1.0
        }
        
        return pillHUDNotificationView(
            ringColor: ringColor,
            ringProgress: progress,
            iconName: icon,
            iconColor: isConnected ? .white : Color.white.opacity(0.60),
            title: title,
            subtitle: subtitle,
            trailingText: trailing,
            is3DSpinning: isAirPods
        )
        .onAppear {
            if isAirPods {
                airPodsSpinAngle = 0.0
                withAnimation(.spring(response: 0.85, dampingFraction: 0.72)) {
                    airPodsSpinAngle = 360.0
                }
            }
        }
    }
    
    // MARK: - Caps Lock Floating HUD
    private var capsLockHUDContent: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(state.isCapsLockOn ? Color.orange : Color.white.opacity(0.18))
                    .frame(width: 24, height: 24)
                
                Image(systemName: "capslock.fill")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(state.isCapsLockOn ? .black : .white)
            }
            
            VStack(alignment: .leading, spacing: 1) {
                Text(state.isCapsLockOn ? "Caps Lock On" : "Caps Lock Off")
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text(state.isCapsLockOn ? "ABC Uppercase" : "abc Lowercase")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.70))
                    .lineLimit(1)
            }
            
            Spacer()
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - Timer Completion Floating HUD
    private var timerDoneHUDContent: some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.orange)
                    .frame(width: 24, height: 24)
                
                Image(systemName: "timer")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
            }
            
            VStack(alignment: .leading, spacing: 1) {
                Text("Time's Up!")
                    .font(.system(size: 11.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                
                Text("\(state.timerSelectedMinutes)m timer finished")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.68))
                    .lineLimit(1)
            }
            
            Spacer(minLength: 4)
            
            HStack(spacing: 6) {
                Button(action: { state.restartTimerFromHUD() }) {
                    Text("Restart")
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Color.orange)
                        .clipShape(Capsule())
                }
                .buttonStyle(BouncyButtonStyle())
                
                Button(action: { state.dismissTimerDoneHUD() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white.opacity(0.85))
                        .frame(width: 20, height: 20)
                        .background(Color(white: 0.18))
                        .clipShape(Circle())
                }
                .buttonStyle(BouncyButtonStyle())
            }
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }
    
    // MARK: - Chat Notification Content (iOS Pill HUD Architecture, Zero Clipping)
    private func chatNotificationContent(chat: ChatNotification) -> some View {
        Button(action: {
            openChatApp(chat)
            state.dismissChatNotification()
        }) {
            HStack(spacing: 12) {
                // 1. Left: Sender Avatar or Real App Icon (matching Pill HUD 28x28)
                ZStack(alignment: .bottomTrailing) {
                    if let avatar = chat.avatarImage {
                        Image(nsImage: avatar)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 28, height: 28)
                            .clipShape(Circle())
                    } else if let appIcon = chat.app.appIcon {
                        Image(nsImage: appIcon)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 28, height: 28)
                            .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    } else {
                        Circle()
                            .fill(chat.app.badgeColor.opacity(0.90))
                            .frame(width: 28, height: 28)
                            .overlay(
                                Text(String(chat.sender.prefix(1)))
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                            )
                    }
                    
                    // App Badge overlay if custom avatar
                    if chat.isCustomAvatar && chat.app != .whatsapp {
                        ZStack {
                            Circle()
                                .fill(chat.app.badgeColor)
                                .frame(width: 10, height: 10)
                            Image(systemName: chat.app.iconName)
                                .font(.system(size: 5.5, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .offset(x: 2, y: 2)
                    }
                }
                .frame(width: 28, height: 28)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(chat.sender)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    Text(chat.message)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.72))
                        .lineLimit(1)
                }
                
                Spacer(minLength: 6)
                
                Text(chat.timestamp)
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.48))
                    .lineLimit(1)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Compact Active Call Pill (Pure Apple Dynamic Island)
    private func compactCallContent(call: CallNotification, duration: Int) -> some View {
        ZStack {
            HStack {
                Image(systemName: "phone.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color(red: 0.20, green: 0.85, blue: 0.40))
                
                Spacer()
                
                waveformView(height: 10)
            }
            
            Text(state.formatCallDuration(duration))
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .padding(.horizontal, 16)
        .contentShape(Rectangle())
        .onTapGesture {
            state.toggleExpand()
        }
    }
    
    // MARK: - Incoming & Active Call Notification Content
    private func callNotificationContent(call: CallNotification) -> some View {
        HStack(spacing: 12) {
            // 1. Caller Avatar
            if let avatar = call.avatarImage {
                Image(nsImage: avatar)
                    .interpolation(.high)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 38, height: 38)
                    .clipShape(Circle())
            } else {
                Circle()
                    .fill(Color(white: 0.22))
                    .frame(width: 38, height: 38)
                    .overlay(
                        Text(String(call.callerName.prefix(1)))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    )
            }
            
            // 2. Subtitle & Caller Name
            VStack(alignment: .leading, spacing: 1.5) {
                switch call.state {
                case .incoming:
                    Text(call.subtitle)
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.60))
                        .lineLimit(1)
                case .active(let dur):
                    HStack(spacing: 4.5) {
                        Text(state.formatCallDuration(dur))
                            .font(.system(size: 10.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundColor(Color(red: 0.20, green: 0.85, blue: 0.40))
                        
                        Text("•")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white.opacity(0.35))
                        
                        Text(call.callType)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.60))
                            .lineLimit(1)
                    }
                }
                
                Text(call.callerName)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
            }
            
            Spacer(minLength: 8)
            
            switch call.state {
            case .incoming:
                HStack(spacing: 12) {
                    Button(action: { state.declineCall() }) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 0.95, green: 0.22, blue: 0.22))
                                .frame(width: 32, height: 32)
                            Image(systemName: "phone.down.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: { state.acceptCall() }) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 0.20, green: 0.82, blue: 0.40))
                                .frame(width: 32, height: 32)
                            Image(systemName: "phone.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .buttonStyle(.plain)
                }
            case .active:
                HStack(spacing: 12) {
                    waveformView(height: 14)
                    
                    // End Call (Red)
                    Button(action: { state.endCall() }) {
                        ZStack {
                            Circle()
                                .fill(Color(red: 0.95, green: 0.22, blue: 0.22))
                                .frame(width: 32, height: 32)
                            Image(systemName: "phone.down.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .offset(y: 2)
        .contentShape(Rectangle())
        .onTapGesture {
            if case .active = call.state {
                state.minimize()
            }
        }
    }
    
    // MARK: - AirDrop & Download Complete Notification Card
    private func airDropCompleteContent(airdrop: AirDropNotification) -> some View {
        let isDownload = airdrop.transferType == .download
        let fileName: String = {
            if case .completed(let f, _) = airdrop.phase { return f }
            return "Item"
        }()
        let fileURL: URL? = {
            if case .completed(_, let u) = airdrop.phase { return u }
            return nil
        }()
        
        let headerTitle = isDownload ? "Download Complete" : "AirDrop Complete"
        let subtitleText: String = {
            if isDownload {
                return airdrop.senderName == "Download" ? "Saved \(fileName) to Downloads" : "Downloaded \(fileName) via \(airdrop.senderName)"
            } else {
                return "Received \(fileName) from \(airdrop.senderName)"
            }
        }()
        
        return VStack(spacing: 8) {
            HStack(spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    Circle()
                        .fill(isDownload ? Color(red: 0.12, green: 0.52, blue: 0.98) : Color(red: 0.15, green: 0.70, blue: 0.35))
                        .frame(width: 28, height: 28)
                        .overlay(
                            Group {
                                if isDownload {
                                    Image(systemName: "arrow.down")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.white)
                                } else {
                                    Text(String(airdrop.senderName.prefix(1)))
                                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                                        .foregroundColor(.white)
                                }
                            }
                        )
                    
                    Image(systemName: isDownload ? "arrow.down.circle.fill" : "wave.3.forward.circle.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(isDownload ? Color(red: 0.20, green: 0.85, blue: 0.40) : Color(red: 0.0, green: 0.48, blue: 1.0))
                        .background(Color.black.clipShape(Circle()))
                        .offset(x: 2, y: 2)
                }
                
                VStack(alignment: .leading, spacing: 1) {
                    Text(headerTitle)
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    
                    Text(subtitleText)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.70))
                        .lineLimit(1)
                }
                
                Spacer()
                
                Button(action: { state.dismissAirDrop() }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(.white.opacity(0.40))
                        .padding(4)
                }
                .buttonStyle(.plain)
            }
            
            HStack(spacing: 8) {
                Button(action: {
                    if let url = fileURL {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                    } else {
                        let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
                        NSWorkspace.shared.open(downloads)
                    }
                    state.dismissAirDrop()
                }) {
                    Text("Show in Finder")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.12))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                
                if isDownload && state.autoAddDownloadsToShelf && fileURL != nil {
                    Button(action: {
                        state.dismissAirDrop()
                        state.shelfSegment = 0
                        state.activeTab = .shelf
                        state.isHoverRevealed = true
                        if state.mode == .compact {
                            state.onModeChangedToExpanded?()
                            withAnimation(state.activeSpringAnimation) {
                                state.mode = .expanded
                            }
                        }
                        state.triggerHaptic(.alignment)
                    }) {
                        Text("Shelf")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 5)
                            .background(Color(white: 0.16))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                
                Button(action: {
                    if let url = fileURL {
                        NSWorkspace.shared.open(url)
                    }
                    state.dismissAirDrop()
                }) {
                    Text("Open")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                        .background(isDownload ? Color(red: 0.12, green: 0.52, blue: 0.98) : Color(red: 0.0, green: 0.48, blue: 1.0))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .offset(y: 2)
    }
    
    private func openChatApp(_ chat: ChatNotification) {
        let bundleId = chat.customBundleIdentifier ?? chat.app.bundleIdentifier
        if !bundleId.isEmpty, let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            NSWorkspace.shared.openApplication(at: appURL, configuration: NSWorkspace.OpenConfiguration())
        }
    }
    
    // MARK: - 1. Compact View (Centered Clock, Timer, & Responsive Media)
    private var compactContent: some View {
        ZStack {
            if let airdrop = state.activeAirDropNotification, case .transferring(let progress, let bytesText) = airdrop.phase {
                let isDownload = airdrop.transferType == .download
                let iconName = isDownload ? "arrow.down.circle.fill" : "wave.3.forward.circle.fill"
                let accent = isDownload ? Color(red: 0.12, green: 0.52, blue: 0.98) : Color(red: 0.0, green: 0.48, blue: 1.0)
                let title: String = {
                    if let p = progress {
                        let pct = Int(max(0, min(100, round(p * 100))))
                        return isDownload ? "Downloading \(pct)%" : "AirDrop \(pct)%"
                    } else if let bytes = bytesText {
                        return isDownload ? "Downloading • \(bytes)" : "AirDrop • \(bytes)"
                    } else {
                        return isDownload ? "Downloading..." : "AirDrop..."
                    }
                }()
                HStack(spacing: 8) {
                    Image(systemName: iconName)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(accent)
                    
                    Text(title)
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    ZStack {
                        Circle()
                            .stroke(Color.white.opacity(0.18), lineWidth: 2.2)
                        if let p = progress {
                            Circle()
                                .trim(from: 0, to: CGFloat(max(0.05, min(1.0, p))))
                                .stroke(accent, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        } else {
                            Circle()
                                .trim(from: 0, to: 0.65)
                                .stroke(accent, style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                        }
                    }
                    .frame(width: 13, height: 13)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .padding(.horizontal, 14)
            } else if state.isTimerRunning {
                HStack(spacing: 5.5) {
                    Image(systemName: "timer")
                        .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        .foregroundColor(.orange)
                    
                    Text(state.timerFormattedString)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else if state.shouldShowMeetingPillInCompact, let meeting = state.upcomingMeeting {
                let calColor = Color(
                    red: meeting.event.colorRGB.red,
                    green: meeting.event.colorRGB.green,
                    blue: meeting.event.colorRGB.blue
                )
                HStack(spacing: 7) {
                    if meeting.event.meetingURL != nil {
                        Image(systemName: "video.fill")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundColor(meeting.isLive ? Color(red: 0.18, green: 0.85, blue: 0.38) : Color(red: 0.25, green: 0.65, blue: 1.0))
                    } else {
                        Circle()
                            .fill(calColor)
                            .frame(width: 7, height: 7)
                    }
                    
                    Text(meeting.event.title)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    Text(meeting.badgeText)
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(meeting.isLive ? Color(red: 0.18, green: 0.85, blue: 0.38) : Color.orange)
                        .fixedSize()
                    
                    if let url = meeting.event.meetingURL {
                        Button(action: { state.joinMeeting(url) }) {
                            Text("Join")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2.5)
                                .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .padding(.horizontal, 12)
            } else if state.isPlaying {
                HStack(spacing: 8) {
                    if let art = state.artworkImage {
                        Image(nsImage: art)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 17, height: 17)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .foregroundColor(.pink)
                    }
                    
                    Text(state.trackTitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    waveformView(height: 12)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .padding(.horizontal, 14)
            } else {
                // Living Notch Idle State: Animated Mascot / Battery Ring + Digital Clock
                let hasLeadingIcon = (state.idleLeadingIcon == .mascot && state.isMascotEnabled) || state.idleLeadingIcon == .battery
                HStack(spacing: hasLeadingIcon ? 8 : 0) {
                    switch state.idleLeadingIcon {
                    case .mascot:
                        if state.isMascotEnabled {
                            MascotView(model: state.mascotModel, size: 20)
                                .offset(x: state.mascotModel.mascotCenterOffset)
                        }
                    case .battery:
                        batteryRingIconView(size: 14.5)
                    case .none:
                        EmptyView()
                    }
                    
                    Text(currentShortTime)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .scaleEffect(max(0.001, state.mascotModel.clockScale))
                        .opacity(state.mascotModel.clockOpacity)
                    
                    if state.isMicActiveInUse {
                        Circle()
                            .fill(state.isMicMuted ? Color(red: 0.95, green: 0.26, blue: 0.26) : Color.orange)
                            .frame(width: 5.5, height: 5.5)
                            .padding(.leading, hasLeadingIcon ? 0 : 5)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                .padding(.horizontal, hasLeadingIcon ? 12 : 8)
            }
        }
        .frame(height: state.shouldShowMeetingPillInCompact ? 30 : 28, alignment: .center)
        .frame(maxWidth: .infinity, alignment: .top)
    }
    
    // MARK: - Minimal Circular Battery Ring (Identical to Connected Devices Aesthetic)
    private func batteryRingIconView(size: CGFloat) -> some View {
        let level = max(1, min(100, state.batteryLevel))
        let progress = CGFloat(level) / 100.0
        let isCharging = state.isBatteryCharging || state.isPowerPlugged
        let ringColor: Color = {
            if isCharging || level > 20 {
                return Color(red: 0.18, green: 0.85, blue: 0.38)
            }
            return Color(red: 1.0, green: 0.23, blue: 0.19)
        }()
        
        return ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 1.9)
            
            Circle()
                .trim(from: 0, to: max(0.05, progress))
                .stroke(ringColor, style: StrokeStyle(lineWidth: 1.9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            
            if isCharging {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 7.0, weight: .bold))
                    .foregroundColor(ringColor)
            }
        }
        .frame(width: size, height: size)
    }
    
    // MARK: - 2. Expanded View (Clean Apple Card with Uniform Snappy Tab Crossfade & Pinned Page Dots)
    private var tabTransition: AnyTransition {
        .opacity
    }
    
    private var expandedContent: some View {
        ZStack(alignment: .bottom) {
            // 1. Tab Contents (Spacious Content-first presentation, generous breathing room)
            Group {
                switch state.activeTab {
                case .stats:
                    systemStatsTabView
                case .music:
                    musicTabView
                case .timer:
                    timerTabView
                case .notes:
                    notesTabView
                case .calendar:
                    calendarTabView
                case .devices:
                    devicesTabView
                case .shelf:
                    shelfTabView
                }
            }
            .transition(tabTransition)
            .id(state.activeTab.rawValue)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.horizontal, 32) // Standardized 32pt horizontal margin for generous breathing room across all tabs
            .padding(.top, (state.activeTab == .music && state.isLyricsEnabled) ? 24 : 22)
            .padding(.bottom, 38)
            .zIndex(1)
            
            // Pinned page indicator bar
            pageDotsBar
                .frame(maxWidth: .infinity)
                .padding(.bottom, 14)
                .zIndex(2)
        }
        .frame(width: islandWidth, height: islandHeight, alignment: .top)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 25)
                .onEnded { value in
                    let dx = value.translation.width
                    let dy = value.translation.height
                    guard abs(dx) > abs(dy) * 1.25 else { return }
                    
                    let now = Date()
                    guard now.timeIntervalSince(lastTabSwipeTime) > 0.30 else { return }
                    lastTabSwipeTime = now
                    
                    if dx < -35 {
                        state.nextTab()
                        state.triggerHaptic(.generic)
                    } else if dx > 35 {
                        state.previousTab()
                        state.triggerHaptic(.generic)
                    }
                }
        )
    }
    
    // MARK: - Apple-Style Minimal Page Dots Indicator
    private var pageDotsBar: some View {
        HStack(spacing: 6) {
            ForEach(Array(IslandTab.allCases.enumerated()), id: \.element) { index, tab in
                let isCurrent = (state.activeTab == tab)
                let isHovered = (hoveredDotLabel == tab.rawValue)
                Button(action: {
                    state.switchToTab(tab)
                }) {
                    Capsule()
                        .fill(isCurrent ? Color.white : Color.white.opacity(isHovered ? 0.78 : 0.40))
                        .frame(width: isCurrent ? 14 : (isHovered ? 7 : 5), height: 5)
                        .shadow(color: isCurrent ? Color.white.opacity(0.35) : Color.clear, radius: 2)
                        .animation(state.animationStyle.springAnimation, value: isCurrent)
                        .animation(.easeInOut(duration: 0.14), value: isHovered)
                        .frame(width: 18, height: 18)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    withAnimation(.easeInOut(duration: 0.14)) {
                        if hovering {
                            hoveredDotLabel = tab.rawValue
                        } else if hoveredDotLabel == tab.rawValue {
                            hoveredDotLabel = nil
                        }
                    }
                }
                .overlay(alignment: .top) {
                    if isHovered {
                        dotTooltipPill(tab.rawValue)
                    }
                }
            }
            
            // Subtle Dot Separator
            Circle()
                .fill(Color.white.opacity(0.20))
                .frame(width: 2.5, height: 2.5)
                .padding(.horizontal, 2)
            
            // Settings Icon Button (Opens Dedicated Settings Window)
            let isSettingsHovered = (hoveredDotLabel == "Settings")
            Button(action: {
                SettingsWindowManager.shared.showSettings()
                state.triggerHaptic(.generic)
            }) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundColor(Color.white.opacity(isSettingsHovered ? 0.85 : 0.40))
                    .frame(width: 14, height: 14)
                    .frame(width: 20, height: 18)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.14)) {
                    if hovering {
                        hoveredDotLabel = "Settings"
                    } else if hoveredDotLabel == "Settings" {
                        hoveredDotLabel = nil
                    }
                }
            }
            .overlay(alignment: .top) {
                if isSettingsHovered {
                    dotTooltipPill("Settings")
                }
            }
        }
        .frame(height: 18)
    }
    
    private func dotTooltipPill(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
            .foregroundColor(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(
                Capsule()
                    .fill(Color(white: 0.16))
                    .overlay(
                        Capsule()
                            .stroke(Color(white: 0.26), lineWidth: 0.5)
                    )
            )
            .shadow(color: .black.opacity(0.45), radius: 4, x: 0, y: 2)
            .fixedSize()
            .offset(y: -22)
            .allowsHitTesting(false)
            .transition(.opacity.combined(with: .scale(scale: 0.92)))
    }
    
    // MARK: - Tab 1: System Monitor & Quick Control Center Split (Asymmetric Vitals + 2x3 Grid)
    private var systemStatsTabView: some View {
        HStack(spacing: 8) {
            // Left Column: Hardware Vitals (or Live Camera Mirror)
            Group {
                if state.isCameraMirrorActive {
                    CameraMirrorCardView(
                        isMicMuted: state.isMicMuted,
                        isMicInUse: state.isMicActiveInUse,
                        onClose: { state.stopCameraMirror() }
                    )
                } else {
                    VStack(spacing: 8) {
                        // Top Row: Hero CPU & RAM Cards
                        HStack(spacing: 8) {
                            statCard(
                                icon: "cpu",
                                iconColor: .white.opacity(0.82),
                                title: "CPU",
                                value: "\(state.currentSystemStats.cpuPercent)%",
                                progress: Double(state.currentSystemStats.cpuPercent) / 100.0,
                                progressColor: state.currentSystemStats.cpuPercent > 85 ? Color.orange : Color.white,
                                subtitle: state.currentSystemStats.cpuPercent > 85 ? "High Activity" : "Normal Load",
                                subtitleColor: state.currentSystemStats.cpuPercent > 85 ? Color.orange : Color.white.opacity(0.55)
                            )
                            
                            statCard(
                                icon: "memorychip",
                                iconColor: .white.opacity(0.82),
                                title: "RAM",
                                value: "\(state.currentSystemStats.ramPercent)%",
                                progress: Double(state.currentSystemStats.ramPercent) / 100.0,
                                progressColor: state.currentSystemStats.ramPercent > 85 ? Color.orange : Color.white,
                                subtitle: String(format: "%.1f / %.0f GB", state.currentSystemStats.ramUsedGB, state.currentSystemStats.ramTotalGB),
                                subtitleColor: Color.white.opacity(0.55)
                            )
                        }
                        .frame(maxHeight: .infinity)
                        
                        // Bottom Unified Card: Live Network & Disk/Power
                        VStack(spacing: 0) {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.arrow.down")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.75))
                                Text("Network")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.72))
                                
                                Spacer(minLength: 4)
                                
                                HStack(spacing: 8) {
                                    HStack(spacing: 3) {
                                        Image(systemName: "arrow.down")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundColor(.white.opacity(0.60))
                                        Text(state.currentSystemStats.downloadSpeed)
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                    }
                                    
                                    HStack(spacing: 3) {
                                        Image(systemName: "arrow.up")
                                            .font(.system(size: 8.5, weight: .bold))
                                            .foregroundColor(.white.opacity(0.60))
                                        Text(state.currentSystemStats.uploadSpeed)
                                            .font(.system(size: 10, weight: .bold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundColor(.white)
                                            .lineLimit(1)
                                    }
                                }
                            }
                            
                            Divider()
                                .background(Color.white.opacity(0.08))
                                .padding(.vertical, 6)
                            
                            HStack(spacing: 6) {
                                Image(systemName: "internaldrive")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundColor(.white.opacity(0.75))
                                Text(String(format: "%.0f GB free", state.currentSystemStats.diskFreeGB))
                                    .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text(String(format: "of %.0f", state.currentSystemStats.diskTotalGB))
                                    .font(.system(size: 9, weight: .medium, design: .rounded))
                                    .foregroundColor(.white.opacity(0.48))
                                    .lineLimit(1)
                                
                                Spacer(minLength: 4)
                                
                                HStack(spacing: 3.5) {
                                    Image(systemName: state.isBatteryCharging ? "bolt.fill" : (state.isPowerPlugged ? "powerplug.fill" : "battery.100"))
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundColor(
                                            state.isBatteryCharging
                                                ? Color(red: 0.18, green: 0.85, blue: 0.38)
                                                : (state.batteryLevel <= 20 ? Color(red: 0.95, green: 0.28, blue: 0.28) : .white.opacity(0.75))
                                        )
                                    Text("\(state.batteryLevel)%")
                                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundColor(state.batteryLevel <= 20 ? Color(red: 0.95, green: 0.28, blue: 0.28) : .white)
                                }
                            }
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color(white: 0.11))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                                )
                        )
                    }
                }
            }
            .frame(width: 256)
            .frame(maxHeight: .infinity)
            
            // Right Column: 2x3 macOS Control Center Action Grid
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    controlCenterTile(
                        icon: state.isCaffeinated ? "cup.and.saucer.fill" : "cup.and.saucer",
                        title: "Keep Awake",
                        isActive: state.isCaffeinated
                    ) {
                        state.toggleCaffeinate()
                    }
                    
                    controlCenterTile(
                        icon: state.isDarkMode ? "moon.fill" : "sun.max.fill",
                        title: state.isDarkMode ? "Dark Mode" : "Light Mode",
                        isActive: state.isDarkMode
                    ) {
                        state.toggleDarkMode()
                    }
                }
                
                HStack(spacing: 6) {
                    controlCenterTile(
                        icon: state.isDNDOn ? "moon.zzz.fill" : "bell.slash",
                        title: "Focus",
                        isActive: state.isDNDOn
                    ) {
                        state.toggleDND()
                    }
                    
                    controlCenterTile(
                        icon: state.isMicMuted ? "mic.slash.fill" : "mic.fill",
                        title: state.isMicMuted ? "Mic Muted" : (state.isMicActiveInUse ? "Mic Live" : "Mic"),
                        isActive: state.isMicMuted || state.isMicActiveInUse,
                        activeFill: state.isMicMuted ? Color(red: 0.90, green: 0.22, blue: 0.22) : Color(red: 0.18, green: 0.85, blue: 0.38),
                        activeForeground: state.isMicMuted ? .white : .black
                    ) {
                        state.toggleMicMute()
                    }
                }
                
                HStack(spacing: 6) {
                    controlCenterTile(
                        icon: state.isCameraMirrorActive ? "video.fill" : "camera.viewfinder",
                        title: "Mirror",
                        isActive: state.isCameraMirrorActive
                    ) {
                        state.toggleCameraMirror()
                    }
                    
                    controlCenterTile(
                        icon: "lock.fill",
                        title: "Lock",
                        isActive: false
                    ) {
                        state.lockScreen()
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    
    private func controlCenterTile(
        icon: String,
        title: String,
        isActive: Bool,
        activeFill: Color = .white,
        activeForeground: Color = .black,
        statusDotColor: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: icon)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundColor(isActive ? activeForeground : .white.opacity(0.85))
                    Spacer(minLength: 4)
                    if let dotColor = statusDotColor {
                        Circle()
                            .fill(dotColor)
                            .frame(width: 5.5, height: 5.5)
                    }
                }
                Spacer(minLength: 2)
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(isActive ? activeForeground : .white.opacity(0.88))
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isActive ? activeFill : Color(white: 0.13))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(isActive ? 0.0 : 0.07), lineWidth: 0.75)
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(BouncyButtonStyle())
    }
    
    private func statCard(
        icon: String,
        iconColor: Color,
        title: String,
        value: String,
        progress: Double,
        progressColor: Color,
        subtitle: String,
        subtitleColor: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(iconColor)
                Text(title)
                    .font(.system(size: 10, weight: .bold, design: .rounded))
                    .foregroundColor(.white.opacity(0.72))
                Spacer(minLength: 0)
            }
            
            Text(value)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white)
                .lineLimit(1)
            
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.12))
                    Capsule()
                        .fill(progressColor)
                        .frame(width: max(4, geo.size.width * CGFloat(min(1.0, max(0.0, progress)))))
                }
            }
            .frame(height: 4.5)
            
            Text(subtitle)
                .font(.system(size: 9, weight: .medium, design: .rounded))
                .foregroundColor(subtitleColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(white: 0.11))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                )
        )
    }
    
    // MARK: - Tab 2: Now Playing (Authentic iOS Dynamic Island Media Player & Apple Music Lyrics)
    private var musicTabView: some View {
        ZStack {
            if state.isLyricsEnabled {
                lyricsSplitView
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeInOut(duration: 0.18)),
                        removal: .opacity.animation(.easeInOut(duration: 0.14))
                    ))
            } else {
                normalMusicPlayerView
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeInOut(duration: 0.18)),
                        removal: .opacity.animation(.easeInOut(duration: 0.14))
                    ))
            }
        }
    }
    
    // MARK: - Normal Player View (Single-column iOS dynamic island music player)
    private var normalMusicPlayerView: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)
            
            // Row 1: Artwork, Title/Artist, and Neon Waveform
            HStack(spacing: 12) {
                ZStack {
                    if let art = state.artworkImage {
                        Image(nsImage: art)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 58, height: 58)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(
                                colors: [Color(red: 0.95, green: 0.25, blue: 0.45), Color(red: 0.48, green: 0.15, blue: 0.85)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 58, height: 58)
                        
                        Image(systemName: "music.note")
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                    }
                }
                .frame(width: 58, height: 58)
                .scaleEffect(state.isPlaying ? 1.0 : 0.88)
                .shadow(
                    color: Color.black.opacity(state.isPlaying ? 0.45 : 0.20),
                    radius: state.isPlaying ? 8 : 3,
                    x: 0,
                    y: state.isPlaying ? 4 : 2
                )
                .animation(.spring(response: 0.40, dampingFraction: 0.70), value: state.isPlaying)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.trackTitle)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    Text(state.artistName)
                        .font(.system(size: 12.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.68))
                        .lineLimit(1)
                }
                
                Spacer(minLength: 8)
                
                // Animated Waveform Indicator (Pure White)
                waveformView(height: 16)
            }
            .padding(.top, 2)
            
            // Row 2: Interactive Scrubber Bar with Knob & Realtime Seeking
            MusicScrubberView(state: state)
            
            // Row 3: Symmetrical Playback Controls (AirPlay Left, Playback Center, Lyrics Right)
            HStack {
                // Left: AirPlay / Audio Output Route
                Button(action: {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.sound") {
                        NSWorkspace.shared.open(url)
                    }
                }) {
                    Image(systemName: "airplayaudio")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white.opacity(0.75))
                        .padding(5)
                }
                .buttonStyle(BouncyButtonStyle())
                .frame(width: 32, alignment: .leading)
                
                Spacer()
                
                // Center: Main Playback Controls
                HStack(spacing: 30) {
                    Button(action: { state.previousTrack() }) {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(BouncyButtonStyle())
                    
                    Button(action: { state.togglePlayPause() }) {
                        Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(BouncyButtonStyle())
                    
                    Button(action: { state.nextTrack() }) {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                    }
                    .buttonStyle(BouncyButtonStyle())
                }
                
                Spacer()
                
                // Right: Apple Music Synchronized Lyrics Toggle Button
                Button(action: { state.toggleLyrics() }) {
                    Image(systemName: "quote.bubble.fill")
                        .font(.system(size: 14.5, weight: .semibold))
                        .foregroundColor(state.isLyricsEnabled ? Color.white : Color.white.opacity(0.60))
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(BouncyButtonStyle())
                .frame(width: 32, alignment: .trailing)
            }
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .padding(.top, 2)
            
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
    
    // MARK: - Apple Music Lyrics Split View (Left: Compact Controls | Right: Synchronized Lyrics)
    private var lyricsSplitView: some View {
        HStack(spacing: 24) {
            // SISI KIRI: Player Column (~255 pt, vertically centered)
            VStack(alignment: .leading, spacing: 10) {
                Spacer(minLength: 0)
                HStack(spacing: 11) {
                    ZStack {
                        if let art = state.artworkImage {
                            Image(nsImage: art)
                                .resizable()
                                .aspectRatio(contentMode: .fill)
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                        } else {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(LinearGradient(
                                    colors: [Color(red: 0.95, green: 0.25, blue: 0.45), Color(red: 0.48, green: 0.15, blue: 0.85)],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .frame(width: 46, height: 46)
                            
                            Image(systemName: "music.note")
                                .font(.system(size: 19, weight: .bold, design: .rounded))
                                .foregroundColor(.white)
                        }
                    }
                    .frame(width: 46, height: 46)
                    .shadow(color: .black.opacity(0.35), radius: 4, x: 0, y: 2)
                    
                    VStack(alignment: .leading, spacing: 2.5) {
                        Text(state.trackTitle)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        
                        Text(state.artistName)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.68))
                            .lineLimit(1)
                    }
                    
                    Spacer(minLength: 4)
                }
                
                // Mini Scrubber Bar
                MusicScrubberView(state: state)
                
                // Symmetrical Controls (AirPlay Left, Playback Center, Lyrics Right - Opsi B)
                HStack {
                    // Left: AirPlay / Audio Output Route
                    Button(action: {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.sound") {
                            NSWorkspace.shared.open(url)
                        }
                    }) {
                        Image(systemName: "airplayaudio")
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.75))
                            .padding(4)
                    }
                    .buttonStyle(BouncyButtonStyle())
                    .frame(width: 28, alignment: .leading)
                    
                    Spacer()
                    
                    // Center: Playback Controls
                    HStack(spacing: 20) {
                        Button(action: { state.previousTrack() }) {
                            Image(systemName: "backward.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .buttonStyle(BouncyButtonStyle())
                        
                        Button(action: { state.togglePlayPause() }) {
                            Image(systemName: state.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 22, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .buttonStyle(BouncyButtonStyle())
                        
                        Button(action: { state.nextTrack() }) {
                            Image(systemName: "forward.fill")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .buttonStyle(BouncyButtonStyle())
                    }
                    
                    Spacer()
                    
                    // Right: Apple Music Synchronized Lyrics Toggle Button (Icon-only Opsi B)
                    Button(action: { state.toggleLyrics() }) {
                        Image(systemName: "quote.bubble.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Color.white)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(BouncyButtonStyle())
                    .frame(width: 28, alignment: .trailing)
                }
                .padding(.horizontal, 4)
                .frame(maxWidth: .infinity)
                
                Spacer(minLength: 0)
            }
            .frame(width: 250)
            .frame(maxHeight: .infinity)
            
            // Divider
            Rectangle()
                .fill(Color.white.opacity(0.12))
                .frame(width: 1)
                .frame(maxHeight: .infinity)
            
            // SISI KANAN: Apple Music Karaoke Scrolling Lyrics (~410 pt)
            lyricsScrollingPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.vertical, 4)
        .clipped()
    }
    
    // MARK: - Apple Music Karaoke Scrolling Lyrics
    private var lyricsScrollingPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            if state.isLoadingLyrics {
                lyricsLoadingView
            } else if let error = state.lyricsErrorMessage, state.lyricsLines.isEmpty {
                lyricsErrorView(message: error)
            } else {
                lyricsListScrollView
            }
        }
    }
    
    private var lyricsLoadingView: some View {
        VStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.85)
            Text("Searching lyrics...")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func lyricsErrorView(message: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "music.mic")
                .font(.system(size: 20))
                .foregroundColor(.white.opacity(0.40))
            Text(message)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.55))
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private var lyricsListScrollView: some View {
        Group {
            if state.isLyricsSynced { syncedLyricsView } else { plainLyricsScrollView }
        }
        .onHover { isHoveringLyrics = $0 }
        .onAppear { installLyricScrollMonitor() }
        .onDisappear {
            if let m = lyricScrollMonitor { NSEvent.removeMonitor(m) }
            lyricScrollMonitor = nil
        }
        .onChange(of: state.currentTrackToken) { _ in
            lyricUserOffset = 0
            lyricFrozenFocus = nil
            lyricRowHeights = [:]
        }
    }

    private var plainLyricsScrollView: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Unsynced lyrics")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.48))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.10)))
                    .padding(.top, 4)
                ForEach(state.lyricsLines.indices, id: \.self) { idx in
                    Text(state.lyricsLines[idx].text)
                        .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.88))
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.trailing, 22)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                Color.clear.frame(height: 20)
            }
            .padding(.horizontal, 6)
        }
    }

    // MARK: Apple-Music-style synced lyrics: manual offset + per-row staggered spring (no ScrollView/scrollTo)
    private static let lyricSpacing: CGFloat = 14

    private var syncedLyricsView: some View {
        GeometryReader { geo in
            let lines = state.lyricsLines
            let active = state.currentLyricIndex
            let focus = lyricFrozenFocus ?? active ?? 0
            let tops = lyricRowTops(count: lines.count)
            let anchorY = geo.size.height * 0.32
            let baseOffset = anchorY - (tops.indices.contains(focus) ? tops[focus] : 0) + lyricUserOffset
            let browsing = lyricFrozenFocus != nil

            ZStack(alignment: .topLeading) {
                ForEach(lines.indices, id: \.self) { idx in
                    lyricRow(lines[idx], idx: idx, active: active, browsing: browsing)
                        .background(GeometryReader { g in
                            Color.clear.preference(key: LyricRowHeightsKey.self, value: [idx: g.size.height])
                        })
                        .offset(y: tops[idx] + baseOffset)
                        .animation(lyricWave(idx: idx, focus: focus), value: active)
                }
            }
            .id(state.currentTrackToken)
            .padding(.horizontal, 6)
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .clipped()
            .mask(LinearGradient(stops: [
                .init(color: .clear, location: 0), .init(color: .black, location: 0.12),
                .init(color: .black, location: 0.80), .init(color: .clear, location: 1),
            ], startPoint: .top, endPoint: .bottom))
            .onPreferenceChange(LyricRowHeightsKey.self) { lyricRowHeights = $0 }
        }
    }

    private func lyricRowTops(count: Int) -> [CGFloat] {
        var y: CGFloat = 0
        return (0..<count).map { i in
            defer { y += (lyricRowHeights[i] ?? 22) + Self.lyricSpacing }
            return y
        }
    }

    /// The line above the new one moves first, then each following line ~35ms later: the Apple Music "wave".
    private func lyricWave(idx: Int, focus: Int) -> Animation {
        let step = Double(min(8, max(0, idx - focus + 1)))
        return .spring(response: 0.55, dampingFraction: 0.86).delay(step * 0.035)
    }

    private func installLyricScrollMonitor() {
        if let m = lyricScrollMonitor { NSEvent.removeMonitor(m) }
        lyricScrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard isHoveringLyrics else { return event }
            lastUserLyricScroll = Date()
            guard state.isLyricsSynced else { return event } // plain lyrics scroll natively
            if lyricFrozenFocus == nil { lyricFrozenFocus = state.currentLyricIndex ?? 0 }
            let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 12
            let limit = lyricRowTops(count: state.lyricsLines.count).last ?? 0
            lyricUserOffset = max(-limit, min(limit, lyricUserOffset + dy))
            DispatchQueue.main.asyncAfter(deadline: .now() + 3.1) {
                guard Date().timeIntervalSince(lastUserLyricScroll) >= 3.0, lyricFrozenFocus != nil else { return }
                returnLyricsToActive()
            }
            return nil
        }
    }

    private func returnLyricsToActive() {
        withAnimation(.spring(response: 0.6, dampingFraction: 0.86)) {
            lyricUserOffset = 0
            lyricFrozenFocus = nil
        }
    }

    @ViewBuilder
    private func lyricRow(_ line: LyricLine, idx: Int, active: Int?, browsing: Bool) -> some View {
        let isCurrent = active == idx
        let distance = active.map { abs($0 - idx) } ?? 4
        // ponytail: no blur past 5 rows away; they're faded/clipped anyway and blur is costly on old GPUs.
        let blur: CGFloat = (isCurrent || browsing || distance > 5) ? 0 : CGFloat(distance) * 0.7

        Button(action: {
            lastUserLyricScroll = .distantPast
            returnLyricsToActive()
            state.seekTo(line.timestamp)
        }) {
            Group {
                if line.isInterlude {
                    lyricInterlude(idx: idx, isCurrent: isCurrent)
                } else {
                    lyricText(line, idx: idx, isCurrent: isCurrent)
                }
            }
            .padding(.trailing, 22)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .opacity(isCurrent ? 1.0 : (browsing ? 0.6 : 0.38))
            .blur(radius: blur)
            .scaleEffect(isCurrent ? 1.0 : 0.92, anchor: .leading)
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: isCurrent)
        }
        .buttonStyle(.plain)
    }

    private func lyricPosition(at date: Date) -> Double {
        state.livePosition(at: date) + state.lyricSyncLeadSeconds
    }

    private func lyricProgress(idx: Int, at date: Date) -> Double {
        LyricTimeline.progress(of: idx, in: state.lyricsLines, at: lyricPosition(at: date))
    }

    private func styledLyricText(_ text: Text) -> some View {
        text
            .font(.system(size: 15, weight: .bold, design: .rounded))
            .multilineTextAlignment(.leading)
            .lineLimit(2)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func lyricText(_ line: LyricLine, idx: Int, isCurrent: Bool) -> some View {
        if isCurrent {
            // Sequential character sweep via AttributedString so line 1 completes before line 2 lights up.
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !state.isPlaying)) { tl in
                let runs = LyricTimeline.fillRuns(of: idx, in: state.lyricsLines, at: lyricPosition(at: tl.date))
                styledLyricText(Text(lyricAttributedText(runs: runs, fallback: line.text)))
            }
        } else {
            styledLyricText(Text(line.text)).foregroundColor(.white)
        }
    }

    private func lyricAttributedText(runs: [LyricFillRun], fallback: String) -> AttributedString {
        guard !runs.isEmpty else {
            var attr = AttributedString(fallback)
            attr.swiftUI.foregroundColor = Color.white.opacity(0.55)
            return attr
        }
        var out = AttributedString()
        for run in runs {
            var part = AttributedString(run.text)
            part.swiftUI.foregroundColor = Color.white.opacity(0.55 + 0.45 * run.fill)
            out.append(part)
        }
        return out
    }

    @ViewBuilder
    private func lyricInterlude(idx: Int, isCurrent: Bool) -> some View {
        if isCurrent {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !state.isPlaying)) { tl in
                let p = lyricProgress(idx: idx, at: tl.date)
                let breath = 1 + 0.08 * sin(tl.date.timeIntervalSinceReferenceDate * 2 * .pi / 1.6)
                lyricDots(progress: p).scaleEffect(CGFloat(breath), anchor: .leading)
            }
        } else {
            lyricDots(progress: 0)
        }
    }

    /// "• • •" that light up one by one across the break.
    private func lyricDots(progress: Double) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<3, id: \.self) { i in
                let lit = max(0, min(1, progress * 3 - Double(i)))
                Circle()
                    .fill(Color.white.opacity(0.35 + 0.65 * lit))
                    .frame(width: 7, height: 7)
            }
        }
        .padding(.vertical, 6)
    }
    
    // MARK: - Tab: Dedicated Timer (Horizontal Ruler Dial, OLED True Black)
    private var timerTabView: some View {
        VStack(spacing: 10) {
            // Upper: Horizontal Draggable Ruler Dial
            RulerDialView(
                selectedMinutes: Binding(
                    get: { state.timerSelectedMinutes },
                    set: { state.setTimerMinutes($0) }
                ),
                isEnabled: !state.isTimerRunning
            )
            .padding(.top, 2)
            
            // Quick Preset Chips
            HStack(spacing: 6) {
                ForEach([5, 15, 25, 45], id: \.self) { mins in
                    let isSelected = (state.timerSelectedMinutes == mins)
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.76)) {
                            state.setTimerMinutes(mins)
                        }
                        state.triggerHaptic(.alignment)
                    }) {
                        Text("\(mins)m")
                            .font(.system(size: 10, weight: isSelected ? .bold : .semibold, design: .rounded))
                            .foregroundColor(isSelected ? .white : .white.opacity(0.82))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3.5)
                            .background(
                                Capsule()
                                    .fill(isSelected ? Color.orange : Color(white: 0.14))
                            )
                    }
                    .buttonStyle(BouncyButtonStyle())
                    .disabled(state.isTimerRunning)
                    .opacity(state.isTimerRunning ? 0.45 : 1.0)
                }
            }
            
            Spacer(minLength: 2)
            
            // Lower: Controls & Big Digital Display
            HStack(alignment: .center) {
                HStack(spacing: 8) {
                    Button(action: { state.toggleTimer() }) {
                        HStack(spacing: 5) {
                            Image(systemName: state.isTimerRunning ? "pause.fill" : "play.fill")
                                .font(.system(size: 10.5, weight: .bold))
                            Text(state.isTimerRunning ? "Pause" : "Start Timer")
                                .font(.system(size: 12, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.orange)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    
                    if state.isTimerRunning || state.timerRemainingSeconds != (state.timerSelectedMinutes * 60) {
                        Button(action: { state.resetTimer() }) {
                            Text("Reset")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                                .foregroundColor(.white.opacity(0.75))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 7)
                                .background(Color.white.opacity(0.12))
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
                
                Spacer()
                
                // Big OLED True Black Digital Readout (e.g. 49:00)
                Text(state.timerFormattedString)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundColor(.orange)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
        }
    }
    
    // MARK: - Tab 3: Reminders & Notes (iOS Reminders Style)
    private var notesTabView: some View {
        VStack(spacing: 7) {
            // Input field with Dark Elegant Container & Pure White Text
            HStack(alignment: .center, spacing: 8) {
                AutoWrapTextField(
                    placeholder: "Add a reminder or note...",
                    text: $state.newTodoText,
                    fontSize: 12,
                    fontWeight: .medium,
                    maxLines: 2,
                    onCommit: {
                        state.addTodo()
                    }
                )
                .frame(minHeight: 22, maxHeight: 38)
                
                Button(action: {
                    state.addTodo()
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                        Text("Add")
                            .font(.system(size: 11, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4.5)
                    .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.15), radius: 2, x: 0, y: 1)
                }
                .buttonStyle(.plain)
                .disabled(state.newTodoText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .opacity(state.newTodoText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? 0.45 : 1.0)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(Color.white.opacity(0.10))
                    .overlay(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .stroke(Color.white.opacity(0.16), lineWidth: 1.0)
                    )
            )
            
            // Scrollable List
            let displayedTodos = showOnlyActiveTodos ? state.todos.filter { !$0.isDone } : state.todos
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4.5) {
                    if displayedTodos.isEmpty {
                        VStack(spacing: 2) {
                            Text(showOnlyActiveTodos ? "All tasks completed! 🎉" : "No reminders yet")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundColor(.white.opacity(0.45))
                            Text("Type above to add a task")
                                .font(.system(size: 8.5, weight: .regular, design: .rounded))
                                .foregroundColor(.white.opacity(0.25))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)
                    } else {
                        ForEach(displayedTodos) { todo in
                            HStack(alignment: .top, spacing: 8) {
                                // Full-width clickable toggle area (Checkmark icon + Text + Spacer)
                                Button(action: {
                                    state.toggleTodo(id: todo.id)
                                }) {
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: todo.isDone ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 14.5, weight: .bold, design: .rounded))
                                            .foregroundColor(todo.isDone ? Color(red: 0.0, green: 0.48, blue: 1.0) : Color.white.opacity(0.50))
                                            .frame(width: 26, height: 26)
                                        
                                        Text(todo.text)
                                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                                            .foregroundColor(todo.isDone ? .white.opacity(0.45) : .white)
                                            .strikethrough(todo.isDone, color: .white.opacity(0.45))
                                            .lineLimit(3)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)
                                            .padding(.vertical, 4.5)
                                        
                                        Spacer(minLength: 0)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                
                                // Dedicated Trash Button with 30x30 hit target and active hover pill
                                Button(action: { state.deleteTodo(id: todo.id) }) {
                                    Image(systemName: "trash")
                                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                                        .foregroundColor(hoveredTrashId == todo.id ? Color.red : Color.white.opacity(0.45))
                                        .frame(width: 30, height: 30)
                                        .background(
                                            Circle()
                                                .fill(hoveredTrashId == todo.id ? Color.red.opacity(0.20) : Color.white.opacity(0.001))
                                        )
                                        .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .onHover { isHovered in
                                    hoveredTrashId = isHovered ? todo.id : nil
                                }
                            }
                            .padding(.leading, 8)
                            .padding(.trailing, 4)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
            }
            .frame(height: 86)
            
            Divider()
                .background(Color.white.opacity(0.10))
                .padding(.vertical, 2)
            
            // Footer Info
            HStack(spacing: 8) {
                // Filter Toggle: All vs Active
                HStack(spacing: 0) {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showOnlyActiveTodos = false
                        }
                    }) {
                        Text("All")
                            .font(.system(size: 9, weight: !showOnlyActiveTodos ? .bold : .medium, design: .rounded))
                            .foregroundColor(!showOnlyActiveTodos ? .white : .white.opacity(0.45))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(!showOnlyActiveTodos ? Color.white.opacity(0.18) : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            showOnlyActiveTodos = true
                        }
                    }) {
                        Text("Active")
                            .font(.system(size: 9, weight: showOnlyActiveTodos ? .bold : .medium, design: .rounded))
                            .foregroundColor(showOnlyActiveTodos ? .white : .white.opacity(0.45))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(showOnlyActiveTodos ? Color.white.opacity(0.18) : Color.clear)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .background(Color.white.opacity(0.07))
                .clipShape(Capsule())
                
                let remaining = state.todos.filter { !$0.isDone }.count
                Text("• \(remaining) remaining")
                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.50))
                
                Spacer()
                
                if state.todos.contains(where: { $0.isDone }) {
                    Button(action: { state.clearCompletedTodos() }) {
                        Text("Clear Completed")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                            .foregroundColor(Color.orange)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 2)
            .padding(.bottom, 4)
        }
    }
    
    // MARK: - Tab: Calendar & Agenda (Interactive Month & Quick Focus)
    private var calendarTabView: some View {
        let days = IslandState.calendarDays(for: state.calendarDisplayedMonth)
        let selectedEvents = state.eventsForSelectedDate
        let syncedEvents = state.syncedEventsForSelectedDate
        let totalCount = selectedEvents.count + syncedEvents.count
        let hasNewTitle = !state.newCalendarEventTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        return HStack(spacing: 8) {
            // Left Column: Fluid Interactive Month Grid (6 Weeks x 7 Days)
            VStack(spacing: 4) {
                // Month Header (< Month YYYY >)
                HStack(spacing: 4) {
                    CalendarChevronButton(systemName: "chevron.left") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            state.previousCalendarMonth()
                        }
                        state.triggerHaptic(.generic)
                    }

                    Spacer(minLength: 2)

                    Text(monthYearString(from: state.calendarDisplayedMonth))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .layoutPriority(1)

                    Spacer(minLength: 2)

                    CalendarChevronButton(systemName: "chevron.right") {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            state.nextCalendarMonth()
                        }
                        state.triggerHaptic(.generic)
                    }
                }
                .padding(.horizontal, 2)

                // Weekday Labels (Mon-Sun, subtle weekend dim)
                HStack(spacing: 2) {
                    ForEach(Array(["M", "T", "W", "T", "F", "S", "S"].enumerated()), id: \.offset) { idx, day in
                        Text(day)
                            .font(.system(size: 9, weight: .bold, design: .rounded))
                            .foregroundColor(idx >= 5 ? .white.opacity(0.38) : .white.opacity(0.62))
                            .frame(maxWidth: .infinity)
                            .frame(height: 13)
                    }
                }

                // Responsive Month Grid (6 rows of 7 fluid cells)
                VStack(spacing: 2) {
                    ForEach(0..<6, id: \.self) { row in
                        HStack(spacing: 2) {
                            ForEach(0..<7, id: \.self) { col in
                                let idx = row * 7 + col
                                if idx < days.count {
                                    let slot = days[idx]
                                    let isToday = Calendar.current.isDateInToday(slot.date)
                                    let isSelected = Calendar.current.isDate(state.calendarSelectedDate, inSameDayAs: slot.date)
                                    let hasEvent = state.hasEvents(on: slot.date)

                                    CalendarDayCellView(
                                        date: slot.date,
                                        isCurrentMonth: slot.isCurrentMonth,
                                        isToday: isToday,
                                        isSelected: isSelected,
                                        hasEvent: hasEvent
                                    ) {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            state.selectCalendarDate(slot.date)
                                        }
                                    }
                                } else {
                                    Color.clear
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                    )
            )

            // Right Column: Selected Date Agenda & Compact Live Clock
            VStack(alignment: .leading, spacing: 6) {
                // Compact Header: Selected Date + Count Badge + Inline Live Clock
                HStack(alignment: .center, spacing: 5) {
                    Text(selectedDateHeaderString(state.calendarSelectedDate))
                        .font(.system(size: 10, weight: .bold, design: .rounded))
                        .foregroundColor(Color(red: 0.25, green: 0.65, blue: 1.0))
                        .textCase(.uppercase)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .layoutPriority(1)

                    Spacer(minLength: 4)

                    if totalCount > 0 {
                        Text("\(totalCount)")
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.75))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.11))
                            .clipShape(Capsule())
                            .fixedSize()
                    }

                    TimelineView(.periodic(from: .now, by: 1.0)) { timeline in
                        Text(liveClockString(from: timeline.date))
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white.opacity(0.90))
                            .monospacedDigit()
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Capsule())
                            .fixedSize()
                    }
                }

                // Quick Event Input (Title + Add)
                HStack(alignment: .center, spacing: 5) {
                    AutoWrapTextField(
                        placeholder: state.isCalendarAuthorized ? "Add local note..." : "Add event...",
                        text: $state.newCalendarEventTitle,
                        fontSize: 10.5,
                        fontWeight: .medium,
                        maxLines: 2,
                        onCommit: {
                            state.addQuickCalendarEvent()
                        }
                    )
                    .frame(minHeight: 18, maxHeight: 30)

                    Button(action: {
                        state.addQuickCalendarEvent()
                    }) {
                        Image(systemName: "plus")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .frame(width: 20, height: 20)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(hasNewTitle ? Color(red: 0.0, green: 0.48, blue: 1.0) : Color.white.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(!hasNewTitle)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.white.opacity(0.09))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color.white.opacity(0.12), lineWidth: 0.75)
                        )
                )

                if !state.isCalendarAuthorized && !state.isCalendarBannerDismissed {
                    let calStatus = state.calendarAuthStatus
                    HStack(spacing: 6) {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Color(red: 0.25, green: 0.65, blue: 1.0))
                        Text(calStatus == .notDetermined ? "Apple Calendar" : "Calendar Access Off")
                            .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.80))
                            .lineLimit(1)
                        Spacer()
                        if calStatus == .notDetermined {
                            Button(action: { state.requestCalendarSyncAccess() }) {
                                Text("Connect")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        } else {
                            Button(action: {
                                if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
                                    NSWorkspace.shared.open(url)
                                }
                            }) {
                                Text("Settings")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Color(white: 0.16))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                        Button(action: { state.dismissCalendarBanner() }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(.white.opacity(0.45))
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(white: 0.11))
                    )
                }

                // Scrollable Event List for Selected Date
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4) {
                        if syncedEvents.isEmpty && selectedEvents.isEmpty {
                            VStack(spacing: 3) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.white.opacity(0.22))
                                    .padding(.bottom, 1)
                                Text("No events for \(shortDateString(state.calendarSelectedDate))")
                                    .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                    .foregroundColor(.white.opacity(0.45))
                                Text("Type an event above")
                                    .font(.system(size: 8, weight: .regular, design: .rounded))
                                    .foregroundColor(.white.opacity(0.26))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 14)
                        } else {
                            ForEach(syncedEvents) { ev in
                                SyncedCalendarEventRowView(
                                    event: ev,
                                    displayTime: ev.displayTime(for: state.selectedDateString)
                                ) { url in
                                    state.joinMeeting(url)
                                }
                            }
                            ForEach(selectedEvents) { ev in
                                CalendarEventRowView(
                                    event: ev,
                                    onToggle: {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            state.toggleQuickCalendarEvent(id: ev.id)
                                        }
                                    },
                                    onDelete: {
                                        withAnimation(.easeInOut(duration: 0.16)) {
                                            state.deleteQuickCalendarEvent(id: ev.id)
                                        }
                                    }
                                )
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 0.75)
                    )
            )
        }
    }
    
    private enum DateFormatters {
        static let shortTime: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return f
        }()
        static let monthYear: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "MMMM yyyy"
            return f
        }()
        static let dayMonth: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "EEE, d MMM"
            return f
        }()
        static let shortDayMonth: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "d MMM"
            return f
        }()
        static let liveClock: DateFormatter = {
            let f = DateFormatter()
            f.dateFormat = "HH:mm:ss"
            return f
        }()
    }

    private func monthYearString(from date: Date) -> String {
        DateFormatters.monthYear.string(from: date)
    }
    
    private func selectedDateHeaderString(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) {
            return "TODAY • \(DateFormatters.shortDayMonth.string(from: date))"
        }
        return DateFormatters.dayMonth.string(from: date)
    }
    
    private func shortDateString(_ date: Date) -> String {
        Calendar.current.isDateInToday(date) ? "Today" : DateFormatters.shortDayMonth.string(from: date)
    }
    
    private func liveClockString(from date: Date) -> String {
        DateFormatters.liveClock.string(from: date)
    }
    
    // MARK: - Tab 4: Connected Devices & Battery Hub (iOS Concept Style)
    private var devicesTabView: some View {
        VStack(spacing: 11) {
            let isDense = state.connectedDevices.count > 3
            HStack(spacing: isDense ? 8 : 12) {
                ForEach(state.connectedDevices) { dev in
                    DeviceCardView(dev: dev, isDense: isDense)
                }
            }
            .padding(.top, 1)
            
            // Bottom System Power Info Pill
            HStack(spacing: 6) {
                Image(systemName: state.isPowerPlugged ? "bolt.fill" : "battery.100")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(state.isBatteryCharging ? Color(red: 0.18, green: 0.85, blue: 0.38) : Color.white.opacity(0.8))
                
                Text(state.isBatteryCharging ? "Charging via Power Adapter" : (state.isPowerPlugged ? "Connected to Power Adapter" : "Running on Battery Power"))
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.85))
                
                Spacer()
                
                Text("Health Normal")
                    .font(.system(size: 8.5, weight: .semibold, design: .rounded))
                    .foregroundColor(Color(red: 0.18, green: 0.85, blue: 0.38))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color(red: 0.18, green: 0.85, blue: 0.38).opacity(0.15))
                    .clipShape(Capsule())
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            .padding(.bottom, 6)
        }
    }
    
    // MARK: - Tab 5: File Shelf & Quick Clipboard
    private var shelfTabView: some View {
        VStack(spacing: 7) {
            // Segment Switcher: Files | Clipboard
            HStack(spacing: 5) {
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        state.shelfSegment = 0
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        Text("Files Shelf")
                            .font(.system(size: 10, weight: state.shelfSegment == 0 ? .bold : .medium, design: .rounded))
                        if !state.shelfFiles.isEmpty {
                            Text("\(state.shelfFiles.count)")
                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 0.5)
                                .background(Color.white.opacity(0.25))
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(state.shelfSegment == 0 ? Color.white.opacity(0.22) : Color.white.opacity(0.06))
                    .foregroundColor(state.shelfSegment == 0 ? .white : .white.opacity(0.55))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        state.shelfSegment = 1
                    }
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.clipboard.fill")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        Text("Clipboard")
                            .font(.system(size: 10, weight: state.shelfSegment == 1 ? .bold : .medium, design: .rounded))
                        if !state.clipboardHistory.isEmpty {
                            Text("\(state.clipboardHistory.count)")
                                .font(.system(size: 8.5, weight: .bold, design: .rounded))
                                .padding(.horizontal, 4)
                                .padding(.vertical, 0.5)
                                .background(Color.white.opacity(0.25))
                                .clipShape(Capsule())
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(state.shelfSegment == 1 ? Color.white.opacity(0.22) : Color.white.opacity(0.06))
                    .foregroundColor(state.shelfSegment == 1 ? .white : .white.opacity(0.55))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                
                Spacer()
                
                Button(action: { state.pickScreenColor() }) {
                    HStack(spacing: 4) {
                        Image(systemName: "eyedropper")
                            .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        Text("Pick Color")
                            .font(.system(size: 10, weight: .semibold, design: .rounded))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3.5)
                    .background(Color(white: 0.14))
                    .foregroundColor(.white.opacity(0.90))
                    .clipShape(Capsule())
                }
                .buttonStyle(BouncyButtonStyle())
            }
            
            if state.shelfSegment == 0 {
                filesShelfContent
            } else {
                clipboardHistoryContent
            }
        }
    }
    
    private var filesShelfContent: some View {
        VStack(spacing: 7) {
            if state.shelfFiles.isEmpty {
                ZStack {
                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                        .stroke(style: StrokeStyle(lineWidth: 1.2, dash: [5]))
                        .fill(isDropTargeted ? Color.green : Color.white.opacity(0.25))
                    
                    VStack(spacing: 3) {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 17, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.70))
                        Text("Drop files here for quick shelf")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundColor(.white.opacity(0.75))
                        Text("Photos, videos, or Word/PDF docs (Max 10)")
                            .font(.system(size: 9, weight: .medium, design: .rounded))
                            .foregroundColor(.white.opacity(0.50))
                    }
                }
                .frame(height: 96)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(state.shelfFiles.enumerated()), id: \.element) { idx, url in
                            let cardCenterX = 27.0 + CGFloat(idx) * 64.0
                            let targetX = 320.0 - cardCenterX
                            shelfFileCard(url: url, index: idx)
                                .modifier(GenieCurvedModifier(
                                    progress: isGenieClearing ? 1.0 : 0.0,
                                    targetX: targetX,
                                    targetY: 55.0,
                                    targetRotation: Double(16 - (idx % 3) * 6),
                                    anchor: .bottomTrailing
                                ))
                                .animation(
                                    .easeInOut(duration: 0.34).delay(Double(idx) * 0.035),
                                    value: isGenieClearing
                                )
                        }
                    }
                    .padding(.horizontal, 2)
                    .padding(.vertical, 4)
                }
                .frame(height: 74)
                
                HStack {
                    Text("\(state.shelfFiles.count)/10 files ready to drag out")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.65))
                    Spacer()
                    Button(action: { triggerGenieClearShelf() }) {
                        HStack(spacing: 5) {
                            TrashCanIconView(isOpen: isTrashLidOpenShelf, color: .red)
                            Text("Clear All")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.red)
                        .scaleEffect(isClearShelfButtonPulsing ? 1.12 : 1.0)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .onDrop(of: ["public.file-url"], isTargeted: $isDropTargeted) { providers in
            handleDroppedFiles(providers)
            return true
        }
    }
    
    private func triggerGenieClearShelf() {
        guard !isGenieClearing, !state.shelfFiles.isEmpty else { return }
        
        // Phase 1: Lid pops open
        withAnimation(.spring(response: 0.22, dampingFraction: 0.62)) {
            isTrashLidOpenShelf = true
            isClearShelfButtonPulsing = true
        }
        
        // Phase 2: Card suction into trash mouth
        withAnimation(.easeInOut(duration: 0.34).delay(0.04)) {
            isGenieClearing = true
        }
        
        let totalDelay = 0.38 + Double(min(state.shelfFiles.count, 6)) * 0.035
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDelay) {
            state.clearShelf()
            isGenieClearing = false
            // Phase 3: Lid snaps shut with spring bounce
            withAnimation(.spring(response: 0.24, dampingFraction: 0.58)) {
                isTrashLidOpenShelf = false
                isClearShelfButtonPulsing = false
            }
        }
    }
    
    private func shelfFileCard(url: URL, index: Int) -> some View {
        let ext = url.pathExtension.lowercased()
        let isVideo = ["mp4", "mov", "m4v", "mkv", "avi", "webm"].contains(ext)
        
        return VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(0.10))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 0.8)
                        )
                    
                    // Asynchronously cached 48x48 thumbnail (zero Main Thread lag)
                    ShelfThumbnailItemView(url: url)
                    
                    if isVideo {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Image(systemName: "play.fill")
                                    .font(.system(size: 7, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(3.5)
                                    .background(Color.black.opacity(0.75))
                                    .clipShape(Circle())
                            }
                        }
                        .padding(3)
                    }
                    
                    // Native AppKit file drag session (100% reliable drop into Finder, Desktop, Mail, etc.)
                    NativeDraggableArea(url: url)
                }
                .frame(width: 48, height: 48)
                
                Button(action: { state.removeFile(at: index) }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color.white.opacity(0.85))
                        .background(Color.black.opacity(0.6))
                        .clipShape(Circle())
                        .frame(width: 18, height: 18)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .offset(x: 3, y: -3)
            }
            
            Text(url.lastPathComponent)
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(0.85))
                .lineLimit(1)
                .frame(width: 52)
        }
        .frame(width: 54)
    }
    
    private var clipboardEmptyView: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Color.white.opacity(0.06))
            
            VStack(spacing: 3) {
                Image(systemName: "doc.on.clipboard")
                    .font(.system(size: 17, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.50))
                Text("Clipboard history is empty")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white.opacity(0.75))
                Text("Copied texts will automatically appear here (Max 20)")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundColor(.white.opacity(0.50))
            }
        }
        .frame(height: 118)
    }
    
    private func clipboardItemRow(item: String, idx: Int) -> some View {
        let isUrl = item.hasPrefix("http://") || item.hasPrefix("https://")
        let isCode = item.contains("{") || item.contains("}") || item.contains("func ")
        let hexRGB = ColorFormatting.parseHexColor(item)
        let clipIcon = isUrl ? "link" : (isCode ? "chevron.left.forwardslash.chevron.right" : "doc.text")
        let iconColor = isUrl ? Color(red: 0.20, green: 0.60, blue: 1.0) : (isCode ? Color.orange : Color.white.opacity(0.50))
        let isCopied = state.copiedClipIndex == idx
        let isHovered = hoveredClipIndex == idx
        
        let suctionY = max(12.0, 129.0 - (CGFloat(idx) * 30.5 + 26.0))
        let reverseIdx = max(0, min(5, (state.clipboardHistory.count - 1) - idx))
        let staggerDelay = Double(reverseIdx) * 0.02
        
        return Button(action: {
            state.copyClip(at: idx)
        }) {
            HStack(spacing: 8) {
                if !isCopied, let rgb = hexRGB {
                    Circle()
                        .fill(Color(red: rgb.red, green: rgb.green, blue: rgb.blue))
                        .frame(width: 11, height: 11)
                        .overlay(
                            Circle()
                                .stroke(Color.white.opacity(0.55), lineWidth: 0.75)
                        )
                } else {
                    Image(systemName: isCopied ? "checkmark.circle.fill" : clipIcon)
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(isCopied ? Color.green : iconColor)
                }
                
                Text(item.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
                
                Spacer(minLength: 6)
                
                Text(isCopied ? "Copied!" : "Copy")
                    .font(.system(size: 9, weight: isCopied ? .bold : .semibold, design: .rounded))
                    .foregroundColor(isCopied ? Color.green : (isHovered ? .white : .white.opacity(0.65)))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(
                        Capsule()
                            .fill(isCopied ? Color.green.opacity(0.22) : Color.white.opacity(isHovered ? 0.18 : 0.10))
                    )
                    .fixedSize()
                    .layoutPriority(1)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 28, alignment: .leading)
            .background(Color.white.opacity(isCopied ? 0.20 : (isHovered ? 0.14 : 0.08)))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                hoveredClipIndex = idx
            } else if hoveredClipIndex == idx {
                hoveredClipIndex = nil
            }
        }
        .modifier(GenieCurvedModifier(
            progress: isGenieClearingClipboard ? 1.0 : 0.0,
            targetX: 35.0,
            targetY: suctionY,
            targetRotation: Double(10 - (idx % 3) * 4),
            anchor: UnitPoint(x: 0.90, y: 1.0)
        ))
        .animation(
            .easeInOut(duration: 0.28).delay(staggerDelay),
            value: isGenieClearingClipboard
        )
    }
    
    private var clipboardHistoryContent: some View {
        VStack(spacing: 7) {
            if state.clipboardHistory.isEmpty {
                clipboardEmptyView
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 4.5) {
                        ForEach(Array(state.clipboardHistory.enumerated()), id: \.offset) { idx, item in
                            clipboardItemRow(item: item, idx: idx)
                        }
                    }
                }
                .frame(height: 118)
                
                HStack {
                    Text("\(state.clipboardHistory.count)/20 items in history")
                        .font(.system(size: 9.5, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.60))
                    Spacer()
                    Button(action: { triggerGenieClearClipboard() }) {
                        HStack(spacing: 5) {
                            TrashCanIconView(isOpen: isTrashLidOpenClipboard, color: .red)
                            Text("Clear All")
                                .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        }
                        .foregroundColor(.red)
                        .scaleEffect(isClearClipboardButtonPulsing ? 1.12 : 1.0)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
    
    private func triggerGenieClearClipboard() {
        guard !isGenieClearingClipboard, !state.clipboardHistory.isEmpty else { return }
        hoveredClipIndex = nil
        
        // Phase 1: Lid pops open
        withAnimation(.spring(response: 0.22, dampingFraction: 0.62)) {
            isTrashLidOpenClipboard = true
            isClearClipboardButtonPulsing = true
        }
        
        // Phase 2: Suction into trash mouth
        withAnimation(.easeInOut(duration: 0.28).delay(0.04)) {
            isGenieClearingClipboard = true
        }
        
        let totalDelay = 0.32 + Double(min(state.clipboardHistory.count, 6)) * 0.02
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDelay) {
            state.clearClipboard()
            isGenieClearingClipboard = false
            // Phase 3: Lid snaps shut with spring bounce
            withAnimation(.spring(response: 0.24, dampingFraction: 0.58)) {
                isTrashLidOpenClipboard = false
                isClearClipboardButtonPulsing = false
            }
        }
    }
    
    
    // MARK: - Helpers
    private func tabIcon(for tab: IslandTab) -> some View {
        switch tab {
        case .stats:
            return Image(systemName: "cpu").font(.system(size: 9.5, weight: .bold, design: .rounded))
        case .music:
            return Image(systemName: "music.note").font(.system(size: 9.5, weight: .bold, design: .rounded))
        case .timer:
            return Image(systemName: "timer").font(.system(size: 9.5, weight: .bold, design: .rounded))
        case .notes:
            return Image(systemName: "checklist").font(.system(size: 9.5, weight: .bold, design: .rounded))
        case .calendar:
            return Image(systemName: "calendar").font(.system(size: 9.5, weight: .bold, design: .rounded))
        case .devices:
            return Image(systemName: "battery.100.bolt").font(.system(size: 9.5, weight: .bold, design: .rounded))
        case .shelf:
            return Image(systemName: "tray.fill").font(.system(size: 9.5, weight: .bold, design: .rounded))
        }
    }
    
    private func tabBadgeCount(for tab: IslandTab) -> Int? {
        switch tab {
        case .notes:
            let count = state.todos.filter { !$0.isDone }.count
            return count > 0 ? count : nil
        case .shelf:
            let count = state.shelfSegment == 0 ? state.shelfFiles.count : state.clipboardHistory.count
            return count > 0 ? count : nil
        default:
            return nil
        }
    }
    
    private func waveformView(height: CGFloat) -> some View {
        HStack(spacing: 2.2) {
            ForEach(0..<state.waveHeights.count, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 1.2)
                    .fill(
                        LinearGradient(
                            colors: [Color.white, Color.white.opacity(0.85)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 2.2, height: max(3.5, height * state.waveHeights[idx]))
                    .shadow(color: Color.white.opacity(0.20), radius: 1, x: 0, y: 0)
            }
        }
    }
    
    private var currentShortTime: String {
        DateFormatters.shortTime.string(from: Date())
    }
}


private struct DeviceCardView: View {
    let dev: ConnectedDevice
    let isDense: Bool
    @State private var spinAngle: Double = 0.0
    
    private var progressValue: CGFloat {
        if dev.batteryLevel > 0 {
            return CGFloat(dev.batteryLevel) / 100.0
        }
        return 1.0
    }
    
    private var ringColor: Color {
        if dev.isCharging {
            return Color(red: 0.18, green: 0.85, blue: 0.38)
        }
        if dev.batteryLevel > 20 || dev.batteryLevel <= 0 {
            return Color(red: 0.18, green: 0.85, blue: 0.38)
        }
        return Color(red: 1.0, green: 0.23, blue: 0.19)
    }
    
    private var batteryText: String {
        if dev.isConnected {
            return dev.batteryLevel > 0 ? "\(dev.batteryLevel)%" : "On"
        }
        return "Off"
    }
    
    var body: some View {
        VStack(spacing: 5) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(dev.isConnected ? 0.12 : 0.06), lineWidth: isDense ? 3.8 : 4.5)
                
                if dev.isConnected {
                    Circle()
                        .trim(from: 0, to: progressValue)
                        .stroke(ringColor, style: StrokeStyle(lineWidth: isDense ? 3.8 : 4.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                }
                
                VStack(spacing: 1) {
                    Image(systemName: dev.iconName)
                        .font(.system(size: isDense ? 14 : 16, weight: .semibold))
                        .foregroundColor(dev.isConnected ? .white : .white.opacity(0.35))
                        .rotation3DEffect(.degrees(spinAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.55)
                    
                    if dev.isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundColor(Color(red: 0.18, green: 0.85, blue: 0.38))
                    }
                }
            }
            .frame(width: isDense ? 46 : 52, height: isDense ? 46 : 52)
            .contentShape(Circle())
            .onAppear {
                if dev.iconName.contains("airpod") && dev.isConnected {
                    spinAngle = 0.0
                    withAnimation(.spring(response: 0.85, dampingFraction: 0.72)) {
                        spinAngle = 360.0
                    }
                }
            }
            .onTapGesture {
                if dev.iconName.contains("airpod") {
                    spinAngle = 0.0
                    IslandState.shared.triggerHaptic(.alignment)
                    withAnimation(.spring(response: 0.85, dampingFraction: 0.72)) {
                        spinAngle = 360.0
                    }
                }
            }
            
            Text(batteryText)
                .font(.system(size: isDense ? 11.5 : 13, weight: .bold, design: .rounded))
                .foregroundColor(dev.isConnected ? .white : .white.opacity(0.40))
            
            Text(dev.name)
                .font(.system(size: isDense ? 9 : 10, weight: .semibold, design: .rounded))
                .foregroundColor(.white.opacity(dev.isConnected ? 0.85 : 0.45))
                .lineLimit(1)
            
            Text(dev.subtitle)
                .font(.system(size: 8, weight: .medium, design: .rounded))
                .foregroundColor(.white.opacity(dev.isConnected ? 0.50 : 0.28))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 7)
        .background(Color.white.opacity(dev.isConnected ? 0.06 : 0.03))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}

// MARK: - Authentic Animated 2-Piece Apple Trash Can Component
public struct TrashCanIconView: View {
    let isOpen: Bool
    var color: Color = .red
    
    public var body: some View {
        VStack(spacing: 0.8) {
            // Lid with handle
            ZStack(alignment: .bottom) {
                // Top handle
                Capsule()
                    .fill(color)
                    .frame(width: 4.2, height: 1.3)
                    .offset(y: -2.0)
                
                // Lid rim
                RoundedRectangle(cornerRadius: 0.8, style: .continuous)
                    .fill(color)
                    .frame(width: 11.5, height: 1.8)
            }
            .rotationEffect(.degrees(isOpen ? -34 : 0), anchor: .bottomLeading)
            .offset(x: isOpen ? -1.4 : 0, y: isOpen ? -2.8 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: isOpen)
            
            // Can Body
            TrashCanBodyShape()
                .fill(color)
                .frame(width: 9.5, height: 9.2)
                .overlay(
                    // Inner ribs
                    HStack(spacing: 2.2) {
                        Capsule().fill(Color.black.opacity(0.35)).frame(width: 1, height: 5.5)
                        Capsule().fill(Color.black.opacity(0.35)).frame(width: 1, height: 5.5)
                    }
                )
        }
        .frame(width: 14, height: 14, alignment: .bottom)
    }
}

struct TrashCanBodyShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let topInset: CGFloat = 0.5
        let bottomInset: CGFloat = 1.2
        path.move(to: CGPoint(x: rect.minX + topInset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - topInset, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - bottomInset, y: rect.maxY - 1.5))
        path.addQuadCurve(
            to: CGPoint(x: rect.maxX - bottomInset - 1.5, y: rect.maxY),
            control: CGPoint(x: rect.maxX - bottomInset, y: rect.maxY)
        )
        path.addLine(to: CGPoint(x: rect.minX + bottomInset + 1.5, y: rect.maxY))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + bottomInset, y: rect.maxY - 1.5),
            control: CGPoint(x: rect.minX + bottomInset, y: rect.maxY)
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - OLED Horizontal Ruler Dial Component (Calibrated 1:1 Precision Dial)
public struct RulerDialView: View {
    @Binding var selectedMinutes: Int
    var isEnabled: Bool = true
    
    private let tickSpacing: CGFloat = 16.0
    private let minMinutes: Int = 5
    private let maxMinutes: Int = 120
    
    @State private var isDragging: Bool = false
    @State private var dragTranslation: CGFloat = 0
    @State private var dragStartMinute: Int = 25
    
    public init(selectedMinutes: Binding<Int>, isEnabled: Bool = true) {
        self._selectedMinutes = selectedMinutes
        self.isEnabled = isEnabled
    }
    
    public var body: some View {
        GeometryReader { geo in
            let baseMinute = isDragging ? dragStartMinute : selectedMinutes
            let activeOffset = isDragging ? dragTranslation : 0
            let middleIndex = CGFloat(maxMinutes - minMinutes) / 2.0
            let currentOffset = -(CGFloat(baseMinute - minMinutes) - middleIndex) * tickSpacing + activeOffset
            
            ZStack(alignment: .bottom) {
                // Ticks track
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(minMinutes...maxMinutes, id: \.self) { min in
                        let isMajor = (min % 5 == 0)
                        let isSelected = (min == selectedMinutes)
                        
                        VStack(spacing: 3) {
                            if isMajor {
                                Text("\(min)m")
                                    .font(.system(size: 10, weight: isSelected ? .bold : .semibold, design: .rounded))
                                    .foregroundColor(isSelected ? .orange : .white.opacity(0.42))
                                    .frame(width: 36, height: 14)
                            } else {
                                Spacer().frame(height: 14)
                            }
                            
                            Rectangle()
                                .fill(isSelected ? Color.orange : (isMajor ? Color.white.opacity(0.60) : Color.white.opacity(0.18)))
                                .frame(width: isSelected ? 2.0 : (isMajor ? 1.5 : 1.0), height: isSelected ? 18 : (isMajor ? 14 : 7))
                        }
                        .frame(width: tickSpacing, height: 42, alignment: .bottom)
                    }
                }
                .offset(x: currentOffset)
                
                // Orange Center Triangle Indicator ▲
                Image(systemName: "triangle.fill")
                    .font(.system(size: 8))
                    .foregroundColor(.orange)
                    .offset(y: 11)
            }
            .frame(width: geo.size.width, height: 48, alignment: .bottom)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { val in
                        guard isEnabled else { return }
                        if !isDragging {
                            isDragging = true
                            dragStartMinute = selectedMinutes
                        }
                        dragTranslation = val.translation.width
                        let deltaMins = Int(round(-dragTranslation / tickSpacing))
                        let candidate = dragStartMinute + deltaMins
                        let clamped = max(minMinutes, min(maxMinutes, candidate))
                        if selectedMinutes != clamped {
                            selectedMinutes = clamped
                            IslandState.shared.triggerHaptic(.alignment)
                        }
                    }
                    .onEnded { _ in
                        guard isEnabled else { return }
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.72)) {
                            dragTranslation = 0
                            isDragging = false
                        }
                    }
            )
        }
        .frame(height: 52)
    }
}

// MARK: - Native AppKit Drag-Out Component for File Shelf
public final class NativeFileDragView: NSView, NSDraggingSource {
    public var fileURL: URL?
    private var dragStartLocation: NSPoint?
    
    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
    
    public override func mouseDown(with event: NSEvent) {
        dragStartLocation = event.locationInWindow
    }
    
    public override func mouseDragged(with event: NSEvent) {
        guard let url = fileURL, let startLoc = dragStartLocation else { return }
        let currentLoc = event.locationInWindow
        let dist = hypot(currentLoc.x - startLoc.x, currentLoc.y - startLoc.y)
        guard dist > 4.0 else { return }
        dragStartLocation = nil
        
        let dragItem = NSDraggingItem(pasteboardWriter: url as NSURL)
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        icon.size = NSSize(width: 48, height: 48)
        let dragRect = NSRect(x: self.bounds.midX - 24, y: self.bounds.midY - 24, width: 48, height: 48)
        dragItem.setDraggingFrame(dragRect, contents: icon)
        
        self.beginDraggingSession(with: [dragItem], event: event, source: self)
    }
    
    public func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        return context == .outsideApplication ? [.copy, .generic] : .copy
    }
}

public struct NativeDraggableArea: NSViewRepresentable {
    public let url: URL
    
    public init(url: URL) {
        self.url = url
    }
    
    public func makeNSView(context: Context) -> NativeFileDragView {
        let view = NativeFileDragView()
        view.fileURL = url
        return view
    }
    
    public func updateNSView(_ nsView: NativeFileDragView, context: Context) {
        nsView.fileURL = url
    }
}

// MARK: - Shelf Asynchronous 48x48 Thumbnail Cache
public final class ShelfThumbnailCache {
    public static let shared = ShelfThumbnailCache()
    private let cache = NSCache<NSURL, NSImage>()
    
    private init() {
        cache.countLimit = 60
    }
    
    public func thumbnail(for url: URL) -> NSImage? {
        return cache.object(forKey: url as NSURL)
    }
    
    public func loadThumbnail(for url: URL, completion: @escaping (NSImage) -> Void) {
        if let cached = cache.object(forKey: url as NSURL) {
            completion(cached)
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let ext = url.pathExtension.lowercased()
            let isImage = ["png", "jpg", "jpeg", "heic", "webp", "gif", "bmp", "tiff"].contains(ext)
            
            var generated: NSImage?
            if isImage {
                if let source = CGImageSourceCreateWithURL(url as CFURL, nil) {
                    let options: [CFString: Any] = [
                        kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceShouldCacheImmediately: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceThumbnailMaxPixelSize: 96
                    ]
                    if let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                        generated = NSImage(cgImage: cgThumb, size: NSSize(width: 48, height: 48))
                    }
                }
            }
            
            if generated == nil {
                let icon = NSWorkspace.shared.icon(forFile: url.path)
                icon.size = NSSize(width: 48, height: 48)
                generated = icon
            }
            
            if let finalImg = generated {
                self?.cache.setObject(finalImg, forKey: url as NSURL)
                DispatchQueue.main.async {
                    completion(finalImg)
                }
            }
        }
    }
}

public struct ShelfThumbnailItemView: View {
    public let url: URL
    @State private var thumbImage: NSImage?
    
    public init(url: URL) {
        self.url = url
    }
    
    public var body: some View {
        Group {
            if let img = thumbImage {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 48, height: 48)
            }
        }
        .onAppear {
            if let cached = ShelfThumbnailCache.shared.thumbnail(for: url) {
                thumbImage = cached
            } else {
                ShelfThumbnailCache.shared.loadThumbnail(for: url) { img in
                    self.thumbImage = img
                }
            }
        }
    }
}

// MARK: - Tactile Bouncy Button Style (Spring Press Feedback)
public struct BouncyButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.88 : 1.0)
            .opacity(configuration.isPressed ? 0.75 : 1.0)
            .animation(.spring(response: 0.25, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

// MARK: - Calendar Subviews (Fluid Hover-Aware Cells & Event Cards)
private struct CalendarChevronButton: View {
    let systemName: String
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 9.5, weight: .bold))
                .foregroundColor(.white.opacity(isHovered ? 0.95 : 0.78))
                .frame(width: 20, height: 20)
                .background(Circle().fill(Color.white.opacity(isHovered ? 0.18 : 0.10)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isHovered = hovering
            }
        }
    }
}

private struct CalendarDayCellView: View {
    let date: Date
    let isCurrentMonth: Bool
    let isToday: Bool
    let isSelected: Bool
    let hasEvent: Bool
    let action: () -> Void

    @State private var isHovered = false

    private var dayNumber: Int {
        Calendar.current.component(.day, from: date)
    }

    private var textColor: Color {
        if isToday || isSelected { return .white }
        return isCurrentMonth ? .white.opacity(0.90) : .white.opacity(0.24)
    }

    private var dotColor: Color {
        if isToday { return .white }
        if isSelected { return Color(red: 0.30, green: 0.70, blue: 1.0) }
        return Color(red: 0.0, green: 0.48, blue: 1.0).opacity(isCurrentMonth ? 1.0 : 0.40)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                    .fill(cellFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                            .stroke(cellStroke, lineWidth: isToday && isSelected ? 1.2 : 0.9)
                    )

                Text("\(dayNumber)")
                    .font(.system(size: 10.5, weight: (isToday || isSelected) ? .bold : .medium, design: .rounded))
                    .foregroundColor(textColor)
                    .lineLimit(1)
                    .offset(y: hasEvent ? -1.5 : 0)

                if hasEvent {
                    VStack {
                        Spacer(minLength: 0)
                        Circle()
                            .fill(dotColor)
                            .frame(width: 2.5, height: 2.5)
                            .padding(.bottom, 1.5)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.10)) {
                isHovered = hovering
            }
        }
    }

    private var cellFill: Color {
        if isToday { return Color(red: 0.0, green: 0.48, blue: 1.0) }
        if isSelected { return Color.white.opacity(isHovered ? 0.24 : 0.18) }
        return isHovered ? Color.white.opacity(0.11) : Color.clear
    }

    private var cellStroke: Color {
        if isToday && isSelected { return Color.white }
        if isSelected && !isToday { return Color.white.opacity(0.68) }
        return Color.clear
    }
}

private struct CalendarEventRowView: View {
    let event: QuickCalendarEvent
    let onToggle: () -> Void
    let onDelete: () -> Void

    @State private var isRowHovered = false
    @State private var isTrashHovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Button(action: onToggle) {
                Image(systemName: event.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundColor(event.isDone ? Color(red: 0.0, green: 0.48, blue: 1.0) : .white.opacity(0.48))
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(.system(size: 10.5, weight: .medium, design: .rounded))
                    .foregroundColor(event.isDone ? .white.opacity(0.42) : .white)
                    .strikethrough(event.isDone, color: .white.opacity(0.42))
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                if !event.timeString.isEmpty && event.timeString != "All Day" {
                    Text(event.timeString)
                        .font(.system(size: 8, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(Color(red: 0.25, green: 0.65, blue: 1.0))
                        .padding(.horizontal, 4.5)
                        .padding(.vertical, 1)
                        .background(Color(red: 0.0, green: 0.48, blue: 1.0).opacity(0.16))
                        .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
                }
            }
            .padding(.top, 2)

            Spacer(minLength: 0)

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundColor(isTrashHovered ? Color.red : .white.opacity(isRowHovered ? 0.60 : 0.28))
                    .frame(width: 22, height: 22)
                    .background(
                        Circle()
                            .fill(isTrashHovered ? Color.red.opacity(0.20) : Color.clear)
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                withAnimation(.easeInOut(duration: 0.12)) {
                    isTrashHovered = hovering
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(isRowHovered ? 0.11 : 0.07))
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isRowHovered = hovering
            }
        }
    }
}

private struct CameraMirrorCardView: View {
    @ObservedObject private var cameraService = CameraMirrorService.shared
    let isMicMuted: Bool
    let isMicInUse: Bool
    let onClose: () -> Void

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(white: 0.10))

            switch cameraService.status {
            case .running:
                if let session = cameraService.activeSession {
                    CameraPreviewView(session: session)
                        .id(cameraService.sessionID)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            case .permissionDenied:
                VStack(spacing: 6) {
                    Image(systemName: "video.slash.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundColor(.orange)
                    Text("Camera Access Needed")
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Button(action: {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                            NSWorkspace.shared.open(url)
                        }
                    }) {
                        Text("Open Settings")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            case .noCamera:
                VStack(spacing: 4) {
                    Image(systemName: "camera.metering.unknown")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.55))
                    Text("No Camera Detected")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))
                }
            case .error(let msg):
                VStack(spacing: 4) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.orange)
                    Text(msg)
                        .font(.system(size: 10, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 14)
                }
            case .idle:
                VStack(spacing: 5) {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundColor(.white.opacity(0.65))
                    Text("Starting camera...")
                        .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.70))
                }
            }

            VStack {
                HStack {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(cameraService.status == .running ? Color(red: 0.18, green: 0.85, blue: 0.38) : Color.white.opacity(0.45))
                            .frame(width: 6, height: 6)
                        Text("MIRROR")
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                            .foregroundColor(.white)
                        if isMicInUse {
                            Circle()
                                .fill(isMicMuted ? Color(red: 0.90, green: 0.22, blue: 0.22) : Color.orange)
                                .frame(width: 5.5, height: 5.5)
                        }
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color(white: 0.12))
                    .clipShape(Capsule())

                    Spacer()

                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 20, height: 20)
                            .background(Color(white: 0.12))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
                .padding(7)

                Spacer()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 0.75)
        )
    }
}

private struct SyncedCalendarEventRowView: View {
    let event: SyncedCalendarEvent
    let displayTime: String
    let onJoin: (URL) -> Void

    @State private var isRowHovered = false

    private var accentColor: Color {
        Color(red: event.colorRGB.red, green: event.colorRGB.green, blue: event.colorRGB.blue)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(accentColor)
                .frame(width: 3, height: 22)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(event.title)
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text(displayTime)
                        .font(.system(size: 8, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundColor(.white.opacity(0.65))
                    Text("• \(event.calendarTitle)")
                        .font(.system(size: 8, weight: .medium, design: .rounded))
                        .foregroundColor(.white.opacity(0.45))
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            if let url = event.meetingURL {
                Button(action: { onJoin(url) }) {
                    HStack(spacing: 3) {
                        Image(systemName: "video.fill")
                            .font(.system(size: 8, weight: .bold))
                        Text("Join")
                            .font(.system(size: 8.5, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(Color(red: 0.0, green: 0.48, blue: 1.0))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(isRowHovered ? 0.11 : 0.07))
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                isRowHovered = hovering
            }
        }
    }
}

// Measured heights of synced lyric rows, keyed by line index.
private struct LyricRowHeightsKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

// MARK: - Isolated Native AppKit Scrubber Bar
private struct MusicScrubberView: View {
    @ObservedObject var state: IslandState
    @State private var isScrubbing = false
    @State private var scrubFraction: Double = 0

    private var validDuration: Double {
        let d = state.totalDurationSeconds
        return (d.isFinite && !d.isNaN && d > 0) ? d : 0
    }

    var body: some View {
        let displayCurrentTime: String = {
            if isScrubbing && validDuration > 0 {
                return state.formatTime(state.safeSeconds(scrubFraction * validDuration))
            }
            return state.currentTime
        }()
        let displayRemainingTime: String = {
            if isScrubbing && validDuration > 0 {
                let remSecs = max(0, validDuration - (scrubFraction * validDuration))
                return "-\(state.formatTime(state.safeSeconds(remSecs)))"
            }
            return state.remainingTime
        }()

        HStack(spacing: 8) {
            Text(displayCurrentTime)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white.opacity(0.65))
                .frame(minWidth: 34, alignment: .leading)

            ScrubberTrackView(
                isPlaying: state.isPlaying,
                duration: validDuration,
                trackToken: state.currentTrackToken,
                fractionProvider: { state.livePlaybackFraction(at: Date()) },
                onScrubChanged: { pct in
                    scrubFraction = pct
                    if !isScrubbing { isScrubbing = true }
                },
                onScrubEnded: { pct in
                    scrubFraction = pct
                    if validDuration > 0 {
                        state.seekTo(pct * validDuration)
                    }
                    isScrubbing = false
                },
                onScrubCancelled: {
                    isScrubbing = false
                }
            )
            .frame(height: 24)

            Text(displayRemainingTime)
                .font(.system(size: 11.5, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white.opacity(0.65))
                .frame(minWidth: 38, alignment: .trailing)
        }
        .padding(.horizontal, 4)
        .onDisappear { isScrubbing = false }
        .onChange(of: state.currentTrackToken) { _ in isScrubbing = false }
    }
}

private struct ScrubberTrackView: NSViewRepresentable {
    let isPlaying: Bool
    let duration: Double
    let trackToken: String
    let fractionProvider: () -> Double
    let onScrubChanged: (Double) -> Void
    let onScrubEnded: (Double) -> Void
    let onScrubCancelled: () -> Void

    func makeNSView(context: Context) -> ScrubberTrackNSView {
        ScrubberTrackNSView()
    }

    func updateNSView(_ nsView: ScrubberTrackNSView, context: Context) {
        nsView.isPlaying = isPlaying
        nsView.duration = duration
        nsView.fractionProvider = fractionProvider
        nsView.onScrubChanged = onScrubChanged
        nsView.onScrubEnded = onScrubEnded
        nsView.onScrubCancelled = onScrubCancelled
        nsView.handleTrackChange(trackToken)
        nsView.syncTimer()
        if !nsView.isScrubbing {
            nsView.needsDisplay = true
        }
    }
}

private final class ScrubberTrackNSView: NSView {
    override var isOpaque: Bool { false }
    override var mouseDownCanMoveWindow: Bool { false }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    var isPlaying = false
    var duration: Double = 0
    private var lastTrackToken = ""
    private(set) var isScrubbing = false
    private var scrubFraction: Double = 0
    private var barHeight: CGFloat = 5.5
    private var tickTimer: Timer?

    var fractionProvider: (() -> Double)?
    var onScrubChanged: ((Double) -> Void)?
    var onScrubEnded: ((Double) -> Void)?
    var onScrubCancelled: (() -> Void)?

    func handleTrackChange(_ token: String) {
        guard token != lastTrackToken else { return }
        lastTrackToken = token
        if isScrubbing {
            isScrubbing = false
            syncTimer()
            DispatchQueue.main.async { [weak self] in
                self?.onScrubCancelled?()
            }
        }
    }

    private func fraction(for event: NSEvent) -> Double? {
        guard bounds.width > 0, duration > 0 else { return nil }
        let x = convert(event.locationInWindow, from: nil).x
        return max(0, min(1, Double(x / bounds.width)))
    }

    override func mouseDown(with event: NSEvent) {
        guard let p = fraction(for: event) else { return }
        isScrubbing = true
        scrubFraction = p
        needsDisplay = true
        syncTimer()
        onScrubChanged?(p)
    }

    override func mouseDragged(with event: NSEvent) {
        guard isScrubbing, let p = fraction(for: event) else { return }
        scrubFraction = p
        needsDisplay = true
        onScrubChanged?(p)
    }

    override func mouseUp(with event: NSEvent) {
        guard isScrubbing else { return }
        let p = fraction(for: event) ?? scrubFraction
        isScrubbing = false
        scrubFraction = p
        onScrubEnded?(p)
        needsDisplay = true
        syncTimer()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard bounds.width > 0, bounds.height > 0 else { return }
        let h = min(bounds.height, barHeight)
        let y = (bounds.height - h) / 2.0
        let trackRect = NSRect(x: 0, y: y, width: bounds.width, height: h)
        let radius = h / 2.0

        NSGraphicsContext.current?.saveGraphicsState()
        let trackPath = NSBezierPath(roundedRect: trackRect, xRadius: radius, yRadius: radius)
        trackPath.addClip()
        NSColor.white.withAlphaComponent(0.20).setFill()
        trackRect.fill()

        let frac = max(0, min(1, isScrubbing ? scrubFraction : (fractionProvider?() ?? 0)))
        let fillW = bounds.width * CGFloat(frac)
        if fillW > 0 {
            let fillRect = NSRect(x: 0, y: y, width: fillW, height: h)
            NSColor.white.withAlphaComponent(0.70).setFill()
            NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius).fill()
        }
        NSGraphicsContext.current?.restoreGraphicsState()
    }

    func syncTimer() {
        let targetHeight: CGFloat = isScrubbing ? 9.5 : 5.5
        let needsHeightAnim = abs(barHeight - targetHeight) >= 0.05
        let needsTick = window != nil && (needsHeightAnim || (isPlaying && !isScrubbing))
        if needsTick {
            if tickTimer == nil {
                let timer = Timer(timeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
                    self?.stepFrame()
                }
                RunLoop.main.add(timer, forMode: .common)
                tickTimer = timer
            }
        } else {
            tickTimer?.invalidate()
            tickTimer = nil
        }
    }

    private func stepFrame() {
        let targetHeight: CGFloat = isScrubbing ? 9.5 : 5.5
        if abs(barHeight - targetHeight) >= 0.05 {
            barHeight += (targetHeight - barHeight) * 0.40
        } else {
            barHeight = targetHeight
        }
        needsDisplay = true
        syncTimer()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            tickTimer?.invalidate()
            tickTimer = nil
            barHeight = 5.5
            if isScrubbing {
                isScrubbing = false
                DispatchQueue.main.async { [weak self] in
                    self?.onScrubCancelled?()
                }
            }
        } else {
            syncTimer()
            needsDisplay = true
        }
    }

    deinit {
        tickTimer?.invalidate()
    }
}
