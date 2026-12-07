//
//  PasswordListView.swift
//  Password Manager
//
//  Created by Wu Liyu on 07.12.26.
//
import SwiftUI

struct PasswordListView: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel = PasswordVaultViewModel()
    @State private var isPresentingAddSheet = false

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.items.isEmpty {
                    ContentUnavailableView(
                        "Keine Passwörter",
                        systemImage: "lock.shield",
                        description: Text("Tippe oben rechts auf +, um einen mit Face ID geschützten Eintrag anzulegen.")
                    )
                } else {
                    List(viewModel.items) { item in
                        NavigationLink(value: item) {
                            HStack(spacing: 12) {
                                Image(systemName: "lock.fill")
                                    .foregroundStyle(.secondary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.headline)
                                    Text(item.username.isEmpty ? "-" : item.username)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }
            }
            .navigationTitle("Passwörter")
            .navigationDestination(for: PasswordItem.self) { item in
                PasswordDetailView(item: item, viewModel: viewModel)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isPresentingAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                            .fontWeight(.semibold)
                    }
                    .accessibilityLabel("Neuer Eintrag")
                }
            }
            .sheet(isPresented: $isPresentingAddSheet) {
                AddPasswordView(viewModel: viewModel)
            }
        }
        onChange(of: scenePhase) {
                    if scenePhase == .background {
                        viewModel.clearAllUnlockedPasswords()
                    }
                }
    }
}
