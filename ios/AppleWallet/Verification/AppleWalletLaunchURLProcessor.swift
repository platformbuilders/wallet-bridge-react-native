// ============================================================================
// APPLE WALLET — LINK DA WALLET (IN-APP VERIFICATION)
// ============================================================================
// A Wallet abre o app pelo `appLaunchURL` do pass. Na frente do pass, os
// parâmetros (`serialNumber`, `passTypeIdentifier`, `action`, "including, but
// not limited to") vêm na mesma URL; no verso, só o `appLaunchURL`. O link pode
// chegar sem `//` (`app:parametros`).
//
// Par do `WalletIntentProcessor` do Android: o app chama `process(_:)` no app
// delegate, e a lib repassa ao JS (`onLaunchURLReceived`) só as URLs que
// começam com um prefixo de `AppleWalletLaunchURLPrefixes` no Info.plist. O
// `appLaunchURL` é do emissor, e a lib não tem scheme de emissor.
//
// O app delegate chama `process(_:)` antes de o TurboModule existir (cold
// start). Por isso o link pendente fica aqui, estático, e não na fila do
// módulo. Fica só o último, entregue uma vez quando o módulo conecta o sink.
// Tudo roda na main thread (app delegate e methodQueue do módulo).
//
// Não há checagem de quem abriu o app: para app de outro time, o iOS entrega
// `sourceApplication` = nil, e a Wallet é da Apple.
//
// Log de diagnóstico (só em build Debug): cada URL que passa por `process(_:)`
// vira um log, casando ou não com um prefixo. Como o link, o log nasce antes
// do módulo: fica aqui, estático, até o JS ligar `setLogListener`, e então
// segue pelo mesmo evento de log do resto da lib.

import Foundation

@objc public final class AppleWalletLaunchURLProcessor: NSObject {

    @objc public static let prefixesInfoPlistKey = "AppleWalletLaunchURLPrefixes"

    private static let boundaryCharacters: Set<Character> = ["?", "/", "#"]
    private static let schemeSeparator: Character = ":"
    private static let authorityMarker = "//"

    private static var pendingEvent: NSDictionary?
    private static var sink: ((NSDictionary) -> Void)?
    private static weak var sinkOwner: AnyObject?

    static let tag = "AppleWallet-LaunchURL"

    /// Teto dos logs à espera do listener. Acima disso, o mais antigo sai.
    private static let pendingLogsLimit = 16
    private static var pendingLogs: [NSDictionary] = []
    private static var logSink: ((NSDictionary) -> Void)?
    private static weak var logSinkOwner: AnyObject?

    /// Parâmetros cujo valor aparece no log. Dos demais sai só o tamanho: o
    /// link pode trazer identificador de cartão.
    private static let loggedParameterKeys: Set<String> = [
        "passTypeIdentifier", "serialNumber", "action",
    ]

    /// Chamar em `application(_:open:options:)` e com `launchOptions[.url]` no
    /// `application(_:didFinishLaunchingWithOptions:)`. Devolve `true` se a URL
    /// é da Wallet (casou com um prefixo do Info.plist). Não consome a URL: o
    /// app segue repassando ao React Native (`RCTLinkingManager`).
    @objc @discardableResult
    public static func process(_ url: URL) -> Bool {
        let prefixes = configuredPrefixes()
        guard matches(url.absoluteString, prefixes: prefixes) else {
            log(.info, "Link ignorado: \(withoutQuery(url)) não casa com os prefixos \(prefixes).")
            return false
        }
        let delivery = hasSink ? "entregue ao JS" : "pendente até o JS ligar o listener"
        log(.info, "Link da Wallet recebido (\(delivery)): \(describe(url)).")
        deliver(event(for: url))
        return true
    }

    // MARK: - Ponte (AppleWallet.mm)

    /// Conecta o destino dos eventos e entrega o link pendente, uma vez.
    @objc public static func attachSink(
        owner: AnyObject,
        sink newSink: @escaping (NSDictionary) -> Void
    ) {
        sinkOwner = owner
        sink = newSink
        guard let event = pendingEvent else { return }
        pendingEvent = nil
        log(.info, "Link pendente entregue ao JS.")
        newSink(event)
    }

    /// Desconecta o destino, se ainda for o deste dono (um reload cria outro
    /// módulo antes de o anterior sair). Um dono desalocado já não recebe:
    /// `sinkOwner` é fraco, e sem dono o link volta a ficar pendente.
    @objc public static func detachSink(owner: AnyObject) {
        guard sinkOwner === owner else { return }
        sinkOwner = nil
        sink = nil
    }

