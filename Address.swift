import AppKit

extension Browser {
    func dismissMatches() {
        pending?.cancel()
        suggestions.isHidden = true
        match = -1
        matches = []
    }
    func suggest() {
        dismissMatches()
        let raw = address.stringValue
        let base = current
        let show = pane.invisible
        guard !raw.isEmpty else { return }
        let work = DispatchWorkItem { [weak self] in
            let paths = Completion.paths(raw, base: base, hidden: show)
            DispatchQueue.main.async {
                guard let self, self.current == base, self.address.stringValue == raw,
                    self.address.currentEditor() != nil
                else { return }
                self.display(paths)
            }
        }
        pending = work
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.12, execute: work)
    }
    func display(_ paths: [URL]) {
        matches = paths
        match = -1
        clear(suggestions)
        let box = address.convert(address.bounds, to: body)
        let height = CGFloat(10 + paths.count * 28)
        suggestions.frame = NSRect(x: box.minX, y: box.minY - height - 3, width: box.width, height: height)
        for (i, u) in paths.enumerated() {
            let b = NSButton(title: "  " + displayName(u), target: self, action: #selector(pick(_:)))
            b.image = symbol(Entry.isFolder(u) ? "folder.fill" : "doc")
            b.imagePosition = .imageLeading
            b.isBordered = false
            b.alignment = .left
            b.tag = i
            b.toolTip = u.path
            b.lineBreakMode = .byTruncatingMiddle
            b.heightAnchor.constraint(equalToConstant: 26).isActive = true
            b.widthAnchor.constraint(equalToConstant: max(60, box.width - 12)).isActive = true
            suggestions.addArrangedSubview(b)
        }
        win.effectiveAppearance.performAsCurrentDrawingAppearance {
            suggestions.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
            suggestions.layer?.borderColor = NSColor.separatorColor.cgColor
        }
        suggestions.isHidden = paths.isEmpty
    }
    @objc func pick(_ sender: NSButton) {
        guard matches.indices.contains(sender.tag) else { return }
        let u = matches[sender.tag]
        dismissMatches()
        pane.load(u)
    }
    func complete() {
        guard !matches.isEmpty else {
            suggest()
            return
        }
        let u = matches[max(match, 0)]
        let value = u.path + (Entry.isFolder(u) ? "/" : "")
        dismissMatches()
        address.stringValue = value
        address.currentEditor()?.string = value
        address.currentEditor()?.selectedRange = NSRange(location: (value as NSString).length, length: 0)
        if value.hasSuffix("/") { suggest() }
    }
    func controlTextDidEndEditing(_ notification: Notification) {
        if notification.object as? NSTextField === address { dismissMatches() }
    }
    func controlTextDidChange(_ notification: Notification) {
        if notification.object as? NSTextField === address { suggest() }
    }
    @objc func searchChanged() { pane.scheduleSearch(search.stringValue) }
    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
        if command == #selector(NSResponder.cancelOperation(_:)) {
            if control === address {
                dismissMatches()
                address.stringValue = current.path
            }
            if control === search {
                search.stringValue = ""
                pane.load(current, filter: "")
            }
            win.makeFirstResponder(pane.focusView)
            return true
        }
        guard control === address else { return false }
        if command == #selector(NSResponder.insertTab(_:)) {
            complete()
            return true
        }
        if !matches.isEmpty {
            if command == #selector(NSResponder.moveDown(_:)) || command == #selector(NSResponder.moveUp(_:)) {
                let delta = command == #selector(NSResponder.moveDown(_:)) ? 1 : -1
                match =
                    match == -1 && delta == -1
                    ? matches.count - 1 : (match + delta + matches.count) % matches.count
                announce(displayName(matches[match]))
                for case let b as NSButton in suggestions.arrangedSubviews {
                    b.setAccessibilityValue(match == b.tag ? tr("Selected") : "")
                    b.font = .systemFont(ofSize: 13, weight: match == b.tag ? .bold : .regular)
                    b.contentTintColor = match == b.tag ? .controlAccentColor : .labelColor
                }
                return true
            }
            if command == #selector(NSResponder.insertNewline(_:)), match >= 0 {
                let url = matches[match]
                dismissMatches()
                pane.load(url)
                return true
            }
        }
        return false
    }
}
