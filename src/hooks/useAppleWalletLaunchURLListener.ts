import { useEffect, useRef, useState } from 'react';
import { Platform } from 'react-native';
import { AppleWalletModule } from '../NativeBuildersWallet';
import type { AppleWalletLaunchURLEvent } from '../types/apple-wallet.types';
import type { WalletListenerOptions } from '../types/common.types';

/**
 * Escuta o link com que a Apple Wallet abre o app (In-App Verification; iOS,
 * no-op nas outras plataformas). É o par do `useGoogleWalletListener` e do
 * `useSamsungWalletListener`: o app chama o `AppleWalletLaunchURLProcessor` no
 * app delegate, e este hook recebe o link.
 *
 * - Registra o listener JS **antes** de `setLaunchURLListener`, que entrega o
 *   link pendente: o link que abriu o app não se perde.
 * - O callback pode mudar a cada render; o hook sempre chama a versão mais
 *   recente, sem registrar o listener de novo.
 * - `options.enabled: false` não assina nada e não chama o nativo.
 */
export const useAppleWalletLaunchURLListener = (
  onLaunchURLReceived: (event: AppleWalletLaunchURLEvent) => void,
  options: WalletListenerOptions = {},
) => {
  const { enabled = true } = options;
  const [isCheckingPendingData, setIsCheckingPendingData] = useState(false);
  const callback = useRef(onLaunchURLReceived);
  callback.current = onLaunchURLReceived;

  useEffect(() => {
    if (!enabled || Platform.OS !== 'ios') return undefined;

    const subscription = AppleWalletModule.onLaunchURLReceived((event) =>
      callback.current(event),
    );

    let mounted = true;
    const requestPendingLaunchURL = async () => {
      setIsCheckingPendingData(true);
      try {
        await AppleWalletModule.setLaunchURLListener();
      } catch {
        // Sem listener nativo não há link pendente a entregar; só o flag volta.
      } finally {
        if (mounted) setIsCheckingPendingData(false);
      }
    };
    void requestPendingLaunchURL();

    return () => {
      mounted = false;
      subscription.remove();
      void AppleWalletModule.removeLaunchURLListener();
    };
  }, [enabled]);

  return { isCheckingPendingData };
};
