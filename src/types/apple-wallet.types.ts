// ============================================================================
// APPLE WALLET TYPES
// ============================================================================
// Contrato público do módulo Apple Wallet (iOS). O TurboModule implementa esta
// spec (src/specs/NativeAppleWallet.ts) e o stub de Android também.
//
// A lib só fala PassKit: não chama backend, não decide elegibilidade e não
// conhece emissor. O app chama o emissor com os dados do passo 1 e devolve os
// blobs do passo 2 em `submitProvisioningData`.

import type {
  AppleLaunchURLPassStatus,
  ApplePassActivationState,
  AppleProvisioningStatus,
  AppleWalletErrorCode,
} from '../enums/apple-wallet.enum';

/** Níveis que o módulo Apple emite no evento de log. */
export type AppleWalletLogLevel = 'INFO' | 'WARN' | 'ERROR';

export type AppleWalletLogEvent = {
  level: AppleWalletLogLevel;
  tag: string;
  message: string;
};

/** Um parâmetro da query do link, como veio (decodificado). */
export interface AppleWalletLaunchURLParameter {
  key: string;
  value: string;
}

/**
 * Link com que a Apple Wallet abriu o app (`appLaunchURL` do pass). A lib não
 * interpreta os parâmetros: a Apple manda `serialNumber`, `passTypeIdentifier`
 * e `action` "including, but not limited to", e eles variam por região e
 * versão do iOS.
 */
export interface AppleWalletLaunchURLEvent {
  /** URL como chegou, para log e para formatos que a Apple não documenta. */
  url: string;
  /**
   * Parâmetros da query, na ordem. Chave repetida aparece repetida, valor
   * ausente vem como `""`. Vazio no verso do pass (só o `appLaunchURL`).
   */
  parameters: AppleWalletLaunchURLParameter[];
}

/** Resultado de `findPassForLaunchURL`: o pass para onde o link aponta. */
export type AppleLaunchURLPassResult =
  | { status: AppleLaunchURLPassStatus.FOUND; pass: ApplePaymentPass }
  | {
      status:
        | AppleLaunchURLPassStatus.NOT_FOUND
        | AppleLaunchURLPassStatus.NO_PASS_PARAMETERS;
    };

export type AppleWalletConstants = {
  PROVISIONING_ENTITLEMENT: string;
  APPLE_LEAF_CERT_OID: string;
  WALLET_URL_SCHEME: string;
  EVENT_LOG: string;
};

export interface AppleWalletSubscription {
  remove(): void;
}

/** Dados do cartão para a sheet do PassKit (`PKAddPaymentPassRequestConfiguration`). */
export interface AppleProvisioningConfig {
  cardholderName: string;
  /** Últimos 4 dígitos do PAN. */
  primaryAccountSuffix: string;
  /** Nome do cartão exibido na sheet. */
  localizedDescription: string;
  /** Valor de `PKPaymentNetwork` (ex.: `Visa`, `MasterCard`, `Elo`). */
  paymentNetwork: string;
  /** FPANID. Quando informado, a Wallet usa para detectar cartão já adicionado. */
  primaryAccountIdentifier?: string;
  /** Validade `MM/YY`, enviada em `cardDetails`. */
  expiration?: string;
}

/**
 * Passo 1 do handshake, entregue pelo PassKit. Base64 padrão (RFC 4648 §4);
 * `certificates` traz o leaf primeiro e a sub-CA depois.
 */
export interface AppleProvisioningCertificatesEvent {
  requestId: string;
  certificates: string[];
  nonce: string;
  nonceSignature: string;
}

/** Passo 2 do handshake: os 3 blobs que o emissor devolve, em Base64. */
export interface AppleSecurePayload {
  activationData: string;
  encryptedPassData: string;
  ephemeralPublicKey: string;
}

/** Pass de pagamento na Wallet (`PKSecureElementPass`). */
export interface ApplePaymentPass {
  /** FPANID: identifica o cartão (o mesmo no iPhone e no Watch). */
  primaryAccountIdentifier: string;
  primaryAccountNumberSuffix: string;
  /** DPANID: identifica o token neste device. Argumento de `activatePass`. */
  deviceAccountIdentifier: string;
  deviceAccountNumberSuffix: string;
  serialNumber: string;
  passTypeIdentifier: string;
  passActivationState: ApplePassActivationState;
  /** `PKPass.isRemotePass`: o pass está em um device pareado. */
  isRemote: boolean;
  /** `PKPass.deviceName`, como o PassKit devolve. */
  deviceName: string;
  localizedDescription: string;
}

/** Transição de estágio ou resultado final do provisioning. */
export interface AppleProvisioningResultEvent {
  requestId: string;
  status: AppleProvisioningStatus;
  /**
   * Pass adicionado (status `ADDED`). O PassKit devolve um pass por fluxo;
   * o cartão no Apple Watch aparece em `listRemotePasses()`.
   */
  pass?: ApplePaymentPass;
  errorCode?: AppleWalletErrorCode;
  errorMessage?: string;
}

/** Erro de um método do módulo: `code` é um AppleWalletErrorCode. */
export interface AppleWalletError extends Error {
  code: AppleWalletErrorCode;
}

export interface AppleWalletSpec {
  getConstants(): AppleWalletConstants;

  /** `ios-device` ou `ios-simulator`; `android` no stub. */
  getEnvironment(): Promise<string>;

  /** Abre o app Wallet. `false` se não for possível neste device. */
  openWallet(): Promise<boolean>;

  // --- Provisioning -------------------------------------------------------

