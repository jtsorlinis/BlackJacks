using System.Numerics;
using System.Runtime.CompilerServices;
using System.Runtime.Intrinsics.Arm;
using A = System.Runtime.Intrinsics.Arm.AdvSimd;
using A64 = System.Runtime.Intrinsics.Arm.AdvSimd.Arm64;
using V = System.Runtime.Intrinsics.Vector128<byte>;
using U8 = System.Runtime.Intrinsics.Vector128<ushort>;
using V4 = System.Runtime.Intrinsics.Vector128<uint>;
using S4 = System.Runtime.Intrinsics.Vector128<int>;
using F4 = System.Runtime.Intrinsics.Vector128<float>;

static unsafe class Engine
{
  public const int MEMORY = 138944 + 128;
  const int CARDS = 416, CUT = 52, SHOE = 448, READY = 392, UNFINISHED = CARDS + 4, REST = CARDS + 5, LANES = 128, GROUP_SHOES = 16 * SHOE, SHOE_ROUNDS = 31;
  const int SH = 8192, K = 65600, FR = 66176, NS = 66688, DK = 111744, TG = 113536, EX = 116864, TOT = 138368, MASK = 138432, SAVED = 138496, TMP = 138560, WAIT = 138624, AUX = 138816;
  const int HARD = 15, SOFT = 16, SPLITS = 17, DOUBLES = 18, COUNT = 19, NEEDED = 20, BET = 21, LIVE = 22, ROUNDS = 23, POS = 24, LAST = 26,
    SCORE = 28, STAKE = 29, DEALER = 38, TODO = 40, START = 41, RANK = 42, EXTRA_NEEDED = 43, EXTRA_COUNT = 44;
  const uint STEP = 0x9e3779b9;

