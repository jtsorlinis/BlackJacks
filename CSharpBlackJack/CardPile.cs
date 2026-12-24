using System.Collections.Generic;
using System.Runtime.CompilerServices;
using System.Runtime.InteropServices;
using System;

namespace CSharpBlackJack
{
  internal class CardPile
  {
    private readonly List<Card> _originalCards;

    private uint state = (uint)DateTime.Now.Ticks;

    // From https://github.com/bryc/code/blob/master/jshash/PRNGs.md
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private static uint splitMix32(uint state)
    {
      var t = (state ^ (state >> 16)) * 0x21f0aaad;
      t = (t ^ (t >> 15)) * 0x735a2d97;
      return t ^ (t >> 15);
    }

    // Scale a 32-bit random number down to 0..s-1
    [MethodImpl(MethodImplOptions.AggressiveInlining)]
    private static uint randRange(uint state, uint s)
    {
      return (uint)(((ulong)splitMix32(state) * s) >> 32);
    }

    public List<Card> mCards = new();

    public CardPile(int numOfDecks)
    {
      for (var x = 0; x < numOfDecks; x++)
      {
        var temp = new Deck();
        mCards.AddRange(temp.mCards);
      }

      _originalCards = new List<Card>(mCards);
    }

    public void Refresh()
    {
      mCards = _originalCards.GetRange(0, _originalCards.Count);
    }

    public string Print()
    {
      var output = "";
      foreach (var card in mCards) output += card.Print() + "\n";
      return output;
    }

    public void Shuffle()
    {
      // Fisher Yates
      Span<Card> cardsSpan = CollectionsMarshal.AsSpan(mCards);
      var next = state;
      for (var i = cardsSpan.Length - 1; i > 0; i--)
      {
        next += 0x9e3779b9;
        int j = (int)randRange(next, (uint)i + 1);
        (cardsSpan[i], cardsSpan[j]) = (cardsSpan[j], cardsSpan[i]);
      }
      state = next;
    }
  }
}