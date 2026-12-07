import { AppleLaunchURLPassStatus } from '../enums/apple-wallet.enum';
import { AppleWalletModule } from '../NativeBuildersWallet';
import type {
  AppleLaunchURLPassResult,
  AppleWalletLaunchURLEvent,
} from '../types/apple-wallet.types';

/** Primeiro valor da chave no link; `undefined` se ela não veio. */
const firstValue = (event: AppleWalletLaunchURLEvent, key: string) =>
  event.parameters.find((parameter) => parameter.key === key)?.value;

/**
 * Leva o link da Wallet ao pass para onde ele aponta, pelo `serialNumber` e
 * pelo `passTypeIdentifier` (primeiro valor de cada). Sem um dos dois, ou com
 * algum vazio, não chama o nativo: é o verso do pass. A rejeição do
 * `findPass` passa adiante.
 *
 * A lib não valida quem abriu o app (o iOS não diz) nem filtra pelo estado do
 * pass: o app decide se segue com a verificação.
 */
export const findPassForLaunchURL = async (
  event: AppleWalletLaunchURLEvent,
): Promise<AppleLaunchURLPassResult> => {
  const serialNumber = firstValue(event, 'serialNumber');
  const passTypeIdentifier = firstValue(event, 'passTypeIdentifier');
  if (!serialNumber || !passTypeIdentifier) {
    return { status: AppleLaunchURLPassStatus.NO_PASS_PARAMETERS };
  }

  const pass = await AppleWalletModule.findPass(
    passTypeIdentifier,
    serialNumber,
  );
  return pass
    ? { status: AppleLaunchURLPassStatus.FOUND, pass }
    : { status: AppleLaunchURLPassStatus.NOT_FOUND };
};
