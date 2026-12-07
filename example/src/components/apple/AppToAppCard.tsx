// Card "App to app": o último link com que a Wallet (ou o apple-wallet-app-mock,
// ou `xcrun simctl openurl`) abriu o example. Mesmo papel do card de intent do
// Google e do Samsung, sem "Aprovar" / "Recusar": a Apple não espera resposta
// do app. Achar o pass pelos parâmetros é do app, não deste card.
import { useState } from 'react';
import { Clipboard, Text } from 'react-native';
import {
  AppleWalletModule,
  useAppleWalletLaunchURLListener,
  type AppleWalletLaunchURLEvent,
} from '@platformbuilders/wallet-bridge-react-native';
import { Button, Card, Row, styles } from './ui';

type ReceivedLink = AppleWalletLaunchURLEvent & { receivedAt: string };

const WITH_AUTHORITY = /^[^:]+:\/\//;

const linkFormat = (url: string) =>
  WITH_AUTHORITY.test(url) ? 'app://' : 'app:';

const formatParameters = (parameters: AppleWalletLaunchURLEvent['parameters']) =>
  parameters.map(({ key, value }) => `${key} = ${value}`).join('\n');

const linkStatus = (link: ReceivedLink | null, isChecking: boolean) => {
  if (link) return `Link recebido às ${link.receivedAt}`;
  return isChecking ? 'Verificando link pendente…' : 'Aguardando link da Wallet';
};

export function AppToAppCard({
  onLog,
}: {
  onLog: (message: string) => void;
}): React.JSX.Element {
  const [link, setLink] = useState<ReceivedLink | null>(null);
  const [walletResult, setWalletResult] = useState<string | null>(null);

  const { isCheckingPendingData } = useAppleWalletLaunchURLListener((event) => {
    setLink({ ...event, receivedAt: new Date().toLocaleTimeString() });
    onLog(`[App to app] link recebido: ${event.url}`);
  });

  const openWallet = async () => {
    try {
      const opened = await AppleWalletModule.openWallet();
      setWalletResult(opened ? 'abriu' : 'não abriu');
    } catch (error) {
      setWalletResult(`erro: ${(error as Error).message}`);
    }
  };

  const copyLink = () => {
    if (!link) return;
    Clipboard.setString(`${link.url}\n${formatParameters(link.parameters)}`);
  };

  return (
    <Card title="App to app">
      <Text style={styles.muted}>
        {linkStatus(link, isCheckingPendingData)}
      </Text>
      {link && (
        <>
          <Row label="url" value={link.url} />
          <Row label="formato" value={linkFormat(link.url)} />
          <Text style={styles.mono} selectable>
            {link.parameters.length > 0
              ? formatParameters(link.parameters)
              : 'sem parâmetros (verso do pass)'}
          </Text>
          <Button title="Copiar" variant="secondary" onPress={copyLink} />
          <Button
            title="Limpar"
            variant="secondary"
            onPress={() => setLink(null)}
          />
        </>
      )}
      <Button title="Abrir Apple Wallet" onPress={openWallet} />
      {walletResult && <Row label="openWallet()" value={walletResult} />}
    </Card>
  );
}
