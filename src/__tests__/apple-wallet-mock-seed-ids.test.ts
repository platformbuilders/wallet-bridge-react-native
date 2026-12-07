import { readFileSync } from 'fs';
import { join } from 'path';

// Os passes que um cenário do mock semeia têm ids fixos, para um link de teste
// apontar para um pass que existe. O README lista esses ids; este teste
// garante que a lista bate com os passes que o `seed` do Swift cria.

const root = join(__dirname, '..', '..');
const fixtures = readFileSync(
  join(root, 'ios', 'AppleWallet', 'Mock', 'MockProvisioningFixtures.swift'),
  'utf8',
);
const types = readFileSync(
  join(root, 'ios', 'AppleWallet', 'Core', 'AppleWalletTypes.swift'),
  'utf8',
);
const readme = readFileSync(join(root, 'README.md'), 'utf8');

type SeededPass = {
  scenario: string;
  card: number;
  device: string;
  state: string;
  serialNumber: string;
  deviceAccountIdentifier: string;
};

/** Nome do case → valor cru, de um enum Swift de String. */
const swiftEnumRawValues = (source: string, enumName: string) => {
  const body = new RegExp(
    `enum ${enumName}: String[^{]*\\{([\\s\\S]*?)\\n\\}`,
  ).exec(source)?.[1];
  if (!body) {
    throw new Error(`enum ${enumName} não encontrado`);
  }
  return new Map(
    [...body.matchAll(/case (\w+) = "([^"]+)"/g)].map(
      (match) => [match[1], match[2]] as [string, string],
    ),
  );
};

const rawValue = (values: Map<string, string>, caseName: string) => {
  const value = values.get(caseName);
  if (!value) {
    throw new Error(`case ${caseName} não encontrado`);
  }
  return value;
};

/** Passes que o `seed` do Swift cria, com os ids que devem receber. */
const passesFromSwiftSeed = (): SeededPass[] => {
  const scenarios = swiftEnumRawValues(fixtures, 'AWScenario');
  const states = swiftEnumRawValues(types, 'AWActivationState');
  const seed = /static func seed\([\s\S]*?\n {8}default:/.exec(fixtures)?.[0];
  if (!seed) {
    throw new Error('seed não encontrado');
  }

  return seed
    .split(/\n {8}case \./)
    .slice(1)
    .flatMap((block) => {
      const scenario = rawValue(scenarios, /^(\w+):/.exec(block)?.[1] ?? '');
      const calls = block.matchAll(
        /card\((\d+), remote: (true|false), state: \.(\w+)\)/g,
      );
      return [...calls].map((call) => {
        const card = Number(call[1]) + 1;
        const remote = call[2] === 'true';
        const ids = `${scenario}_${card}_${remote ? 'REMOTE' : 'LOCAL'}`;
        return {
          scenario,
          card,
          device: remote ? 'Apple Watch' : 'iPhone',
          state: rawValue(states, call[3] ?? ''),
          serialNumber: `FAKE_SERIAL_${ids}`,
          deviceAccountIdentifier: `FAKE_DPANID_${ids}`,
        };
      });
    });
};

/** Linhas da tabela de ids fixos do README. */
const passesFromReadme = (): SeededPass[] =>
  [
    ...readme.matchAll(
      /^\| `(\w+)` \| (\d+) \| (iPhone|Apple Watch) \| `(\w+)` \| `(\w+)` \| `(\w+)` \|$/gm,
    ),
  ].map((row) => ({
    scenario: row[1] ?? '',
    card: Number(row[2]),
    device: row[3] ?? '',
    state: row[4] ?? '',
    serialNumber: row[5] ?? '',
    deviceAccountIdentifier: row[6] ?? '',
  }));

describe('Apple Wallet mock: ids fixos dos passes semeados', () => {
  const seeded = passesFromSwiftSeed();

  it('seeds passes in the scenarios that have a Wallet with cards', () => {
    expect([...new Set(seeded.map((pass) => pass.scenario))].sort()).toEqual([
      'ACTIVATING',
      'ALREADY_ADDED',
      'DEACTIVATED',
      'MIXED_DEVICE_STATES',
      'MULTIPLE_PENDING',
    ]);
  });

  it('gives each seeded pass its own ids', () => {
    const ids = seeded.flatMap((pass) => [
      pass.serialNumber,
      pass.deviceAccountIdentifier,
    ]);
    expect(new Set(ids).size).toBe(ids.length);
  });

  it('README lists the same ids that the seed creates', () => {
    expect(passesFromReadme()).toEqual(seeded);
  });
});
