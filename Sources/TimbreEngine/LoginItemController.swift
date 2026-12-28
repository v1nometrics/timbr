// SPDX-License-Identifier: MPL-2.0
import Combine
import Foundation
import OSLog
import ServiceManagement
import TimbreCore

@MainActor
public protocol LoginItemService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItemService {}

/// macOS owns the setting. Remember only whether the initial default was already offered.
@MainActor
public final class LoginItemController: ObservableObject {
    @Published public private(set) var status: SMAppService.Status?
    @Published public private(set) var failed = false
    public var offersDefault: Bool { status == .notRegistered && !defaults.bool(forKey: configuredKey) }

    private let configuredKey = "timbr.loginItemConfigured"
    private let defaults: UserDefaults
    private let service: (any LoginItemService)?

    public init(bundlePath: String = Bundle.main.bundlePath, auxiliary: Bool,
                defaults: UserDefaults = .standard, service: any LoginItemService = SMAppService.mainApp) {
        self.defaults = defaults
        let installed = UpdatePolicy.isStandardApplicationsPath(bundlePath, homeDirectory: NSHomeDirectory())
        self.service = installed && !auxiliary ? service : nil
        refresh()
    }

    public func refresh() {
        let current = service?.status
        // An existing registration or revoked approval also counts as a decision.
        if (current == .enabled || current == .requiresApproval) && !defaults.bool(forKey: configuredKey) {
            defaults.set(true, forKey: configuredKey)
        }
        if status != current {
            status = current
            failed = false
        }
    }

    /// Called on setup completion or the first normal launch after upgrading.
    public func applyDefaultIfNeeded(enabled: Bool = true) {
        refresh()
        guard offersDefault else { return }
        setEnabled(enabled)
    }

    public func setEnabled(_ enabled: Bool) {
        guard let service else { return }
        defaults.set(true, forKey: configuredKey)
        refresh()
        failed = false
        if enabled && (status == .enabled || status == .requiresApproval) { return }
        if !enabled && status == .notRegistered { return }

        do {
            if enabled { try service.register() } else { try service.unregister() }
        } catch {
            Logger(subsystem: "com.timbr.app", category: "login").error("Login item change failed: \(error.localizedDescription)")
        }
        // A successful call can still require approval. Always read back the effective state.
        refresh()
        failed = enabled ? status != .enabled && status != .requiresApproval : status != .notRegistered
    }
}
