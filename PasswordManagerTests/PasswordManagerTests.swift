//
//  PasswordManagerTests.swift
//  PasswordManagerTests
//
//  Created by Wu Liyu on 07.12.26.
//

import Foundation
import Security
import Testing
@testable import Password_Manager

@Suite("Password Vault Unit Tests")
struct PasswordManagerTests {
    @Test("Validates non-empty title and password")
    @MainActor
    func validateValidInput() throws {
        try PasswordItem.validateInput(title: "GitHub", password: "secret")
    }

    @Test("Rejects empty title and empty password")
    @MainActor
    func validateInvalidInput() {
        #expect(throws: PasswordItem.ValidationError.emptyTitle) {
            try PasswordItem.validateInput(title: "   ", password: "secret")
        }
        #expect(throws: PasswordItem.ValidationError.emptyPassword) {
            try PasswordItem.validateInput(title: "GitHub", password: "")
        }
    }

    @Test("Maps OSStatus codes accurately")
    @MainActor
    func mapOSStatusCodes() {
        #expect(KeychainStoreError.map(status: errSecDuplicateItem) == .duplicateItem)
        #expect(KeychainStoreError.map(status: errSecItemNotFound, isReadWithBiometrics: false) == .itemNotFound)
        #expect(KeychainStoreError.map(status: errSecItemNotFound, isReadWithBiometrics: true) == .biometricsInvalidated)
        #expect(KeychainStoreError.map(status: errSecUserCanceled) == .userCanceled)
        #expect(KeychainStoreError.map(status: errSecAuthFailed) == .authFailed)
    }

    @Test("Generates deterministic unique account keys")
    @MainActor
    func uniqueAccountKeyGeneration() {
        let id1 = UUID()
        let id2 = UUID()
        #expect(PasswordItem.makeAccountKey(id: id1) != PasswordItem.makeAccountKey(id: id2))
    }
}
