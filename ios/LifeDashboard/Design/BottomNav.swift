import SwiftUI

/// Custom bottom navigation, mirroring the web `.bottom-nav`: 58pt high,
/// 1pt solid top border, per item a 5pt dot (transparent, active red) above a
/// 12pt label. Inactive `ink-3`, active `ink`. No TabView.
struct BottomNav: View {
    @Binding var selection: AppTab

    var body: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { tab in
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: 3) {
                        Circle()
                            .fill(selection == tab ? Theme.ColorToken.red : .clear)
                            .frame(width: 5, height: 5)
                        Text(tab.label)
                            .font(Theme.body(12))
                            .foregroundStyle(selection == tab ? Theme.ColorToken.ink : Theme.ColorToken.ink3)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Theme.navHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.label)
            }
        }
        .background(Theme.ColorToken.bg)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.ColorToken.line)
                .frame(height: 1)
        }
    }
}
