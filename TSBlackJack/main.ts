import { BET, simulate } from "./engine.ts";

// toFixed rounds exact binary ties (e.g. 51.625) away from zero, while the
// other ports round them to even, so step those back a digit to match
const toFixed2 = (value: number): string => {
  const fixed = value.toFixed(2);
  const lastDigit = Number(fixed.at(-1));
  const isTie = Number.isInteger(value * 8) && (value * 8) % 2 !== 0;
  return isTie && lastDigit % 2 === 1
    ? fixed.slice(0, -1) + (lastDigit - 1)
    : fixed;
};

const args = process.argv.slice(2);
const rounds = Number(args[0] ?? 1000000);
if (args.length > 2 || args.some(arg => !/^[0-9]+$/.test(arg))
    || rounds < 1 || rounds > 0x7fffffff
    || (args.length === 2 && BigInt(args[1]) >= 1n << 64n)) {
  console.error("Usage: main.ts [rounds [seed]]");
  process.exit(1);
}
const seed = args.length === 2 ? BigInt(args[1]) : undefined;
const start = performance.now();
const earnings = simulate(rounds, seed);
const seconds = (performance.now() - start) / 1000;
let casino = 0;
for (const [i, amount] of earnings.entries()) {
  casino -= amount;
  const percent = toFixed2(amount / (rounds * BET) * 100);
  console.log(`Player ${i + 1} earnings: ${amount}\t\tReturn: ${percent}%`);
}
console.log(`Casino earnings: ${casino}`);
console.log(`Played ${rounds} rounds in ${seconds.toFixed(3)} seconds`);
