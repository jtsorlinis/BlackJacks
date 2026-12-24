using System;
using System.Runtime.CompilerServices;

namespace CSharpBlackJack;

internal sealed partial class Engine
{
  public const int Bet = 10;
  private const int Players = 5, MaxHands = 4, Cards = 8 * 52, CutCards = 52;
  private const int CardsDealt = 2 * (Players + 1);
  private const int MaxRoundsPerShoe = (Cards - CutCards) / CardsDealt + 1;
  private const int Games = 64;
  private const uint SeedStep = 0x9e3779b9;

  private readonly byte[] original = new byte[Cards];
  private readonly Game[] games = new Game[Games];
  private readonly int[] active = new int[Games], drawing = new int[Games];

  [InlineArray(Cards)]
  private struct ShoeCards { private byte first; }

  [InlineArray(Players + 1)]
  private struct HandStates { private byte first; }

  private sealed class Game(Strategy[] strategies)
  {
    public ShoeCards Shoe;
    public int Used, RunningCount, HalfBet, Deal;
    private Strategy strategy = strategies[StandAll];
    public HandStates Hands;
    public readonly (int Seat, int Score)[] Extras = new (int, int)[Players * (MaxHands - 1)];
    public int ExtraCount;
    public readonly long[] Earnings = new long[Players];

    public void Shuffle(byte[] original, uint seed)
    {
      Span<byte> shoe = Shoe;
      original.CopyTo(shoe);
      Used = RunningCount = 0;
      for (int i = 0; i < Cards - 1; i++)
      {
        seed += SeedStep;
        uint t = (seed ^ (seed >> 16)) * 0x21f0aaad;
        t = (t ^ (t >> 15)) * 0x735a2d97;
        t ^= t >> 15;
        int j = Cards - 1 - (int)(((ulong)t * (uint)(Cards - i)) >> 32);
        (shoe[i], shoe[j]) = (shoe[j], shoe[i]);
      }
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private int TakeCard()
    {
      if (Used >= Cards) throw new InvalidOperationException("Shoe exhausted");
      return Shoe[Used++];
    }

    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    public int DrawCard(int state)
    {
      Step next = strategy.Draw[state * Stride + TakeCard()];
      RunningCount += next.CountDelta;
      return next.State;
    }

    public int SplitHand(int seat)
    {
      int rank = Shoe[Deal + seat], totalHands = 2, finished = 0, first = 0;
      while (finished < totalHands)
      {
        int card = TakeCard();
        RunningCount += HiLo[card];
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
        while (state >= HitBase) state = DrawCard(state);
        if (finished == 0) first = state;
        else Extras[ExtraCount++] = (seat, state);
        finished++;
      }
      return first;
    }

    public void DealRound()
    {
      HalfBet = Bet / 2 * Math.Max(1, RunningCount * 52 / (Cards - Used) - 1);
      Deal = Used;
      Used += CardsDealt;
      ExtraCount = 0;

      ReadOnlySpan<byte> cards = Shoe[Deal..Used];
      int upcard = cards[Players];
      Step dealer = strategies[Dealer].Opening[upcard * Stride + cards[CardsDealt - 1]];
      strategy = strategies[dealer.State == 21 ? StandAll : upcard];
      Hands[Players] = dealer.State;
      int count = RunningCount + dealer.CountDelta;
      for (int seat = 0; seat < Players; seat++)
      {
        Step opening = strategy.Opening[cards[seat] * Stride + cards[seat + Players + 1]];
        Hands[seat] = opening.State;
        count += opening.CountDelta;
      }
      RunningCount = count;
    }

    public void StartDealer()
    {
      bool needed = false;
      for (int i = 0; i < Players; i++) needed |= Hands[i] > DoubledBust;
      for (int i = 0; i < ExtraCount; i++) needed |= Extras[i].Score > DoubledBust;
      if (!needed) Hands[Players] = Bust;
      strategy = strategies[Dealer];
    }

    public void Settle(int[] payouts)
    {
      int row = Hands[Players] * ScoreCount;
      for (int i = 0; i < Players; i++)
        Earnings[i] += payouts[row + Hands[i]] * HalfBet;
      for (int i = 0; i < ExtraCount; i++)
      {
        var (seat, score) = Extras[i];
        Earnings[seat] += payouts[row + score] * HalfBet;
      }
    }
  }

  public Engine()
  {
    BuildTables();
    ReadOnlySpan<byte> values = [11, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10];
    for (int i = 0; i < Cards; i++) original[Cards - 1 - i] = values[i % 13];
    for (int i = 0; i < Games; i++) games[i] = new Game(strategies);
  }

  private void FinishHands(int count, int seat)
  {
    Game[] games = this.games;
    int[] active = this.active, drawing = this.drawing;
    int unfinished = 0;
    for (int i = 0; i < count; i++)
    {
      drawing[unfinished] = active[i];
      unfinished += games[active[i]].Hands[seat] >= Split ? 1 : 0;
    }
    while (unfinished > 0)
    {
      int drawn = unfinished;
      unfinished = 0;
      for (int i = 0; i < drawn; i++)
      {
        Game game = games[drawing[i]];
        int state = game.Hands[seat];
        state = state == Split ? game.SplitHand(seat) : game.DrawCard(state);
        game.Hands[seat] = (byte)state;
        drawing[unfinished] = drawing[i];
        unfinished += state >= HitBase ? 1 : 0;
      }
    }
  }

  private long PlayShoes(int count, long maxRounds)
  {
    for (int i = 0; i < count; i++) active[i] = i;
    long played = 0;
    while (count > 0 && played < maxRounds)
    {
      played += count;
      for (int i = 0; i < count; i++) games[active[i]].DealRound();
      for (int seat = 0; seat < Players; seat++) FinishHands(count, seat);
      for (int i = 0; i < count; i++) games[active[i]].StartDealer();
      FinishHands(count, Players);
      int open = 0;
      for (int i = 0; i < count; i++)
      {
        Game game = games[active[i]];
        game.Settle(payouts);
        active[open] = active[i];
        open += Cards - game.Used >= CutCards ? 1 : 0;
      }
      count = open;
    }
    return played;
  }

  public long[] Simulate(int rounds, uint seed)
  {
    int interval = rounds > 1000 ? rounds / 100 : 0;
    long played = 0, nextProgress = interval;
    while (played < rounds)
    {
      long left = rounds - played;
      int count = left >= Games * MaxRoundsPerShoe ? Games : 1;
      for (int i = 0; i < count; i++)
      {
        games[i].Shuffle(original, seed);
        seed = unchecked(seed + (Cards - 1) * SeedStep);
      }
      played += PlayShoes(count, left);
      while (interval > 0 && nextProgress <= played)
      {
        Console.Error.Write($"\tProgress: {nextProgress * 100 / rounds}%\r");
        nextProgress += interval;
      }
    }
    var earnings = new long[Players];
    foreach (Game game in games)
      for (int seat = 0; seat < Players; seat++) earnings[seat] += game.Earnings[seat];
    return earnings;
  }
}
