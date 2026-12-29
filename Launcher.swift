import AppKit
import Carbon.HIToolbox
import ServiceManagement

private let accent = NSColor(srgbRed: 0.44, green: 0.78, blue: 1, alpha: 1)

private func label(_ text: String, _ size: CGFloat, _ color: NSColor, _ weight: NSFont.Weight = .regular) -> NSTextField {
    let field = NSTextField(labelWithString: text)
    field.font = .systemFont(ofSize: size, weight: weight)
    field.textColor = color
    field.lineBreakMode = .byTruncatingMiddle
    return field
}

private func symbol(_ name: String, size: CGFloat, color: NSColor) -> NSImageView {
    let view = NSImageView()
    view.image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
    view.symbolConfiguration = .init(pointSize: size, weight: .medium)
    view.contentTintColor = color
    return view
}

final class Panel: NSPanel {
    override var canBecomeKey: Bool { true }
    var recordKey: ((NSEvent) -> Void)?
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, let recordKey {
            if !event.isARepeat { recordKey(event) }
            return
        }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
           let key = event.charactersIgnoringModifiers,
           let action = ["a": "selectAll:", "c": "copy:", "v": "paste:", "x": "cut:", "z": "undo:"][key] {
            return NSApp.sendAction(Selector(action), to: nil, from: self)
        }
        return super.performKeyEquivalent(with: event)
    }
}

private final class Row: NSTableCellView {
    let name = label("", 15, .labelColor, .medium)
    let path = label("", 12, .secondaryLabelColor)
    let tagText = label("", 11, .secondaryLabelColor)
    let folder = symbol("folder.fill", size: 20, color: accent)
    let remove = NSButton()
    let arrow = symbol("return", size: 13, color: accent)
    override init(frame: NSRect) {
        super.init(frame: frame)
        remove.isBordered = false
        remove.image = NSImage(systemSymbolName: "trash", accessibilityDescription: "移除失效记录")
        remove.toolTip = "仅从启动器移除，不删除文件或修改 IDE 历史"
        remove.contentTintColor = .systemOrange
        remove.frame = NSRect(x: 581, y: 13, width: 30, height: 28)
        for v in [folder, name, path, tagText, arrow, remove] { addSubview(v) }
        wantsLayer = true
        layer?.cornerRadius = 10
        tagText.alignment = .right
        name.frame = NSRect(x: 54, y: 27, width: 455, height: 20)
        path.frame = NSRect(x: 54, y: 9, width: 480, height: 16)
        folder.frame = NSRect(x: 11, y: 12, width: 34, height: 30)
        tagText.frame = NSRect(x: 503, y: 23, width: 76, height: 17)
        arrow.frame = NSRect(x: 584, y: 16, width: 26, height: 22)
    }
    required init?(coder: NSCoder) { fatalError() }

    func display(_ project: Project, selected: Bool) {
        name.stringValue = project.name
        path.stringValue = project.shortPath
        name.textColor = project.exists ? .labelColor : .secondaryLabelColor
        folder.contentTintColor = project.exists ? accent : .tertiaryLabelColor
        tagText.stringValue = project.exists ? (project.visit.time > 0 ? "最近打开" : "") : "路径失效"
        tagText.textColor = project.exists ? .secondaryLabelColor : .systemOrange
        remove.isHidden = project.exists
        remove.setAccessibilityLabel("移除失效记录 " + project.name)
        arrow.isHidden = !selected || !project.exists
        layer?.backgroundColor = selected ? NSColor(srgbRed: 0.18, green: 0.38, blue: 0.60, alpha: 0.56).cgColor : nil
    }
}

struct Shortcut: Codable {
    let code: UInt32
    let modifiers: UInt32
    let key: String

