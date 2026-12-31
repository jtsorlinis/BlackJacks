using System.Diagnostics;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;

[module: SkipLocalsInit]

static unsafe class Program
{
  [DllImport("/usr/lib/libSystem.B.dylib")]
  static extern nint write(int file, byte* from, nint count);

  static ReadOnlySpan<byte> TEXT => "Player \0 earnings: \0\t\tReturn: \0%\n\0Casino earnings: \0\nPlayed \0 rounds in \0 seconds\n\0\tProgress: \0%\r\0Usage: CSharpBlackJack [rounds [seed]]\n\0"u8;

  const int PLAYER = 0, EARNINGS = 8, RETURN = 20, LINE = 31, CASINO = 34, PLAYED = 52, ROUNDS = 61, SECONDS = 73, PROGRESS = 83, PERCENT = 95, USAGE = 98;

  static byte* Put(byte* p, int at)
  {
    fixed (byte* text = TEXT)
      for (byte* s = text + at; *s != 0;) *p++ = *s++;
    return p;
  }

  static byte* Put(byte* p, long value, int width)
  {
    byte* digits = stackalloc byte[24];
    int count = 0;
    if (value < 0)
    {
      *p++ = (byte)'-';
      value = -value;
    }
    do
    {
      digits[count++] = (byte)('0' + (ulong)value % 10);
      value = (long)((ulong)value / 10);
    } while (value != 0 || count < width);
    while (count > 0) *p++ = digits[--count];
    return p;
  }

  static byte* PutPercent(byte* p, double x)
  {
    ulong bits = *(ulong*)&x, n = 0, m = ((bits & (1ul << 52) - 1) | 1ul << 52) * 100;
    if (bits >> 63 != 0) *p++ = (byte)'-';
    int shift = 1075 - (int)(bits >> 52 & 2047);
    if (shift < 64)
    {
      ulong half = 1ul << shift - 1, rest = m & (half << 1) - 1;
      n = m >> shift;
      if (rest > half || rest == half && (n & 1) != 0) n++;
    }
    p = Put(p, (long)(n / 100), 1);
    *p++ = (byte)'.';
    return Put(p, (long)(n % 100), 2);
  }

  static void Flush(int file, byte* from, byte* to)
  {
    while (from < to)
    {
      nint wrote = write(file, from, (nint)(to - from));
      if (wrote <= 0) return;
      from += wrote;
    }
  }

  public static void Progress(ulong percent)
  {
    byte* text = stackalloc byte[32];
    Flush(2, text, Put(Put(Put(text, PROGRESS), (long)percent, 1), PERCENT));
  }

  static bool Number(string s, ulong max, ref ulong n)
  {
    if (s.Length == 0) return false;
    n = 0;
    for (int i = 0; i < s.Length; i++)
    {
      uint digit = s[i] - (uint)'0';
      if (digit > 9) return false;
      n = n * 10 + digit;
      if (n > max) return false;
    }
    return true;
  }

  static int Main(string[] args)
  {
    byte* start = stackalloc byte[1024], p = start, memory = stackalloc byte[Engine.MEMORY];
    long begin = Stopwatch.GetTimestamp(), casino = 0;
    ulong rounds = 1_000_000, seed = (uint)begin;
    if (args.Length > 2 || args.Length > 0 && (!Number(args[0], int.MaxValue, ref rounds) || rounds == 0) ||
        args.Length > 1 && !Number(args[1], uint.MaxValue, ref seed))
    {
      Flush(2, start, Put(p, USAGE));
      return 1;
    }
    long* earnings = Engine.Simulate(memory, (long)rounds, (uint)seed);
    long elapsed = (Stopwatch.GetTimestamp() - begin + 500_000) / 1_000_000;
    for (int i = 0; i < 5; i++)
    {
      casino -= earnings[i];
      p = Put(Put(Put(p, PLAYER), i + 1, 1), EARNINGS);
      p = Put(Put(p, earnings[i], 1), RETURN);
      p = Put(PutPercent(p, earnings[i] / ((double)rounds * 10) * 100), LINE);
    }
    p = Put(Put(Put(Put(p, CASINO), casino, 1), PLAYED), (long)rounds, 1);
    p = Put(Put(p, ROUNDS), elapsed / 1000, 1);
    *p++ = (byte)'.';
    Flush(1, start, Put(Put(p, elapsed % 1000, 3), SECONDS));
    return 0;
  }
}
