// ============================================================================
// WALLET MOCK — TELA
// ============================================================================
// Monta o link que a Apple Wallet manda ao app do emissor e abre o app:
//
//   <scheme>://<host>/<path>?<chave>=<valor>&…
//
// O destino é o `appLaunchURL` do pass. O valor do gerador é só o padrão: a
// pessoa troca scheme, host e path na tela, sem build novo. Os parâmetros são
// uma lista livre (padrão: `deviceAccountIdentifier`). Os presets apontam para
// os passes pendentes que o mock nativo da lib semeia (PassPresets.swift).
//
// O campo "Link livre", fixo no rodapé, é o que o botão abre. O formulário
// preenche o campo a cada mudança; a pessoa pode editar o texto à mão depois.
// Destinos salvos, histórico e o último estado da tela ficam no aparelho
// (MockStore.swift).

import SwiftUI
import UIKit

struct ContentView: View {

    @StateObject private var store = MockStore(initialScreen: ScreenState(link: LaunchLink(
        scheme: Self.infoValue("TargetURLScheme"),
        host: Self.infoValue("TargetURLHost"),
        path: Self.infoValue("TargetURLPath"),
        parameters: [
            LinkParameter(key: WalletParameter.deviceAccountIdentifier, value: ""),
        ]
    )))
    @State private var status: String?
    @State private var isNamingDestination = false
    @State private var destinationName = ""

