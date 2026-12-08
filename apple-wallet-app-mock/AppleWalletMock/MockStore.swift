// ============================================================================
// WALLET MOCK — ESTADO SALVO
// ============================================================================
// O que a pessoa configurou fica no aparelho, em `UserDefaults`, e volta quando
// o app de mock abre de novo:
//
// - o estado da tela: destino, formato, parâmetros e o texto do link livre;
// - os destinos salvos com nome, para trocar de app alvo sem digitar de novo;
// - o histórico dos últimos links enviados, para reenviar com um toque.
//
// Nenhum destino vem de fábrica: os destinos só entram digitados na tela.
//
// Só Foundation e Combine, sem UIKit.

import Combine
import Foundation

/// Estado da tela que volta ao abrir o app de mock de novo.
struct ScreenState: Codable, Equatable {
    var link: LaunchLink
    /// Texto do campo "Link livre": o que o botão "Abrir app" abre.
    var freeText = ""
}

/// `appLaunchURL` salvo com um nome (por exemplo, o example ou o app de uma brand).
struct SavedDestination: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var scheme: String
    var host: String
    var path: String

    func matches(_ link: LaunchLink) -> Bool {
        scheme == link.scheme && host == link.host && path == link.path
    }
}

/// Link enviado pelo botão "Abrir app", exatamente como foi aberto.
struct SentLink: Codable, Identifiable, Equatable {
    var id = UUID()
    var url: String
    var date: Date
}

final class MockStore: ObservableObject {
    /// Quantos links o histórico guarda; o mais antigo sai primeiro.
    static let historyLimit = 10

    private enum Key {
        static let screen = "walletMock.screen"
        static let destinations = "walletMock.destinations"
        static let history = "walletMock.history"
    }

    @Published var screen: ScreenState {
        didSet { save(screen, forKey: Key.screen) }
    }
    @Published private(set) var destinations: [SavedDestination] {
        didSet { save(destinations, forKey: Key.destinations) }
    }
    @Published private(set) var history: [SentLink] {
        didSet { save(history, forKey: Key.history) }
    }

    private let defaults: UserDefaults

    /// `initialScreen` vale só na primeira abertura, ou quando o estado salvo não decodifica mais.
    init(initialScreen: ScreenState, defaults: UserDefaults = .standard) {
        self.defaults = defaults
        screen = Self.load(ScreenState.self, forKey: Key.screen, from: defaults) ?? initialScreen
        destinations = Self.load([SavedDestination].self, forKey: Key.destinations, from: defaults) ?? []
        history = Self.load([SentLink].self, forKey: Key.history, from: defaults) ?? []
    }

    // MARK: - Destinos

    /// Salva o destino da tela com o nome dado. Um nome que já existe tem o destino trocado.
    func saveDestination(named name: String) {
        let name = name.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let link = screen.link
        if let index = destinations.firstIndex(where: { $0.name == name }) {
            destinations[index].scheme = link.scheme
            destinations[index].host = link.host
            destinations[index].path = link.path
        } else {
            destinations.append(SavedDestination(name: name, scheme: link.scheme, host: link.host, path: link.path))
        }
    }

    func useDestination(_ destination: SavedDestination) {
        screen.link.scheme = destination.scheme
        screen.link.host = destination.host
        screen.link.path = destination.path
    }

    func deleteDestinations(at offsets: IndexSet) {
        destinations = destinations.enumerated()
            .filter { !offsets.contains($0.offset) }
            .map(\.element)
    }

    // MARK: - Histórico

    /// Põe o link no topo do histórico. Um link repetido sobe, em vez de aparecer duas vezes.
    func recordSent(_ url: String) {
        var entries = history.filter { $0.url != url }
        entries.insert(SentLink(url: url, date: Date()), at: 0)
        history = Array(entries.prefix(Self.historyLimit))
    }

    func clearHistory() {
        history = []
    }

    // MARK: - UserDefaults

    private func save<Value: Encodable>(_ value: Value, forKey key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    private static func load<Value: Decodable>(_ type: Value.Type, forKey key: String, from defaults: UserDefaults) -> Value? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
