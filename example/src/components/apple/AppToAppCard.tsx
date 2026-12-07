// Card "App to app": o último link com que a Wallet (ou o apple-wallet-app-mock,
// ou `xcrun simctl openurl`) abriu o example. Mesmo papel do card de intent do
// Google e do Samsung, sem "Aprovar" / "Recusar": a Apple não espera resposta
// do app. A cada link, o card procura o pass com `findPassForLaunchURL` e
// mostra o resultado; "Verificar este pass" abre a verificação com o DPANID.
import { useRef, useState } from 'react';
import { Clipboard, Text } from 'react-native';
import {
  AppleLaunchURLPassStatus,
  AppleWalletModule,
  findPassForLaunchURL,
  useAppleWalletLaunchURLListener,
  type AppleLaunchURLPassResult,
  type AppleWalletLaunchURLEvent,
} from '@platformbuilders/wallet-bridge-react-native';
import { Button, Card, Row, styles } from './ui';

type ReceivedLink = AppleWalletLaunchURLEvent & { receivedAt: string };

const WITH_AUTHORITY = /^[^:]+:\/\//;

const linkFormat = (url: string) =>
  WITH_AUTHORITY.test(url) ? 'app://' : 'app:';

const formatParameters = (
  parameters: AppleWalletLaunchURLEvent['parameters'],
) => parameters.map(({ key, value }) => `${key} = ${value}`).join('\n');

const linkStatus = (link: ReceivedLink | null, isChecking: boolean) => {
  if (link) return `Link recebido às ${link.receivedAt}`;
  return isChecking
    ? 'Verificando link pendente…'
    : 'Aguardando link da Wallet';
};

/** Resultado da busca do pass, ou a mensagem do erro do `findPass`. */
type PassLookup = AppleLaunchURLPassResult | { error: string } | 'searching';

function PassLookupResult({
  lookup,
  onVerify,
}: {
  lookup: PassLookup;
  onVerify: (deviceAccountIdentifier: string) => void;
}): React.JSX.Element {
  if (lookup === 'searching') {
    return <Text style={styles.muted}>Procurando o pass…</Text>;
  }
  if ('error' in lookup) {
    return <Row label="findPass()" value={`erro: ${lookup.error}`} />;
  }
  if (lookup.status !== AppleLaunchURLPassStatus.FOUND) {
    return (
      <Text style={styles.muted}>
        {lookup.status === AppleLaunchURLPassStatus.NO_PASS_PARAMETERS
          ? 'link sem serialNumber e passTypeIdentifier (como o verso do pass)'
          : 'nenhum pass da Wallet bate com o link'}
      </Text>
    );
  }

  const { pass } = lookup;
  return (
    <>
      <Row
        label="device"
        value={`${pass.deviceName}${pass.isRemote ? ' (remoto)' : ''}`}
      />
      <Row label="final" value={pass.primaryAccountNumberSuffix} />
      <Row label="estado" value={pass.passActivationState} />
      <Row label="DPANID" value={pass.deviceAccountIdentifier} />
      <Button
        title="Verificar este pass"
        onPress={() => onVerify(pass.deviceAccountIdentifier)}
      />
    </>
  );
}

export function AppToAppCard({
  onLog,
  onVerify,
}: {
  onLog: (message: string) => void;
  onVerify: (deviceAccountIdentifier: string) => void;
}): React.JSX.Element {
  const [link, setLink] = useState<ReceivedLink | null>(null);
  const [lookup, setLookup] = useState<PassLookup | null>(null);
  const [walletResult, setWalletResult] = useState<string | null>(null);
  // Só o resultado do último link vale: uma busca antiga não sobrescreve.
  const lastLookup = useRef(0);

  const lookUpPass = async (event: AppleWalletLaunchURLEvent) => {
    const id = ++lastLookup.current;
    setLookup('searching');
    let result: PassLookup;
    try {
      result = await findPassForLaunchURL(event);
    } catch (error) {
      const { code, message } = error as { code?: string; message: string };
      result = { error: code ?? message };
    }
    if (id !== lastLookup.current) return;
    setLookup(result);
    onLog(
      `[App to app] findPassForLaunchURL: ${'error' in result ? result.error : result.status}`,
    );
  };

  const { isCheckingPendingData } = useAppleWalletLaunchURLListener((event) => {
    setLink({ ...event, receivedAt: new Date().toLocaleTimeString() });
    onLog(`[App to app] link recebido: ${event.url}`);
    void lookUpPass(event);
  });

  const clear = () => {
    lastLookup.current += 1;
    setLink(null);
    setLookup(null);
  };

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
          {lookup && <PassLookupResult lookup={lookup} onVerify={onVerify} />}
          <Button title="Copiar" variant="secondary" onPress={copyLink} />
          <Button title="Limpar" variant="secondary" onPress={clear} />
        </>
      )}
      <Button title="Abrir Apple Wallet" onPress={openWallet} />
      {walletResult && <Row label="openWallet()" value={walletResult} />}
    </Card>
  );
}
