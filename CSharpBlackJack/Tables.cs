using System;

namespace CSharpBlackJack;

internal sealed partial class Engine
{
  private const int StandAll = 0, Dealer = 1, Ace = 11, Ranks = 12;
  private const int Stride = 16;
  private const int Bust = 0, Natural = 1, DoubledBust = 2;
  private const int TotalCount = 22, DoubledOffset = TotalCount;
  private const int ScoreCount = 2 * TotalCount, Split = ScoreCount;
  private const int HitBase = Split + 1;
  private const int DoubleDownBase = HitBase + 2 * TotalCount;
  private const int StateCount = DoubleDownBase + 2 * TotalCount;
  private static readonly sbyte[] HiLo = [0, 0, 1, 1, 1, 1, 1, 0, 0, 0, -1, -1];

  private readonly struct Step(int state, int countDelta)
  {
    public readonly byte State = (byte)state;
    public readonly sbyte CountDelta = (sbyte)countDelta;
  }

  private sealed class Strategy
  {
    public readonly Step[] Opening = new Step[Ranks * Stride];
    public readonly Step[] Draw = new Step[StateCount * Stride];
    public readonly int[] WithoutSplit = new int[Ranks];
  }

  private readonly Strategy[] strategies = new Strategy[Ranks];
  private readonly int[] payouts = new int[TotalCount * ScoreCount];

  private static (int, bool) AddCard(int total, bool soft, int card)
  {
    if (card == Ace && (soft || total >= 11)) card = 1;
    soft |= card == Ace;
    total += card;
    return total > 21 && soft ? (total - 10, false) : (total, soft);
  }

  private void BuildTables()
  {
    var hard = Strategies.Array2dToMap(Strategies.StratHard);
    var soft = Strategies.Array2dToMap(Strategies.StratSoft);
    var pairs = Strategies.Array2dToMap(Strategies.StratSplit);

    int Decide(int upcard, int total, bool isSoft, bool isOpening, int pair = 0)
    {
      if (total > 21) return Bust;
      int handIndex = total + (isSoft ? TotalCount : 0);
      if (upcard == StandAll) return total;
      if (upcard == Dealer) return total >= 17 ? total : HitBase + handIndex;
      if (total == 21) return isOpening ? Natural : 21;
      char action = pair is not (0 or 5 or 10) ? pairs[pair * Ranks + upcard]
          : (isSoft ? soft : hard)[total * Ranks + upcard];
      return action switch
      {
        'S' => total,
        'P' => Split,
        'D' when isOpening => DoubleDownBase + handIndex,
        'D' when isSoft && total == 18 => 18,
        _ => HitBase + handIndex
      };
    }

    for (int upcard = 0; upcard < Ranks; upcard++)
    {
      var strategy = strategies[upcard] = new Strategy();
      for (int first = 2; first <= Ace; first++)
      for (int second = 2; second <= Ace; second++)
      {
        var (total, isSoft) = AddCard(first, first == Ace, second);
        int state = Decide(upcard, total, isSoft, true, first == second ? first : 0);
        strategy.Opening[first * Stride + second] = new Step(state, HiLo[first] + HiLo[second]);
        if (state == Split && first != Ace)
          strategy.WithoutSplit[first] = Decide(upcard, total, isSoft, true);
      }
      for (int state = HitBase; state < StateCount; state++)
      for (int card = 2; card <= Ace; card++)
      {
        int handIndex = (state - HitBase) % (2 * TotalCount);
        var (total, isSoft) = AddCard(handIndex % TotalCount, handIndex >= TotalCount, card);
        int next = state >= DoubleDownBase ? (total > 21 ? DoubledBust : DoubledOffset + total)
            : Decide(upcard, total, isSoft, false);
        strategy.Draw[state * Stride + card] = new Step(next, HiLo[card]);
      }
    }

    for (int dealerTotal = 0; dealerTotal < TotalCount; dealerTotal++)
    {
      var payout = payouts.AsSpan(dealerTotal * ScoreCount, ScoreCount);
      for (int total = 0; total < TotalCount; total++)
      {
        payout[total] = 2 * Math.Sign(total - dealerTotal);
        payout[DoubledOffset + total] = 4 * Math.Sign(total - dealerTotal);
      }
      payout[Bust] = -2;
      payout[Natural] = 3;
      payout[DoubledBust] = -4;
    }
  }
}
