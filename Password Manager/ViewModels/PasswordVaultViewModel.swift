//
//  PasswordVaultViewModel.swift
//  Password Manager
//
//  Created by Wu Liyu on 07.12.26.
//
import Foundation
import Observation

@MainActor
@Observable
final class PasswordVaultViewModel {
    private static let metadataStorageKey = "at.fhj.nmd.a1.passwordvault.metadata.v1"

    var items: [PasswordItem] = []
    var unlockedPasswords: [UUID: String] = [:]
    var errorMessage: String?
    var invalidatedItemIDs: Set<UUID> = []
    var isLoading = false

    private let keychainStore: KeychainStore
    private let userDefaults: UserDefaults

    init(
        keychainStore: KeychainStore = KeychainStore(),
        userDefaults: UserDefaults = .standard
    ) {
        self.keychainStore = keychainStore
        self.userDefaults = userDefaults
        loadMetadata()
    }

    func password(for item: PasswordItem) -> String? {
        unlockedPasswords[item.id]
    }

    func isInvalidated(_ item: PasswordItem) -> Bool {
        invalidatedItemIDs.contains(item.id)
    }

    func hidePassword(for item: PasswordItem) {
        unlockedPasswords.removeValue(forKey: item.id)
        errorMessage = nil
    }

    func clearTransientState(for itemID: UUID) {
        unlockedPasswords.removeValue(forKey: itemID)
        errorMessage = nil
    }

    func addEntry(title: String, username: String, password: String) async -> Bool {
        errorMessage = nil
        do {
            try PasswordItem.validateInput(title: title, password: password)
            let newItem = PasswordItem(title: title, username: username)
            try await keychainStore.savePassword(password, account: newItem.keychainAccount)
            items.insert(newItem, at: 0)
            saveMetadata()
            return true
        } catch let error as PasswordItem.ValidationError {
            errorMessage = error.errorDescription
            return false
        } catch let error as KeychainStoreError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = "Der Eintrag konnte nicht gespeichert werden."
            return false
        }
    }

    func unlockPassword(for item: PasswordItem) async {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            let secret = try await keychainStore.loadPassword(
                account: item.keychainAccount,
                localizedReason: "Passwort für „\(item.title)“ mit Face ID anzeigen"
            )
            invalidatedItemIDs.remove(item.id)
            unlockedPasswords[item.id] = secret
        } catch let error as KeychainStoreError {
            unlockedPasswords.removeValue(forKey: item.id)
            if error.isBiometryInvalidation {
                invalidatedItemIDs.insert(item.id)
            }
            errorMessage = error.errorDescription
        } catch {
            unlockedPasswords.removeValue(forKey: item.id)
            errorMessage = "Face-ID-Abfrage fehlgeschlagen."
        }
    }

    func recreatePassword(for item: PasswordItem, newPassword: String) async -> Bool {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            guard !newPassword.isEmpty else {
                throw PasswordItem.ValidationError.emptyPassword
            }
            try await keychainStore.deletePassword(account: item.keychainAccount)
            try await keychainStore.savePassword(newPassword, account: item.keychainAccount)
            invalidatedItemIDs.remove(item.id)
            unlockedPasswords[item.id] = newPassword
            return true
        } catch let error as PasswordItem.ValidationError {
            errorMessage = error.errorDescription
            return false
        } catch let error as KeychainStoreError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = "Der Eintrag konnte nicht neu angelegt werden."
            return false
        }
    }

    func deleteEntry(_ item: PasswordItem) async -> Bool {
        errorMessage = nil
        isLoading = true
        defer { isLoading = false }

        do {
            try await keychainStore.deletePassword(account: item.keychainAccount)
            unlockedPasswords.removeValue(forKey: item.id)
            invalidatedItemIDs.remove(item.id)
            items.removeAll { $0.id == item.id }
            saveMetadata()
            return true
        } catch let error as KeychainStoreError {
            errorMessage = error.errorDescription
            return false
        } catch {
            errorMessage = "Der Eintrag konnte nicht gelöscht werden."
            return false
        }
    }

    private func loadMetadata() {
        guard let data = userDefaults.data(forKey: Self.metadataStorageKey),
              let decoded = try? JSONDecoder().decode([PasswordItem].self, from: data)
        else {
            items = []
            return
        }
        items = decoded
    }

    private func saveMetadata() {
        guard let encoded = try? JSONEncoder().encode(items) else {
            return
        }
        userDefaults.set(encoded, forKey: Self.metadataStorageKey)
    }
    
    func clearAllUnlockedPasswords(){
        unlockedPasswords.removeAll()
        errorMessage = nil
    }
}