    static let standard = Shortcut(code: UInt32(kVK_ANSI_Y), modifiers: UInt32(shiftKey | cmdKey), key: "Y")
    static let flags: [(NSEvent.ModifierFlags, Int, String)] = [
        (.control, controlKey, "⌃"), (.option, optionKey, "⌥"), (.shift, shiftKey, "⇧"), (.command, cmdKey, "⌘")
    ]

    var title: String {
        Self.flags.filter { modifiers & UInt32($0.1) != 0 }.map { $0.2 }.joined() + key
    }

    static func recorded(_ event: NSEvent) -> Shortcut? {
        let flags = event.modifierFlags
        guard !flags.intersection([.control, .command, .option]).isEmpty else { return nil }
        let mods = Self.flags.reduce(0) { flags.contains($1.0) ? $0 | $1.1 : $0 }
        let special = [kVK_Space: "空格", kVK_LeftArrow: "←", kVK_RightArrow: "→",
                       kVK_UpArrow: "↑", kVK_DownArrow: "↓"]
        let key = special[Int(event.keyCode)] ?? event.characters(byApplyingModifiers: [])?.uppercased()
        guard let key, !key.isEmpty, key.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && $0.value < 0xF700 }) else { return nil }
        return Shortcut(code: UInt32(event.keyCode), modifiers: UInt32(mods), key: key)
    }
}

