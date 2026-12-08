// Tela Apple Wallet do example, separada por fluxo: Push (In-App
// Provisioning), Verificação (In-App Verification) e Passes. O example liga
// APPLE_WALLET_USE_MOCK no Info.plist, então em build Debug a lib usa o mock
// nativo; o painel de mock troca o cenário e a implementação. O card "App to
// app" mostra o link com que a Wallet abriu o example.
import { useEffect, useState } from 'react';
import { ScrollView, StyleSheet, Text } from 'react-native';
import {
  AppleWalletModule,
  useAppleWalletLogListener,
} from '@platformbuilders/wallet-bridge-react-native';
import { AppToAppCard } from './apple/AppToAppCard';
import { MockPanel } from './apple/MockPanel';
import { PassesList } from './apple/PassesList';
import { PushFlow } from './apple/PushFlow';
import { VerificationFlow } from './apple/VerificationFlow';
import { Card, Chips, Row, styles as ui } from './apple/ui';

const FLOWS = ['Push', 'Verificação', 'Passes'] as const;
type Flow = (typeof FLOWS)[number];

export function AppleWalletExample(): React.JSX.Element {
  const [flow, setFlow] = useState<Flow>('Push');
  const [environment, setEnvironment] = useState<string | null>(null);
  const [verifyDpan, setVerifyDpan] = useState('');
  const [refreshKey, setRefreshKey] = useState(0);
  const [logs, setLogs] = useState<string[]>([]);

  const addLog = (message: string) =>
    setLogs((current) => [message, ...current].slice(0, 30));
  const refreshPasses = () => setRefreshKey((key) => key + 1);
  const openVerification = (deviceAccountIdentifier: string) => {
    setVerifyDpan(deviceAccountIdentifier);
    setFlow('Verificação');
  };

  useAppleWalletLogListener((event) =>
    addLog(`[${event.level}] ${event.tag}: ${event.message}`),
  );

  useEffect(() => {
    const loadEnvironment = async () =>
      setEnvironment(await AppleWalletModule.getEnvironment());
    void loadEnvironment();
  }, []);

  return (
    <ScrollView contentContainerStyle={styles.container}>
      <Text style={styles.title}>Apple Wallet</Text>
      <Row label="getEnvironment()" value={environment} />

      <AppToAppCard onLog={addLog} onVerify={openVerification} />

      <MockPanel onChange={refreshPasses} />

      <Chips options={FLOWS} value={flow} onChange={setFlow} />

      {flow === 'Push' && <PushFlow onLog={addLog} />}
      {flow === 'Verificação' && (
        <VerificationFlow
          deviceAccountIdentifier={verifyDpan}
          onDone={refreshPasses}
        />
      )}
      {flow === 'Passes' && (
        <PassesList refreshKey={refreshKey} onVerify={openVerification} />
      )}

      {logs.length > 0 && (
        <Card title="Logs">
          {logs.map((log, index) => (
            <Text key={index} style={ui.mono}>
              {log}
            </Text>
          ))}
        </Card>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  container: {
    padding: 20,
    backgroundColor: '#f5f5f5',
  },
  title: {
    fontSize: 24,
    fontWeight: 'bold',
    textAlign: 'center',
    marginBottom: 12,
    color: '#333',
  },
});
