// Testa o helper que leva o link da Wallet ao pass: lê `serialNumber` e
// `passTypeIdentifier` do evento e chama o `findPass` do nativo.
import { AppleLaunchURLPassStatus } from '../enums/apple-wallet.enum';
import type {
  AppleWalletLaunchURLEvent,
  AppleWalletLaunchURLParameter,
} from '../types/apple-wallet.types';
import {
  mockApplePendingPass,
  mockAppleWalletModule,
  resetAllMocks,
} from './__mocks__/index';

jest.mock('../NativeBuildersWallet', () => ({
  AppleWalletModule: mockAppleWalletModule,
}));

const { findPassForLaunchURL } =
  require('../utils/apple-wallet-launch-url') as typeof import('../utils/apple-wallet-launch-url');

const PASS_TYPE = 'pass.com.builders.wallet.mock';
const SERIAL = 'FAKE_SERIAL_2_PHONE';

const event = (
  ...parameters: AppleWalletLaunchURLParameter[]
): AppleWalletLaunchURLEvent => ({
  url: 'app://launch',
  parameters,
});

const passParameters = [
  { key: 'serialNumber', value: SERIAL },
  { key: 'passTypeIdentifier', value: PASS_TYPE },
];

describe('findPassForLaunchURL', () => {
  beforeEach(resetAllMocks);

  it('returns FOUND with the pass that findPass resolves', async () => {
    mockAppleWalletModule.findPass.mockResolvedValue(mockApplePendingPass);

    await expect(
      findPassForLaunchURL(event(...passParameters)),
    ).resolves.toEqual({
      status: AppleLaunchURLPassStatus.FOUND,
      pass: mockApplePendingPass,
    });
    expect(mockAppleWalletModule.findPass).toHaveBeenCalledWith(
      PASS_TYPE,
      SERIAL,
    );
  });

  it('returns NOT_FOUND when findPass resolves null', async () => {
    await expect(
      findPassForLaunchURL(event(...passParameters)),
    ).resolves.toEqual({ status: AppleLaunchURLPassStatus.NOT_FOUND });
  });

  it.each([
    ['no parameters (back of the pass)', []],
    ['no serialNumber', [{ key: 'passTypeIdentifier', value: PASS_TYPE }]],
    ['no passTypeIdentifier', [{ key: 'serialNumber', value: SERIAL }]],
    [
      'an empty serialNumber',
      [
        { key: 'serialNumber', value: '' },
        { key: 'passTypeIdentifier', value: PASS_TYPE },
      ],
    ],
    [
      'an empty passTypeIdentifier',
      [
        { key: 'serialNumber', value: SERIAL },
        { key: 'passTypeIdentifier', value: '' },
      ],
    ],
  ])(
    'returns NO_PASS_PARAMETERS with %s, without calling native',
    async (_case, parameters) => {
      await expect(findPassForLaunchURL(event(...parameters))).resolves.toEqual(
        { status: AppleLaunchURLPassStatus.NO_PASS_PARAMETERS },
      );
      expect(mockAppleWalletModule.findPass).not.toHaveBeenCalled();
    },
  );

  it('uses the first value of a repeated key and ignores the other keys', async () => {
    await findPassForLaunchURL(
      event(
        { key: 'action', value: 'verify' },
        { key: 'serialNumber', value: SERIAL },
        { key: 'other', value: 'x' },
        { key: 'serialNumber', value: 'SECOND' },
        { key: 'passTypeIdentifier', value: PASS_TYPE },
        { key: 'passTypeIdentifier', value: 'pass.second' },
      ),
    );

    expect(mockAppleWalletModule.findPass).toHaveBeenCalledTimes(1);
    expect(mockAppleWalletModule.findPass).toHaveBeenCalledWith(
      PASS_TYPE,
      SERIAL,
    );
  });

  it('lets the native rejection through', async () => {
    const error = Object.assign(new Error('unavailable'), {
      code: 'PASS_LIBRARY_UNAVAILABLE',
    });
    mockAppleWalletModule.findPass.mockRejectedValue(error);

    await expect(findPassForLaunchURL(event(...passParameters))).rejects.toBe(
      error,
    );
  });
});
