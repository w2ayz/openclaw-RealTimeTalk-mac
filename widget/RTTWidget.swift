// RTTWidget — always-on-top floating panel for RealTimeTalk.
// Hosts the daemon's /widget page in a WKWebView. Build: ./build.sh
// Daemon URL: --url <url>, else $RTT_WIDGET_URL, else http://127.0.0.1:19000/widget
import Cocoa
import WebKit
import Carbon.HIToolbox

let defaultExpanded = NSSize(width: 340, height: 190)
let minExpanded = NSSize(width: 260, height: 120)
let collapsedSize = NSSize(width: 340, height: 38)

func widgetURL() -> URL {
    let args = CommandLine.arguments
    if let i = args.firstIndex(of: "--url"), i + 1 < args.count, let u = URL(string: args[i + 1]) { return u }
    if let e = ProcessInfo.processInfo.environment["RTT_WIDGET_URL"], let u = URL(string: e) { return u }
    return URL(string: "http://127.0.0.1:19000/widget")!
}

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class App: NSObject, NSApplicationDelegate, WKScriptMessageHandler, WKNavigationDelegate, NSWindowDelegate {
    var panel: FloatingPanel!
    var web: WKWebView!
    var item: NSStatusItem!
    var retry: Timer?
    let url = widgetURL()
    let defaults = UserDefaults.standard
    var expandedSize = defaultExpanded

    func applicationDidFinishLaunching(_ n: Notification) {
        // One widget only (launchd copy + a hand-launched copy would double up).
        if let id = Bundle.main.bundleIdentifier,
           NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 {
            NSApp.terminate(nil); return
        }
        if defaults.double(forKey: "expW") > 0 {
            expandedSize = NSSize(width: max(minExpanded.width, defaults.double(forKey: "expW")),
                                  height: max(minExpanded.height, defaults.double(forKey: "expH")))
        }
        let collapsed = defaults.bool(forKey: "collapsed")
        let size = collapsed ? NSSize(width: expandedSize.width, height: collapsedSize.height) : expandedSize
        panel = FloatingPanel(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.borderless, .nonactivatingPanel],
                              backing: .buffered, defer: false)
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.delegate = self

        let cfg = WKWebViewConfiguration()
        cfg.userContentController.add(self, name: "rtt")
        web = WKWebView(frame: NSRect(origin: .zero, size: size), configuration: cfg)
        web.setValue(false, forKey: "drawsBackground")
        web.navigationDelegate = self
        web.wantsLayer = true
        web.layer?.cornerRadius = 12
        web.layer?.masksToBounds = true
        web.autoresizingMask = [.width, .height]
        panel.contentView = web

        if let s = defaults.string(forKey: "frame") {
            // Saved frame may be from the other (collapsed/expanded) size: keep its top edge.
            let saved = NSRectFromString(s)
            panel.setFrame(NSRect(x: saved.minX, y: saved.maxY - size.height,
                                  width: size.width, height: size.height), display: false)
        } else { placeDefault() }
        clampOnScreen()
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [weak self] _ in self?.clampOnScreen() }
        panel.orderFrontRegardless()
        load()
        setupStatusItem()
        registerHotKey()
    }

    func placeDefault() {
        guard let scr = NSScreen.main else { return }
        panel.setFrameOrigin(NSPoint(x: scr.visibleFrame.maxX - panel.frame.width - 16,
                                     y: scr.visibleFrame.maxY - panel.frame.height - 16))
    }

    // After a reboot / display change the saved spot may no longer exist (unplugged monitor).
    // If too little of the window is on any screen, pull it back onto the main one.
    func clampOnScreen() {
        let f = panel.frame
        let ok = NSScreen.screens.contains { scr in
            let i = f.intersection(scr.visibleFrame)
            return !i.isNull && i.width >= min(f.width, 120) && i.height >= min(f.height, 30)
        }
        if !ok { placeDefault(); defaults.set(NSStringFromRect(panel.frame), forKey: "frame") }
    }

    func load() { web.load(URLRequest(url: url, timeoutInterval: 5)) }

    // Daemon down at launch -> keep retrying; once the page loads it polls on its own.
    func webView(_ w: WKWebView, didFailProvisionalNavigation n: WKNavigation!, withError e: Error) { scheduleRetry() }
    func webView(_ w: WKWebView, didFail n: WKNavigation!, withError e: Error) { scheduleRetry() }
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) { retry?.invalidate(); retry = nil }
    func scheduleRetry() {
        guard retry == nil else { return }
        retry = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in self?.load() }
    }

    // Page tells us when it collapses/expands; keep the top edge fixed.
    func userContentController(_ c: WKUserContentController, didReceive m: WKScriptMessage) {
        guard let d = m.body as? [String: Any] else { return }
        if d["drag"] != nil {
            if let ev = NSApp.currentEvent { panel.performDrag(with: ev) }
            return
        }
        if let r = d["resize"] as? [String: Any], let w = r["w"] as? Double, let h = r["h"] as? Double {
            let vis = (panel.screen ?? NSScreen.main)?.visibleFrame ?? .infinite
            expandedSize = NSSize(width: min(max(w, minExpanded.width), vis.width),
                                  height: min(max(h, minExpanded.height), vis.height))
            defaults.set(expandedSize.width, forKey: "expW")
            defaults.set(expandedSize.height, forKey: "expH")
            var f = panel.frame
            f.origin.y += f.height - expandedSize.height   // keep the top edge fixed
            f.size = expandedSize
            panel.setFrame(f, display: true)
            return
        }
        guard let col = d["collapsed"] as? Bool else { return }
        defaults.set(col, forKey: "collapsed")
        let size = col ? NSSize(width: expandedSize.width, height: collapsedSize.height) : expandedSize
        var f = panel.frame
        f.origin.y += f.height - size.height
        f.size = size
        panel.setFrame(f, display: true, animate: true)
    }

    func windowDidMove(_ n: Notification) { defaults.set(NSStringFromRect(panel.frame), forKey: "frame") }

    func toggle() {
        if panel.isVisible { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    func setupStatusItem() {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "RTT"
        let m = NSMenu()
        m.addItem(withTitle: "Show / Hide  (⌃⌥R)", action: #selector(menuToggle), keyEquivalent: "").target = self
        m.addItem(withTitle: "Open Full Portal", action: #selector(openPortal), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Quit RTT Widget", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = m
    }
    @objc func menuToggle() { toggle() }
    @objc func openPortal() {
        var c = URLComponents(url: url, resolvingAgainstBaseURL: false)!
        c.path = "/log"
        if let u = c.url { NSWorkspace.shared.open(u) }
    }

    // Ctrl+Opt+R. Carbon hotkeys need no Accessibility permission.
    func registerHotKey() {
        var ref: EventHotKeyRef?
        let id = EventHotKeyID(signature: OSType(0x52545457), id: 1)  // 'RTTW'
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, ud in
            Unmanaged<App>.fromOpaque(ud!).takeUnretainedValue().toggle()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        RegisterEventHotKey(UInt32(kVK_ANSI_R), UInt32(controlKey | optionKey), id,
                            GetApplicationEventTarget(), 0, &ref)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)   // no Dock icon
let delegate = App()
app.delegate = delegate
app.run()
