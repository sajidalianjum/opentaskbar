import AppKit

// Background of the Droplet style: live system glass, so windows behind the bar show through,
// using only the public material: clear glass with a 20% tint, dark or light with the theme.
// Before macOS 26 there is no system glass: a dark fill.
final class DropletSurfaceView: NSView {
    static let cornerRadius: CGFloat = 18

    // Reduce Transparency: an opaque bar instead of the glass.
    var isOpaqueFallback = false {
        didSet { updateFill() }
    }

    // Custom theme colour; nil follows the effective appearance (black when dark, white when light).
    var customTint: NSColor? {
        didSet { updateFill() }
    }

    private var glass: NSView?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = Self.cornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        if #available(macOS 26.0, *) {
            let glass = NSGlassEffectView()
            glass.cornerRadius = Self.cornerRadius
            if #available(macOS 27.0, *) { glass.effectIsInteractive = false }
            glass.style = .clear
            glass.translatesAutoresizingMaskIntoConstraints = false
            addSubview(glass)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
            self.glass = glass
        }
        updateFill()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // Purely decorative: clicks on the bar's empty area go to the taskbar, not the glass.
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateFill()
    }

    // Recomputed whenever the theme or the system appearance changes.
    func updateFill() {
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let base = customTint ?? (isDark ? NSColor.black : NSColor.white)
        if #available(macOS 26.0, *), let glass = glass as? NSGlassEffectView {
            glass.tintColor = base.withAlphaComponent(0.20)
        }
        glass?.isHidden = isOpaqueFallback
        layer?.backgroundColor = isOpaqueFallback ? base.cgColor
            : (glass == nil ? base.withAlphaComponent(0.55).cgColor : nil)
    }
}