    private var link: LaunchLink { store.screen.link }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("MOCK — não é a Apple Wallet")
                        .font(.caption.monospaced().bold())
                        .foregroundStyle(.white)
                        .padding(6)
                        .background(Color.orange, in: Capsule())
                }

                destinationSection
                savedDestinationsSection
                linkSection
                parametersSection
                targetPassSection

                historySection
            }
            .safeAreaInset(edge: .bottom) { openBar }
            .navigationTitle("Wallet Mock")
            .onAppear {
                if store.screen.freeText.isEmpty {
                    store.screen.freeText = link.urlString ?? ""
                }
            }
            .onChange(of: store.screen.link) { newLink in
                store.screen.freeText = newLink.urlString ?? ""
            }
            .alert("Salvar destino", isPresented: $isNamingDestination) {
                TextField("nome", text: $destinationName)
                Button("Salvar") { store.saveDestination(named: destinationName) }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Um nome que já existe tem o destino trocado.")
            }
        }
    }

    // MARK: - Seções

    private var destinationSection: some View {
        Section {
            LabeledField(label: "scheme", text: $store.screen.link.scheme)
            LabeledField(label: "host", text: $store.screen.link.host)
            LabeledField(label: "path", text: $store.screen.link.path)
        } header: {
            Text("Destino (appLaunchURL)")
        } footer: {
            Text("O padrão vem do gerador do projeto. Mude aqui para abrir outro app.")
        }
    }

    private var savedDestinationsSection: some View {
        Section {
            ForEach(store.destinations) { destination in
                Button {
                    store.useDestination(destination)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(destination.name)
                            Text(Self.appLaunchURL(of: destination))
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer()
                        if destination.matches(link) {
                            Image(systemName: "checkmark").foregroundStyle(.tint)
                        }
                    }
                }
                .foregroundStyle(.primary)
            }
            .onDelete { store.deleteDestinations(at: $0) }
            Button("Salvar destino atual…") {
                destinationName = store.destinations.first { $0.matches(link) }?.name ?? ""
                isNamingDestination = true
            }
        } header: {
            Text("Destinos salvos")
        } footer: {
            Text("Toque para usar; deslize para apagar. Ficam só neste aparelho.")
        }
    }

    private var linkSection: some View {
        Section("Link") {
            Picker("Formato", selection: $store.screen.link.format) {
                Text("app://").tag(LinkFormat.hierarchical)
                Text("app:").tag(LinkFormat.opaque)
            }
            .pickerStyle(.segmented)
        }
    }

    private var parametersSection: some View {
        Section {
            ForEach($store.screen.link.parameters) { $parameter in
                HStack {
                    TextField("chave", text: $parameter.key)
                    Text("=").foregroundStyle(.secondary)
                    TextField("valor", text: $parameter.value)
                    Button {
                        store.screen.link.parameters.removeAll { $0.id == parameter.id }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    // Sem isso, o Form faz a linha inteira virar o botão.
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Apagar \(parameter.key)")
                }
                .technicalInput()
            }
            .onDelete { store.screen.link.parameters.remove(atOffsets: $0) }
            Button("Adicionar parâmetro") {
                store.screen.link.parameters.append(LinkParameter(key: "", value: ""))
            }
        } header: {
            Text("Parâmetros")
        } footer: {
            Text("Entram no link na ordem da lista. Toque no x para apagar. Chave vazia fica de fora.")
        }
    }

    private var targetPassSection: some View {
        Section {
            Picker("Preset", selection: presetSelection) {
                Text("Nenhum").tag(PassPreset?.none)
                ForEach(PassPresets.all) { preset in
                    Text(preset.label).tag(PassPreset?.some(preset))
                }
            }
            .pickerStyle(.menu)
        } header: {
            Text("Pass alvo")
        } footer: {
            Text("Presets: passes pendentes do mock nativo. O preset preenche `deviceAccountIdentifier`, `serialNumber` e `passTypeIdentifier` que estiverem na lista; sem nenhum deles, adiciona `deviceAccountIdentifier`. O app de destino precisa estar no mesmo cenário. Para um pass que nasceu do push, copie o id na lista de passes e cole no valor.")
        }
    }

    private var historySection: some View {
        Section {
            if store.history.isEmpty {
                Text("Nenhum link enviado ainda.").foregroundStyle(.secondary)
            }
            ForEach(store.history) { entry in
                Button {
                    open(entry.url)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(entry.url)
                            .font(.caption.monospaced())
                            .lineLimit(3)
                        Text(entry.date, style: .time)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .foregroundStyle(.primary)
            }
            if !store.history.isEmpty {
                Button("Limpar histórico", role: .destructive) { store.clearHistory() }
            }
        } header: {
            Text("Histórico")
        } footer: {
            Text("Os últimos \(MockStore.historyLimit) links enviados. Toque para abrir de novo, exatamente como foi.")
        }
    }

    /// Campo "Link livre" e botão fixos no rodapé, à vista enquanto a pessoa edita.
    private var openBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Link livre")
                .font(.caption)
                .foregroundStyle(.secondary)
            TextField("app://host/path?chave=valor", text: $store.screen.freeText, axis: .vertical)
                .technicalInput()
                .lineLimit(1...4)
                .padding(8)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button("Abrir app") { open(store.screen.freeText) }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.screen.freeText.isEmpty)
                if let status {
                    Text(status).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial)
    }

    // MARK: - Ações

    /// Preset cujas chaves presentes na lista têm os valores dele.
    /// Escolher um preenche essas chaves; sem nenhuma, adiciona `deviceAccountIdentifier`.
    private var presetSelection: Binding<PassPreset?> {
        Binding(
            get: {
                PassPresets.all.first { preset in
                    let present = preset.values.filter { parameterIndex($0.key) != nil }
                    return !present.isEmpty && present.allSatisfy { parameter($0.key) == $0.value }
                }
            },
            set: { preset in
                guard let preset else { return }
                let present = preset.values.filter { parameterIndex($0.key) != nil }
                guard !present.isEmpty else {
                    store.screen.link.parameters.append(LinkParameter(
                        key: WalletParameter.deviceAccountIdentifier,
                        value: preset.deviceAccountIdentifier
                    ))
                    return
                }
                for (key, value) in present {
                    if let index = parameterIndex(key) {
                        store.screen.link.parameters[index].value = value
                    }
                }
            }
        )
    }

    private func parameterIndex(_ key: String) -> Int? {
        link.parameters.firstIndex { $0.key.trimmingCharacters(in: .whitespaces) == key }
    }

    private func parameter(_ key: String) -> String? {
        parameterIndex(key).map { link.parameters[$0].value }
    }

    private func open(_ urlString: String) {
        guard let url = Self.url(exactly: urlString) else {
            status = "O iOS não aceita esse texto como URL."
            return
        }
        store.recordSent(urlString)
        UIApplication.shared.open(url) { opened in
            status = opened ? "Abriu." : "Nenhum app com esse scheme."
        }
    }

    /// URL com o texto exato: no iOS 17+, `URL(string:)` recodificaria um `%` inválido.
    private static func url(exactly text: String) -> URL? {
        if #available(iOS 17, *) {
            return URL(string: text, encodingInvalidCharacters: false)
        }
        return URL(string: text)
    }

    /// O `appLaunchURL` do destino, sem parâmetros.
    private static func appLaunchURL(of destination: SavedDestination) -> String {
        let link = LaunchLink(scheme: destination.scheme, host: destination.host, path: destination.path)
        return link.urlString ?? "\(destination.scheme)://\(destination.host)/\(destination.path)"
    }

    private static func infoValue(_ key: String) -> String {
        (Bundle.main.object(forInfoDictionaryKey: key) as? String) ?? ""
    }
}

/// Campo de uma linha com rótulo fixo à esquerda.
private struct LabeledField: View {
    let label: String
    @Binding var text: String

    var body: some View {
        HStack {
            Text(label)
                .font(.footnote.monospaced())
                .foregroundStyle(.secondary)
                .frame(width: 56, alignment: .leading)
            TextField(label, text: $text)
                .technicalInput()
        }
    }
}

private extension View {
    /// Texto técnico: monoespaçado, sem maiúscula automática nem correção.
    func technicalInput() -> some View {
        textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(.footnote.monospaced())
    }
}
