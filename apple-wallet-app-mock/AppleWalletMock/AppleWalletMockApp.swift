// ============================================================================
// WALLET MOCK — APP
// ============================================================================
// Simula a Apple Wallet abrindo o app do emissor pelo `appLaunchURL` do pass
// (In-App Verification). No aparelho real é a Wallet que faz isso, quando o
// usuário toca em um cartão pendente de ativação.
//
// Ferramenta de desenvolvimento, sem dado real: roda no Simulator e, com o time
// de assinatura do gerador (APPLE_WALLET_MOCK_DEVELOPMENT_TEAM), no iPhone. O app alvo recebe
// o link pelo `AppleWalletLaunchURLProcessor` da lib, acha o pass com
// `findPassForLaunchURL` e chama `AppleWalletModule.activatePass`.

import SwiftUI

@main
struct AppleWalletMockApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