  /** `PKAddPaymentPassViewController.canAddPaymentPass()`. */
  canAddPaymentPass(): Promise<boolean>;

  /**
   * `PKPassLibrary.canAddSecureElementPass(primaryAccountIdentifier:)`, como o
   * PassKit devolve. Segundo a Apple, sem o entitlement de provisioning o
   * método responde `false`.
   */
  canAddSecureElementPass(primaryAccountIdentifier: string): Promise<boolean>;

  /**
   * Apresenta a sheet do PassKit e resolve com o `requestId`. Os passos
   * seguintes chegam por `onProvisioningCertificates` e `onProvisioningResult`.
   * Não faz pré-checagem: decidir se o fluxo deve começar (cartão já na
   * Wallet, pendente de ativação) é do app. Rejeita só quando o PassKit não
   * consegue seguir: `ENTITLEMENT_MISSING`, `NO_SECURE_ELEMENT`,
   * `ALREADY_IN_PROGRESS` ou `INVALID_CONFIGURATION`.
   */
  startInAppProvisioning(config: AppleProvisioningConfig): Promise<string>;

  /**
   * Entrega o passo 2 ao PassKit. Resolve `true` quando os dados foram
   * entregues ao PassKit; o pass adicionado chega em `onProvisioningResult`
   * (status `ADDED`). Rejeita com `NOT_IN_PROGRESS` ou
   * `INVALID_SECURE_PAYLOAD`.
   *
   * Prazo do PassKit: até 20 s depois de `onProvisioningCertificates`.
   * Passado o prazo, o PassKit mostra o próprio erro, ignora os dados e o
   * fluxo termina com o erro que o PassKit informar (`FAILED` / `UNKNOWN` ou
   * `CANCELED` / `SYSTEM_CANCELED`), sem indicar que foi o prazo. A lib
   * não tem timer próprio: uma chamada depois do prazo ainda pode resolver
   * `true`. O app deve chamar o emissor assim que o passo 1 chegar e usar
   * `cancelProvisioning()` se não houver resposta a tempo. O mock não simula
   * o prazo.
   */
  submitProvisioningData(payload: AppleSecurePayload): Promise<boolean>;

  /**
   * Cancela o provisioning em andamento. `false` se não havia nenhum. O
   * fluxo termina em `onProvisioningResult` com `CANCELED` / `APP_CANCELED`.
   */
  cancelProvisioning(): Promise<boolean>;

  // --- Passes -------------------------------------------------------------

  /** `PKPassLibrary.passes(of: .secureElement)`: passes deste device. */
  listPasses(): Promise<ApplePaymentPass[]>;

  /**
   * `PKPassLibrary.remoteSecureElementPasses`: passes de devices pareados.
   * Juntar com `listPasses` e identificar o device é do app.
   */
  listRemotePasses(): Promise<ApplePaymentPass[]>;

  /**
   * `WCSession.isPaired`: há um Apple Watch pareado. A lib espera a sessão
   * terminar de ativar (assíncrono) antes de responder; sem ativação em ~2 s,
   * resolve `false`.
   */
  isWatchPaired(): Promise<boolean>;

  /**
   * Pass com este `passTypeIdentifier` e `serialNumber`, no formato do
   * `listPasses`. Procura primeiro no iPhone, depois no Apple Watch. Devolve o
   * pass em qualquer estado: decidir o que fazer é do app. `null` quando nada
   * bate, e também sem o entitlement (o PassKit não devolve o pass). Rejeita
   * com `PASS_LIBRARY_UNAVAILABLE`.
   */
  findPass(
    passTypeIdentifier: string,
    serialNumber: string,
  ): Promise<ApplePaymentPass | null>;

  // --- Verification -------------------------------------------------------

  /**
   * Ativa um pass `REQUIRES_ACTIVATION` com o `activationData` do emissor
   * (Base64). Rejeita com `PASS_LIBRARY_UNAVAILABLE`, `PASS_NOT_FOUND`,
   * `INVALID_SECURE_PAYLOAD` ou `ACTIVATION_FAILED`.
   */
  activatePass(
    deviceAccountIdentifier: string,
    activationData: string,
  ): Promise<boolean>;

  // --- Eventos ------------------------------------------------------------

  /** Passo 1: repassar ao emissor e devolver o passo 2 em `submitProvisioningData`. */
  onProvisioningCertificates(
    listener: (event: AppleProvisioningCertificatesEvent) => void,
  ): AppleWalletSubscription;

  onProvisioningResult(
    listener: (event: AppleProvisioningResultEvent) => void,
  ): AppleWalletSubscription;

  setLogListener(): Promise<boolean>;
  removeLogListener(): Promise<boolean>;

  /** Assina os logs de diagnóstico (só emitidos em build Debug). */
  onLog(
    listener: (event: AppleWalletLogEvent) => void,
  ): AppleWalletSubscription;

  // --- Link da Wallet (In-App Verification) -------------------------------

  /**
   * Liga a entrega de `onLaunchURLReceived` e entrega o link pendente (o do
   * cold start, ou o último que chegou com o listener desligado), uma vez só.
   * O link vem do `AppleWalletLaunchURLProcessor`, que o app chama no app
   * delegate.
   */
  setLaunchURLListener(): Promise<boolean>;
  removeLaunchURLListener(): Promise<boolean>;

  /** Links da Wallet que casaram com `AppleWalletLaunchURLPrefixes`. */
  onLaunchURLReceived(
    listener: (event: AppleWalletLaunchURLEvent) => void,
  ): AppleWalletSubscription;
}
