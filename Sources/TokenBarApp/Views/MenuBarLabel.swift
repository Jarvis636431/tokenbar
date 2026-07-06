import SwiftUI

struct MenuBarLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .monospacedDigit()
    }
}
