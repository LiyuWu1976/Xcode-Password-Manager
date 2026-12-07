//
//  AddPasswordView.swift
//  Password Manager
//
//  Created by Wu Liyu on 07.12.26.
//
import SwiftUI

struct AddPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @Bindable var viewModel: PasswordVaultViewModel

    @State private var title = ""
    @State private var username = ""
    @State private var password = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Titel", text: $title)
                        .textInputAutocapitalization(.words)
                    TextField("Benutzername", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Passwort", text: $password)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }

                Section {
                    Text("Das Passwort wird mit Face ID geschützt. Ein Gerätecode muss eingerichtet sein.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage = viewModel.errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task {
                            let saved = await viewModel.addEntry(
                                title: title,
                                username: username,
                                password: password
                            )
                            if saved {
                                password = ""
                                dismiss()
                            }
                        }
                    } label: {
                        Text("Speichern")
                            .frame(maxWidth: .infinity)
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                    .listRowBackground(Color.clear)
                }
            }
            .navigationTitle("Neuer Eintrag")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Abbrechen") {
                        viewModel.errorMessage = nil
                        password = ""
                        dismiss()
                    }
                }
            }
            .onDisappear {
                password = ""
            }
        }
    }
}
