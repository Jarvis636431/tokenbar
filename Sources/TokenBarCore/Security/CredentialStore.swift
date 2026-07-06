import Foundation

public protocol CredentialStore: Sendable {
    func secret(for reference: String) throws -> String
    func save(secret: String, for reference: String) throws
}

public enum CredentialError: Error, Equatable, Sendable {
    case missingCredential(String)
    case keychainError(OSStatus)
}

public final class InMemoryCredentialStore: CredentialStore, @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: String]

    public init(values: [String: String]) {
        self.values = values
    }

    public func secret(for reference: String) throws -> String {
        lock.lock()
        defer { lock.unlock() }

        guard let value = values[reference], !value.isEmpty else {
            throw CredentialError.missingCredential(reference)
        }
        return value
    }

    public func save(secret: String, for reference: String) throws {
        lock.lock()
        defer { lock.unlock() }

        values[reference] = secret
    }
}
