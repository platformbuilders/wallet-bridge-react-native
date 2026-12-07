// ============================================================================
// WALLET MOCK — TELA
// ============================================================================
// Monta o link que a Apple Wallet manda ao app do emissor e abre o app:
//
//   frente do pass: <scheme>://<host>/<path>?serialNumber=…&passTypeIdentifier=…&action=…
//   verso do pass:  <scheme>://<host>/<path>
//
// O destino é o `appLaunchURL` do pass. O valor do gerador é só o padrão: a
// pessoa troca scheme, host e path na tela, sem build novo. Os presets apontam
// para os passes pendentes que o mock nativo da lib semeia (PassPresets.swift).
// Destinos salvos, histórico e o último estado da tela ficam no aparelho
// (MockStore.swift).

import SwiftUI
import UIKit

struct ContentView: View {

    @StateObject private var store = MockStore(initialScreen: ScreenState(link: LaunchLink(
        scheme: Self.infoValue("TargetURLScheme"),
        host: Self.infoValue("TargetURLHost"),
        path: Self.infoValue("TargetURLPath"),
        walletParameters: [
            LinkParameter(key: WalletParameter.serialNumber, value: ""),
            LinkParameter(key: WalletParameter.passTypeIdentifier, value: PassPresets.passTypeIdentifier),
            LinkParameter(key: WalletParameter.action, value: "verify"),
        ]
    )))
    @State private var status: String?
    @State private var isNamingDestination = false
    @State private var destinationName = ""

    private var link: LaunchLink { store.screen.link }

    /// Link que será aberto: o montado ou o texto do "link livre", como foi digitado.
    private var urlString: String? {
        if store.screen.isFreeText {
            return store.screen.freeText.isEmpty ? nil : store.screen.freeText
        }
        return link.urlString
    }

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

                Section {
                    Toggle("Link livre", isOn: $store.screen.isFreeText)
                } footer: {
                    Text("Abre o texto exatamente como foi digitado.")
                }

                if store.screen.isFreeText {
                    Section("Link livre") {
                        TextField("app://host/path?chave=valor", text: $store.screen.freeText, axis: .vertical)
                            .technicalInput()
                    }
                } else {
                    destinationSection
                    savedDestinationsSection
                    linkSection
                    if link.side == .front {
                        walletParametersSection
                        targetPassSection
                        extrasSection
                    }
                }

                historySection
            }
            .safeAreaInset(edge: .bottom) { openBar }
            .navigationTitle("Wallet Mock")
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
            Picker("Entrada", selection: $store.screen.link.side) {
                Text("Frente do pass").tag(LinkSide.front)
                Text("Verso do pass").tag(LinkSide.back)
            }
            .pickerStyle(.segmented)
            Picker("Formato", selection: $store.screen.link.format) {
                Text("app://").tag(LinkFormat.hierarchical)
                Text("app:").tag(LinkFormat.opaque)
            }
            .pickerStyle(.segmented)
        }
    }

    private var walletParametersSection: some View {
        Section {
            ForEach($store.screen.link.walletParameters) { $parameter in
                VStack(alignment: .leading, spacing: 4) {
                    Toggle(parameter.key, isOn: $parameter.isOn)
                        .font(.footnote.monospaced())
                    TextField("valor", text: $parameter.value)
                        .technicalInput()
                        .disabled(!parameter.isOn)
                        .foregroundStyle(parameter.isOn ? .primary : .secondary)
                }
            }
        } header: {
            Text("Parâmetros da Wallet")
        } footer: {
            Text("Desligado, o parâmetro sai do link.")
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
            Button("Colar serialNumber da área de transferência") {
                setWalletParameter(WalletParameter.serialNumber, to: UIPasteboard.general.string ?? "")
            }
        } header: {
            Text("Pass alvo")
        } footer: {
            Text("Presets: passes pendentes do mock nativo. O app de destino precisa estar no mesmo cenário. Para um pass que nasceu do push, copie o serial na lista de passes e cole aqui.")
        }
    }

    private var extrasSection: some View {
        Section("Parâmetros extras") {
            ForEach($store.screen.link.extras) { $extra in
                HStack {
                    TextField("chave", text: $extra.key)
                    Text("=").foregroundStyle(.secondary)
                    TextField("valor", text: $extra.value)
                }
                .technicalInput()
            }
            .onDelete { store.screen.link.extras.remove(atOffsets: $0) }
            Button("Adicionar parâmetro") {
                store.screen.link.extras.append(LinkParameter(key: "", value: ""))
            }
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

    /// Prévia e botão fixos no rodapé, à vista enquanto a pessoa edita.
    private var openBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(urlString ?? (store.screen.isFreeText ? "Digite o link." : "URL inválida: confira o scheme."))
                .font(.footnote.monospaced())
                .foregroundStyle(urlString == nil ? .red : .primary)
                .textSelection(.enabled)
                .lineLimit(4)
            HStack {
                Button("Abrir app") {
                    if let urlString { open(urlString) }
                }
                    .buttonStyle(.borderedProminent)
                    .disabled(urlString == nil)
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

    /// Preset que bate com o `serialNumber` e o `passTypeIdentifier` da tela; escolher um preenche os dois.
    private var presetSelection: Binding<PassPreset?> {
        Binding(
            get: {
                PassPresets.all.first { preset in
                    walletParameter(WalletParameter.serialNumber) == preset.serialNumber
                        && walletParameter(WalletParameter.passTypeIdentifier) == PassPresets.passTypeIdentifier
                }
            },
            set: { preset in
                guard let preset else { return }
                setWalletParameter(WalletParameter.serialNumber, to: preset.serialNumber)
                setWalletParameter(WalletParameter.passTypeIdentifier, to: PassPresets.passTypeIdentifier)
            }
        )
    }

    private func walletParameter(_ key: String) -> String? {
        link.walletParameters.first { $0.key == key }?.value
    }

    private func setWalletParameter(_ key: String, to value: String) {
        guard let index = link.walletParameters.firstIndex(where: { $0.key == key }) else { return }
        store.screen.link.walletParameters[index].value = value
        store.screen.link.walletParameters[index].isOn = true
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

    /// O `appLaunchURL` do destino, sem parâmetros, como o verso do pass abriria.
    private static func appLaunchURL(of destination: SavedDestination) -> String {
        let link = LaunchLink(scheme: destination.scheme, host: destination.host, path: destination.path, side: .back)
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