final class Launcher: NSObject, NSApplicationDelegate, NSWindowDelegate, NSTextFieldDelegate, NSTableViewDataSource, NSTableViewDelegate {
    private let panel = Panel(contentRect: NSRect(x: 0, y: 0, width: 640, height: 490),
                              styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private let search = NSTextField()
    private let table = NSTableView()
    private let counter = label("正在读取项目…", 12, .secondaryLabelColor)
    private let empty = label("没有匹配的项目", 15, .secondaryLabelColor)
    private let status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let catalog = Catalog()
    private let queue = DispatchQueue(label: "local.openidea.launcher.catalog", qos: .userInitiated)
    private var all: [Project] = []
    private var results: [Project] = []
    private var hotKey: EventHotKeyRef?
    private var shortcut = Shortcut.standard
    private let searchItem = NSMenuItem(title: "搜索项目", action: #selector(showPanel), keyEquivalent: "")
    private let shortcutButton = NSButton(title: "", target: nil, action: #selector(editShortcut))
    private let searchContent = NSView(frame: NSRect(x: 0, y: 0, width: 640, height: 490))
    private var editingShortcut: Bool { panel.recordKey != nil }
    private var candidate = Shortcut.standard
    private let preview = label("", 32, .labelColor, .medium)
    private let instruction = label("", 14, .secondaryLabelColor)
    private let save = NSButton(title: "保存", target: nil, action: #selector(saveShortcut))
    private var roots = UserDefaults.standard.stringArray(forKey: "scanRoots") ?? []
    private let foldersMenu = NSMenu()
    private var refreshing = false
    private var pendingRefresh = false
    private var storageIssue: String?
    private let login = NSMenuItem(title: "登录时启动", action: #selector(toggleLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        configurePanel()
        let menu = NSMenu()
        menu.addItem(searchItem)
        searchItem.target = self
        menu.addItem(withTitle: "修改快捷键…", action: #selector(editShortcut), keyEquivalent: "").target = self
        let folders = menu.addItem(withTitle: "扫描目录", action: nil, keyEquivalent: "")
        folders.submenu = foldersMenu
        updateFoldersMenu()
        menu.addItem(login)
        login.target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "退出 OpenIDEA Launcher", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        status.menu = menu
        status.button?.image = NSImage(systemSymbolName: "folder.badge.magnifyingglass", accessibilityDescription: "OpenIDEA Launcher") ?? NSImage(systemSymbolName: "folder", accessibilityDescription: "OpenIDEA Launcher")
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let handler = InstallEventHandler(GetApplicationEventTarget(), { _, _, context in
            let owner = Unmanaged<Launcher>.fromOpaque(context!).takeUnretainedValue()
            if owner.editingShortcut { owner.selectShortcut(owner.shortcut) } else { owner.togglePanel() }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), nil)
        if let data = UserDefaults.standard.data(forKey: "shortcut"),
           let saved = try? JSONDecoder().decode(Shortcut.self, from: data) {
            shortcut = saved
        }
        if handler != noErr || !register(shortcut) {
            shortcutButton.title = "设置快捷键"
            alert("无法注册 \(shortcut.title)。请从菜单栏选择“修改快捷键”。")
        }
        updateLogin()
        refresh()
        // 最近列表有数量上限，在切换回 IDE 时也收集新记录。
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(activated(_:)), name: NSWorkspace.didActivateApplicationNotification, object: nil)
    }

    private func updateFoldersMenu() {
        foldersMenu.removeAllItems()
        foldersMenu.addItem(withTitle: "添加扫描目录…", action: #selector(addFolders), keyEquivalent: "").target = self
        foldersMenu.addItem(.separator())
        foldersMenu.addItem(withTitle: "自动读取 OpenIDEA、IntelliJ IDEA 及 Toolbox 历史", action: nil, keyEquivalent: "")
        for path in roots {
            let item = foldersMenu.addItem(withTitle: "停止扫描  " + (path as NSString).abbreviatingWithTildeInPath,
                                           action: #selector(removeFolder(_:)), keyEquivalent: "")
            item.representedObject = path
            item.target = self
        }
    }

    @objc private func folderOptions(_ button: NSButton) {
        foldersMenu.popUp(positioning: nil, at: NSPoint(x: 0, y: button.bounds.height), in: button)
    }

    @objc private func addFolders() {
        dismiss()
        let picker = NSOpenPanel()
        picker.message = "选择一个或多个项目目录或父目录，将向下扫描三层。"
        picker.prompt = "添加"
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = true
        NSApp.activate(ignoringOtherApps: true)
        guard picker.runModal() == .OK else { return }
        for url in picker.urls {
            let path = url.standardizedFileURL.path
            if !roots.contains(path) { roots.append(path) }
        }
        saveFolders()
        showPanel()
    }

    @objc private func removeFolder(_ sender: NSMenuItem) {
        guard let path = sender.representedObject as? String else { return }
        roots.removeAll { $0 == path }
        saveFolders()
    }

    private func saveFolders() {
        UserDefaults.standard.set(roots, forKey: "scanRoots")
        updateFoldersMenu()
        refresh()
    }

    private func register(_ next: Shortcut) -> Bool {
        if hotKey != nil, next.code == shortcut.code, next.modifiers == shortcut.modifiers { return true }
        let id = EventHotKeyID(signature: 0x4f49444a, id: 1)
        var replacement: EventHotKeyRef?
        // 先申请新组合，避免冲突时丢失原来的全局快捷键。
        guard RegisterEventHotKey(next.code, next.modifiers, id, GetApplicationEventTarget(),
                                  OptionBits(kEventHotKeyExclusive), &replacement) == noErr else { return false }
        if let hotKey { UnregisterEventHotKey(hotKey) }
        hotKey = replacement
        shortcut = next
        searchItem.title = "搜索项目    " + next.title
        status.button?.toolTip = "搜索 OpenIDEA 项目  " + next.title
        shortcutButton.title = next.title
        return true
    }

    @objc private func editShortcut() {
        if !panel.isVisible { showPanel() }
        let content = NSView(frame: searchContent.bounds)
        content.wantsLayer = true
        content.layer?.cornerRadius = 19
        content.layer?.backgroundColor = searchContent.layer?.backgroundColor
        content.layer?.borderWidth = 1
        content.layer?.borderColor = searchContent.layer?.borderColor
        let title = label("修改快捷键", 20, .labelColor, .semibold)
        let current = label("当前快捷键  " + shortcut.title, 14, .secondaryLabelColor)
        let cancel = NSButton(title: "取消", target: self, action: #selector(cancelShortcut))
        let reset = NSButton(title: "恢复默认（⇧⌘Y）", target: self, action: #selector(resetShortcut))
        save.target = self
        save.bezelColor = .systemBlue
        for (field, y, height) in [(title, 395, 30), (current, 352, 22), (preview, 236, 52), (instruction, 192, 26)] {
            field.alignment = .center
            field.frame = NSRect(x: 20, y: y, width: 600, height: height)
            content.addSubview(field)
        }
        for (button, x, width) in [(reset, 47, 170), (cancel, 386, 100), (save, 490, 100)] {
            button.frame = NSRect(x: x, y: 60, width: width, height: 36)
            content.addSubview(button)
        }
        panel.contentView = content
        panel.makeFirstResponder(panel)
        candidate = shortcut
        preview.stringValue = "请按下新的组合键"
        preview.textColor = accent
        instruction.stringValue = "请包含 ⌘、⌃ 或 ⌥ 中的至少一个，按 Esc 取消"
        save.isEnabled = false
        panel.recordKey = { [weak self] event in
            guard let self else { return }
            switch Int(event.keyCode) {
            case kVK_Escape: self.cancelShortcut()
            case kVK_Return, kVK_ANSI_KeypadEnter:
                if self.save.isEnabled { self.saveShortcut() }
            default:
                if let next = Shortcut.recorded(event) {
                    self.selectShortcut(next)
                } else {
                    self.instruction.stringValue = "请使用 ⌘、⌃ 或 ⌥ 搭配字母、数字、空格或方向键"
                    self.save.isEnabled = false
                }
            }
        }
    }

    private func selectShortcut(_ next: Shortcut) {
        candidate = next
        preview.stringValue = next.title
        instruction.stringValue = "按回车保存，按 Esc 取消"
        save.isEnabled = true
    }

    @objc private func resetShortcut() { selectShortcut(.standard) }

    @objc private func saveShortcut() {
        guard register(candidate) else {
            instruction.stringValue = "该组合已被占用或不受系统支持，请更换组合键"
            save.isEnabled = false
            return
        }
        UserDefaults.standard.set(try? JSONEncoder().encode(candidate), forKey: "shortcut")
        cancelShortcut()
    }

    @objc private func cancelShortcut() {
        panel.recordKey = nil
        panel.contentView = searchContent
        panel.makeFirstResponder(search)
    }

    @objc private func activated(_ notification: Notification) {
        let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
        if let bundle = app?.bundleIdentifier, bundle == "ai.l0ng.openidea" || bundle.hasPrefix("com.jetbrains.intellij") {
            queue.async { [self] in
                catalog.readHistory()
                saveHistory()
            }
        }
    }

    private func saveHistory() {
        do {
            try catalog.persist()
            DispatchQueue.main.async { [self] in storageIssue = nil }
        } catch {
            DispatchQueue.main.async { [self] in storageIssue = "历史记录保存失败：" + error.localizedDescription }
        }
    }

    private func updateLogin() {
        let state = SMAppService.mainApp.status
        login.state = state == .enabled ? .on : (state == .requiresApproval ? .mixed : .off)
        login.title = state == .requiresApproval ? "登录时启动（需系统批准）" : "登录时启动"
    }

    @objc private func toggleLogin() {
        do {
            let service = SMAppService.mainApp
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch { alert("无法设置登录时启动：" + error.localizedDescription) }
        updateLogin()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !editingShortcut && !panel.isVisible { showPanel() }
        return true
    }

    private func configurePanel() {
        panel.title = "OpenIDEA Launcher"
        panel.appearance = NSAppearance(named: .darkAqua)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        panel.delegate = self
        let root = searchContent
        root.wantsLayer = true
        root.layer?.cornerRadius = 19
        root.layer?.masksToBounds = true
        root.layer?.backgroundColor = NSColor(srgbRed: 0.098, green: 0.11, blue: 0.14, alpha: 0.99).cgColor
        root.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        root.layer?.borderWidth = 1
        panel.contentView = root
        func place(_ view: NSView, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
            view.frame = NSRect(x: x, y: y, width: w, height: h)
            root.addSubview(view)
        }
        place(symbol("magnifyingglass", size: 21, color: accent), 19, 441, 32, 32)
        search.isBordered = false
        search.drawsBackground = false
        search.focusRingType = .none
        search.font = .systemFont(ofSize: 22, weight: .regular)
        search.placeholderString = "搜索项目"
        search.setAccessibilityLabel("搜索项目")
        search.delegate = self
        search.cell?.usesSingleLineMode = true
        place(search, 62, 441, 435, 31)
        shortcutButton.target = self
        shortcutButton.isBordered = false
        shortcutButton.alignment = .right
        shortcutButton.font = .systemFont(ofSize: 14, weight: .medium)
        shortcutButton.contentTintColor = .secondaryLabelColor
        shortcutButton.toolTip = "修改快捷键"
        shortcutButton.setAccessibilityLabel("修改快捷键")
        place(shortcutButton, 502, 443, 113, 28)
        for y in [425, 36] {
            let line = NSBox()
            line.boxType = .separator
            place(line, 0, CGFloat(y), 640, 1)
        }
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.scrollerStyle = .overlay
        scroll.autohidesScrollers = true
        table.headerView = nil
        table.backgroundColor = .clear
        table.selectionHighlightStyle = .none
        table.style = .plain
        table.intercellSpacing = .zero
        table.rowHeight = 54
        table.focusRingType = .none
        table.allowsColumnResizing = false
        let col = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("project"))
        col.width = 620
        table.addTableColumn(col)
        table.dataSource = self
        table.delegate = self
        table.target = self
        table.action = #selector(clicked)
        scroll.documentView = table
        place(scroll, 10, 42, 620, 378)
        empty.alignment = .center
        place(empty, 30, 221, 580, 23)
        place(counter, 21, 10, 230, 17)
        let folders = NSButton(title: "扫描目录 ▾", target: self, action: #selector(folderOptions(_:)))
        folders.isBordered = false
        folders.font = .systemFont(ofSize: 12)
        folders.contentTintColor = accent
        place(folders, 261, 6, 98, 25)
        let keys = label("↑ ↓  选择       ↩  打开       esc  关闭", 12, .secondaryLabelColor)
        keys.alignment = .right
        place(keys, 366, 10, 252, 17)
    }

    private func refresh() {
        guard !refreshing else {
            pendingRefresh = true
            return
        }
        let scanRoots = roots
        refreshing = true
        queue.async { [self] in
            let projects = catalog.scan(roots: scanRoots)
            saveHistory()
            DispatchQueue.main.async { [self] in
                refreshing = false
                if pendingRefresh {
                    pendingRefresh = false
                    refresh()
                    return
                }
                all = projects
                filter(keep: table.selectedRow > 0)
            }
        }
    }

    private func togglePanel() {
        if panel.isVisible { dismiss() } else { showPanel() }
    }

    @objc private func showPanel() {
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main ?? NSScreen.screens.first else { return }
        let bounds = screen.visibleFrame
        panel.setFrameOrigin(NSPoint(x: round(bounds.midX - 320), y: round(bounds.midY - 245 + max(0, bounds.height - 490) * 0.12)))
        search.stringValue = ""
        filter()
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(search)
        refresh()
    }

    private func dismiss() {
        if editingShortcut { cancelShortcut() }
        panel.orderOut(nil)
    }
    func windowDidResignKey(_ notification: Notification) { dismiss() }

    func controlTextDidChange(_ obj: Notification) { filter() }

    private func filter(keep: Bool = false) {
        let previousPath = keep && results.indices.contains(table.selectedRow) ? results[table.selectedRow].path : nil
        results = Project.search(search.stringValue, in: all)
        table.reloadData()
        empty.isHidden = !results.isEmpty
        empty.stringValue = all.isEmpty ? (refreshing ? "正在读取项目…" : "暂无项目，请通过下方的“扫描目录”添加文件夹") : "没有匹配的项目"
        counter.stringValue = storageIssue ?? "OpenIDEA   ·   \(results.count) 个项目"
        if !results.isEmpty {
            select(results.firstIndex { $0.path == previousPath } ?? 0)
            if previousPath == nil { table.scrollRowToVisible(0) }
        }
    }

    private func select(_ row: Int) {
        guard results.indices.contains(row) else { return }
        table.selectRowIndexes(IndexSet(integer: row), byExtendingSelection: false)
        table.scrollRowToVisible(row)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        switch command {
        case #selector(NSResponder.moveUp(_:)): select(table.selectedRow - 1)
        case #selector(NSResponder.moveDown(_:)): select(table.selectedRow + 1)
        case #selector(NSResponder.insertNewline(_:)): openProject(at: table.selectedRow)
        case #selector(NSResponder.cancelOperation(_:)): dismiss()
        default: return false
        }
        return true
    }

    func numberOfRows(in tableView: NSTableView) -> Int { results.count }
    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        let key = NSUserInterfaceItemIdentifier("row")
        let cell = tableView.makeView(withIdentifier: key, owner: self) as? Row ?? Row(frame: .zero)
        cell.identifier = key
        cell.remove.target = self
        cell.remove.action = #selector(removeMissing(_:))
        cell.display(results[row], selected: row == tableView.selectedRow)
        return cell
    }

    func tableViewSelectionDidChange(_ notification: Notification) {
        let visible = table.rows(in: table.visibleRect)
        for i in visible.location..<NSMaxRange(visible) where results.indices.contains(i) {
            let cell = table.view(atColumn: 0, row: i, makeIfNecessary: false) as? Row
            cell?.display(results[i], selected: table.selectedRow == i)
        }
    }

    @objc private func removeMissing(_ button: NSButton) {
        let row = table.row(for: button)
        guard results.indices.contains(row), !results[row].exists else { return }
        let path = results[row].path
        queue.async { [self] in
            catalog.removeMissing(path)
            saveHistory()
        }
        refresh()
        panel.makeFirstResponder(search)
    }

    @objc private func clicked() { openProject(at: table.clickedRow) }

    private func alert(_ message: String) {
        NSApp.activate(ignoringOtherApps: true)
        let box = NSAlert()
        box.messageText = "OpenIDEA Launcher"
        box.informativeText = message
        box.runModal()
    }

    private func openProject(at row: Int) {
        guard results.indices.contains(row) else { return }
        let project = results[row]
        var dir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: project.path, isDirectory: &dir), dir.boolValue else {
            counter.stringValue = "目录不存在或无权访问，请选择其他项目"
            panel.makeFirstResponder(search)
            return
        }
        let process = Process()
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "ai.l0ng.openidea") else {
            alert("未找到 OpenIDEA，请先安装并启动一次 OpenIDEA。")
            return
        }
        process.executableURL = app.appendingPathComponent("Contents/Resources/bin/openidea")
        process.arguments = [project.path]
        let errors = Pipe()
        process.standardError = errors
        process.terminationHandler = { [self] p in
            if p.terminationStatus == 0 {
                queue.async { [self] in
                    catalog.note(project.path, time: Date().timeIntervalSince1970 * 1000)
                    saveHistory()
                }
            } else {
                let data = errors.fileHandleForReading.availableData
                let detail = String(decoding: data, as: UTF8.self)
                DispatchQueue.main.async { [self] in alert("打开 \(project.name) 失败。\n" + detail) }
            }
        }
        do {
            try process.run()
            dismiss()
        } catch { alert("无法启动 OpenIDEA：" + error.localizedDescription) }
    }
}
