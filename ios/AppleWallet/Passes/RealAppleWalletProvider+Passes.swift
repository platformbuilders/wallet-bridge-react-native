// ============================================================================
// APPLE WALLET — PASSES (PKPassLibrary)
// ============================================================================
// Repassa os passes de pagamento como o PassKit devolve, sem interpretar:
//   - listPasses       → PKPassLibrary.passes(of: .secureElement)
//   - listRemotePasses → PKPassLibrary.remoteSecureElementPasses
//   - findPass         → PKPassLibrary.pass(withPassTypeIdentifier:serialNumber:),
//                        depois remoteSecureElementPasses
// Juntar as listas, identificar o device (iPhone, Apple Watch) e decidir o
// que fazer com cada estado é do app. Funciona sem o entitlement de
// provisioning: o PKPassLibrary devolve os passes do próprio emissor.

import Foundation
import PassKit

extension RealAppleWalletProvider {

    func listPasses() -> [AWPaymentPass] {
        Self.localPasses().map(Self.makePass)
    }

    func listRemotePasses() -> [AWPaymentPass] {
        Self.remotePasses().map(Self.makePass)
    }

    func isWatchPaired(completion: @escaping (Bool) -> Void) {
        watchSession.isPaired(completion: completion)
    }

    /// Sem o entitlement, o PassKit devolve `nil` e o resultado é o mesmo de
    /// "nada bate". O pass vem em qualquer estado: decidir é do app.
    func findPass(
        passTypeIdentifier: String,
        serialNumber: String,
        completion: @escaping (AWPaymentPass?, NSError?) -> Void
    ) {
        guard PKPassLibrary.isPassLibraryAvailable() else {
            completion(
                nil,
                AWError.make(.passLibraryUnavailable, "PKPassLibrary indisponível neste device.")
            )
            return
        }

        let library = PKPassLibrary()
        let localPass = library.pass(
            withPassTypeIdentifier: passTypeIdentifier,
            serialNumber: serialNumber
        )?.secureElementPass
        let pass = localPass ?? library.remoteSecureElementPasses.first {
            $0.passTypeIdentifier == passTypeIdentifier && $0.serialNumber == serialNumber
        }
        log(.info, pass == nil ? "findPass() — nenhum pass bate." : "findPass() — pass encontrado.")
        completion(pass.map(Self.makePass), nil)
    }

    // MARK: - Helpers

    static func localPasses() -> [PKSecureElementPass] {
        guard PKPassLibrary.isPassLibraryAvailable() else { return [] }
        return PKPassLibrary().passes(of: .secureElement).compactMap(\.secureElementPass)
    }

    static func remotePasses() -> [PKSecureElementPass] {
        guard PKPassLibrary.isPassLibraryAvailable() else { return [] }
        return PKPassLibrary().remoteSecureElementPasses
    }

    /// Campos do `PKSecureElementPass`, sem transformação além do enum de estado.
    static func makePass(_ sePass: PKSecureElementPass) -> AWPaymentPass {
        let pass = AWPaymentPass()
        pass.primaryAccountIdentifier = sePass.primaryAccountIdentifier
        pass.primaryAccountNumberSuffix = sePass.primaryAccountNumberSuffix
        pass.deviceAccountIdentifier = sePass.deviceAccountIdentifier
        pass.deviceAccountNumberSuffix = sePass.deviceAccountNumberSuffix
        pass.serialNumber = sePass.serialNumber
        pass.passTypeIdentifier = sePass.passTypeIdentifier
        pass.activationState = activationState(sePass.passActivationState)
        pass.isRemote = sePass.isRemotePass
        pass.deviceName = sePass.deviceName
        pass.localizedDescription = sePass.localizedDescription
        return pass
    }

    static func activationState(
        _ state: PKSecureElementPass.PassActivationState
    ) -> AWActivationState {
        switch state {
        case .activated: return .activated
        case .requiresActivation: return .requiresActivation
        case .activating: return .activating
        case .suspended: return .suspended
        case .deactivated: return .deactivated
        @unknown default: return .unknown
        }
    }

    /// Pass com este DPANID, locais e remotos. Necessário porque o JS só
    /// conhece o identificador, e o `activate` do PassKit pede o objeto.
    static func findSecureElementPass(
        deviceAccountIdentifier: String
    ) -> PKSecureElementPass? {
        (localPasses() + remotePasses())
            .first { $0.deviceAccountIdentifier == deviceAccountIdentifier }
    }
}
