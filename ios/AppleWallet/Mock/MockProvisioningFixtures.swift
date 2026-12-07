// ============================================================================
// APPLE WALLET MOCK — CENÁRIOS E FIXTURES (só Debug)
// ============================================================================
// Tudo aqui é falso e inerte: nenhum certificado, chave ou dado de cartão real.
// Os valores decodificados começam com "FAKE_". Sem emissor nem bandeira fixa:
// rede e nome vêm da config que o app manda, e os FPANIDs semeados podem ser
// passados em `configure({ primaryAccountIdentifiers })`.

#if DEBUG

import Foundation

/// Cenários do mock. Espelha AppleWalletMockScenario no TS.
enum AWScenario: String, CaseIterable {
    /// Wallet vazia; push conclui no iPhone.
    case happyPush = "HAPPY_PUSH"
    /// Watch pareado; a sheet oferece adicionar também ao Watch.
    case phoneAndWatch = "PHONE_AND_WATCH"
    /// Mesmo cartão no iPhone (ativo) e no Watch (pendente).
    case mixedDeviceStates = "MIXED_DEVICE_STATES"
    /// Vários passes pendentes de ativação, em devices diferentes.
    case multiplePending = "MULTIPLE_PENDING"
    /// Um pass desativado e um ativo.
    case deactivated = "DEACTIVATED"
    /// Um pass em ativação (aguardando o emissor).
    case activating = "ACTIVATING"
    /// Usuário cancela na sheet.
    case userCanceled = "USER_CANCELED"
    case entitlementMissing = "ENTITLEMENT_MISSING"
    case noSecureElement = "NO_SECURE_ELEMENT"
    /// `canAddSecureElementPass` responde `false`; o provisioning segue (decidir é do app).
    case alreadyAdded = "ALREADY_ADDED"
    /// O PassKit rejeita o passo 2.
    case invalidActivationData = "INVALID_ACTIVATION_DATA"
    /// `activatePass` falha.
    case activationFailed = "ACTIVATION_FAILED"

    /// Cenários em que há um Apple Watch pareado.
    var hasWatch: Bool {
        switch self {
        case .phoneAndWatch, .mixedDeviceStates, .multiplePending: return true
        default: return false
        }
    }
}

enum MockProvisioningFixtures {

    static let passTypeIdentifier = "pass.com.builders.wallet.mock"

    private static func base64(_ plain: String) -> String {
        Data(plain.utf8).base64EncodedString()
    }

    private static func uniqueSuffix() -> String {
        "\(Int(Date().timeIntervalSince1970 * 1000))_\(Int.random(in: 0..<100_000))"
    }

    static func defaultPrimaryAccountIdentifiers() -> [String] {
        ["FAKE_FPANID_1", "FAKE_FPANID_2", "FAKE_FPANID_3"]
    }

    // MARK: - Handshake

    static func certificatesEvent(requestId: String) -> AWProvisioningCertificatesEvent {
        let suffix = uniqueSuffix()
        return AWProvisioningCertificatesEvent(
            requestId: requestId,
            certificates: [
                base64("FAKE_LEAF_CERT|oid=\(AWConst.appleLeafCertOID)|req=\(suffix)"),
                base64("FAKE_SUB_CA_CERT|req=\(suffix)"),
            ],
            nonce: base64("FAKE_NONCE|\(suffix)"),
            nonceSignature: base64("FAKE_NONCE_SIGNATURE|\(suffix)")
        )
    }

    // MARK: - Passes

    /// `idSuffix` entra no `serialNumber` e no `deviceAccountIdentifier`, seguido
    /// do device (`LOCAL` ou `REMOTE`).
    static func pass(
        idSuffix: String,
        primaryAccountIdentifier: String,
        primaryAccountNumberSuffix: String,
        remote: Bool,
        state: AWActivationState,
        description: String
    ) -> AWPaymentPass {
        let device = remote ? "REMOTE" : "LOCAL"
        let pass = AWPaymentPass()
        pass.primaryAccountIdentifier = primaryAccountIdentifier
        pass.primaryAccountNumberSuffix = primaryAccountNumberSuffix
        pass.deviceAccountIdentifier = "FAKE_DPANID_\(idSuffix)_\(device)"
        pass.deviceAccountNumberSuffix = String(Int.random(in: 1000...9999))
        pass.serialNumber = "FAKE_SERIAL_\(idSuffix)_\(device)"
        pass.passTypeIdentifier = passTypeIdentifier
        pass.activationState = state
        // Como o PassKit devolve: o app decide o que é iPhone ou Watch.
        pass.isRemote = remote
        pass.deviceName = remote ? "Apple Watch" : "iPhone"
        pass.localizedDescription = description
        return pass
    }

    /// Pass recém-provisionado a partir da config do app. Nasce pendente:
    /// quem ativa é o emissor (como o token do Google/Samsung). Os ids são
    /// aleatórios: cada push cria um pass novo.
    static func provisionedPass(
        config: AWProvisioningRequestConfig,
        remote: Bool
    ) -> AWPaymentPass {
        pass(
            idSuffix: uniqueSuffix(),
            primaryAccountIdentifier: config.primaryAccountIdentifier
                ?? "FAKE_FPANID_\(uniqueSuffix())",
            primaryAccountNumberSuffix: config.primaryAccountSuffix,
            remote: remote,
            state: .requiresActivation,
            description: config.localizedDescription
        )
    }

    /// Passes que já estão na Wallet ao entrar no cenário. Os ids são fixos,
    /// derivados do cenário, do cartão e do device (por exemplo,
    /// `FAKE_SERIAL_MULTIPLE_PENDING_2_REMOTE`): um link de teste aponta para
    /// um pass que existe. O README lista esses ids.
    static func seed(
        for scenario: AWScenario,
        primaryAccountIdentifiers ids: [String]
    ) -> [AWPaymentPass] {
        /// Pass do cartão `index` (0, 1…): FPANID da config, final "1111", "2222"…
        func card(_ index: Int, remote: Bool, state: AWActivationState) -> AWPaymentPass {
            let number = index + 1
            return pass(
                idSuffix: "\(scenario.rawValue)_\(number)",
                primaryAccountIdentifier: index < ids.count ? ids[index] : "FAKE_FPANID_\(number)",
                primaryAccountNumberSuffix: String(repeating: String(number), count: 4),
                remote: remote,
                state: state,
                description: "Cartão \(number)"
            )
        }

        switch scenario {
        case .mixedDeviceStates:
            return [
                card(0, remote: false, state: .activated),
                card(0, remote: true, state: .requiresActivation),
            ]
        case .multiplePending:
            return [
                card(0, remote: false, state: .requiresActivation),
                card(1, remote: false, state: .requiresActivation),
                card(1, remote: true, state: .requiresActivation),
            ]
        case .deactivated:
            return [
                card(0, remote: false, state: .deactivated),
                card(1, remote: false, state: .activated),
            ]
        case .activating:
            return [card(0, remote: false, state: .activating)]
        case .alreadyAdded:
            return [card(0, remote: false, state: .activated)]
        default:
            return []
        }
    }
}

#endif
