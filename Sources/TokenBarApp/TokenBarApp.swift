import SwiftUI

@main
struct TokenBarApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra(model.menuBarTitle, systemImage: "chart.bar.xaxis") {
            ProviderListView(model: model)
                .task {
                    model.start()
                }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(model: model)
        }
    }
}
