using System;
using System.Runtime.CompilerServices;

namespace CSharpBlackJack;

internal sealed class Engine
{
  public const int Bet = 10;
  private const int Players = 5, MaxHands = 4, Cards = 8 * 52, Cut = 52;
  private const int Ace = 11, Ranks = 12;
  private const int Stride = 16; // Pad lookup rows to a power of two.
  // Finished hands are scores, optionally offset by Doubled. Drawing hands
  // carry a total and a soft-ace flag in the range above Hit or DoubleDown.
  private const int Bust = 0, Natural = 1, Totals = 22, Doubled = Totals;
  private const int Split = 2 * Totals, Hit = Split + 1;
  private const int DoubleDown = Hit + 2 * Totals, States = DoubleDown + 2 * Totals;
  private static readonly sbyte[] HiLo = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

  private readonly struct Step(int state, int count)
  {
    public readonly byte State = (byte)state;
    public readonly sbyte Count = (sbyte)count;
  }

  private sealed class Strategy
  {
    public readonly Step[] Open = new Step[Ranks * Stride];
    public readonly Step[] Draw = new Step[States * Stride];
    public readonly int[] NoSplit = new int[Ranks];
  }

  private readonly Strategy[] strategies = new Strategy[Ranks];
  private readonly int[] payouts = new int[Totals * Split];
  private readonly byte[] original = new byte[Cards + 1];
  private readonly byte[] cards = new byte[Cards + 1];
  private int used, count;
  private readonly int[] scores = new int[Players * MaxHands];
  private readonly int[] owners = new int[Players * MaxHands];
  private int hands;

  private static (int, bool) AddCard(int total, bool soft, int card)
  {
    if (card == Ace && (soft || total >= 11)) card = 1;
    soft |= card == Ace;
    total += card;
    return total > 21 && soft ? (total - 10, false) : (total, soft);
  }

