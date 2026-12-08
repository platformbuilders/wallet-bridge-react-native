// ============================================================================
// WALLET MOCK — PRESETS DO PASS ALVO
// ============================================================================
// Passes pendentes que o mock nativo da lib semeia, com os ids fixos do README
// (seção "Mock (Debug builds)"). O app de mock não importa a lib: estes ids são
// uma cópia, e um teste Jest da lib confere que batem com o seed.
//
// Para o link achar o pass, o example precisa estar no mesmo cenário.

struct PassPreset: Identifiable, Hashable {
    let scenario: String
    let card: Int
    let device: String
    let serialNumber: String
    let deviceAccountIdentifier: String

    var id: String { serialNumber }
    var label: String { "\(scenario) · cartão \(card) · \(device)" }

    /// Valor de cada chave que o preset preenche, na ordem em que entram no link.
    var values: [(key: String, value: String)] {
        [
            (WalletParameter.deviceAccountIdentifier, deviceAccountIdentifier),
            (WalletParameter.serialNumber, serialNumber),
            (WalletParameter.passTypeIdentifier, PassPresets.passTypeIdentifier),
        ]
    }
}

enum PassPresets {
    /// `passTypeIdentifier` dos passes do mock nativo.
    static let passTypeIdentifier = "pass.com.builders.wallet.mock"

    static let all: [PassPreset] = [
        PassPreset(
            scenario: "MULTIPLE_PENDING", card: 1, device: "iPhone",
            serialNumber: "FAKE_SERIAL_MULTIPLE_PENDING_1_LOCAL",
            deviceAccountIdentifier: "FAKE_DPANID_MULTIPLE_PENDING_1_LOCAL"
        ),
        PassPreset(
            scenario: "MULTIPLE_PENDING", card: 2, device: "iPhone",
            serialNumber: "FAKE_SERIAL_MULTIPLE_PENDING_2_LOCAL",
            deviceAccountIdentifier: "FAKE_DPANID_MULTIPLE_PENDING_2_LOCAL"
        ),
        PassPreset(
            scenario: "MULTIPLE_PENDING", card: 2, device: "Apple Watch",
            serialNumber: "FAKE_SERIAL_MULTIPLE_PENDING_2_REMOTE",
            deviceAccountIdentifier: "FAKE_DPANID_MULTIPLE_PENDING_2_REMOTE"
        ),
        PassPreset(
            scenario: "MIXED_DEVICE_STATES", card: 1, device: "Apple Watch",
            serialNumber: "FAKE_SERIAL_MIXED_DEVICE_STATES_1_REMOTE",
            deviceAccountIdentifier: "FAKE_DPANID_MIXED_DEVICE_STATES_1_REMOTE"
        ),
    ]
}
