# @platformbuilders/wallet-bridge-react-native

[![npm version](https://badge.fury.io/js/%40platformbuilders%2Fwallet-bridge-react-native.svg)](https://badge.fury.io/js/%40platformbuilders%2Fwallet-bridge-react-native)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Platform](https://img.shields.io/badge/Platform-Android-green.svg)](https://developer.android.com/)
[![React Native](https://img.shields.io/badge/React%20Native-0.70+-blue.svg)](https://reactnative.dev/)
[![TypeScript](https://img.shields.io/badge/TypeScript-5.0+-blue.svg)](https://www.typescriptlang.org/)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](CONTRIBUTING.md)

A React Native library that facilitates integration with digital wallets (Google Pay, Samsung Pay).

---

## 📊 Project Status

| Aspect | Status |
|---------|--------|
| Development | ✅ Active |
| Stable Version | 1.3.0 (2.0.0 in progress) |
| Tests | ✅ Jest + native build in CI |
| Documentation | ✅ Complete |
| iOS Support | ✅ Apple Wallet In-App Provisioning (PassKit) |
| Open Issues | [View on GitHub](https://github.com/platformbuilders/wallet-bridge-react-native/issues) |

---

## 📋 Requirements

| Technology | Minimum Version | Recommended |
|------------|---------------|-------------|
| Node.js | 20.19.4 | 22.x |
| React Native | 0.80.0 | 0.86.x |
| React | 18.0.0 | 19.2.x |
| Java (Android build) | 17 | 17 |
| Android SDK | API 24 | API 36 |

> ⚠️ **New Architecture is required.** Starting with 2.0.0 the library targets the React Native New Architecture only. Apps on React Native 0.80–0.81 must keep `newArchEnabled=true` (Android) and `RCT_NEW_ARCH_ENABLED=1` (iOS). Apps that still run the legacy architecture should stay on the 1.x line.

### Migrating from 1.x

The native modules are TurboModules in 2.0.0. Method names, constants, event names and event payloads did not change, but **events are no longer emitted through `RCTDeviceEventEmitter`**. Listeners registered directly with `DeviceEventEmitter` or `NativeEventEmitter` stop receiving App2App intents and logs:

```typescript
// ❌ 1.x: no longer receives anything in 2.0.0
DeviceEventEmitter.addListener('GoogleWalletIntentReceived', handleIntent);
DeviceEventEmitter.addListener('WalletLog', handleLog);
```

Use the library hooks (recommended) or the service event emitters instead:

```typescript
// ✅ 2.0.0: hooks (register the listeners before the pending intent is requested)
useGoogleWalletListener(handleIntent, handleNoIntent, handleValidCallerNoIntent);
useGoogleWalletLogListener(handleLog, { enabled: __DEV__ });

// ✅ 2.0.0: event emitter, outside React
const removeListener =
  GoogleWalletService.walletEventEmitter.addIntentListener(handleIntent);
await GoogleWalletService.startIntentListener();
```

The same applies to Samsung Wallet (`useSamsungWalletListener`, `useSamsungWalletLogListener`, `SamsungWalletService.walletEventEmitter`).

Other changes:

- Peer dependencies are `react >= 18` and `react-native >= 0.80` with the New Architecture enabled.
- Enums can be imported from `@platformbuilders/wallet-bridge-react-native/enums` without a `patch-package` patch. The `/src/enums` path used with the 1.x patch keeps working.

### Tested Versions

The example app is built and tested with:

- ✅ React Native 0.86.3 / React 19.2.3 (New Architecture enabled)
- ✅ Android API 36, Java 17

---

## 📦 Installation

### Installation via NPM

```bash
npm add @platformbuilders/wallet-bridge-react-native
# or
yarn add @platformbuilders/wallet-bridge-react-native
```

## ⚙️ Configuration

### 1. Enable wallet in gradle.properties

```properties
# android/gradle.properties

# Enable SDKs
GOOGLE_WALLET_ENABLED=true
SAMSUNG_WALLET_ENABLED=true
```

### 2. Install SDKs (if enabled)

**Google Pay SDK:**

- Download from: <https://developers.google.com/pay/issuers/apis/push-provisioning/android/releases>
- Place in: `android/libs/com/google/android/gms/play-services-tapandpay/`

**Samsung Pay SDK:**

- Download from: <https://developer.samsung.com/samsung-pay>
- Rename to: `samsungpay_<version>.jar`
- Place in: `android/libs/`

### 3. Build

```bash
cd android
./gradlew clean build
```

### 4. Mock Mode for Development

For development without real SDKs, or to avoid your device being added to wallet blacklists, enable mock mode:

```properties
# android/gradle.properties

# Enable mock mode
GOOGLE_WALLET_USE_MOCK=true
SAMSUNG_WALLET_USE_MOCK=true

# Configure mock server URL (optional)
# For local development
GOOGLE_WALLET_MOCK_API_URL=http://localhost:3000

# For Android emulator (use host IP)
# GOOGLE_WALLET_MOCK_API_URL=http://10.0.2.2:3000

# For physical device (use local network IP)
# GOOGLE_WALLET_MOCK_API_URL=http://192.168.1.100:3000

# Samsung Wallet Mock
SAMSUNG_WALLET_MOCK_API_URL=http://localhost:3000
```

#### Optional Endpoints (for Advanced Testing)

> ⚠️ **Important:** These endpoints are **completely optional**. The mock mode works perfectly without them, using default simulated values that can be customized to simulate different scenarios.

**When to use endpoints:**
- **Main benefit:** Change simulations without rebuilding the app - you can modify mock responses on the server and test different scenarios instantly
- You want to test with dynamic responses from a server
- You need to simulate complex scenarios that require server-side logic
- You want to facilitate testing by centralizing mock data in a server

**When you don't need endpoints:**
- The mocks already have default values that work out of the box
- You can modify the mock implementation directly to simulate different scenarios
- You prefer a simpler setup without running a server

If you choose to implement a mock HTTP server for advanced testing, your implementation should provide the following endpoints:

1. `GET /wallet/availability` - Checks wallet availability
2. `GET /wallet/info` - Returns wallet information
3. `GET /wallet/token/status` - Checks token status
4. `GET /wallet/tokens` - Lists wallet tokens
5. `GET /wallet/is-tokenized` - Checks if card is tokenized
6. `GET /wallet/view-token` - Views specific token
7. `POST /wallet/create` - Creates wallet
8. `POST /wallet/set-intent-listener` - Activates intent listener
9. `DELETE /wallet/remove-intent-listener` - Removes listener
10. `POST /wallet/set-activation-result` - Sets activation result
11. `POST /wallet/finish-activity` - Finishes activity
12. `GET /wallet/environment` - Returns environment
13. `POST /wallet/add-card` - Adds card to wallet

**Mock Behavior (with or without endpoints):**

- `checkWalletAvailability()`: Returns default simulated value, or queries mock server in real-time (if configured)
- `getSecureWalletInfo()`: Returns default simulated data, or from local API (if configured)
- `addCardToWallet()`: Validates data and simulates different scenarios based on last digits (default behavior), or uses server response (if configured)
- `listTokens()`: Returns 2 default simulated tokens (Visa and Mastercard), or from local API (if configured)
- `getConstants()`: Returns correct constants (ELO = 14/12, TOKEN_STATE_* = 1-6)

**Default Mock Values:**
The library includes default simulated values that work immediately without any server setup. These values can be modified directly in the mock implementation to simulate different scenarios (success, errors, edge cases, etc.) without needing to implement any endpoints.

**Using Local API (Optional):**
If you configure `GOOGLE_WALLET_MOCK_API_URL` or `SAMSUNG_WALLET_MOCK_API_URL` in `gradle.properties`, the mocks will query your server for responses. If not configured, the mocks will use only the default simulated values (no HTTP requests are made).

## 🎯 Basic Usage

### Enums

Enums are exported from the package root and from the `enums` subpath, which only loads the enums (no native module access). `src/enums` is kept as an alias for apps that used the 1.x patch:

```javascript
import { GoogleActivationStatus, SamsungActivationStatus } from '@platformbuilders/wallet-bridge-react-native/enums';
```

### Google Pay

```javascript
import { GoogleWalletModule } from '@platformbuilders/wallet-bridge-react-native';

// Check availability
const isAvailable = await GoogleWalletModule.checkWalletAvailability();

// Get wallet information
const walletInfo = await GoogleWalletModule.getSecureWalletInfo();

// Add card
const cardData = {
  address: {
    address1: '123 Main Street',
    countryCode: 'US',
    locality: 'New York',
    administrativeArea: 'NY',
    name: 'John Doe',
    phoneNumber: '+12125551234',
    postalCode: '10001'
  },
  card: {
    opaquePaymentCard: 'eyJ0eXBlIjoiL0dvb2dsZV9QYXlfQ2FyZCIsInRva2VuIjoiZXhhbXBsZV90b2tlbl9kYXRhIn0=',
    network: GoogleWalletModule.getConstants().CARD_NETWORK_ELO,
    tokenServiceProvider: GoogleWalletModule.getConstants().TOKEN_PROVIDER_ELO,
    displayName: 'John Doe - Visa',
    lastDigits: '1234'
  }
};
const result: string | null = await GoogleWalletModule.addCardToWallet(cardData);
// result pode ser null se o tokenId não estiver disponível

// List tokens
const tokens = await GoogleWalletModule.listTokens();
```

### Samsung Pay

```javascript
import { SamsungWalletModule } from '@platformbuilders/wallet-bridge-react-native';

// Check availability
const isAvailable = await SamsungWalletModule.checkWalletAvailability();

// Get wallet information
const walletInfo = await SamsungWalletModule.getSecureWalletInfo();

// Add card
const result = await SamsungWalletModule.addCard(
  'payload_base64_string',
  'issuer-123',
  'VISA',
  'CREDIT'
);

// List tokens
const tokens = await SamsungWalletModule.listTokens();
```

> ⚠️ **Important:** Samsung Pay and Google Pay have different signatures for adding cards:
>
> - **Google Pay:** Accepts object with `address` and `card`
> - **Samsung Pay:** Accepts separate parameters (`payload`, `issuerId`, etc.)

### Apple Wallet (iOS)

`AppleWalletModule` wraps PassKit only. The library **does not call any backend, does not decide eligibility and knows no issuer**: the app sends the step 1 data to its issuer and hands the step 2 response back. On other platforms the module answers through a stub (queries resolve neutral values, actions reject with `NOT_SUPPORTED_ON_PLATFORM`).

#### Setup

- The pod links `PassKit`, `UIKit` and `WatchConnectivity` for every iOS app, also apps that do not use Apple Wallet. Linking PassKit alone needs no entitlement.
- In-App Provisioning needs the restricted entitlement `com.apple.developer.payment-pass-provisioning`, granted by Apple, in the app provisioning profile. Without it `startInAppProvisioning` rejects with `ENTITLEMENT_MISSING` on a device and `canAddPaymentPass` answers `false`.
- `listPasses`, `listRemotePasses` and `activatePass` see only the passes whose `associatedApplicationIdentifiers` include the app (configured by the issuer with Apple).

#### In-App Provisioning (push)

```typescript
import {
  AppleProvisioningStatus,
  AppleWalletModule,
  useAppleWalletListener,
} from '@platformbuilders/wallet-bridge-react-native';

useAppleWalletListener({
  // Step 1: certificates (leaf first), nonce and nonceSignature, standard Base64.
  onProvisioningCertificates: async (event) => {
    const payload = await myIssuerApi.pushProvisioning(event); // your backend
    // Step 2: the three Base64 blobs from the issuer.
    await AppleWalletModule.submitProvisioningData({
      activationData: payload.activationData,
      encryptedPassData: payload.encryptedPassData,
      ephemeralPublicKey: payload.ephemeralPublicKey,
    });
  },
  onProvisioningResult: (event) => {
    if (event.status === AppleProvisioningStatus.ADDED) {
      // event.pass. A copy on the Apple Watch shows up in listRemotePasses().
    }
  },
});

// PassKit as is: deciding whether to offer "Add to Apple Wallet" is up to the app.
const deviceCanAdd = await AppleWalletModule.canAddPaymentPass();
const cardCanBeAdded = await AppleWalletModule.canAddSecureElementPass(fpanId);

await AppleWalletModule.startInAppProvisioning({
  cardholderName: 'NAME ON CARD',
  primaryAccountSuffix: '1234',
  localizedDescription: 'My card',
  paymentNetwork: 'Visa', // PKPaymentNetwork raw value
  primaryAccountIdentifier: fpanId, // optional, FPANID
  expiration: '12/30', // optional, MM/YY
});
```

`startInAppProvisioning` does no pre-check: deciding whether to start (card already in Wallet, pending activation) is up to the app. It only rejects when PassKit itself cannot proceed. `submitProvisioningData` resolves `true` once the data was handed to PassKit (within the step 2 deadline, see below); the added pass arrives in `onProvisioningResult` with status `ADDED`. The encryption scheme is always `ECC_V2`.

#### Passes and In-App Verification

```typescript
const passes = await AppleWalletModule.listPasses(); // PKPassLibrary.passes(of: .secureElement)
const remotePasses = await AppleWalletModule.listRemotePasses(); // remoteSecureElementPasses
// Each pass, as PassKit returns it: primaryAccountIdentifier (FPANID),
// deviceAccountIdentifier (DPANID), passActivationState (ACTIVATED |
// REQUIRES_ACTIVATION | ACTIVATING | SUSPENDED | DEACTIVATED, or UNKNOWN for a
// state PassKit adds later), isRemote,
// deviceName, suffixes. Merging the lists and telling iPhone from Apple Watch
// is up to the app.

const watchPaired = await AppleWalletModule.isWatchPaired();

// In-App Verification: Wallet opens the app through the pass appLaunchURL
// (see "Wallet launch URL" below). After ID&V, get the activation data from
// the issuer and activate the pass on that device:
await AppleWalletModule.activatePass(deviceAccountIdentifier, activationData);
```

#### Wallet launch URL (In-App Verification)

When a card is pending verification, Wallet opens the issuer app through the pass `appLaunchURL`. From the front of the pass, the parameters come in the same URL ("including, but not limited to" `serialNumber`, `passTypeIdentifier` and `action`; they vary by region and iOS version). From the back of the pass, only the `appLaunchURL` arrives. The link may come without `//` (`app:parameters`).

The library forwards that link to JS, as `WalletIntentProcessor` does with the Google and Samsung intents on Android:

1. Declare the prefixes of your `appLaunchURL` in the app `Info.plist`. Only URLs that start with one of them are forwarded; without the key nothing is. A prefix matches the URL with and without `//`, the scheme is compared case-insensitively, and the prefix must end at `?`, `/`, `#` or the end of the URL (`app://launch` does not match `app://launchother`).

```xml
<!-- ios/<App>/Info.plist. Use your own appLaunchURL. -->
<key>AppleWalletLaunchURLPrefixes</key>
<array>
  <string>myapp://launch</string>
</array>
```

2. Call the processor from the app delegate, in both places iOS hands the URL over. It does not consume the URL: keep passing it to React Native.

```swift
import wallet_bridge_react_native

// application(_:didFinishLaunchingWithOptions:): the app was closed (cold start)
if let url = launchOptions?[.url] as? URL {
  AppleWalletLaunchURLProcessor.process(url)
}

// application(_:open:options:): the app was running
AppleWalletLaunchURLProcessor.process(url) // true when it matched a prefix
return RCTLinkingManager.application(app, open: url, options: options)
```

In an Expo app there is no app delegate to edit: make the same calls from an `ExpoAppDelegateSubscriber` in a local Expo module.

```swift
// modules/<module>/ios/LaunchURLAppDelegateSubscriber.swift
import ExpoModulesCore
import wallet_bridge_react_native

public final class LaunchURLAppDelegateSubscriber: ExpoAppDelegateSubscriber {
  // Cold start: the app was closed.
  public func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    if let url = launchOptions?[.url] as? URL {
      AppleWalletLaunchURLProcessor.process(url)
    }
    return true
  }

  // The app was running. Return false so Expo keeps handing the URL to React Native.
  public func application(
    _ app: UIApplication,
    open url: URL,
    options: [UIApplication.OpenURLOptionsKey: Any] = [:]
  ) -> Bool {
    AppleWalletLaunchURLProcessor.process(url)
    return false
  }
}
```

Register the subscriber in the module's `expo-module.config.json`:

```json
{
  "platforms": ["apple"],
  "apple": {
    "appDelegateSubscribers": ["LaunchURLAppDelegateSubscriber"]
  }
}
```

3. Listen in JS, at the root of the app:

```typescript
import { useAppleWalletLaunchURLListener } from '@platformbuilders/wallet-bridge-react-native';

const { isCheckingPendingData } = useAppleWalletLaunchURLListener((event) => {
  // event.url: the URL as it arrived
  // event.parameters: [{ key, value }] in query order, decoded; repeated keys
  // stay repeated, a key without value comes as ''. Empty from the back of the pass.
});
```

The hook subscribes before it calls `setLaunchURLListener()`, which delivers the pending link once: the one from the cold start, or the last one that arrived while the listener was off (only the last is kept). On cleanup it removes the subscription and calls `removeLaunchURLListener()`. It is a no-op outside iOS and with `{ enabled: false }`.

The event carries the parameters as they came; the library does not interpret them.

In Debug builds, every URL that reaches `AppleWalletLaunchURLProcessor.process(_:)` is logged under the tag `AppleWallet-LaunchURL`, whether it matched a prefix or not: to the device console, and to `onLog` / `useAppleWalletLogListener`. A log from the cold start waits for `setLogListener()` (the last 16 are kept) and carries the time the URL arrived. A matched URL is logged without its query, followed by its parameters: the value of `passTypeIdentifier`, `serialNumber` and `action`, and only the length of any other. A URL that did not match is logged without its query, next to the configured prefixes. Release builds log nothing.

4. Find the pass the link points to:

```typescript
import {
  AppleLaunchURLPassStatus,
  findPassForLaunchURL,
} from '@platformbuilders/wallet-bridge-react-native';

const result = await findPassForLaunchURL(event);
if (result.status === AppleLaunchURLPassStatus.FOUND) {
  // result.pass: ApplePaymentPass, in any state. Decide here what to do with it,
  // for example go on with the verification only when it is REQUIRES_ACTIVATION.
}
```

| `status` | When |
|---|---|
| `FOUND` | A pass matches the `serialNumber` and the `passTypeIdentifier` of the link. It comes in `result.pass`. |
| `NOT_FOUND` | The link has both parameters, but no pass the app can see matches. |
| `NO_PASS_PARAMETERS` | `serialNumber` or `passTypeIdentifier` is missing or empty, as from the back of the pass. The native module is not called. |

The helper takes the first value of each key and ignores `action` and any other key. It calls `findPass(passTypeIdentifier, serialNumber)`, which looks on the iPhone first (`PKPassLibrary.pass(withPassTypeIdentifier:serialNumber:)`, Secure Element passes only), then on paired devices (`remoteSecureElementPasses`). It resolves the pass in the `listPasses()` format, or `null` when nothing matches. Without the entitlement PassKit returns no pass, so the result is the same `null`. Without `PKPassLibrary`, it rejects with `PASS_LIBRARY_UNAVAILABLE`, and the helper lets that rejection through. On Android, `findPass` resolves `null`. The mock looks in the passes of the current scenario, the seeded ones and the ones added by a push.

**The library cannot tell who opened the app.** iOS sets `sourceApplication` to `nil` when the caller belongs to another developer team, as Wallet does, and the link carries no signature: any app can open your app with the same scheme. There is no equivalent of `isValidCallingPackage`, so the event does not say "valid caller". What stands in for that check:

- the link only matters if `findPass` finds a pass, and PassKit only returns passes your app can see;
- the app goes on only when the pass is pending (`REQUIRES_ACTIVATION`);
- the activation needs the `activationData` from the issuer, after the issuer's own checks. A forged link at most opens the verification of a pass the customer already has.

#### API

| Method | Returns | Notes |
|---|---|---|
| `canAddPaymentPass()` | `Promise<boolean>` | `PKAddPaymentPassViewController.canAddPaymentPass()` |
| `canAddSecureElementPass(fpanId)` | `Promise<boolean>` | `PKPassLibrary.canAddSecureElementPass`; per Apple, it returns `false` without the entitlement |
| `startInAppProvisioning(config)` | `Promise<string>` | `requestId`; presents the PassKit sheet |
| `submitProvisioningData(payload)` | `Promise<boolean>` | Step 2; pass arrives in `onProvisioningResult` |
| `cancelProvisioning()` | `Promise<boolean>` | `false` when nothing is in progress |
| `listPasses()` | `Promise<ApplePaymentPass[]>` | `passes(of: .secureElement)` |
| `listRemotePasses()` | `Promise<ApplePaymentPass[]>` | `remoteSecureElementPasses` (paired devices) |
| `isWatchPaired()` | `Promise<boolean>` | `WCSession.isPaired`; waits for the session to activate (async), `false` after ~2 s without activation |
| `findPass(passTypeIdentifier, serialNumber)` | `Promise<ApplePaymentPass \| null>` | iPhone first, then paired devices; or `findPassForLaunchURL(event)` |
| `activatePass(dpanId, activationData)` | `Promise<boolean>` | In-App Verification |
| `setLaunchURLListener()` / `removeLaunchURLListener()` | `Promise<boolean>` | Wallet launch URL; or `useAppleWalletLaunchURLListener` |
| `openWallet()` / `getEnvironment()` | | |
| `onProvisioningCertificates` / `onProvisioningResult` / `onLog` / `onLaunchURLReceived` | subscription | or `useAppleWalletListener` / `useAppleWalletLogListener` / `useAppleWalletLaunchURLListener` |

Errors carry `code` from `AppleWalletErrorCode` (`ENTITLEMENT_MISSING`, `NO_SECURE_ELEMENT`, `ALREADY_IN_PROGRESS`, `NOT_IN_PROGRESS`, `INVALID_CONFIGURATION`, `INVALID_SECURE_PAYLOAD`, `USER_CANCELED`, `PASS_NOT_FOUND`, `ACTIVATION_FAILED`, ...).

A provisioning flow that ends without a pass arrives in `onProvisioningResult` as `CANCELED`, with the code saying who ended it:

| Who ended it | `errorCode` |
|---|---|
| The user closed the PassKit sheet | `USER_CANCELED` |
| The app called `cancelProvisioning()` | `APP_CANCELED` |
| PassKit ended it (`PKAddPaymentPassError.systemCancelled`) | `SYSTEM_CANCELED` |

Any other PassKit error arrives as `FAILED` / `UNKNOWN`.

**Step 2 has a 20-second deadline set by PassKit.** Once `onProvisioningCertificates` fires, PassKit waits at most 20 seconds for the step 2 data. After that it shows its own error and ignores the data, and `onProvisioningResult` arrives with whatever error PassKit reports (`FAILED` / `UNKNOWN` or `CANCELED` / `SYSTEM_CANCELED`): PassKit does not report that the cause was the deadline. The library adds no timer of its own, so it cannot tell when the deadline has passed. A `submitProvisioningData` sent after it may still resolve `true` even though PassKit ignores it. Call the issuer as soon as step 1 arrives, keep the request under that budget, and call `cancelProvisioning` if the issuer cannot answer in time. The mock waits in `AWAITING_HOST` indefinitely and does not simulate the deadline.

Wallet Extensions (the issuer entries shown inside the Wallet app) run in a separate process and are native Swift in the app; they are not part of this library.

#### Mock (Debug builds)

The library always uses the real PassKit provider by default, also in Debug. To use the native mock (a look-alike sheet with a `MOCK` badge and an in-memory pass library), turn it on explicitly in the app `Info.plist`, as `GOOGLE_WALLET_USE_MOCK` / `SAMSUNG_WALLET_USE_MOCK` on Android:

```xml
<!-- ios/<App>/Info.plist -->
<key>APPLE_WALLET_USE_MOCK</key>
<true/>
```

The key only takes effect in Debug builds; Release builds do not compile the mock. A string value (`YES`, `true`, `1`) also works, so it can come from a build setting such as `$(APPLE_WALLET_USE_MOCK)`. With the key on, the control below also switches between the mock and the real provider at runtime; with it off, `setImplementation(MOCK)` rejects with `NOT_SUPPORTED_ON_PLATFORM`.

```typescript
import {
  AppleWalletImplementation,
  AppleWalletMockControl,
  AppleWalletMockScenario,
} from '@platformbuilders/wallet-bridge-react-native/testing';

await AppleWalletMockControl.configure({
  scenario: AppleWalletMockScenario.MULTIPLE_PENDING,
  primaryAccountIdentifiers: ['FPANID_OF_MY_CARD'], // match your cards
});
await AppleWalletMockControl.setImplementation(AppleWalletImplementation.REAL);
```

Scenarios: `HAPPY_PUSH`, `PHONE_AND_WATCH`, `MIXED_DEVICE_STATES`, `MULTIPLE_PENDING`, `DEACTIVATED`, `ACTIVATING`, `USER_CANCELED`, `ENTITLEMENT_MISSING`, `NO_SECURE_ELEMENT`, `ALREADY_ADDED`, `INVALID_ACTIVATION_DATA`, `ACTIVATION_FAILED`. In Release the mock is not compiled: `getImplementation` resolves `real`, `setImplementation(REAL)` resolves `true`, and `setImplementation(MOCK)`, `configure`, `reset` and `getState` reject with `NOT_SUPPORTED_ON_PLATFORM`.

The passes a scenario seeds have fixed ids, derived from the scenario, the card and the device, so a test link can point to a pass that exists. Card 1 uses the first `primaryAccountIdentifiers` entry and the suffix `1111`, card 2 the second entry and `2222` (`FAKE_FPANID_1`, `FAKE_FPANID_2` when not configured). Passes added by a push get new random ids.

| Scenario | Card | Device | Activation state | `serialNumber` | `deviceAccountIdentifier` |
| --- | --- | --- | --- | --- | --- |
| `MIXED_DEVICE_STATES` | 1 | iPhone | `ACTIVATED` | `FAKE_SERIAL_MIXED_DEVICE_STATES_1_LOCAL` | `FAKE_DPANID_MIXED_DEVICE_STATES_1_LOCAL` |
| `MIXED_DEVICE_STATES` | 1 | Apple Watch | `REQUIRES_ACTIVATION` | `FAKE_SERIAL_MIXED_DEVICE_STATES_1_REMOTE` | `FAKE_DPANID_MIXED_DEVICE_STATES_1_REMOTE` |
| `MULTIPLE_PENDING` | 1 | iPhone | `REQUIRES_ACTIVATION` | `FAKE_SERIAL_MULTIPLE_PENDING_1_LOCAL` | `FAKE_DPANID_MULTIPLE_PENDING_1_LOCAL` |
| `MULTIPLE_PENDING` | 2 | iPhone | `REQUIRES_ACTIVATION` | `FAKE_SERIAL_MULTIPLE_PENDING_2_LOCAL` | `FAKE_DPANID_MULTIPLE_PENDING_2_LOCAL` |
| `MULTIPLE_PENDING` | 2 | Apple Watch | `REQUIRES_ACTIVATION` | `FAKE_SERIAL_MULTIPLE_PENDING_2_REMOTE` | `FAKE_DPANID_MULTIPLE_PENDING_2_REMOTE` |
| `DEACTIVATED` | 1 | iPhone | `DEACTIVATED` | `FAKE_SERIAL_DEACTIVATED_1_LOCAL` | `FAKE_DPANID_DEACTIVATED_1_LOCAL` |
| `DEACTIVATED` | 2 | iPhone | `ACTIVATED` | `FAKE_SERIAL_DEACTIVATED_2_LOCAL` | `FAKE_DPANID_DEACTIVATED_2_LOCAL` |
| `ACTIVATING` | 1 | iPhone | `ACTIVATING` | `FAKE_SERIAL_ACTIVATING_1_LOCAL` | `FAKE_DPANID_ACTIVATING_1_LOCAL` |
| `ALREADY_ADDED` | 1 | iPhone | `ACTIVATED` | `FAKE_SERIAL_ALREADY_ADDED_1_LOCAL` | `FAKE_DPANID_ALREADY_ADDED_1_LOCAL` |

#### Example app and Wallet mock app

- `yarn build:app-example:ios` runs the example; the Apple screen has the "App to app" card (the last Wallet launch URL and an "Open Apple Wallet" button), the Push, Verification and Passes flows and the mock panel. The example declares the prefix `builderswalletexample://wallet-launch`, so `xcrun simctl openurl booted "builderswalletexample://wallet-launch?serialNumber=S1"` shows up in the card.
- `yarn build:apple-wallet-mock` builds the Wallet mock app on the booted Simulator, or on a connected iPhone when `APPLE_WALLET_MOCK_DEVELOPMENT_TEAM` is set (see "Wallet mock app on an iPhone" below). It plays the role of Wallet: it builds the link that Wallet sends to the issuer app and opens the target app with it.

The Wallet mock app screen:

- **Destination (`appLaunchURL`):** scheme, host and path of the target app. The generator values are only the defaults; change them on the screen to open another app, without a new build.
- **Link:** format `app://host/path` or `app:host/path`.
- **Parameters ("Parâmetros"):** a free list of key/value pairs, in link order. Add one with "Adicionar parâmetro" and delete it with the x beside it (or a swipe); a pair with an empty key stays out of the link. The default list holds only `deviceAccountIdentifier`. Keys and values are percent-encoded.
- **Target pass:** presets with the fixed ids of the pending passes of `MULTIPLE_PENDING` (card 1 iPhone, card 2 iPhone, card 2 Apple Watch) and `MIXED_DEVICE_STATES` (card 1 Apple Watch), from the table above. A preset fills the `deviceAccountIdentifier`, `serialNumber` and `passTypeIdentifier` keys that are in the list (the mock `passTypeIdentifier`); with none of them, it adds `deviceAccountIdentifier`. The target app must be in the same scenario. For a pass added by a push, copy its id from the example passes list and paste it as the value.
- **Free link ("Link livre"):** a field fixed at the bottom with the link that "Abrir app" opens, exactly as typed. Every change on the form above rewrites it; edit the text by hand afterwards to send anything else. After opening, the result shows next to the button: "Abriu." or "Nenhum app com esse scheme.".
- **Saved destinations ("Destinos salvos"):** "Salvar destino atual…" saves the scheme, host and path on the screen under a name (saving an existing name replaces its destination). Tap a destination to use it; swipe to delete it. None come preinstalled: type each `appLaunchURL` on the screen.
- **History ("Histórico"):** the last 10 links opened, newest first. Tap one to open it again, exactly as it was sent; a link sent again moves to the top.
- The screen state (destination, format, parameters and free link), the saved destinations and the history stay on the device (`UserDefaults`) and come back when the Wallet mock app opens again.

With the defaults and the first preset, the link looks like `builderswalletexample://wallet-launch?deviceAccountIdentifier=FAKE_DPANID_MULTIPLE_PENDING_1_LOCAL`. `findPassForLaunchURL` reads `serialNumber` and `passTypeIdentifier`: add both keys to the list to test it; without them it resolves `NO_PASS_PARAMETERS`.

Generator variables (all optional):

| Variable | Default | Use |
| --- | --- | --- |
| `APPLE_WALLET_MOCK_TARGET_SCHEME` | `builderswalletexample` | scheme of the default destination |
| `APPLE_WALLET_MOCK_TARGET_HOST` | `wallet-launch` | host of the default destination |
| `APPLE_WALLET_MOCK_TARGET_PATH` | empty | path of the default destination |
| `APPLE_WALLET_MOCK_BUNDLE_ID` | `com.builders.applewalletmock` | bundle id of the Wallet mock app |
| `APPLE_WALLET_MOCK_DEVELOPMENT_TEAM` | empty | signing team; with it the app is signed and installs on an iPhone, without it the project is unsigned and runs only on the Simulator |

The build script also reads `APPLE_WALLET_MOCK_DEVICE_ID` (the iPhone UDID), to pick an iPhone when more than one is connected.

The Wallet mock app is a separate Xcode project and does not import the library, so the preset ids are a copy; a Jest test checks them against the native mock seed.

##### Wallet mock app on an iPhone

Like the Google Wallet mock goes to an Android phone through `adb`, the Wallet mock app can go to an iPhone:

1. Connect the iPhone (cable or same network), with Developer Mode on, and sign in to Xcode with an account of your team.
2. Run `APPLE_WALLET_MOCK_DEVELOPMENT_TEAM=<your team id> yarn build:apple-wallet-mock`. The project uses Xcode automatic signing, and `xcodebuild -allowProvisioningUpdates` creates the development profile. If the default bundle id is taken in your team, also set `APPLE_WALLET_MOCK_BUNDLE_ID` to one of yours.
3. The script installs and opens the app with `xcrun devicectl`. On the first install, trust the developer in Settings > General > VPN & Device Management.

The target app (the example or your app) must be installed on the same iPhone. Keep the team id and bundle id in your environment: never commit them.

### App2App (Manual Provisioning)

```javascript
import { GoogleWalletModule, GoogleWalletEventEmitter } from '@platformbuilders/wallet-bridge-react-native';

// Listen to events first: setIntentListener delivers the pending intent
const eventEmitter = new GoogleWalletEventEmitter();
const removeListener = eventEmitter.addIntentListener((event) => {
  if (event.type === 'ACTIVATE_TOKEN') {
    const activationParams = JSON.parse(event.data);
    // Process activation
  }
});

// Then activate the listener
await GoogleWalletModule.setIntentListener();

// Set result
await GoogleWalletModule.setActivationResult('approved', 'ACTIVATION_CODE');
await GoogleWalletModule.finishActivity();
```

**AndroidManifest.xml:**

```xml
<activity android:name=".MainActivity">
  <intent-filter>
    <action android:name="android.intent.action.MAIN" />
    <category android:name="android.intent.category.LAUNCHER" />
  </intent-filter>
  <!-- This activity handles App To App ACTIVATE_TOKEN action Google Pay -->
  <!-- Replace {PACKAGE_NAME} by your app package name -->
  <intent-filter>
    <action android:name="{PACKAGE_NAME}.action.ACTIVATE_TOKEN"/>
    <category android:name="android.intent.category.DEFAULT"/>
  </intent-filter>

  <!-- This activity handles App To App LAUNCH_A2A_IDV action Samsung Pay -->
  <!-- Replace {PACKAGE_NAME} by your app package name -->
  <intent-filter>
    <action android:name="{PACKAGE_NAME}.action.LAUNCH_A2A_IDV"/>
    <category android:name="android.intent.category.DEFAULT"/>
  </intent-filter>
</activity>
```

### ‼️ To avoid breaking builds on iOS

```bash
cd ios && pod install
```

---

## 🪝 React Hooks

The library provides custom hooks to facilitate integration in React components.

All hooks are no-ops outside Android.

> 🔒 Intent events carry provisioning data. Never log, persist or send them to analytics: hand them to your provisioning flow only.

### useGoogleWalletListener

Hook to handle Google Wallet App2App intents.

```typescript
import { useGoogleWalletListener } from '@platformbuilders/wallet-bridge-react-native';

function App() {
  const { isCheckingPendingData } = useGoogleWalletListener(
    (event) => {
      if (event.type === 'ACTIVATE_TOKEN') {
        startManualProvisioning(event);
      }
    },
    () => clearWalletFlow(), // optional: the app was opened without an intent
    () => showNoIntentError(), // optional: valid caller, but no intent data
    { enabled: isGoogleWalletEnabled }, // optional, default true
  );

  return <View>...</View>;
}
```

| Parameter | Description |
|-----------|-------------|
| `onIntentReceived(event)` | Called with the intent that opened the app |
| `onNoIntentReceived()` | Optional. The app was opened without a wallet intent |
| `onValidCallerNoIntentReceived()` | Optional. The caller is a valid wallet, but no intent data arrived |
| `options.enabled` | Optional, default `true`. When `false`, nothing is subscribed and the native listener is not started |

Returns `{ isCheckingPendingData }`, which is `true` while the pending intent is being requested from the native side.

**Behavior:**

- Registers the JS listeners **before** `setIntentListener`, so the pending intent that opened the app is not lost
- Always calls the latest callbacks, without subscribing again on every render
- Removes the listeners and calls `removeIntentListener` on unmount

### useGoogleWalletLogListener

Hook to capture Google Wallet diagnostic logs. Keep it disabled in production builds.

```typescript
import { useGoogleWalletLogListener } from '@platformbuilders/wallet-bridge-react-native';

function DebugPanel() {
  const [logs, setLogs] = useState([]);

  useGoogleWalletLogListener(
    (log) => setLogs((prev) => [...prev, log]),
    { enabled: __DEV__ },
  );

  return <LogView logs={logs} />;
}
```

| Parameter | Description |
|-----------|-------------|
| `onLogReceived(log)` | Called for each native log event |
| `options.enabled` | Optional, default `true`. When `false`, nothing is subscribed and native logging is not started |

Returns `{ isListeningLogs }`, which is `true` while native logging is active (after the native listener starts, until the hook is disabled or unmounted).

### useSamsungWalletListener

Same signature and behavior as `useGoogleWalletListener`, for Samsung Wallet App2App intents.

### useSamsungWalletLogListener

Same signature and behavior as `useGoogleWalletLogListener`, for Samsung Wallet logs.

---

## 📝 Logging Methods

### GoogleWalletModule

| Method | Description | Return |
|--------|-----------|---------|
| `setLogListener` | Activates SDK log listener | `Promise<boolean>` |
| `removeLogListener` | Removes log listener | `Promise<boolean>` |

### SamsungWalletModule

| Method | Description | Return |
|--------|-----------|---------|
| `setLogListener` | Activates SDK log listener | `Promise<boolean>` |
| `removeLogListener` | Removes log listener | `Promise<boolean>` |

### Log Listeners Usage

```typescript
// Listen to logs via EventEmitter (before activating)
const logEmitter = new GoogleWalletEventEmitter();
const removeLogListener = logEmitter.addLogListener((log) => {
  debugLogStore.add(log); // your dev-only log viewer
});

// Activate logging
await GoogleWalletModule.setLogListener();

// Deactivate when not needed
removeLogListener();
await GoogleWalletModule.removeLogListener();
```

### Available Logs

Logs include:

- SDK operations (start, end, errors)
- Token transition states
- Native SDK errors and warnings
- Network events (when applicable)

---

## 🐛 Debug and Logging

### Enable Detailed Logs

For development, enable the log hooks only in debug builds and send the logs to a dev-only viewer:

```typescript
// At the root of the app (App.tsx)
useGoogleWalletLogListener(debugLogStore.add, { enabled: __DEV__ });
useSamsungWalletLogListener(debugLogStore.add, { enabled: __DEV__ });
```

Native logs go through `WalletLogger`, which is suppressed in non-debuggable builds. Do not forward wallet events or logs to the console, crash reporting or analytics in production.

---

## Event Emitters - Available Events

### GoogleWalletEventEmitter

**1. Intent Events (addIntentListener)**

```typescript
interface GoogleWalletIntentEvent {
  action: string;                    // Intent action
  type: GoogleWalletIntentType;      // 'ACTIVATE_TOKEN', etc.
  data?: string;                     // Decoded data
  dataFormat?: GoogleWalletDataFormat; // 'base64_decoded' | 'raw'
  callingPackage?: string;           // Calling app package
  originalData?: string;             // Original data in base64
  error?: string;                    // Error message (if any)
  extras?: Record<string, any>;      // Intent extras
}
```

**2. Log Events (addLogListener)**

```typescript
interface GoogleWalletLogEvent {
  level: 'debug' | 'info' | 'warn' | 'error';
  message: string;
  timestamp: number;
  metadata?: Record<string, any>;
}
```

### SamsungWalletEventEmitter

Similar to Google Wallet, but with Samsung Pay specific types.

---

### 🔋 Running the Project

At the project root, open 2 terminals and run the following commands:

- In the first terminal, run the command below:

```bash
yarn react-native start
# or
npx react-native start
```

- Then, in the second terminal, run the command:

```bash
yarn react-native run-android
# or
npx react-native run-android
```

> **⚠️ Warning:** This second command is only for building on a physical device or emulator.

### 🧪 Continuous Integration

- `check.yml` runs on every PR: install, `yarn test` and `yarn lint` (which includes the typecheck).
- `native-build.yml` runs on PRs that touch native code, the codegen specs, the example or the package manifest:
  - **iOS:** builds the example in Debug and Release on the Simulator and fails if the Apple Wallet mock reaches the Release binary.
  - **Android:** builds the example with `GOOGLE_WALLET_ENABLED=false` and `SAMSUNG_WALLET_ENABLED=false`, so only `src/main` and the `noGoogleWallet` / `noSamsungWallet` stubs are compiled.

> **⚠️ The real Android source sets (`googleWallet`, `samsungWallet`) are not compiled in this repository's CI.** The Tap and Pay and Samsung Pay SDKs belong to the consumer app and are not committed here. Before merging a change under `android/`, build a consumer app with both flags set to `true`, the SDKs in its `android/libs/`, and the library dependency pointing to your branch.

## 🔗 Useful Links

- [Google Pay Android Push Provisioning](https://developers.google.com/pay/issuers/apis/push-provisioning/android)
- [Samsung Pay SDK](https://developer.samsung.com/samsung-pay)
- [React Native Documentation](https://reactnative.dev/)

## 📄 License

MIT - see the [LICENSE](LICENSE) file for details.
