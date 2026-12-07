#!/bin/bash

# Builda e instala o apple-wallet-app-mock no simulador iOS aberto ou, com o time
# de assinatura, no iPhone conectado.
# Espelha build-android-google-wallet-mock.sh: gera projeto -> build -> install -> launch.
#
# Uso:
#   ./scripts/build-ios-apple-wallet-mock.sh
#   APPLE_WALLET_MOCK_TARGET_SCHEME=meuapp APPLE_WALLET_MOCK_TARGET_HOST=launch ./scripts/build-ios-apple-wallet-mock.sh
#
# No iPhone (cabo ou mesma rede, com o modo desenvolvedor ligado):
#   APPLE_WALLET_MOCK_DEVELOPMENT_TEAM=<time> ./scripts/build-ios-apple-wallet-mock.sh
#   APPLE_WALLET_MOCK_DEVICE_ID=<udid>  escolhe o iPhone quando há mais de um conectado
#
# O destino do gerador é só o padrão da tela: scheme, host e path mudam no app.

set -e
set -o pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOCK_DIR="$ROOT_DIR/apple-wallet-app-mock"
PROJECT="$MOCK_DIR/AppleWalletMock.xcodeproj"
SCHEME="AppleWalletMock"
BUNDLE_ID="${APPLE_WALLET_MOCK_BUNDLE_ID:-com.builders.applewalletmock}"
TEAM="${APPLE_WALLET_MOCK_DEVELOPMENT_TEAM:-}"
DERIVED="$MOCK_DIR/build"

echo "🚀 Build do apple-wallet-app-mock..."

if ! command -v xcodebuild &> /dev/null; then
  echo "❌ xcodebuild não encontrado. Instale o Xcode."
  exit 1
fi

if [ -z "$TEAM" ]; then
  DEVICE_ID=$(xcrun simctl list devices booted -j \
    | python3 -c "import json,sys; d=json.load(sys.stdin)['devices']; ids=[x['udid'] for v in d.values() for x in v if x.get('state')=='Booted']; print(ids[0] if ids else '')")

  if [ -z "$DEVICE_ID" ]; then
    echo "❌ Nenhum simulador iOS aberto. Abra um (ou rode 'yarn example ios') e tente de novo."
    exit 1
  fi
  echo "📱 Simulador: $DEVICE_ID"
  PRODUCTS="Debug-iphonesimulator"
else
  DEVICE_ID="${APPLE_WALLET_MOCK_DEVICE_ID:-}"
  if [ -z "$DEVICE_ID" ]; then
    DEVICES_JSON="$(mktemp)"
    trap 'rm -f "$DEVICES_JSON"' EXIT
    xcrun devicectl list devices --quiet --json-output "$DEVICES_JSON" > /dev/null
    DEVICE_ID=$(python3 -c "
import json, sys
devices = json.load(open(sys.argv[1]))['result']['devices']
ids = [d['hardwareProperties']['udid'] for d in devices
       if d.get('hardwareProperties', {}).get('platform') == 'iOS'
       and d.get('connectionProperties', {}).get('tunnelState') != 'unavailable'
       and d.get('hardwareProperties', {}).get('udid')]
print(ids[0] if ids else '')
" "$DEVICES_JSON")
  fi

  if [ -z "$DEVICE_ID" ]; then
    echo "❌ Nenhum iPhone conectado. Conecte um (com o modo desenvolvedor ligado) ou informe APPLE_WALLET_MOCK_DEVICE_ID."
    exit 1
  fi
  echo "📱 iPhone: $DEVICE_ID"
  PRODUCTS="Debug-iphoneos"
fi

# O projeto não é versionado: é sempre regenerado a partir dos fontes.
echo "🔧 Gerando projeto Xcode..."
(cd "$ROOT_DIR" && BUNDLE_GEMFILE=example/Gemfile bundle exec ruby apple-wallet-app-mock/generate-project.rb)

rm -rf "$DERIVED"

# Com time, deixa o Xcode criar o perfil de desenvolvimento do bundle id.
SIGNING_ARGS=()
if [ -n "$TEAM" ]; then
  SIGNING_ARGS=(-allowProvisioningUpdates)
fi

echo "🔨 Buildando..."
xcodebuild \
  -project "$PROJECT" \
  -scheme "$SCHEME" \
  -configuration Debug \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath "$DERIVED" \
  ${SIGNING_ARGS[@]+"${SIGNING_ARGS[@]}"} \
  build \
  | grep -E "error:|BUILD SUCCEEDED|BUILD FAILED" || true

APP_PATH="$DERIVED/Build/Products/$PRODUCTS/$SCHEME.app"
if [ ! -f "$APP_PATH/$SCHEME" ]; then
  echo "❌ Binário não foi gerado em $APP_PATH/$SCHEME"
  exit 1
fi

echo "📱 Instalando..."
if [ -z "$TEAM" ]; then
  xcrun simctl install "$DEVICE_ID" "$APP_PATH"
  xcrun simctl launch "$DEVICE_ID" "$BUNDLE_ID" || echo "⚠️  Instalado, mas não abriu sozinho."
else
  xcrun devicectl device install app --device "$DEVICE_ID" "$APP_PATH"
  xcrun devicectl device process launch --device "$DEVICE_ID" "$BUNDLE_ID" \
    || echo "⚠️  Instalado, mas não abriu sozinho. Se o iPhone pedir, confie no desenvolvedor em Ajustes > Geral > VPN e Gerenciamento de Dispositivos."
fi

echo "✅ apple-wallet-app-mock instalado."
if [ -z "$TEAM" ]; then
  echo ""
  echo "💡 Mesmo fluxo pela CLI:"
  echo "   xcrun simctl openurl $DEVICE_ID \\"
  echo "     \"builderswalletexample://wallet-launch?serialNumber=<SERIAL>&passTypeIdentifier=<TYPE>&action=verify\""
fi