    /// Conecta o destino dos logs e entrega os que ficaram à espera.
    @objc public static func attachLogSink(
        owner: AnyObject,
        sink newSink: @escaping (NSDictionary) -> Void
    ) {
        logSinkOwner = owner
        logSink = newSink
        let queued = pendingLogs
        pendingLogs.removeAll()
        queued.forEach(newSink)
    }

    /// Desconecta o destino dos logs, se ainda for o deste dono.
    @objc public static func detachLogSink(owner: AnyObject) {
        guard logSinkOwner === owner else { return }
        logSinkOwner = nil
        logSink = nil
    }

    // MARK: - Entrega

    private static var hasSink: Bool { sink != nil && sinkOwner != nil }

    private static func deliver(_ event: NSDictionary) {
        if let sink, sinkOwner != nil {
            sink(event)
            return
        }
        pendingEvent = event
    }

    // MARK: - Log

    private static let logTimeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()

    /// A hora vai na mensagem: o log pendente só chega ao JS depois.
    private static func log(_ level: AWLogLevel, _ message: String) {
        #if DEBUG
        let stamped = "[\(logTimeFormatter.string(from: Date()))] \(message)"
        AWDebugLog.write(tag: tag, level: level, message: stamped)
        let event = AWLogEvent(level: level, tag: tag, message: stamped).toDictionary() as NSDictionary
        if let logSink, logSinkOwner != nil {
            logSink(event)
            return
        }
        if pendingLogs.count >= pendingLogsLimit {
            pendingLogs.removeFirst()
        }
        pendingLogs.append(event)
        #endif
    }

    /// URL até a query, que pode trazer dado de outro deep link do app.
    static func withoutQuery(_ url: URL) -> String {
        let text = url.absoluteString
        guard let end = text.firstIndex(where: { $0 == "?" || $0 == "#" }) else {
            return text
        }
        return String(text[..<end])
    }

    /// URL sem a query e os parâmetros, com o valor só dos conhecidos.
    static func describe(_ url: URL) -> String {
        let items = parameters(of: url).map { item -> String in
            let key = item["key"] ?? ""
            let value = item["value"] ?? ""
            return loggedParameterKeys.contains(key)
                ? "\(key)=\(value)"
                : "\(key)=<\(value.count) caracteres>"
        }
        let list = items.isEmpty ? "sem parâmetros" : items.joined(separator: ", ")
        return "\(withoutQuery(url)) — \(list)"
    }

    private static func event(for url: URL) -> NSDictionary {
        [
            "url": url.absoluteString,
            "parameters": parameters(of: url),
        ]
    }

    // MARK: - Filtro

    private static func configuredPrefixes() -> [String] {
        Bundle.main.object(forInfoDictionaryKey: prefixesInfoPlistKey) as? [String] ?? []
    }

    static func matches(_ url: String, prefixes: [String]) -> Bool {
        prefixes.contains { matches(url, prefix: $0) }
    }

    /// `app://launch` casa com `app://launch`, `app://launch?…`, `app:launch?…`
    /// e `app://launch/…`, e não com `app://launchoutro`. O scheme é comparado
    /// sem diferenciar maiúsculas, como o iOS faz com URL schemes.
    static func matches(_ url: String, prefix: String) -> Bool {
        guard
            let target = splitScheme(url),
            let expected = splitScheme(prefix),
            !expected.scheme.isEmpty,
            target.scheme == expected.scheme,
            target.rest.hasPrefix(expected.rest)
        else { return false }

        let remainder = target.rest.dropFirst(expected.rest.count)
        guard let next = remainder.first, let last = expected.rest.last else {
            return true
        }
        return boundaryCharacters.contains(next) || boundaryCharacters.contains(last)
    }

    /// Scheme em minúsculas e o resto sem o `//` depois do `:`.
    private static func splitScheme(_ text: String) -> (scheme: String, rest: Substring)? {
        guard let separator = text.firstIndex(of: schemeSeparator) else { return nil }
        var rest = text[text.index(after: separator)...]
        if rest.hasPrefix(authorityMarker) {
            rest = rest.dropFirst(authorityMarker.count)
        }
        return (text[..<separator].lowercased(), rest)
    }

    // MARK: - Parâmetros

    /// Query na ordem, decodificada (`+` vira espaço). Chave repetida fica
    /// repetida, valor ausente vira `""`. Sem query, ou URL que o
    /// `URLComponents` não decompõe: lista vazia.
    static func parameters(of url: URL) -> [[String: String]] {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return []
        }
        components.percentEncodedQuery = components.percentEncodedQuery?
            .replacingOccurrences(of: "+", with: "%20")
        return (components.queryItems ?? []).map { item in
            ["key": item.name, "value": item.value ?? ""]
        }
    }
}
