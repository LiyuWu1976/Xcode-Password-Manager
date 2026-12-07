//
//  KeychainStore.swift
//  Password Manager
//
//  Created by Wu Liyu on 07.12.26.
//
import Foundation
import LocalAuthentication
import Security

enum KeychainStoreError: LocalizedError, Equatable, Sendable {
    case duplicateItem
    case itemNotFound
    case userCanceled
    case authFailed
    case biometricsInvalidated
    case accessControlCreationFailed
    case invalidData
    case unhandledStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .duplicateItem:
            "Dieser Eintrag existiert bereits in der Keychain."
        case .itemNotFound:
            "Der Eintrag wurde in der Keychain nicht gefunden."
        case .userCanceled:
            "Face ID abgebrochen. Das Passwort bleibt verborgen."
        case .authFailed:
            "Face ID fehlgeschlagen. Bitte erneut versuchen."
        case .biometricsInvalidated:
            "Eintrag nicht mehr lesbar: Face ID wurde am Gerät neu eingerichtet oder geändert. Das gespeicherte Passwort ist dadurch verloren."
        case .accessControlCreationFailed:
            "Die Face-ID-Zugriffsregel konnte nicht erstellt werden. Ist ein Gerätecode aktiviert?"
        case .invalidData:
            "Die gespeicherten Passwortdaten konnten nicht gelesen werden."
        case .unhandledStatus(let status):
            "Keychain-Fehler (OSStatus: \(status))."
        }
    }

    var isBiometryInvalidation: Bool {
        self == .biometricsInvalidated
    }

    var canRetryAuthentication: Bool {
        switch self {
        case .userCanceled, .authFailed:
            true
        default:
            false
        }
    }

    static func map(status: OSStatus, isReadWithBiometrics: Bool = false) -> KeychainStoreError {
        switch status {
        case errSecSuccess:
            return .unhandledStatus(errSecSuccess)
        case errSecDuplicateItem:
            return .duplicateItem
        case errSecItemNotFound:
            return isReadWithBiometrics ? .biometricsInvalidated : .itemNotFound
        case errSecUserCanceled:
            return .userCanceled
        case errSecAuthFailed:
            return .authFailed
        default:
            return .unhandledStatus(status)
        }
    }
}

actor KeychainStore {
    private let service: String

    init(service: String = "at.fhj.nmd.a1.passwordvault") {
        self.service = service
    }

    private func baseQuery(account: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
    }

    private func makeAccessControl() throws -> SecAccessControl {
        var error: Unmanaged<CFError>?
        guard let accessControl = SecAccessControlCreateWithFlags(
            nil,
            kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
            .biometryCurrentSet,
            &error
        ) else {
            throw KeychainStoreError.accessControlCreationFailed
        }
        return accessControl
    }

    func savePassword(_ password: String, account: String, updateIfExists: Bool = false) throws {
        guard !password.isEmpty else {
            throw PasswordItem.ValidationError.emptyPassword
        }

        let passwordData = Data(password.utf8)
        let accessControl = try makeAccessControl()

        var addQuery = baseQuery(account: account)
        addQuery[kSecValueData as String] = passwordData
        addQuery[kSecAttrAccessControl as String] = accessControl

        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        if addStatus == errSecSuccess {
            return
        }

        if addStatus == errSecDuplicateItem && updateIfExists {
            try updatePassword(password, account: account)
            return
        }

        throw KeychainStoreError.map(status: addStatus, isReadWithBiometrics: false)
    }

    func updatePassword(_ password: String, account: String) throws {
        guard !password.isEmpty else {
            throw PasswordItem.ValidationError.emptyPassword
        }

        let accessControl = try makeAccessControl()
        let query = baseQuery(account: account)
        let attributesToUpdate: [String: Any] = [
            kSecValueData as String: Data(password.utf8),
            kSecAttrAccessControl as String: accessControl
        ]

        let status = SecItemUpdate(query as CFDictionary, attributesToUpdate as CFDictionary)
        guard status == errSecSuccess else {
            throw KeychainStoreError.map(status: status, isReadWithBiometrics: false)
        }
    }

    func loadPassword(
        account: String,
        localizedReason: String = "Passwort mit Face ID freischalten"
    ) throws -> String {
        let context = LAContext()
        context.localizedReason = localizedReason

        #if targetEnvironment(simulator)
        try evaluateSimulatorPolicyIfNeeded(context: context, localizedReason: localizedReason)
        #endif

        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecUseAuthenticationContext as String] = context

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess else {
            throw KeychainStoreError.map(status: status, isReadWithBiometrics: true)
        }

        guard let data = result as? Data,
              let password = String(data: data, encoding: .utf8)
        else {
            throw KeychainStoreError.invalidData
        }

        return password
    }

    func deletePassword(account: String) throws {
        let status = SecItemDelete(baseQuery(account: account) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainStoreError.map(status: status, isReadWithBiometrics: false)
        }
    }

    #if targetEnvironment(simulator)
    private func evaluateSimulatorPolicyIfNeeded(
        context: LAContext,
        localizedReason: String
    ) throws {
        var authError: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &authError) else {
            if let laError = authError as? LAError {
                switch laError.code {
                case .userCancel, .appCancel, .systemCancel:
                    throw KeychainStoreError.userCanceled
                case .authenticationFailed:
                    throw KeychainStoreError.authFailed
                case .biometryNotEnrolled, .biometryLockout:
                    throw KeychainStoreError.biometricsInvalidated
                default:
                    throw KeychainStoreError.authFailed
                }
            }
            throw KeychainStoreError.authFailed
        }

        let semaphore = DispatchSemaphore(value: 0)
        var evaluationError: Error?

        context.evaluatePolicy(
            .deviceOwnerAuthenticationWithBiometrics,
            localizedReason: localizedReason
        ) { success, error in
            if !success {
                if let laError = error as? LAError {
                    switch laError.code {
                    case .userCancel, .appCancel, .systemCancel:
                        evaluationError = KeychainStoreError.userCanceled
                    case .authenticationFailed:
                        evaluationError = KeychainStoreError.authFailed
                    case .biometryNotEnrolled, .biometryLockout:
                        evaluationError = KeychainStoreError.biometricsInvalidated
                    default:
                        evaluationError = KeychainStoreError.authFailed
                    }
                } else {
                    evaluationError = KeychainStoreError.authFailed
                }
            }
            semaphore.signal()
        }

        semaphore.wait()
        if let evaluationError {
            throw evaluationError
        }
    }
    #endif
}

