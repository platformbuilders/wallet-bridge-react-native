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

import SwiftUI
import UIKit

struct ContentView: View {

    @State private var link = LaunchLink(
        scheme: Self.infoValue("TargetURLScheme"),
        host: Self.infoValue("TargetURLHost"),
        path: Self.infoValue("TargetURLPath"),
        walletParameters: [
            LinkParameter(key: WalletParameter.serialNumber, value: ""),
            LinkParameter(key: WalletParameter.passTypeIdentifier, value: PassPresets.passTypeIdentifier),
            LinkParameter(key: WalletParameter.action, value: "verify"),
        ]
    )
    @State private var isFreeText = false
    @State private var freeText = ""
    @State private var status: String?

    /// Link que será aberto: o montado ou o texto do "link livre", como foi digitado.
    private var urlString: String? {
        if isFreeText {
            return freeText.isEmpty ? nil : freeText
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
                    Toggle("Link livre", isOn: $isFreeText)
                } footer: {
                    Text("Abre o texto exatamente como foi digitado.")
                }

                if isFreeText {
                    Section("Link livre") {
                        TextField("app://host/path?chave=valor", text: $freeText, axis: .vertical)
                            .technicalInput()
                    }
                } else {
                    destinationSection
                    linkSection
                    if link.side == .front {
                        walletParametersSection
                        targetPassSection
                        extrasSection
                    }
                }
            }
            .safeAreaInset(edge: .bottom) { openBar }
            .navigationTitle("Wallet Mock")
        }
    }

    // MARK: - Seções

    private var destinationSection: some View {
        Section {
            LabeledField(label: "scheme", text: $link.scheme)
            LabeledField(label: "host", text: $link.host)
            LabeledField(label: "path", text: $link.path)
        } header: {
            Text("Destino (appLaunchURL)")
        } footer: {
            Text("O padrão vem do gerador do projeto. Mude aqui para abrir outro app.")
        }
    }

    private var linkSection: some View {
        Section("Link") {
            Picker("Entrada", selection: $link.side) {
                Text("Frente do pass").tag(LinkSide.front)
                Text("Verso do pass").tag(LinkSide.back)
            }
            .pickerStyle(.segmented)
            Picker("Formato", selection: $link.format) {
                Text("app://").tag(LinkFormat.hierarchical)
                Text("app:").tag(LinkFormat.opaque)
            }
            .pickerStyle(.segmented)
        }
    }

    private var walletParametersSection: some View {
        Section {
            ForEach($link.walletParameters) { $parameter in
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
            ForEach($link.extras) { $extra in
                HStack {
                    TextField("chave", text: $extra.key)
                    Text("=").foregroundStyle(.secondary)
                    TextField("valor", text: $extra.value)
                }
                .technicalInput()
            }
            .onDelete { link.extras.remove(atOffsets: $0) }
            Button("Adicionar parâmetro") {
                link.extras.append(LinkParameter(key: "", value: ""))
            }
        }
    }

    /// Prévia e botão fixos no rodapé, à vista enquanto a pessoa edita.
    private var openBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(urlString ?? (isFreeText ? "Digite o link." : "URL inválida: confira o scheme."))
                .font(.footnote.monospaced())
                .foregroundStyle(urlString == nil ? .red : .primary)
                .textSelection(.enabled)
                .lineLimit(4)
            HStack {
                Button("Abrir app") { open() }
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
        link.walletParameters[index].value = value
        link.walletParameters[index].isOn = true
    }

    private func open() {
        guard let urlString else { return }
        guard let url = Self.url(exactly: urlString) else {
            status = "O iOS não aceita esse texto como URL."
            return
        }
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
