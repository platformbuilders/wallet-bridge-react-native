// ============================================================================
// WALLET MOCK — LINK
// ============================================================================
// Monta o link que a Apple Wallet manda ao app do emissor na In-App
// Verification. O destino é o `appLaunchURL` do pass (scheme, host e path).
// Na frente do pass, a Wallet junta parâmetros como `serialNumber`,
// `passTypeIdentifier` e `action`; no verso, abre só o `appLaunchURL`.
//
// Só Foundation, sem UIKit.

import Foundation

/// Nomes dos parâmetros que a Wallet manda na frente do pass.
enum WalletParameter {
    static let serialNumber = "serialNumber"
    static let passTypeIdentifier = "passTypeIdentifier"
    static let action = "action"
}

/// De onde a pessoa abriu o app na Wallet.
enum LinkSide: String, Codable {
    /// Frente do pass: `appLaunchURL` com os parâmetros ligados.
    case front
    /// Verso do pass: só o `appLaunchURL`.
    case back
}

/// Forma do link: `app://host/path` ou `app:host/path`.
enum LinkFormat: String, Codable {
    case hierarchical
    case opaque
}

struct LinkParameter: Identifiable, Codable, Equatable {
    var id = UUID()
    var key: String
    var value: String
    var isOn = true
}

/// `Codable` para a tela voltar como estava (MockStore.swift).
struct LaunchLink: Codable, Equatable {
    var scheme: String
    var host: String
    var path: String
    var side: LinkSide = .front
    var format: LinkFormat = .hierarchical
    /// Parâmetros da Wallet (`serialNumber`, `passTypeIdentifier`, `action`), na ordem.
    var walletParameters: [LinkParameter] = []
    /// Parâmetros extras, depois dos da Wallet.
    var extras: [LinkParameter] = []

    /// O link pronto para abrir, ou `nil` quando o scheme não é válido.
    var urlString: String? {
        let scheme = scheme.trimmingCharacters(in: .whitespaces)
        guard Self.isValidScheme(scheme) else { return nil }

        var link = scheme + (format == .hierarchical ? "://" : ":")
        link += Self.encode(host.trimmingCharacters(in: .whitespaces), allowed: .urlHostAllowed)

        let path = path.trimmingCharacters(in: .whitespaces)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if !path.isEmpty {
            link += "/" + Self.encode(path, allowed: .urlPathAllowed)
        }

        if side == .front {
            let query = (walletParameters + extras)
                .filter { $0.isOn && !$0.key.trimmingCharacters(in: .whitespaces).isEmpty }
                .map { Self.encodeQuery($0.key) + "=" + Self.encodeQuery($0.value) }
                .joined(separator: "&")
            if !query.isEmpty {
                link += "?" + query
            }
        }

        return URL(string: link) == nil ? nil : link
    }

    /// RFC 3986: letra, depois letras, dígitos, `+`, `-` ou `.`.
    private static func isValidScheme(_ scheme: String) -> Bool {
        scheme.range(of: "^[A-Za-z][A-Za-z0-9+.-]*$", options: .regularExpression) != nil
    }

    private static func encode(_ text: String, allowed: CharacterSet) -> String {
        text.addingPercentEncoding(withAllowedCharacters: allowed) ?? text
    }

    /// Também codifica `&`, `=`, `+` e `#`, que mudariam a leitura da query.
    private static func encodeQuery(_ text: String) -> String {
        encode(text, allowed: CharacterSet.urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+#")))
    }
}
