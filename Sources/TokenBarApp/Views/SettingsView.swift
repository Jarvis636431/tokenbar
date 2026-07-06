import SwiftUI
import TokenBarCore

struct SettingsView: View {
    @State private var credentialRef = ""
    @State private var secret = ""
    @State private var message = ""

    private let credentialStore = KeychainCredentialStore()

    var body: some View {
        Form {
            Section("Configuration") {
                Text(ConfigStore.defaultConfigURL.path)
                    .font(.caption)
                    .textSelection(.enabled)
                    .foregroundStyle(.secondary)
            }

            Section("Credential") {
                TextField("credentialRef", text: $credentialRef)
                SecureField("API key", text: $secret)

                Button("Save to Keychain") {
                    saveCredential()
                }
                .disabled(credentialRef.isEmpty || secret.isEmpty)

                if !message.isEmpty {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding()
        .frame(width: 520)
    }

    private func saveCredential() {
        do {
            try credentialStore.save(secret: secret, for: credentialRef)
            secret = ""
            message = "Saved \(credentialRef) to Keychain."
        } catch {
            message = "Could not save credential: \(error)"
        }
    }
}
