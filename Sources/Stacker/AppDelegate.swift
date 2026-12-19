import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    static weak var shared: AppDelegate?

    private var statusItem: NSStatusItem!
    private var panel: FloatingGamePanel!
    private let engine = GameEngine()
    private var keyMonitor: Any?
    private var globalClickMonitor: Any?
    private var globalKeyMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        setupMainMenu()
        setupStatusItem()
        setupPanel()
        setupKeyMonitor()

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            self.showPanel()
        }
        UpdateManager.shared.checkOnLaunch()
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        // App Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Hide Stacker", action: #selector(hidePanel), keyEquivalent: "w")
        appMenu.addItem(withTitle: "Quit Stacker", action: #selector(quitApp), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        // Edit Menu (Essential for TextField Cut, Copy, Paste, Select All, Undo)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)

        NSApp.mainMenu = mainMenu
    }

    func applicationWillTerminate(_ notification: Notification) {
        engine.endShowcaseModeIfNeeded()
        engine.saveCurrentState()
        ScoreHistoryManager.shared.save()
    }

    func applicationDidResignActive(_ notification: Notification) {
        engine.autoPause()
    }

    // MARK: - Menu Bar Setup
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = createTetrisMenuBarIcon()
            button.imagePosition = .imageOnly
            button.toolTip = "Stacker - Falling Tetra Blocks"
            button.target = self
            button.action = #selector(handleStatusItemClick(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            showContextMenu()
        } else {
            togglePanel()
        }
    }

    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Toggle Stacker", action: #selector(togglePanel), keyEquivalent: "t"))

        if StudyLockManager.shared.isLocked {
            let lockItem = NSMenuItem(title: "🔒 Study Lock: \(StudyLockManager.shared.formattedRemainingTime)", action: nil, keyEquivalent: "")
            lockItem.isEnabled = false
            menu.addItem(lockItem)
        } else {
            menu.addItem(NSMenuItem(title: "🔒 Study Lock...", action: #selector(openStudyLock), keyEquivalent: "l"))
            let nudgeItem = NSMenuItem(title: "🔔 Break Guard (Nudge on Clear)", action: #selector(toggleBreakNudgeMenu), keyEquivalent: "n")
            nudgeItem.state = StudyLockManager.shared.isBreakNudgeEnabled ? .on : .off
            menu.addItem(nudgeItem)
            menu.addItem(NSMenuItem(title: "Restart Game", action: #selector(restartGame), keyEquivalent: ""))
        }

        menu.addItem(NSMenuItem.separator())
        if case .readyToInstall(let ver, _) = UpdateManager.shared.state {
            menu.addItem(NSMenuItem(title: "⬆ Install Update v\(ver) & Relaunch", action: #selector(installUpdateNow), keyEquivalent: ""))
        } else {
            menu.addItem(NSMenuItem(title: "Check for Updates… (v\(UpdateManager.shared.currentVersion))", action: #selector(checkForUpdatesMenu), keyEquivalent: ""))
        }
        menu.addItem(NSMenuItem(title: "Quit Stacker", action: #selector(quitApp), keyEquivalent: "q"))
        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        DispatchQueue.main.async {
            self.statusItem.menu = nil
        }
    }

    @objc private func openStudyLock() {
        engine.activeModalTab = .focusLock
        engine.showHistory = true
        if !panel.isVisible {
            showPanel()
        }
    }

    @objc private func toggleBreakNudgeMenu() {
        StudyLockManager.shared.toggleBreakNudge(engine: engine)
    }

    @objc private func restartGame() {
        engine.startNewGame()
        if !panel.isVisible {
            showPanel()
        }
    }

    @objc private func checkForUpdatesMenu() {
        UpdateManager.shared.checkForUpdates(userInitiated: true)
    }

    @objc private func installUpdateNow() {
        UpdateManager.shared.installStagedUpdateAndRelaunch()
    }

    func persistStateBeforeTermination() {
        engine.endShowcaseModeIfNeeded()
        engine.saveCurrentState()
        ScoreHistoryManager.shared.saveAndWait()
    }

    @objc func quitApp() {
        persistStateBeforeTermination()
        UpdateManager.shared.applyStagedUpdateOnQuitIfReady()
        NSApp.terminate(nil)
    }

final class ClickableHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }

    override var safeAreaInsets: NSEdgeInsets {
        NSEdgeInsets()
    }
}

    // MARK: - Floating Panel Setup
    private func setupPanel() {
        let width = GameConfig.gameWidth
        let height = GameConfig.totalHeight
        let rect = NSRect(x: 0, y: 0, width: width, height: height)

        panel = FloatingGamePanel(contentRect: rect)
        panel.alphaValue = CGFloat(WindowManager.shared.paneOpacity)

        let hostingView = ClickableHostingView(rootView: GameView(engine: engine))
        if #available(macOS 13.3, *) {
            hostingView.safeAreaRegions = []
        }
        hostingView.frame = rect
        panel.contentView = hostingView

        NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: panel,
            queue: .main
        ) { [weak self] _ in
            self?.hidePanel()
        }
    }

    private func setupGlobalMonitors() {
        removeGlobalMonitors()

        // 1. Global click monitor to automatically close the app when clicking outside
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            guard let self = self, self.panel.isVisible else { return }
            let mouseLocation = NSEvent.mouseLocation

            // If user clicked the menu bar icon itself, let handleStatusItemClick handle the toggle
            if let button = self.statusItem.button,
               let buttonWindow = button.window,
               buttonWindow.frame.contains(mouseLocation) {
                return
            }

            if !self.panel.frame.contains(mouseLocation) {
                DispatchQueue.main.async {
                    self.hidePanel()
                }
            }
        }

        // 2. Global Escape key monitor: hitting Escape ANYWHERE closes Stacker immediately without clicking inside first!
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            guard let self = self, self.panel.isVisible else { return }
            if event.keyCode == 53 { // Escape
                DispatchQueue.main.async {
                    self.hidePanel()
                }
            }
        }
    }

    private func removeGlobalMonitors() {
        if let m = globalClickMonitor {
            NSEvent.removeMonitor(m)
            globalClickMonitor = nil
        }
        if let m = globalKeyMonitor {
            NSEvent.removeMonitor(m)
            globalKeyMonitor = nil
        }
    }

    @objc func togglePanel() {
        if panel.isVisible {
            hidePanel()
        } else {
            showPanel()
        }
    }

    // Always auto-open in the top right corner of the screen
    func showPanel() {
        if let screen = NSScreen.main ?? NSScreen.screens.first {
            let panelWidth = GameConfig.gameWidth
            let panelHeight = GameConfig.totalHeight
            let margin: CGFloat = 12.0

            let x = screen.visibleFrame.maxX - panelWidth - margin
            let y = screen.visibleFrame.maxY - panelHeight - margin

            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }

        panel.makeKeyAndOrderFront(nil)
        WindowManager.shared.isPanelVisible = true
        NSApp.activate(ignoringOtherApps: true)

        if !engine.isPaused && !engine.isDead && !StudyLockManager.shared.isLocked {
            engine.startLoop()
        }
        setupGlobalMonitors()
    }

    @objc func hidePanel() {
        engine.previewingTheme = nil
        engine.autoPause()
        engine.stopLoop()
        WindowManager.shared.isPanelVisible = false
        panel.orderOut(nil)
        removeGlobalMonitors()
    }

    func activateAndMakeKey() {
        WindowManager.shared.isPanelVisible = true
        panel?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func updatePanelOpacity(_ opacity: Double) {
        panel?.alphaValue = CGFloat(max(0.3, min(1.0, opacity)))
    }

    // MARK: - Keyboard Monitoring with Key Hold Support
    private func setupKeyMonitor() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            guard let self = self, self.panel.isVisible else { return event }

            let isDown = event.type == .keyDown

            // 1. If Emergency Unlock sheet is open, prioritize text entry and dialog controls:
            if StudyLockManager.shared.showEmergencyUnlock {
                if event.modifierFlags.contains(.command) {
                    let key = event.charactersIgnoringModifiers?.lowercased()
                    if key == "w" {
                        if isDown { self.hidePanel() }
                        return nil
                    } else if key == "q" {
                        if isDown { self.quitApp() }
                        return nil
                    }
                    // Pass standard edit commands (⌘V, ⌘C, ⌘A, ⌘X, ⌘Z) to the active TextField
                    return event
                }

                // Escape: Cancel emergency unlock
                if event.keyCode == 53 {
                    if isDown {
                        StudyLockManager.shared.showEmergencyUnlock = false
                        StudyLockManager.shared.typedPhrase = ""
                        StudyLockManager.shared.unlockError = false
                    }
                    return nil
                }

                // Enter / Return: Submit emergency unlock
                if event.keyCode == 36 {
                    if isDown {
                        if StudyLockManager.shared.emergencyUnlock(typedPhrase: StudyLockManager.shared.typedPhrase) {
                            StudyLockManager.shared.showEmergencyUnlock = false
                            StudyLockManager.shared.typedPhrase = ""
                            StudyLockManager.shared.unlockError = false
                        } else {
                            StudyLockManager.shared.unlockError = true
                        }
                    }
                    return nil
                }

                // Forward all typing keys (letters, numbers, space, backspace, delete, arrows) to TextField
                return event
            }

            // Command shortcuts: ⌘W closes window, ⌘Q quits app, ⌘R prevented from resetting score
            if event.modifierFlags.contains(.command) {
                if isDown {
                    switch event.charactersIgnoringModifiers?.lowercased() {
                    case "w":
                        self.hidePanel()
                    case "q":
                        self.quitApp()
                    case "r":
                        // Explicitly ignore ⌘R so it does not reset the score or game
                        break
                    default:
                        break
                    }
                }
                return nil
            }

            // If study lock is active, ignore all game inputs! Allow only Escape (53) to hide window
            if StudyLockManager.shared.isLocked {
                if event.keyCode == 53 && isDown {
                    self.hidePanel()
                }
                return nil
            }

            // While previewing a theme fullscreen, Escape returns cleanly to Themes tab
            if self.engine.previewingTheme != nil {
                if event.keyCode == 53 && isDown {
                    self.engine.previewingTheme = nil
                }
                return nil
            }

            // Toggle stealth auto-play showcase mode with Backtick (`) / Tilde (~)
            let isShowcaseHotkey = event.keyCode == 50
                || event.charactersIgnoringModifiers == "`"
                || event.charactersIgnoringModifiers == "~"
            if isShowcaseHotkey {
                if isDown && !event.isARepeat && !self.engine.showHistory {
                    self.engine.toggleShowcaseMode()
                }
                return nil
            }

            // While showcase auto-play is active, Esc or '1' stops auto-play; manual movement inputs are swallowed
            if self.engine.isShowcaseActive {
                switch event.keyCode {
                case 18, 53: // '1' or Escape: stop auto-play and return directly to live gameplay
                    if isDown && !event.isARepeat {
                        self.engine.endShowcaseModeIfNeeded(resumeIfAlive: true)
                    }
                    return nil
                case 33, 27: // Opacity down
                    if isDown {
                        WindowManager.shared.adjust(by: -0.05)
                    }
                    return nil
                case 30, 24: // Opacity up
                    if isDown {
                        WindowManager.shared.adjust(by: 0.05)
                    }
                    return nil
                case 49, 15: // Spacebar / R: restart showcase game only if dead
                    if isDown && !event.isARepeat && self.engine.isDead {
                        self.engine.startNewShowcaseGame()
                    }
                    return nil
                default:
                    return nil
                }
            }

            // Ignore gameplay hotkeys while a modal sheet (Scores, Stats, Study Lock) is open
            if self.engine.showHistory {
                if isDown && event.keyCode == 53 {
                    self.hidePanel()
                }
                return nil
            }

            switch event.keyCode {
            // 'N' (45): Toggle Clean-Board Break Guard mode
            case 45:
                if isDown && !event.isARepeat {
                    StudyLockManager.shared.toggleBreakNudge(engine: self.engine)
                }
                return nil
            // Left Arrow (123) / 'A' (0): Hold to move continuously
            case 123, 0:
                if !event.isARepeat {
                    self.engine.setLeftHeld(isDown)
                }
                return nil

            // Right Arrow (124) / 'D' (2): Hold to move continuously
            case 124, 2:
                if !event.isARepeat {
                    self.engine.setRightHeld(isDown)
                }
                return nil

            // Down Arrow (125) / 'S' (1): Soft Drop (same smooth speed as horizontal move!)
            case 125, 1:
                if !event.isARepeat {
                    self.engine.setSoftDropping(isDown)
                }
                return nil

            // Up Arrow (126) / 'W' (13) / 'E' (14): Rotate Clockwise
            case 126, 13, 14:
                if isDown && !event.isARepeat {
                    self.engine.rotate(dir: 1)
                }
                return nil

            // 'Q' (12): Rotate Counter-Clockwise
            case 12:
                if isDown && !event.isARepeat {
                    self.engine.rotate(dir: -1)
                }
                return nil

            // Spacebar (49): Unpause when paused, restart when dead, hard drop while playing!
            case 49:
                if isDown && !event.isARepeat {
                    if self.engine.isDead {
                        self.engine.startNewGame()
                    } else if self.engine.isPaused {
                        self.engine.unpause()
                    } else {
                        self.engine.hardDrop()
                    }
                }
                return nil

            // 'P' (35): Toggle Pause
            case 35:
                if isDown {
                    self.engine.togglePause()
                }
                return nil

            // 'R' (15): Restart game only after dying (preserves active score during gameplay)
            case 15:
                if isDown && self.engine.isDead {
                    self.engine.startNewGame()
                }
                return nil

            // Escape (53): Close / Hide Panel
            case 53:
                if isDown {
                    self.hidePanel()
                }
                return nil

            // '[' (33) / '-' (27): Quick transparency adjustment down (more see-through)
            case 33, 27:
                if isDown {
                    WindowManager.shared.adjust(by: -0.05)
                }
                return nil

            // ']' (30) / '=' (24): Quick transparency adjustment up (more solid)
            case 30, 24:
                if isDown {
                    WindowManager.shared.adjust(by: 0.05)
                }
                return nil

            default:
                if isDown && self.engine.isDead {
                    self.engine.startNewGame()
                    return nil
                }
                return event
            }
        }
    }

    // MARK: - Tetris Menu Bar Icon
    private func createTetrisMenuBarIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }

            let blockSize: CGFloat = 4.5
            let spacing: CGFloat = 1.0
            let startX: CGFloat = (size.width - (blockSize * 3 + spacing * 2)) / 2
            let startY: CGFloat = (size.height - (blockSize * 2 + spacing)) / 2

            context.setFillColor(NSColor.black.cgColor)

            // Top 3 blocks
            for i in 0..<3 {
                let x = startX + CGFloat(i) * (blockSize + spacing)
                let y = startY + blockSize + spacing
                let blockRect = CGRect(x: x, y: y, width: blockSize, height: blockSize)
                context.fill(blockRect)
            }

            // Bottom center block
            let centerX = startX + 1 * (blockSize + spacing)
            let centerY = startY
            let centerRect = CGRect(x: centerX, y: centerY, width: blockSize, height: blockSize)
            context.fill(centerRect)

            return true
        }

        image.isTemplate = true
        return image
    }
}
