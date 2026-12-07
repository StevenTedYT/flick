import AppKit

/// Translucent snap preview drawn while a gesture is in progress.
final class OverlayController {
    static let shared = OverlayController()

    private lazy var panel: NSPanel = {
        let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                            backing: .buffered, defer: true)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = overlayView
        return panel
    }()

    private let overlayView = OverlayView()
    private var isVisible = false

    func show(_ plan: ActionPlan) {
        overlayView.configure(title: plan.title, symbol: plan.symbol, destructive: plan.isDestructive)
        let frame = cocoaFrame(for: plan)

        if isVisible {
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.14
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(frame, display: true)
                panel.animator().alphaValue = 1
            }
        } else {
            isVisible = true
            panel.setFrame(frame, display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                panel.animator().alphaValue = 1
            }
        }
    }

    func hide() {
        guard isVisible else { return }
        isVisible = false
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            guard let self, !self.isVisible else { return }
            self.panel.orderOut(nil)
        })
    }

    private func cocoaFrame(for plan: ActionPlan) -> CGRect {
        if let preview = plan.preview {
            return Screens.flip(preview).insetBy(dx: 6, dy: 6)
        }
        // No geometry (e.g. quitting from the Dock): small HUD centered on the cursor's screen.
        let screen = NSScreen.screens.first { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) } ?? NSScreen.main
        let bounds = screen?.frame ?? .zero
        let size = CGSize(width: 220, height: 140)
        return CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                      width: size.width, height: size.height)
    }
}

private final class OverlayView: NSView {
    private let icon = NSImageView()
    private let label = NSTextField(labelWithString: "")
    private let stack = NSStackView()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.borderWidth = 2

        icon.symbolConfiguration = .init(pointSize: 34, weight: .semibold)
        label.font = .systemFont(ofSize: 15, weight: .semibold)
        label.alignment = .center

        stack.orientation = .vertical
        stack.spacing = 8
        stack.addArrangedSubview(icon)
        stack.addArrangedSubview(label)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    func configure(title: String, symbol: String, destructive: Bool) {
        let tint: NSColor = destructive ? .systemRed : .controlAccentColor
        layer?.backgroundColor = tint.withAlphaComponent(0.22).cgColor
        layer?.borderColor = tint.withAlphaComponent(0.85).cgColor
        icon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        icon.contentTintColor = .white
        label.stringValue = title
        label.textColor = .white
        label.shadow = {
            let shadow = NSShadow()
            shadow.shadowBlurRadius = 4
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.5)
            return shadow
        }()
    }
}