  static void Prime(byte* m, uint seed)
  {
    ushort* to = (ushort*)(m + TG + READY * 8);
    for (nuint d = 0; d < 4; d++)
    {
      for (uint i = 0; i < 24; i++)
      {
        uint r = seed += STEP;
        r = (r ^ r >> 16) * 0x21f0aaad;
        r = (r ^ r >> 15) * 0x735a2d97;
        r ^= r >> 15;
        to[(i >> 3) * 32 + d * 8 + (i & 7)] = (ushort)(((ulong)r * (CARDS - i) >> 32));
      }
      seed += unchecked(391 * STEP);
    }
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static uint Shuffle(byte* m, byte* lanes, uint seed)
  {
    byte** s = (byte**)(m + AUX);
    V4* t = (V4*)(m + AUX + 64), c = (V4*)(m + K);
    System.Runtime.Intrinsics.Vector64<short> n;
    ulong r0, r1, r2, r3, q0, q1, q2, q3, x0, x1, x2, x3, j;
    
    nuint i;
    uint batch = READY / 8 - 3;
    bool last = false;
    byte* k0 = m + DK, at = m + TG;
    for (nuint d = 0; d < 4; d++)
    {
      nuint lane = lanes[d] & 15u;
      byte* g = m + (nuint)(lanes[d] >> 4) * 1024 + lane, shoe = m + SH + (nuint)lanes[d] * SHOE;
      *(ushort*)(g + lane + POS * 16) = (ushort)(lane * SHOE);
      g[COUNT * 16] = 0;
      g[LIVE * 16] = g[ROUNDS * 16] = 255;
      *(uint*)(shoe + CARDS) = seed;
      shoe[UNFINISHED] = 1;
      s[d] = shoe;
      t[d] = c[26] + A.DuplicateToVector128(seed + unchecked(24 * STEP));
      seed += unchecked(415 * STEP);
      Unsafe.CopyBlockUnaligned(k0 + d * SHOE, m + FR, CARDS);
    }
    for (i = 0; i < 12; i++) ((V4*)at)[i] = ((V4*)(at + READY * 8))[i];
    byte* s0 = s[0], s1 = s[1], s2 = s[2], s3 = s[3], k1 = k0 + SHOE, k2 = k1 + SHOE, k3 = k2 + SHOE, top = k0 + CARDS - 1;
    V4 t0 = t[0], t1 = t[1], t2 = t[2], t3 = t[3];
    V4 step4 = c[27], step8 = c[28], m0 = c[29], m1 = c[30], sign = c[31], a, b;
    S4 eight = ((S4*)c)[34], ahead = eight + eight + eight, lo0 = ((S4*)c)[32] - ahead, hi0 = ((S4*)c)[33] - ahead, x, y;
    
  batches:
    do
    {
      r0 = *(ulong*)(at + 0); q0 = *(ulong*)(at + 8);
      r1 = *(ulong*)(at + 16); q1 = *(ulong*)(at + 24);
      r2 = *(ulong*)(at + 32); q2 = *(ulong*)(at + 40);
      r3 = *(ulong*)(at + 48); q3 = *(ulong*)(at + 56);
      j = r0 & 0x1ff; x0 = k0[j]; k0[j] = top[0];
      a = t0 ^ A.ShiftRightLogical(t0, 16); b = t0 + step4;
      j = r1 & 0x1ff; x1 = k1[j]; k1[j] = top[448];
      t0 += step8; a *= m0; b ^= A.ShiftRightLogical(b, 16);
      j = r2 & 0x1ff; x2 = k2[j]; k2[j] = top[896];
      b *= m0; a ^= A.ShiftRightLogical(a, 15);
      j = r3 & 0x1ff; x3 = k3[j]; k3[j] = top[1344];
      b ^= A.ShiftRightLogical(b, 15); a *= m1;
      j = r0 >> 16 & 0x1ff; x0 |= (ulong)k0[j] << 8; k0[j] = top[-1];
      b *= m1; sign = A.ShiftRightAndInsert(sign, a, 15); a ^= sign;
      j = r1 >> 16 & 0x1ff; x1 |= (ulong)k1[j] << 8; k1[j] = top[447];
      sign = A.ShiftRightAndInsert(sign, b, 15); b ^= sign; x = A.MultiplyDoublingSaturateHigh(*(S4*)&a, lo0);
      j = r2 >> 16 & 0x1ff; x2 |= (ulong)k2[j] << 8; k2[j] = top[895];
      y = A.MultiplyDoublingSaturateHigh(*(S4*)&b, hi0); n = A.AddHighNarrowingLower(x, lo0);
      j = r3 >> 16 & 0x1ff; x3 |= (ulong)k3[j] << 8; k3[j] = top[1343];
      *(System.Runtime.Intrinsics.Vector128<short>*)(at + 192) = A.AddHighNarrowingUpper(n, y, hi0);
      j = r0 >> 32 & 0x1ff; x0 |= (ulong)k0[j] << 16; k0[j] = top[-2];
      a = t1 ^ A.ShiftRightLogical(t1, 16); b = t1 + step4;
      j = r1 >> 32 & 0x1ff; x1 |= (ulong)k1[j] << 16; k1[j] = top[446];
      t1 += step8; a *= m0; b ^= A.ShiftRightLogical(b, 16);
      j = r2 >> 32 & 0x1ff; x2 |= (ulong)k2[j] << 16; k2[j] = top[894];
      b *= m0; a ^= A.ShiftRightLogical(a, 15);
      j = r3 >> 32 & 0x1ff; x3 |= (ulong)k3[j] << 16; k3[j] = top[1342];
      b ^= A.ShiftRightLogical(b, 15); a *= m1;
      j = r0 >> 48; x0 |= (ulong)k0[j] << 24; k0[j] = top[-3];
      b *= m1; sign = A.ShiftRightAndInsert(sign, a, 15); a ^= sign;
      j = r1 >> 48; x1 |= (ulong)k1[j] << 24; k1[j] = top[445];
      sign = A.ShiftRightAndInsert(sign, b, 15); b ^= sign; x = A.MultiplyDoublingSaturateHigh(*(S4*)&a, lo0);
      j = r2 >> 48; x2 |= (ulong)k2[j] << 24; k2[j] = top[893];
      y = A.MultiplyDoublingSaturateHigh(*(S4*)&b, hi0); n = A.AddHighNarrowingLower(x, lo0);
      j = r3 >> 48; x3 |= (ulong)k3[j] << 24; k3[j] = top[1341];
      *(System.Runtime.Intrinsics.Vector128<short>*)(at + 208) = A.AddHighNarrowingUpper(n, y, hi0);
      j = q0 & 0x1ff; x0 |= (ulong)k0[j] << 32; k0[j] = top[-4];
      a = t2 ^ A.ShiftRightLogical(t2, 16); b = t2 + step4;
      j = q1 & 0x1ff; x1 |= (ulong)k1[j] << 32; k1[j] = top[444];
      t2 += step8; a *= m0; b ^= A.ShiftRightLogical(b, 16);
      j = q2 & 0x1ff; x2 |= (ulong)k2[j] << 32; k2[j] = top[892];
      b *= m0; a ^= A.ShiftRightLogical(a, 15);
      j = q3 & 0x1ff; x3 |= (ulong)k3[j] << 32; k3[j] = top[1340];
      b ^= A.ShiftRightLogical(b, 15); a *= m1;
      j = q0 >> 16 & 0x1ff; x0 |= (ulong)k0[j] << 40; k0[j] = top[-5];
      b *= m1; sign = A.ShiftRightAndInsert(sign, a, 15); a ^= sign;
      j = q1 >> 16 & 0x1ff; x1 |= (ulong)k1[j] << 40; k1[j] = top[443];
      sign = A.ShiftRightAndInsert(sign, b, 15); b ^= sign; x = A.MultiplyDoublingSaturateHigh(*(S4*)&a, lo0);
      j = q2 >> 16 & 0x1ff; x2 |= (ulong)k2[j] << 40; k2[j] = top[891];
      y = A.MultiplyDoublingSaturateHigh(*(S4*)&b, hi0); n = A.AddHighNarrowingLower(x, lo0);
      j = q3 >> 16 & 0x1ff; x3 |= (ulong)k3[j] << 40; k3[j] = top[1339];
      *(System.Runtime.Intrinsics.Vector128<short>*)(at + 224) = A.AddHighNarrowingUpper(n, y, hi0);
      j = q0 >> 32 & 0x1ff; x0 |= (ulong)k0[j] << 48; k0[j] = top[-6];
      a = t3 ^ A.ShiftRightLogical(t3, 16); b = t3 + step4;
      j = q1 >> 32 & 0x1ff; x1 |= (ulong)k1[j] << 48; k1[j] = top[442];
      t3 += step8; a *= m0; b ^= A.ShiftRightLogical(b, 16);
      j = q2 >> 32 & 0x1ff; x2 |= (ulong)k2[j] << 48; k2[j] = top[890];
      b *= m0; a ^= A.ShiftRightLogical(a, 15);
      j = q3 >> 32 & 0x1ff; x3 |= (ulong)k3[j] << 48; k3[j] = top[1338];
      b ^= A.ShiftRightLogical(b, 15); a *= m1;
      j = q0 >> 48; x0 |= (ulong)k0[j] << 56; k0[j] = top[-7];
      b *= m1; sign = A.ShiftRightAndInsert(sign, a, 15); a ^= sign;
      j = q1 >> 48; x1 |= (ulong)k1[j] << 56; k1[j] = top[441];
      sign = A.ShiftRightAndInsert(sign, b, 15); b ^= sign; x = A.MultiplyDoublingSaturateHigh(*(S4*)&a, lo0);
      j = q2 >> 48; x2 |= (ulong)k2[j] << 56; k2[j] = top[889];
      y = A.MultiplyDoublingSaturateHigh(*(S4*)&b, hi0); n = A.AddHighNarrowingLower(x, lo0);
      j = q3 >> 48; x3 |= (ulong)k3[j] << 56; k3[j] = top[1337];
      *(System.Runtime.Intrinsics.Vector128<short>*)(at + 240) = A.AddHighNarrowingUpper(n, y, hi0);
      lo0 -= eight; hi0 -= eight;
      at += 64;
      *(ulong*)s0 = x0; s0 += 8;
      *(ulong*)s1 = x1; s1 += 8;
      *(ulong*)s2 = x2; s2 += 8;
      *(ulong*)s3 = x3; s3 += 8;
      top -= 8;
    } while (--batch != 0);
    if (!last)
    {
      last = true;
      batch = 3;
      a = A.DuplicateToVector128(unchecked((4 * 415 - READY) * STEP));
      t0 += a; t1 += a; t2 += a; t3 += a;
      lo0 = ((S4*)(m + K))[32]; hi0 = ((S4*)(m + K))[33];
      
      goto batches;
    }
    k0 = m + DK;
    for (i = 0; i < 4; i++)
    {
      s0 = ((byte**)(m + AUX))[i];
      a = *(V4*)k0;
      *(ulong*)(s0 + REST + 16) = *(ulong*)(k0 + 16);
      *(V4*)(s0 + REST) = a;
      *(V4*)(s0 + READY) = a ^ a;
      *(ulong*)(s0 + READY + 16) = 0;
      k0 += SHOE;
    }
    return seed;
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static ulong* Unready(byte* m, byte* half, byte* shoes, ulong mask, uint seat, ulong* end)
  {
    uint bit = (uint)BitOperations.TrailingZeroCount(mask), lane = bit >> 2, last = lane * SHOE + READY;
    bit &= 3;
    ushort* pos = (ushort*)(half + bit * 1024 + lane * 2 + POS * 16);
    byte* shoe = shoes + bit * GROUP_SHOES + lane * SHOE, rest = shoe + REST;
    uint state = *(uint*)(shoe + CARDS) + unchecked(READY * STEP);
    if (*pos > last) *pos = (ushort)last;
    shoe[UNFINISHED] = 0;
    byte* cards = stackalloc byte[CARDS - READY];
    for (int i = 0; i < CARDS - READY; i++) cards[i] = rest[i];
    for (uint left = CARDS - READY; left > 0; left--)
    {
      uint r = state += STEP;
      r = (r ^ r >> 16) * 0x21f0aaad;
      r = (r ^ r >> 15) * 0x735a2d97;
      r ^= r >> 15;
      uint at = (uint)((ulong)r * left >> 32);
      shoe[CARDS - left] = cards[at];
      cards[at] = cards[left - 1];
    }
    return FinishHands(m, half, shoes, mask, seat, end);
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static void Deal(byte* m)
  {
    V* k = (V*)(m + K), g = (V*)m;
    byte* shoes = m + SH;
    V hilo = k[0], n1 = k[11], n2 = k[12], n127 = k[22], zero = n1 ^ n1, l, h;
    U8 cut = ((U8*)k)[25], s0, s1;
    F4 f;
    V4 a, b, c, d;
    do
    {
      U8* pos = (U8*)(g + POS);
      ushort* p = (ushort*)pos;
      V count = g[COUNT], live = g[LIVE], up = A.BitwiseClear(count, A.CompareGreaterThan(count, n127));
      l = A64.ZipLow(up, zero); h = A64.ZipHigh(up, zero);
      s0 = *(U8*)&l * cut; s1 = *(U8*)&h * cut;
      U8 e0 = pos[2] - pos[0] + cut;
      { U8 u = A64.ZipLow(s0, *(U8*)&zero), e = A64.ZipLow(e0, *(U8*)&zero); f = A64.Divide(A.ConvertToSingle(*(V4*)&u), A.ConvertToSingle(*(V4*)&e)); a = A.ConvertToUInt32RoundToZero(f); }
      { U8 u = A64.ZipHigh(s0, *(U8*)&zero), e = A64.ZipHigh(e0, *(U8*)&zero); f = A64.Divide(A.ConvertToSingle(*(V4*)&u), A.ConvertToSingle(*(V4*)&e)); b = A.ConvertToUInt32RoundToZero(f); }
      U8 e1 = pos[3] - pos[1] + cut;
      { U8 u = A64.ZipLow(s1, *(U8*)&zero), e = A64.ZipLow(e1, *(U8*)&zero); f = A64.Divide(A.ConvertToSingle(*(V4*)&u), A.ConvertToSingle(*(V4*)&e)); c = A.ConvertToUInt32RoundToZero(f); }
      { U8 u = A64.ZipHigh(s1, *(U8*)&zero), e = A64.ZipHigh(e1, *(U8*)&zero); f = A64.Divide(A.ConvertToSingle(*(V4*)&u), A.ConvertToSingle(*(V4*)&e)); d = A.ConvertToUInt32RoundToZero(f); }
      l = A64.UnzipEven(*(V*)&a, *(V*)&b); h = A64.UnzipEven(*(V*)&c, *(V*)&d);
      g[BET] = live & (A.Max(A64.UnzipEven(l, h), n2) - n1);
      V r0 = *(V*)(shoes + p[0]), r1 = *(V*)(shoes + p[1]), r2 = *(V*)(shoes + p[2]), r3 = *(V*)(shoes + p[3]), r4 = *(V*)(shoes + p[4]), r5 = *(V*)(shoes + p[5]), r6 = *(V*)(shoes + p[6]), r7 = *(V*)(shoes + p[7]), r8 = *(V*)(shoes + p[8]), r9 = *(V*)(shoes + p[9]), r10 = *(V*)(shoes + p[10]), r11 = *(V*)(shoes + p[11]), r12 = *(V*)(shoes + p[12]), r13 = *(V*)(shoes + p[13]), r14 = *(V*)(shoes + p[14]), r15 = *(V*)(shoes + p[15]), t0, t1, t2, t3, t4, t5, t6, t7, t8, t9, t10, t11, t12, t13, t14, t15;
      for (int i = 0; i < 2; i++)
      {
        t0 = A64.ZipLow(r0, r8); t1 = A64.ZipHigh(r0, r8);
        t2 = A64.ZipLow(r1, r9); t3 = A64.ZipHigh(r1, r9);
        t4 = A64.ZipLow(r2, r10); t5 = A64.ZipHigh(r2, r10);
        t6 = A64.ZipLow(r3, r11); t7 = A64.ZipHigh(r3, r11);
        t8 = A64.ZipLow(r4, r12); t9 = A64.ZipHigh(r4, r12);
        t10 = A64.ZipLow(r5, r13); t11 = A64.ZipHigh(r5, r13);
        t12 = A64.ZipLow(r6, r14); t13 = A64.ZipHigh(r6, r14);
        t14 = A64.ZipLow(r7, r15); t15 = A64.ZipHigh(r7, r15);
        r0 = A64.ZipLow(t0, t8); r1 = A64.ZipHigh(t0, t8);
        r2 = A64.ZipLow(t1, t9); r3 = A64.ZipHigh(t1, t9);
        r4 = A64.ZipLow(t2, t10); r5 = A64.ZipHigh(t2, t10);
        r6 = A64.ZipLow(t3, t11); r7 = A64.ZipHigh(t3, t11);
        r8 = A64.ZipLow(t4, t12); r9 = A64.ZipHigh(t4, t12);
        r10 = A64.ZipLow(t5, t13); r11 = A64.ZipHigh(t5, t13);
        r12 = A64.ZipLow(t6, t14); r13 = A64.ZipHigh(t6, t14);
        r14 = A64.ZipLow(t7, t15); r15 = A64.ZipHigh(t7, t15);
      }
      g[0] = r0; g[1] = r1; g[2] = r2; g[3] = r3; g[4] = r4; g[5] = r5; g[6] = r6; g[7] = r7; g[8] = r8; g[9] = r9; g[10] = r10; g[11] = r11; g[12] = r12; g[13] = r13; g[14] = r14;
      count = count + A64.VectorTableLookup(hilo, r0) + A64.VectorTableLookup(hilo, r1) + A64.VectorTableLookup(hilo, r2) + A64.VectorTableLookup(hilo, r3) + A64.VectorTableLookup(hilo, r4) + A64.VectorTableLookup(hilo, r5) + A64.VectorTableLookup(hilo, r6) + A64.VectorTableLookup(hilo, r7) + A64.VectorTableLookup(hilo, r8) + A64.VectorTableLookup(hilo, r9) + A64.VectorTableLookup(hilo, r10) + A64.VectorTableLookup(hilo, r11);
      l = A.CompareEqual(r5 + r11, k[15]) & A.CompareEqual(A.Min(r5, r11), n1);
      up = A.OrNot(r5, A.BitwiseClear(live, l));
      l = live & k[16];
      g[HARD] = A64.VectorTableLookup(k[2], up);
      g[SOFT] = A64.VectorTableLookup(k[3], up);
      g[SPLITS] = A64.VectorTableLookup(k[4], up);
      g[DOUBLES] = A64.VectorTableLookup(k[5], up);
      g[COUNT] = count;
      pos[0] = A.AddWideningLower(pos[0], *(System.Runtime.Intrinsics.Vector64<byte>*)&l);
      pos[1] = A.AddWideningUpper(pos[1], l);
      g[EXTRA_NEEDED] = zero;
      g[EXTRA_COUNT] = zero;
      g += 64;
      shoes += GROUP_SHOES;
    } while (g != (V*)(m + 8192));
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static ulong Seat(byte* m, V* g, byte* shoes, nint seat)
  {
    V* k = (V*)(m + K), end = g - 64;
    g += 192;
    shoes += 3 * GROUP_SHOES;
    V ace11 = k[1], hilo = k[0], hands = k[7], aced = k[8], ranks = k[6];
    V n1 = k[11], n2 = k[12], n20 = k[18], n32 = k[20], n80 = k[21], n212 = k[23], found = n1 ^ n1, n4 = n2 + n2;
    do
    {
      V* q = g + seat, r = q + seat + SCORE;
      U8* pos = (U8*)(g + POS);
      ushort* p = (ushort*)pos;
      V c0, c1, c2;
      if (seat == 0)
      {
        c0 = g[12]; c1 = g[13]; c2 = g[14];
      }
      else
      {
        F4 f0 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[0]));
        f0 = A.LoadAndInsertScalar(f0, 1, (float*)(shoes + p[1]));
        f0 = A.LoadAndInsertScalar(f0, 2, (float*)(shoes + p[2]));
        f0 = A.LoadAndInsertScalar(f0, 3, (float*)(shoes + p[3]));
        F4 f1 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[4]));
        f1 = A.LoadAndInsertScalar(f1, 1, (float*)(shoes + p[5]));
        f1 = A.LoadAndInsertScalar(f1, 2, (float*)(shoes + p[6]));
        f1 = A.LoadAndInsertScalar(f1, 3, (float*)(shoes + p[7]));
        F4 f2 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[8]));
        f2 = A.LoadAndInsertScalar(f2, 1, (float*)(shoes + p[9]));
        f2 = A.LoadAndInsertScalar(f2, 2, (float*)(shoes + p[10]));
        f2 = A.LoadAndInsertScalar(f2, 3, (float*)(shoes + p[11]));
        F4 f3 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[12]));
        f3 = A.LoadAndInsertScalar(f3, 1, (float*)(shoes + p[13]));
        f3 = A.LoadAndInsertScalar(f3, 2, (float*)(shoes + p[14]));
        f3 = A.LoadAndInsertScalar(f3, 3, (float*)(shoes + p[15]));
        V e0 = A64.UnzipEven(*(V*)&f0, *(V*)&f1), e1 = A64.UnzipEven(*(V*)&f2, *(V*)&f3), o0 = A64.UnzipOdd(*(V*)&f0, *(V*)&f1), o1 = A64.UnzipOdd(*(V*)&f2, *(V*)&f3);
        c0 = A64.UnzipEven(e0, e1); c1 = A64.UnzipEven(o0, o1); c2 = A64.UnzipOdd(e0, e1);
      }
      V first = *q, second = q[6];
      V total = first + second, eleven = A64.VectorTableLookup(ace11, A.Min(first, second));
      V plain = A.CompareGreaterThan(total, eleven), natural = A.CompareEqual(total, eleven);
      V doubled = A.CompareTest(g[DOUBLES], A.BitwiseSelect(plain, A64.VectorTableLookup(hands, total), A64.VectorTableLookup(aced, total)));
      V split = A.CompareTest(g[SPLITS], A64.VectorTableLookup(ranks, A.CompareEqual(first, second) & first));
      V special = split | doubled;
      V hard = A.BitwiseClear(g[HARD], special), soft = A.BitwiseClear(g[SOFT], special);
      V drawing = A.BitwiseClear(A.CompareGreaterThan(A.BitwiseSelect(plain, g[HARD], g[SOFT]), total), split) | doubled;
      V count = g[COUNT], draws = drawing & n1, wide = split;
      c0 &= drawing;
      total += c0;
      eleven |= A64.VectorTableLookup(ace11, c0);
      count += A64.VectorTableLookup(hilo, c0);
      wide = A.CompareGreaterThan(total, eleven);
      drawing = A.CompareGreaterThan(A.BitwiseSelect(wide, hard, soft), total);
      draws -= drawing;
      c1 &= drawing;
      total += c1;
      eleven |= A64.VectorTableLookup(ace11, c1);
      count += A64.VectorTableLookup(hilo, c1);
      wide = A.CompareGreaterThan(total, eleven);
      drawing = A.CompareGreaterThan(A.BitwiseSelect(wide, hard, soft), total);
      draws -= drawing;
      c2 &= drawing;
      total += c2;
      eleven |= A64.VectorTableLookup(ace11, c2);
      count += A64.VectorTableLookup(hilo, c2);
      wide = A.CompareGreaterThan(total, eleven);
      drawing = A.CompareGreaterThan(A.BitwiseSelect(wide, hard, soft), total);
      pos[0] = A.AddWideningLower(pos[0], *(System.Runtime.Intrinsics.Vector64<byte>*)&draws);
      pos[1] = A.AddWideningUpper(pos[1], draws);
      g[COUNT] = count;
      found = found + found - (drawing | split);
      wide = A.BitwiseClear(n20, wide) + total;
      g[START] = A.BitwiseSelect(split, first + n80, wide);
      g[RANK] = A.BitwiseSelect(split & plain, first, n32);
      r[0] = wide + total + n212 - natural;
      r[1] = A.BitwiseSelect(doubled, n4, n2 - natural);
      g -= 64;
      shoes -= GROUP_SHOES;
    } while (g != end);
    U8 pairs = A.ShiftRightLogicalAdd(*(U8*)&found, *(U8*)&found, 4);
    found = A64.UnzipEven(*(V*)&pairs, *(V*)&pairs);
    return A.Extract(*(System.Runtime.Intrinsics.Vector128<ulong>*)&found, 0);
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static ulong Dealer(byte* m, V* g, byte* shoes)
  {
    V* k = (V*)(m + K), end = g - 64;
    g += 192;
    shoes += 3 * GROUP_SHOES;
    V ace11 = k[1], hilo = k[0], n1 = k[11], n7 = k[13], n17 = k[17], n20 = k[18], n32 = k[20], n212 = k[23], n127 = k[22], found = n1 ^ n1;
    do
    {
      U8* pos = (U8*)(g + POS);
      ushort* p = (ushort*)pos;
      F4 f0 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[0]));
      f0 = A.LoadAndInsertScalar(f0, 1, (float*)(shoes + p[1]));
      f0 = A.LoadAndInsertScalar(f0, 2, (float*)(shoes + p[2]));
      f0 = A.LoadAndInsertScalar(f0, 3, (float*)(shoes + p[3]));
      F4 f1 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[4]));
      f1 = A.LoadAndInsertScalar(f1, 1, (float*)(shoes + p[5]));
      f1 = A.LoadAndInsertScalar(f1, 2, (float*)(shoes + p[6]));
      f1 = A.LoadAndInsertScalar(f1, 3, (float*)(shoes + p[7]));
      F4 f2 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[8]));
      f2 = A.LoadAndInsertScalar(f2, 1, (float*)(shoes + p[9]));
      f2 = A.LoadAndInsertScalar(f2, 2, (float*)(shoes + p[10]));
      f2 = A.LoadAndInsertScalar(f2, 3, (float*)(shoes + p[11]));
      F4 f3 = System.Runtime.Intrinsics.Vector128.CreateScalarUnsafe(*(float*)(shoes + p[12]));
      f3 = A.LoadAndInsertScalar(f3, 1, (float*)(shoes + p[13]));
      f3 = A.LoadAndInsertScalar(f3, 2, (float*)(shoes + p[14]));
      f3 = A.LoadAndInsertScalar(f3, 3, (float*)(shoes + p[15]));
      V e0 = A64.UnzipEven(*(V*)&f0, *(V*)&f1), e1 = A64.UnzipEven(*(V*)&f2, *(V*)&f3), o0 = A64.UnzipOdd(*(V*)&f0, *(V*)&f1), o1 = A64.UnzipOdd(*(V*)&f2, *(V*)&f3);
      V c0 = A64.UnzipEven(e0, e1), c1 = A64.UnzipEven(o0, o1), c2 = A64.UnzipOdd(e0, e1);
      V first = g[5], second = g[11], needed = g[EXTRA_NEEDED];
      V total = first + second, eleven = A64.VectorTableLookup(ace11, A.Min(first, second)), natural = A.CompareEqual(total, eleven);
      V most = A.Max(A.Max(A.Max(g[28] + n1, g[30] + n1), A.Max(g[32] + n1, g[34] + n1)), g[36] + n1);
      needed = (A.CompareTest(needed, needed) | A.CompareGreaterThan(most, n127)) & g[LIVE];
      V hard = needed & n17, soft = needed & n7;
      V drawing = A.CompareGreaterThan(A.BitwiseSelect(A.CompareGreaterThan(total, eleven), hard, soft), total);
      V count = g[COUNT], draws = drawing & n1, wide = eleven;
      c0 &= drawing;
      total += c0;
      eleven |= A64.VectorTableLookup(ace11, c0);
      count += A64.VectorTableLookup(hilo, c0);
      wide = A.CompareGreaterThan(total, eleven);
      drawing = A.CompareGreaterThan(A.BitwiseSelect(wide, hard, soft), total);
      draws -= drawing;
      c1 &= drawing;
      total += c1;
      eleven |= A64.VectorTableLookup(ace11, c1);
      count += A64.VectorTableLookup(hilo, c1);
      wide = A.CompareGreaterThan(total, eleven);
      drawing = A.CompareGreaterThan(A.BitwiseSelect(wide, hard, soft), total);
      draws -= drawing;
      c2 &= drawing;
      total += c2;
      eleven |= A64.VectorTableLookup(ace11, c2);
      count += A64.VectorTableLookup(hilo, c2);
      wide = A.CompareGreaterThan(total, eleven);
      drawing = A.CompareGreaterThan(A.BitwiseSelect(wide, hard, soft), total);
      pos[0] = A.AddWideningLower(pos[0], *(System.Runtime.Intrinsics.Vector64<byte>*)&draws);
      pos[1] = A.AddWideningUpper(pos[1], draws);
      g[COUNT] = count;
      found = found + found - drawing;
      wide = A.BitwiseClear(n20, wide) + total;
      g[START] = wide;
      g[RANK] = n32;
      g[DEALER] = wide + total + n212 - natural;
      g[5] = n1 ^ n1;
      g -= 64;
      shoes -= GROUP_SHOES;
    } while (g != end);
    U8 pairs = A.ShiftRightLogicalAdd(*(U8*)&found, *(U8*)&found, 4);
    found = A64.UnzipEven(*(V*)&pairs, *(V*)&pairs);
    return A.Extract(*(System.Runtime.Intrinsics.Vector128<ulong>*)&found, 0);
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static ulong* FinishHands(byte* m, byte* half, byte* shoes, ulong mask, uint seat, ulong* end)
  {
    if (mask == 0) return end;
    V* k = (V*)(m + K);
    V hilo = k[0], lanes = k[9], c;
    nuint score = (SCORE + 2 * seat) * 16, bit, lane;
    nint limit = seat < 4 ? READY - 12 + 3 * (nint)seat : READY, left, i;
    byte* table = m + NS, g, shoe, home, states, from, opening, at;
    ulong* next;
    uint tag = seat << 8, rank, alive, pending, splits, card, s0, s1, s2, state;
    do
    {
      bit = (nuint)BitOperations.TrailingZeroCount(mask);
      lane = bit >> 2;
      bit &= 3;
      g = half + bit * 1024 + lane;
      home = shoes + bit * GROUP_SHOES;
      shoe = home + lane * SHOE;
      s0 = g[START * 16];
      rank = g[RANK * 16];
      states = table + (nuint)g[5 * 16] * 4096;
      from = home + *(ushort*)(g + lane + POS * 16);
      opening = states + s0 * 16;
      at = from;
      next = end;
      alive = 0;
      pending = 1 + (s0 >> 6);
      splits = 2;
    deal:
      card = *at;
      s0 = opening[card];
      if (card == rank) goto pair;
    play:
      s1 = states[s0 * 16 + at[1]];
      s2 = states[s1 * 16 + at[2]];
      state = states[s2 * 16 + at[3]];
      at = at + 4 - (nuint)(s0 >> 7) - (nuint)(s1 >> 7) - (nuint)(s2 >> 7);
      if (state < 0x80) goto more;
    finished:
      alive |= state;
      if (--pending != 0)
      {
        *next++ = (uint)(g - m) | (ulong)(state | tag) << 32;
        goto deal;
      }
      if (at - shoe > limit && shoe[UNFINISHED] != 0) return Unready(m, half, shoes, mask, seat, end);
      end = next;
      g[score] = (byte)(-(int)(state & 31) >> 31 & 212 + 2 * (int)(state & 31));
      g[score + 16] = (byte)(2 + (state >> 4 & 2));
      left = (nint)(at - from);
      c = A64.VectorTableLookup(hilo, *(V*)from) & A.CompareGreaterThan(A.DuplicateToVector128((byte)left), lanes);
      if (left > 16) goto wide;
    counted:
      g[EXTRA_COUNT * 16] += A.Extract(A64.AddAcross(c), 0);
      g[EXTRA_NEEDED * 16] |= (byte)(alive & 31);
      *(ushort*)(g + lane + POS * 16) = (ushort)(at - home);
      mask &= mask - 1;
      continue;
    pair:
      if (splits == 0) goto play;
      splits--;
      pending++;
      at++;
      goto deal;
    more:
      do state = states[state * 16 + *at++]; while (state < 0x80);
      goto finished;
    wide:
      for (i = 16; i < left; i += 16) c += A64.VectorTableLookup(hilo, *(V*)(from + i)) & A.CompareGreaterThan(A.DuplicateToVector128((byte)(left - i)), lanes);
      goto counted;
    } while (mask != 0);
    return end;
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static void PlayRound(byte* m)
  {
    V* k = (V*)(m + K);
    ulong* masks = (ulong*)(m + AUX), end = (ulong*)(m + EX);
    Deal(m);
    for (uint seat = 0; seat < 5; seat++)
      for (nint h = 0; h < 2; h++)
      {
        byte* half = m + h * 4096, shoes = m + SH + h * (4 * GROUP_SHOES);
        V* g = (V*)half;
        if (seat != 0) end = FinishHands(m, half, shoes, masks[h], seat - 1, end);
        masks[h] = Seat(m, g, shoes, (nint)seat);
      }
    for (nint h = 0; h < 2; h++)
    {
      byte* half = m + h * 4096, shoes = m + SH + h * (4 * GROUP_SHOES);
      end = FinishHands(m, half, shoes, masks[h], 4, end);
      masks[h] = Dealer(m, (V*)half, shoes);
    }
    FinishHands(m, m, m + SH, masks[0], 5, end);
    FinishHands(m, m + 4096, m + SH + 4 * GROUP_SHOES, masks[1], 5, end);
    Settle(m, end);
  }

  [MethodImpl(MethodImplOptions.NoInlining)]
  static void Settle(byte* m, ulong* end)
  {
    V* k = (V*)(m + K), g = (V*)m;
    V n214 = k[24], bits = k[10];
    V4 w0 = *(V4*)&bits ^ *(V4*)&bits, w1 = w0, w2 = w0, w3 = w0, w4 = w0, l0 = w0, l1 = w0, l2 = w0, l3 = w0, l4 = w0;
    do
    {
      U8* pos = (U8*)(g + POS);
      V dealer = A.Max(g[DEALER], n214), live = g[LIVE], bet = g[BET], score, stake;
      g[DEALER] = dealer;
      score = g[28]; stake = g[29]; w0 = Dp.DotProduct(w0, bet, A.CompareGreaterThan(score, dealer) & stake); l0 = Dp.DotProduct(l0, bet, A.CompareGreaterThan(dealer, score) & stake);
      score = g[30]; stake = g[31]; w1 = Dp.DotProduct(w1, bet, A.CompareGreaterThan(score, dealer) & stake); l1 = Dp.DotProduct(l1, bet, A.CompareGreaterThan(dealer, score) & stake);
      score = g[32]; stake = g[33]; w2 = Dp.DotProduct(w2, bet, A.CompareGreaterThan(score, dealer) & stake); l2 = Dp.DotProduct(l2, bet, A.CompareGreaterThan(dealer, score) & stake);
      score = g[34]; stake = g[35]; w3 = Dp.DotProduct(w3, bet, A.CompareGreaterThan(score, dealer) & stake); l3 = Dp.DotProduct(l3, bet, A.CompareGreaterThan(dealer, score) & stake);
      score = g[36]; stake = g[37]; w4 = Dp.DotProduct(w4, bet, A.CompareGreaterThan(score, dealer) & stake); l4 = Dp.DotProduct(l4, bet, A.CompareGreaterThan(dealer, score) & stake);
      g[COUNT] += g[EXTRA_COUNT];
      U8 o0 = A.CompareGreaterThanOrEqual(pos[2], pos[0]), o1 = A.CompareGreaterThanOrEqual(pos[3], pos[1]);
      V rounds = g[ROUNDS] + live;
      V open = A64.UnzipEven(*(V*)&o0, *(V*)&o1) & A.CompareTest(rounds, rounds) & live;
      g[LIVE] = open;
      g[ROUNDS] = rounds;
      g[TODO] = A.BitwiseClear(live, open);
      g += 64;
    } while (g != (V*)(m + 8192));
    uint* sums = (uint*)(m + TMP);
    *(V4*)sums = A64.AddPairwise(A64.AddPairwise(w0, w1), A64.AddPairwise(w2, w3));
    *(V4*)(sums + 4) = A64.AddPairwise(A64.AddPairwise(w4, l0), A64.AddPairwise(l1, l2));
    *(V4*)(sums + 8) = A64.AddPairwise(A64.AddPairwise(l3, l4), l4);
    long* totals = (long*)(m + TOT);
    for (nint i = 0; i < 5; i++) totals[i] += (long)sums[i] - sums[i + 5];
    for (ulong* e = (ulong*)(m + EX); e < end; e++)
    {
      ulong x = *e;
      byte* p = m + (uint)x;
      uint hand = (uint)(x >> 32);
      int d = 212 + 2 * (int)(hand & 31) - p[DEALER * 16];
      totals[hand >> 8] += (((d >> 31) - (-d >> 31)) * p[BET * 16]) << (int)(1 + (hand >> 5 & 1));
    }
    for (nint i = 0; i < 2; i++)
    {
      g = (V*)(m + 4096 + i * 4096);
      V b0 = A64.AddPairwise(g[TODO - 256] & bits, g[TODO - 192] & bits), b1 = A64.AddPairwise(g[TODO - 128] & bits, g[TODO - 64] & bits);
      b0 = A64.AddPairwise(b0, b1);
      b0 = A64.AddPairwise(b0, b0);
      ((ulong*)(m + MASK))[i] = A.Extract(*(System.Runtime.Intrinsics.Vector128<ulong>*)&b0, 0);
    }
  }

  static uint Fill(byte* m, uint seed)
  {
    byte* waiting = m + WAIT;
    for (nuint i = 0; i < LANES; i++) waiting[i] = (byte)i;
    for (nuint i = 0; i < LANES; i += 4) seed = Shuffle(m, waiting + i, seed);
    return seed;
  }

  static long Drain(byte* m, int live)
  {
    ulong* masks = (ulong*)(m + MASK);
    long played = 0;
    while (live != 0)
    {
      PlayRound(m);
      played += live;
      live -= BitOperations.PopCount(masks[0]) + BitOperations.PopCount(masks[1]);
    }
    return played;
  }

  static long Progress(long next, long interval, long played, long rounds)
  {
    do
    {
      Program.Progress((ulong)(next * 100 / rounds));
      next += interval;
    } while (next <= played);
    return next;
  }

  static long Stream(byte* m, long rounds, ref uint seed, ref long next)
  {
    byte* waiting = m + WAIT;
    ulong* masks = (ulong*)(m + MASK);
    long played = 0, interval = next;
    int count = 0, live = LANES;
    seed = Fill(m, seed);
    do
    {
      PlayRound(m);
      played += live;
      if (next <= played) next = Progress(next, interval, played, rounds);
      live -= BitOperations.PopCount(masks[0]) + BitOperations.PopCount(masks[1]);
      if (played + LANES * SHOE_ROUNDS > rounds) continue;
      for (int h = 0; h < 2; h++)
      {
        ulong w = masks[h];
        int i = 5;
        do
        {
          waiting[count] = (byte)(h * 64 + BitOperations.TrailingZeroCount(w));
          count += w != 0 ? 1 : 0;
          w &= w - 1;
        } while (--i > 0 || w != 0);
      }
      while (count >= 4)
      {
        count -= 4;
        live += 4;
        seed = Shuffle(m, waiting + count, seed);
      }
    } while (live != 0);
    return played;
  }

  public static long* Simulate(byte* m, long rounds, uint seed)
  {
    m = (byte*)((nuint)m + 127 & ~(nuint)127);
    long* totals = (long*)(m + TOT), saved = (long*)(m + SAVED);
    for (nint i = 0; i < 1024; i++) ((long*)m)[i] = 0;
    for (nint i = 0; i < 5; i++) totals[i] = 0;
    for (nint i = 0; i < LANES; i++) ((ushort*)(m + (i >> 4) * 1024 + LAST * 16))[i & 15] = (ushort)((i & 15) * SHOE + CARDS - CUT);
    fixed (byte* data = DATA)
    {
      long* from = (long*)data;
      for (nint i = 0; i < 124; i++) ((long*)(m + K))[i] = *from++;
      for (nint up = 0; up < 11; up++)
      {
        long* to = (long*)(m + NS + up * 4096);
        for (nint i = 0; i < 192; i++) to[i] = *from++;
        for (nint i = 256; i < 384; i++) to[i] = (i >> 1) * 0x0101010101010101;
      }
    }
    Prime(m, seed);
    long next = rounds > 1000 ? rounds / 100 : long.MaxValue, interval = next, played = 0;
    if (rounds >= 2 * LANES * SHOE_ROUNDS) played = Stream(m, rounds, ref seed, ref next);
    while (played < rounds)
    {
      for (nint i = 0; i < 5; i++) saved[i] = totals[i];
      seed = Fill(m, seed);
      long batch = Drain(m, LANES), left = rounds - played;
      if (batch > left)
      {
        batch = left;
        for (nint i = 0; i < 5; i++) totals[i] = saved[i];
        int live = 0;
        for (nint i = 0; i < LANES; i++)
        {
          byte* g = m + (i >> 4) * 1024 + (i & 15);
          long limit = 255 - g[ROUNDS * 16];
          if (limit > left) limit = left;
          left -= limit;
          g[ROUNDS * 16] = (byte)limit;
          g[LIVE * 16] = 0;
          if (limit != 0)
          {
            g[LIVE * 16] = 255;
            live++;
          }
          g[COUNT * 16] = 0;
          *(ushort*)(g + (i & 15) + POS * 16) = (ushort)((i & 15) * SHOE);
        }
        Drain(m, live);
      }
      played += batch;
      if (next <= played) next = Progress(next, interval, played, rounds);
    }
    for (nint i = 0; i < 5; i++) totals[i] *= 5;
    return totals;
  }

  static ReadOnlySpan<byte> DATA => [0, 255, 1, 1, 1, 1, 1, 0, 0, 0, 255, 0, 0, 0, 0, 0, 0, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 17, 17, 13, 13, 12, 12, 12, 17, 17, 17, 17, 0, 0, 0, 0, 0, 7, 9, 8, 8, 8, 8, 8, 8, 8, 9, 9, 0, 0, 0, 0, 0, 0, 160, 251, 251, 251, 255, 255, 179, 224, 224, 160, 0, 0, 0, 0, 0, 0, 0, 6, 103, 119, 127, 127, 6, 6, 6, 4, 0, 0, 0, 0, 0, 0, 128, 1, 2, 4, 0, 8, 16, 32, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 4, 0, 0, 0, 0, 0, 0, 0, 8, 8, 16, 16, 32, 64, 0, 0, 0, 0, 0, 0, 0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 2, 4, 8, 16, 32, 64, 128, 1, 2, 4, 8, 16, 32, 64, 128, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 12, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 17, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 20, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 21, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 32, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 80, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 127, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 212, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 214, 52, 0, 52, 0, 52, 0, 52, 0, 52, 0, 52, 0, 52, 0, 52, 0, 185, 121, 55, 158, 114, 243, 110, 60, 43, 109, 166, 218, 228, 230, 221, 120, 228, 230, 221, 120, 228, 230, 221, 120, 228, 230, 221, 120, 228, 230, 221, 120, 200, 205, 187, 241, 200, 205, 187, 241, 200, 205, 187, 241, 200, 205, 187, 241, 173, 170, 240, 33, 173, 170, 240, 33, 173, 170, 240, 33, 173, 170, 240, 33, 151, 45, 90, 115, 151, 45, 90, 115, 151, 45, 90, 115, 151, 45, 90, 115, 0, 0, 0, 128, 0, 0, 0, 128, 0, 0, 0, 128, 0, 0, 0, 128, 0, 0, 208, 0, 0, 128, 207, 0, 0, 0, 207, 0, 0, 128, 206, 0, 0, 0, 206, 0, 0, 128, 205, 0, 0, 0, 205, 0, 0, 128, 204, 0, 0, 0, 4, 0, 0, 0, 4, 0, 0, 0, 4, 0, 0, 0, 4, 0, 0, 0, 192, 1, 0, 0, 192, 1, 0, 0, 192, 1, 0, 0, 192, 1, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 10, 10, 10, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 145, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 22, 23, 24, 25, 26, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 23, 24, 25, 26, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 24, 25, 26, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 25, 26, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 26, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 145, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 145, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 28, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 22, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 28, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 50, 51, 12, 141, 142, 143, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 50, 51, 12, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 9, 50, 51, 12, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 9, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 9, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 6, 27, 8, 9, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 146, 9, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 9, 148, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 49, 50, 51, 12, 141, 142, 143, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 49, 50, 51, 12, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 49, 50, 51, 12, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 49, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 49, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 6, 67, 8, 49, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 68, 49, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 49, 148, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 4, 65, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 5, 66, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 6, 67, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 68, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 49, 148, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 63, 4, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 3, 64, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 4, 65, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 5, 66, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 6, 67, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 68, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 49, 148, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 63, 4, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 3, 64, 5, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 4, 65, 6, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 5, 66, 7, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 6, 67, 8, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 7, 68, 49, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 49, 148, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 141, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 142, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 143, 144, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 146, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 146, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 22, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 23, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 24, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 25, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 26, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 27, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 146, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 146, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 28, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 22, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 28, 9, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 50, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 50, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 1, 22, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 2, 23, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 28, 9, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 11, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 21, 22, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 22, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 23, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 24, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 25, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 26, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 27, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 28, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 147, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 148, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 128, 160, 171, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 161, 172, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 162, 173, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 163, 174, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 164, 175, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 165, 176, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 166, 177, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 167, 178, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 168, 179, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 169, 180, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 170, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 173, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 174, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 175, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 176, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 177, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 178, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 179, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 180, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 181, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 173, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 174, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 175, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 176, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 177, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 178, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 179, 180, 181, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 160, 0, 21, 2, 3, 4, 5, 6, 7, 8, 9, 10, 51, 12, 13, 14, 15, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 140, 141, 142, 143, 144, 2, 23, 4, 5, 6, 7, 8, 9, 10, 51, 12, 13, 14, 15, 16, 145, 3, 24, 5, 6, 7, 8, 9, 10, 51, 12, 13, 14, 15, 16, 145, 146, 4, 25, 6, 7, 8, 9, 10, 51, 12, 13, 14, 15, 16, 145, 146, 147, 5, 26, 7, 8, 9, 10, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 6, 27, 8, 9, 10, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 7, 28, 9, 10, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 8, 147, 10, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 9, 148, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 10, 149, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 51, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 12, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 13, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 14, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 15, 16, 145, 146, 147, 148, 149, 128, 128, 128, 128, 128, 128, 128, 128, 128];
}
