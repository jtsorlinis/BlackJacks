using System;
using System.Diagnostics;
using System.Globalization;
using CSharpBlackJack;

CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;
int rounds = 1_000_000;
ulong seed = (ulong)DateTime.UtcNow.Ticks;
if (args.Length > 2 ||
    (args.Length >= 1 && (!int.TryParse(args[0], NumberStyles.None, null, out rounds) || rounds <= 0)) ||
    (args.Length == 2 && !ulong.TryParse(args[1], NumberStyles.None, null, out seed)))
{
  Console.Error.WriteLine("Usage: CSharpBlackJack [rounds [seed]]");
  return 1;
}

var timer = Stopwatch.StartNew();
var earnings = new Engine().Simulate(rounds, seed);
timer.Stop();
long casino = 0;
for (int i = 0; i < earnings.Length; i++)
{
  casino -= earnings[i];
  double percent = earnings[i] / ((double)rounds * Engine.Bet) * 100;
  Console.WriteLine($"Player {i + 1} earnings: {earnings[i]}\t\tReturn: {percent:F2}%");
}
Console.WriteLine($"Casino earnings: {casino}");
Console.WriteLine($"Played {rounds} rounds in {timer.Elapsed.TotalSeconds:F3} seconds");
return 0;
