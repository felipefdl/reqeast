//
//  EnvironmentManagerView.swift
//  Reqeast
//

import SwiftUI

struct EnvironmentManagerView: View {
    @Binding var environments: [ApiEnvironment]
    let projectId: UUID
    @Environment(\.dismiss) private var dismiss

    @State private var newEnvName = ""

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            HStack {
                Text("Environments")
                    .font(.headline)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if environments.isEmpty {
                        environmentEmptyState
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    } else {
                        ForEach($environments) { $env in
                            EnvironmentEditorView(environment: $env)
                            Divider()
                        }
                    }

                    HStack(spacing: 8) {
                        TextField("New Environment", text: $newEnvName)
                            .devTextInput()
                            .onSubmit(addEnvironment)
                        Button("Add", action: addEnvironment)
                            .disabled(newEnvName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(16)
            }

            Divider()

            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .frame(width: 500, height: 500)
        #else
        NavigationStack {
            List {
                if environments.isEmpty {
                    Section {
                        environmentEmptyState
                    }
                } else {
                    ForEach($environments) { $env in
                        EnvironmentEditorView(environment: $env)
                    }
                }

                Section {
                    HStack {
                        TextField("New Environment", text: $newEnvName)
                            .devTextInput()
                            .onSubmit(addEnvironment)
                        Button("Add", action: addEnvironment)
                            .disabled(newEnvName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .navigationTitle("Environments")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
            }
        }
        #endif
    }

    private func addEnvironment() {
        let name = newEnvName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        environments.append(ApiEnvironment(projectId: projectId, name: name))
        newEnvName = ""
    }

    private var environmentEmptyState: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Environments let you define reusable variables for your requests.")

            VStack(alignment: .leading, spacing: 4) {
                Text("Variable:  host = api.example.com")
                Text("URL:       https://{{host}}/users")
            }
            .font(.system(.callout, design: .monospaced))

            Text("Use {{variable}} in URLs, headers, body, and auth fields.")
        }
        .foregroundStyle(.secondary)
    }
}
