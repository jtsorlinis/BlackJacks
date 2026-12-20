using System;
using System.Runtime.CompilerServices;

namespace CSharpBlackJack;

internal sealed partial class Engine
{
  public const int Bet = 10;
  private const int Players = 5, MaxHands = 4, Cards = 8 * 52, CutCards = 52;
  private readonly byte[] original = new byte[Cards + 1];
  private readonly byte[] cards = new byte[Cards + 1];
  private int used, runningCount;
  private readonly int[] scores = new int[Players];
  private readonly (int Seat, int Score)[] extras = new (int, int)[Players * (MaxHands - 1)];
  private int extraCount;

  public Engine()
  {
    BuildTables();
    ReadOnlySpan<byte> values = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10];
    for (int i = 0; i < Cards; i++) original[Cards - 1 - i] = values[i % 13];
    original[Cards] = 10;
  }

  private void Shuffle(ref ulong seed)
  {
    Array.Copy(original, cards, original.Length);
    used = runningCount = 0;
    ulong x = seed;
    for (int i = 0; i < Cards - 1; i++)
    {
      ulong n = (ulong)(Cards - i);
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

  private int TakeCard()
  {
    if (used >= Cards) throw new InvalidOperationException("Shoe exhausted");
    return cards[used++];
  }

  [MethodImpl(MethodImplOptions.AggressiveInlining)]
  private int FinishHand(Strategy strategy, int state)
  {
    while (state >= HitBase)
    {
      Step next = strategy.Draw[state * Stride + TakeCard()];
      runningCount += next.CountDelta;
      state = next.State;
    }
    return state;
  }

  private int SplitHand(Strategy strategy, int rank, int seat)
  {
    int totalHands = 2, finished = 0, first = 0;
    while (finished < totalHands)
    {
      int card = TakeCard();
      runningCount += HiLo[card];
      int state = strategy.Opening[rank * Stride + card].State;
      if (rank == Ace) state = card == Ace ? 12 : Ace + card;
      else if (state == Split)
      {
        if (totalHands < MaxHands)
        {
          totalHands++;
          continue;
        }
        state = strategy.WithoutSplit[rank];
      }
      int score = FinishHand(strategy, state);
      if (finished == 0) first = score;
      else extras[extraCount++] = (seat, score);
      finished++;
    }
    return first;
  }

  private static bool NeedsDealer(int score) => (score > Natural) & (score != DoubledOffset);

  private void PlayRound(long[] earnings)
  {
    int halfBet = Bet / 2 * Math.Max(1, runningCount * 52 / (Cards - used) - 1);
    int start = used;
    used += 2 * (Players + 1);
    int upcard = cards[start + Players];
    Strategy dealer = strategies[0], strategy = strategies[upcard];
    Step dealerOpening = dealer.Opening[upcard * Stride + cards[used - 1]];
    runningCount += dealerOpening.CountDelta;
    if (dealerOpening.State == 21)
    {
      for (int i = 0; i < Players; i++)
      {
        Step opening = strategy.Opening[cards[start + i] * Stride + cards[start + i + Players + 1]];
        runningCount += opening.CountDelta;
        if (opening.State != Natural) earnings[i] -= 2 * halfBet;
      }
      return;
    }

    extraCount = 0;
    bool dealerNeeded = false;
    for (int i = 0; i < Players; i++)
    {
      int rank = cards[start + i];
      Step opening = strategy.Opening[rank * Stride + cards[start + i + Players + 1]];
      Step next = strategy.Draw[opening.State * Stride + cards[used]];
      used += opening.State >= HitBase ? 1 : 0;
      if (used > Cards) throw new InvalidOperationException("Shoe exhausted");
      runningCount += opening.CountDelta + next.CountDelta;
      int state = next.State;
      if (state >= Split)
        state = state == Split ? SplitHand(strategy, rank, i) : FinishHand(strategy, state);
      scores[i] = state;
      dealerNeeded |= NeedsDealer(state);
    }
    for (int i = 0; i < extraCount; i++)
      dealerNeeded |= NeedsDealer(extras[i].Score);
    int dealerTotal = dealerNeeded ? FinishHand(dealer, dealerOpening.State) : Bust;
    int payoutRow = dealerTotal * ScoreCount;
    for (int i = 0; i < Players; i++)
      earnings[i] += payouts[payoutRow + scores[i]] * halfBet;
    for (int i = 0; i < extraCount; i++)
    {
      var (seat, score) = extras[i];
      earnings[seat] += payouts[payoutRow + score] * halfBet;
    }
  }

  public long[] Simulate(int rounds, ulong seed)
  {
    var earnings = new long[Players];
    int interval = rounds > 1000 ? rounds / 100 : 0;
    long played = 0, nextProgress = interval;
    while (played < rounds)
    {
      Shuffle(ref seed);
      while (played < rounds && Cards - used >= CutCards)
      {
        played++;
        if (played == nextProgress)
        {
          Console.Error.Write($"\tProgress: {played * 100 / rounds}%\r");
          nextProgress += interval;
        }
        PlayRound(earnings);
      }
    }
    return earnings;
  }
}
