import { BET, simulate } from "./engine.ts";

const formatReturnHalfEven = (value: number): string => {
  const fixed = value.toFixed(2);
  const lastDigit = Number(fixed.at(-1));
  const isHalfway = Number.isInteger(value * 8) && (value * 8) % 2 !== 0;
  return isHalfway && lastDigit % 2 === 1
    ? fixed.slice(0, -1) + (lastDigit - 1)
    : fixed;
};

const args = process.argv.slice(2);
const rounds = Number(args[0] ?? 1000000);
if (args.length > 2 || args.some(arg => !/^[0-9]+$/.test(arg))
    || rounds < 1 || rounds > 0x7fffffff
    || (args.length === 2 && Number(args[1]) > 0xffffffff)) {
  console.error("Usage: main.ts [rounds [seed]]");
  process.exit(1);
}
const seed = args.length === 2 ? Number(args[1]) : Date.now() | 0;
const start = performance.now();
const earnings = simulate(rounds, seed);
const seconds = (performance.now() - start) / 1000;
let casino = 0;
for (const [i, amount] of earnings.entries()) {
  casino -= amount;
  const percent = formatReturnHalfEven(amount / (rounds * BET) * 100);
  console.log(`Player ${i + 1} earnings: ${amount}\t\tReturn: ${percent}%`);
}
console.log(`Casino earnings: ${casino}`);
console.log(`Played ${rounds} rounds in ${seconds.toFixed(3)} seconds`);
