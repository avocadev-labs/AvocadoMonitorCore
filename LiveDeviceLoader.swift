import AppKit
import Foundation

// Shared by the menu bar apps (compiled in from this repo by their build scripts, never copied).
// The apps ask the AvocadoLoader Remote Script inside Live to load a Max for Live device; see README.md.

/// One Max for Live device from the shared catalog.
struct LiveDevice: Decodable, Equatable {
    let name: String
    /// File path relative to the User Library folder.
    let path: String
    /// "midi" or "audio": decides the kind of track a new-track load creates.
    let kind: String
    /// Hardware keys (the MIDI Hub's StudioModel raw values) the device belongs to.
    let hardware: [String]
}

/// The device list installed by AvocadoLiveLoader's install.sh; one source of truth for every app.
struct LiveDeviceCatalog: Decodable {
    let port: UInt16
    let liveApp: String
    let libraryRoot: String
    let hardwareNames: [String: String]
    let devices: [LiveDevice]

    static let installedURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Avocado/m4l-devices.json")

    /// Reads a catalog file.
    /// - Parameter url: catalog location; the installed one by default.
    /// - Returns: the catalog, or nil when it is missing or malformed.
    static func load(from url: URL = installedURL) -> LiveDeviceCatalog? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(LiveDeviceCatalog.self, from: data)
    }

    /// Devices for one hardware key, in catalog order.
    func devices(for hardware: String) -> [LiveDevice] {
        devices.filter { $0.hardware.contains(hardware) }
    }

    /// Absolute .amxd location, for the open-in-Live fallback.
    func fileURL(of device: LiveDevice) -> URL {
        URL(fileURLWithPath: (libraryRoot as NSString).expandingTildeInPath).appendingPathComponent(device.path)
    }
}

/// Where a load puts the device.
enum LiveTrackTarget: String {
    case newTrack = "new"
    case selectedTrack = "selected"
}

/// Outcome of one request to the Remote Script.
enum LiveLoadResult: Equatable {
    case loaded(String)
    case refused(String)
    /// Nothing answered: Live is closed or the AvocadoLoader control surface is off.
    case noAnswer
}

/// UDP client for the AvocadoLoader Remote Script (127.0.0.1, one JSON datagram each way).
enum LiveLoaderClient {
    static let timeout: TimeInterval = 1.5

    /// Builds the request datagram.
    /// - Parameters:
    ///   - device: the device to load.
    ///   - target: new track or the selected one.
    ///   - id: request id echoed by the reply.
    /// - Returns: UTF-8 JSON.
    static func request(for device: LiveDevice, target: LiveTrackTarget, id: String) -> Data {
        let fields = ["id": id, "op": "load", "path": device.path, "kind": device.kind, "target": target.rawValue]
        return (try? JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys])) ?? Data()
    }

    /// Sends one load request and waits for the answer; blocks, so call it off the main thread.
    /// - Parameters:
    ///   - device: the device to load.
    ///   - target: new track or the selected one.
    ///   - port: the Remote Script's UDP port.
    /// - Returns: what Live said, or .noAnswer after `timeout`.
    static func load(_ device: LiveDevice, target: LiveTrackTarget, port: UInt16) -> LiveLoadResult {
        let id = UUID().uuidString
        guard let reply = exchange(request(for: device, target: target, id: id), port: port),
              let fields = try? JSONSerialization.jsonObject(with: reply) as? [String: Any],
              fields["id"] as? String == id else { return .noAnswer }
        let message = fields["message"] as? String ?? ""
        return fields["ok"] as? Bool == true ? .loaded(message) : .refused(message)
    }

    private static func exchange(_ payload: Data, port: UInt16) -> Data? {
        let fd = socket(AF_INET, SOCK_DGRAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var wait = timeval(tv_sec: Int(timeout), tv_usec: Int32((timeout - floor(timeout)) * 1_000_000))
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &wait, socklen_t(MemoryLayout<timeval>.size))
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_port = port.bigEndian
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        let sent = payload.withUnsafeBytes { bytes in
            withUnsafePointer(to: &address) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    sendto(fd, bytes.baseAddress, payload.count, 0, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        guard sent == payload.count else { return nil }
        var buffer = [UInt8](repeating: 0, count: 4096)
        let received = recv(fd, &buffer, buffer.count, 0)
        return received > 0 ? Data(buffer[0..<received]) : nil
    }
}

/// Builds the right-click "Max for Live" submenu and carries out the choice.
final class LiveDeviceMenu: NSObject {
    static let shared = LiveDeviceMenu()

    private struct Choice {
        let device: LiveDevice
        let target: LiveTrackTarget
        let catalog: LiveDeviceCatalog
    }

    /// The "Max for Live" item for the given hardware, grouped by hardware when there is more than one.
    /// - Parameter hardware: hardware keys, in display order.
    /// - Returns: nil when the catalog is not installed or lists nothing for this hardware.
    func menuItem(for hardware: [String]) -> NSMenuItem? {
        guard let catalog = LiveDeviceCatalog.load() else { return nil }
        let groups = hardware.map { ($0, catalog.devices(for: $0)) }.filter { !$0.1.isEmpty }
        guard !groups.isEmpty else { return nil }
        let submenu = NSMenu()
        for (key, devices) in groups {
            if groups.count > 1 {
                if submenu.numberOfItems > 0 { submenu.addItem(.separator()) }
                let header = NSMenuItem(title: catalog.hardwareNames[key] ?? key, action: nil, keyEquivalent: "")
                header.isEnabled = false
                submenu.addItem(header)
            }
            devices.forEach { submenu.addItem(deviceItem($0, catalog: catalog)) }
        }
        let item = NSMenuItem(title: "Max for Live", action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    private func deviceItem(_ device: LiveDevice, catalog: LiveDeviceCatalog) -> NSMenuItem {
        let item = NSMenuItem(title: device.name, action: nil, keyEquivalent: "")
        let targets = NSMenu()
        for (title, target) in [("Add on New Track", LiveTrackTarget.newTrack), ("Add on Selected Track", .selectedTrack)] {
            let choice = NSMenuItem(title: title, action: #selector(choose(_:)), keyEquivalent: "")
            choice.target = self
            choice.representedObject = Choice(device: device, target: target, catalog: catalog)
            targets.addItem(choice)
        }
        item.submenu = targets
        return item
    }

    @objc private func choose(_ sender: NSMenuItem) {
        guard let choice = sender.representedObject as? Choice else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = LiveLoaderClient.load(choice.device, target: choice.target, port: choice.catalog.port)
            DispatchQueue.main.async { self.report(result, for: choice) }
        }
    }

    private func report(_ result: LiveLoadResult, for choice: Choice) {
        switch result {
        case .loaded:
            return
        case let .refused(message):
            alert("Live didn't add \(choice.device.name)", message, buttons: ["OK"])
        case .noAnswer:
            let answer = alert("Live didn't answer",
                               "Open Live and set a Control Surface slot to AvocadoLoader (Settings › Link, Tempo & MIDI). "
                               + "Opening the file instead puts the device on Live's selected track.",
                               buttons: ["Open in Live", "Cancel"])
            if answer == .alertFirstButtonReturn { openInLive(choice) }
        }
    }

    private func openInLive(_ choice: Choice) {
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open([choice.catalog.fileURL(of: choice.device)],
                                withApplicationAt: URL(fileURLWithPath: choice.catalog.liveApp),
                                configuration: configuration)
    }

    @discardableResult
    private func alert(_ title: String, _ text: String, buttons: [String]) -> NSApplication.ModalResponse {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        buttons.forEach { alert.addButton(withTitle: $0) }
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal()
    }
}
