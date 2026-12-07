//
//  PasswordDetailView.swift
//  Password Manager
//
//  Created by Wu Liyu on 07.12.26.
//
import SwiftUI

struct PasswordDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let item: PasswordItem
    @Bindable var viewModel: PasswordVaultViewModel

    @State private var isShowingRecreateSheet = false
    @State private var replacementPassword = ""

    var body: some View {
        List {
            if viewModel.isInvalidated(item) {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Eintrag nicht mehr lesbar")
                            .font(.headline)
                            .foregroundStyle(.red)
                        Text("Face ID wurde am Gerät neu eingerichtet oder geändert. Das gespeicherte Passwort ist dadurch verloren.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)

                    Button {
                        replacementPassword = ""
                        isShowingRecreateSheet = true
                    } label: {
                        Text("Eintrag neu anlegen")
                            .frame(maxWidth: .infinity)
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .listRowBackground(Color.clear)
                }
            } else {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Benutzername")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(item.username.isEmpty ? "-" : item.username)
                            .font(.body)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Passwort")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let secret = viewModel.password(for: item) {
                            HStack {
                                Text(secret)
                                    .font(.body.monospaced())
                                    .textSelection(.enabled)
                                Spacer()
                                Button("Verbergen") {
                                    viewModel.hidePassword(for: item)
                                }
                                .font(.subheadline)
                            }
                        } else {
                            HStack {
                                Text("••••••••••••")
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if viewModel.isLoading {
                                    ProgressView()
                                } else {
                                    Button("Face ID") {
                                        Task {
                                            await viewModel.unlockPassword(for: item)
                                        }
                                    }
                                    .font(.subheadline)
                                }
                            }
                        }
                    }
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(errorMessage)
                                .font(.subheadline)
                                .foregroundStyle(.red)
                            Button("Erneut versuchen") {
                                Task {
                                    await viewModel.unlockPassword(for: item)
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }

            Section {
                Button(role: .destructive) {
                    Task {
                        let deleted = await viewModel.deleteEntry(item)
                        if deleted {
                            dismiss()
                        }
                    }
                } label: {
                    Text("Eintrag löschen")
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.large)
        .task(id: item.id) {
            if viewModel.password(for: item) == nil && !viewModel.isInvalidated(item) {
                await viewModel.unlockPassword(for: item)
            }
        }
        .onDisappear {
            viewModel.clearTransientState(for: item.id)
        }
        .sheet(isPresented: $isShowingRecreateSheet) {
            NavigationStack {
                Form {
                    Section {
                        SecureField("Neues Passwort", text: $replacementPassword)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Text("Der alte, nicht mehr lesbare Keychain-Eintrag wird ersetzt und mit der aktuellen Face ID neu geschützt.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("Eintrag neu anlegen")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Abbrechen") {
                            replacementPassword = ""
                            isShowingRecreateSheet = false
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Speichern") {
                            Task {
                                let ok = await viewModel.recreatePassword(
                                    for: item,
                                    newPassword: replacementPassword
                                )
                                if ok {
                                    replacementPassword = ""
                                    isShowingRecreateSheet = false
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
