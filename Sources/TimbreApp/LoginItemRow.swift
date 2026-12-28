// SPDX-License-Identifier: MPL-2.0
import AppKit
import ServiceManagement
import SwiftUI
import TimbreCore
import TimbreDesignSystem
import TimbreEngine

struct LoginItemRow: View {
    @ObservedObject var item: LoginItemController
    let language: TimbreLanguage
    var initialChoice: Binding<Bool>?
    @Environment(\.palette) private var c

    private func t(_ key: String) -> String { TimbreStrings.get(key, lang: language) }

    private var needsAttention: Bool {
        item.status == .requiresApproval || item.status == .notFound || item.failed
    }

    private var detail: String {
        if item.status == nil { return t("ui.login.install") }
        if item.status == .requiresApproval { return t("ui.login.approval") }
        if item.failed || item.status == .notFound { return t("ui.login.failed") }
        return t("ui.login.detail")
    }

    private var selection: Binding<Bool> {
        if item.offersDefault, let initialChoice { return initialChoice }
        return Binding(get: { item.status == .enabled }, set: { item.setEnabled($0) })
    }

    var body: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(t("ui.login.title")).type(TimbreTypography.body).foregroundStyle(c.ink_primary)
                Text(detail).type(TimbreTypography.caption).foregroundStyle(c.ink_muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 16)
            if item.status != nil && (initialChoice == nil || needsAttention) {
                Button {
                    SMAppService.openSystemSettingsLoginItems()
                } label: {
                    Label(t("ui.login.items"), systemImage: "arrow.up.right")
                }
                .buttonStyle(.t(.ghost, compact: true))
                .help(t("tcc.open_settings"))
            }
            if item.status != .requiresApproval {
                TSwitch(isOn: selection, label: t("ui.login.title"))
                    .disabled(item.status == nil)
                    .accessibilityHint(detail)
            }
        }
        .onAppear { item.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            item.refresh()
        }
    }
}