  public Engine()
  {
    var hard = Strategies.Array2dToMap(Strategies.StratHard);
    var soft = Strategies.Array2dToMap(Strategies.StratSoft);
    var pairs = Strategies.Array2dToMap(Strategies.StratSplit);

    int Decide(int up, int total, bool isSoft, bool initial, int pair = 0)
    {
      if (total > 21) return Bust;
      int hand = total + (isSoft ? Totals : 0);
      if (up == 0) return total >= 17 ? total : Hit + hand;
      if (total == 21) return initial ? Natural : 21;
      char action = pair is not (0 or 5 or 10) ? pairs[pair * Ranks + up]
          : (isSoft ? soft : hard)[total * Ranks + up];
      return action switch
      {
        'S' => total,
        'P' => Split,
        'D' when initial => DoubleDown + hand,
        'D' when isSoft && total == 18 => 18,
        _ => Hit + hand
      };
    }

    for (int up = 0; up <= Ace; up++)
    {
      if (up == 1) continue;
      var s = strategies[up] = new Strategy();
      for (int a = 2; a <= Ace; a++)
      for (int b = 2; b <= Ace; b++)
      {
        var (total, isSoft) = AddCard(a, a == Ace, b);
        int state = Decide(up, total, isSoft, true, a == b ? a : 0);
        s.Open[a * Stride + b] = new Step(state, HiLo[a] + HiLo[b]);
        if (state == Split && a != Ace)
          s.NoSplit[a] = Decide(up, total, isSoft, true);
      }
      for (int state = 0; state < States; state++)
      for (int card = 2; card <= Ace; card++)
      {
        int index = state * Stride + card;
        if (state < Hit)
        {
          s.Draw[index] = new Step(state, 0);
          continue;
        }
        int hand = (state - Hit) % (2 * Totals);
        var (total, isSoft) = AddCard(hand % Totals, hand >= Totals, card);
        int next = state >= DoubleDown ? Doubled + (total > 21 ? Bust : total)
            : Decide(up, total, isSoft, false);
        s.Draw[index] = new Step(next, HiLo[card]);
      }
    }

    for (int d = 0; d < Totals; d++)
    for (int p = 0; p < Split; p++)
    {
      int total = p % Totals, stake = p >= Doubled ? 4 : 2;
      payouts[d * Split + p] = p == Natural ? 3
          : total == Bust ? -stake : Math.Sign(total - d) * stake;
    }
    ReadOnlySpan<byte> values = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10];
    for (int i = 0; i < Cards; i++) original[Cards - 1 - i] = values[i % 13];
    original[Cards] = 10; // Non-consuming peek at the end of a shoe.
    for (int i = 0; i < Players; i++) owners[i] = i;
  }

  private void Shuffle(ref ulong seed)
  {
    Array.Copy(original, cards, original.Length);
    used = count = 0;
    ulong x = seed;
    for (int i = 0; i < Cards - 1; i++)
    {
      ulong n = (ulong)(Cards - i);
      // Wyrand and unbiased multiply-high range reduction.
      while (true)
      {
        x += 0xa0761d6478bd642f;
        ulong high = Math.BigMul(x, x ^ 0xe7037ed1a0b428db, out ulong low);
        ulong index = Math.BigMul(high ^ low, n, out ulong remainder);
        if (remainder < n && remainder < (0UL - n) % n) continue;
        int j = Cards - 1 - (int)index;
        (cards[i], cards[j]) = (cards[j], cards[i]);
        break;
      }
    }
    seed = x;
  }

  private int Take()
  {
    if (used >= Cards) throw new InvalidOperationException("Shoe exhausted");
    return cards[used++];
  }

  [MethodImpl(MethodImplOptions.AggressiveInlining)]
  private int Finish(Strategy s, int state)
  {
    while (state >= Hit)
    {
      Step next = s.Draw[state * Stride + Take()];
      count += next.Count;
      state = next.State;
    }
    return state;
  }

  private int SplitHand(Strategy s, int rank, int seat)
  {
    int pending = 2, first = 0;
    for (int i = 0; i < pending; i++)
    {
      int card = Take();
      count += HiLo[card];
      int state = s.Open[rank * Stride + card].State;
      if (rank == Ace) state = card == Ace ? 12 : Ace + card;
      else if (state == Split)
      {
        if (pending < MaxHands)
        {
          pending++;
          i--;
          continue;
        }
        state = s.NoSplit[rank];
      }
      int score = Finish(s, state);
      if (i == 0) first = score;
      else
      {
        owners[hands] = seat;
        scores[hands++] = score;
      }
    }
    return first;
  }

  // Evaluate both cheap comparisons so a bust doesn't introduce a branch.
  private static bool NeedsDealer(int score) => (score > Natural) & (score != Doubled);

  private void Round(long[] earnings)
  {
    int halfBet = Bet / 2 * Math.Max(1, count * 52 / (Cards - used) - 1);
    int start = used;
    used += 2 * (Players + 1);
    int up = cards[start + Players];
    Strategy dealer = strategies[0], s = strategies[up];
    Step house = dealer.Open[up * Stride + cards[used - 1]];
    count += house.Count;
    if (house.State == 21)
    {
      for (int i = 0; i < Players; i++)
      {
        Step open = s.Open[cards[start + i] * Stride + cards[start + i + Players + 1]];
        count += open.Count;
        if (open.State != Natural) earnings[i] -= 2 * halfBet;
      }
      return;
    }

    hands = Players;
    bool active = false;
    for (int i = 0; i < Players; i++)
    {
      int rank = cards[start + i];
      Step open = s.Open[rank * Stride + cards[start + i + Players + 1]];
      Step next = s.Draw[open.State * Stride + cards[used]];
      used += open.State >= Hit ? 1 : 0;
      if (used > Cards) throw new InvalidOperationException("Shoe exhausted");
      count += open.Count + next.Count;
      int state = next.State;
      if (state >= Split)
        state = state == Split ? SplitHand(s, rank, i) : Finish(s, state);
      scores[i] = state;
      active |= NeedsDealer(state);
    }
    for (int i = Players; i < hands; i++)
      active |= NeedsDealer(scores[i]);
    int row = (active ? Finish(dealer, house.State) : Bust) * Split;
    for (int i = 0; i < hands; i++)
      earnings[owners[i]] += payouts[row + scores[i]] * halfBet;
  }

  public long[] Simulate(int rounds, ulong seed)
  {
    var earnings = new long[Players];
    while (rounds > 0)
    {
      Shuffle(ref seed);
      while (rounds > 0 && Cards - used >= Cut)
      {
        Round(earnings);
        rounds--;
      }
    }
    return earnings;
  }
}
