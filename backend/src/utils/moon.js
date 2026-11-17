// Full moon dates (Jean Meeus, Astronomical Algorithms, ch. 49): accurate to
// a few minutes, which is plenty to find the calendar day in Sri Lanka.
// Poya days follow the full moon; HR should still check them against the
// official government calendar and adjust a day if needed.

const rad = (d) => (d * Math.PI) / 180;
const norm = (d) => ((d % 360) + 360) % 360;

/** Moment of the full moon for lunation index k (k = 0 near 6 Jan 2000). */
function fullMoon(kNew) {
  const k = kNew + 0.5;
  const T = k / 1236.85;
  const T2 = T * T;
  const T3 = T2 * T;
  const T4 = T3 * T;
  let jde = 2451550.09766 + 29.530588861 * k + 0.00015437 * T2 - 0.00000015 * T3 + 0.00000000073 * T4;
  const E = 1 - 0.002516 * T - 0.0000074 * T2;
  const M = rad(norm(2.5534 + 29.1053567 * k - 0.0000014 * T2 - 0.00000011 * T3));
  const Mp = rad(norm(201.5643 + 385.81693528 * k + 0.0107582 * T2 + 0.00001238 * T3 - 0.000000058 * T4));
  const F = rad(norm(160.7108 + 390.67050284 * k - 0.0016118 * T2 - 0.00000227 * T3 + 0.000000011 * T4));
  const Om = rad(norm(124.7746 - 1.56375588 * k + 0.0020672 * T2 + 0.00000215 * T3));
  const s = Math.sin;
  jde +=
    -0.40614 * s(Mp) +
    0.17302 * E * s(M) +
    0.01614 * s(2 * Mp) +
    0.01043 * s(2 * F) +
    0.00734 * E * s(Mp - M) -
    0.00515 * E * s(Mp + M) +
    0.00209 * E * E * s(2 * M) -
    0.00111 * s(Mp - 2 * F) -
    0.00057 * s(Mp + 2 * F) +
    0.00056 * E * s(2 * Mp + M) -
    0.00042 * s(3 * Mp) +
    0.00042 * E * s(M + 2 * F) +
    0.00038 * E * s(M - 2 * F) -
    0.00024 * E * s(2 * Mp - M) -
    0.00017 * s(Om) -
    0.00007 * s(Mp + 2 * M) +
    0.00004 * s(2 * Mp - 2 * F) +
    0.00004 * s(3 * M) +
    0.00003 * s(Mp + M - 2 * F) +
    0.00003 * s(2 * Mp + 2 * F) -
    0.00003 * s(Mp + M + 2 * F) +
    0.00003 * s(Mp - M + 2 * F) -
    0.00002 * s(Mp - M - 2 * F) -
    0.00002 * s(3 * Mp + M) +
    0.00002 * s(4 * Mp);
  // JDE (dynamical time) → UTC; ΔT ≈ 70 s is below the precision needed here.
  return new Date((jde - 2440587.5) * 86_400_000);
}

/** Local calendar dates ('YYYY-MM-DD') of every full moon in `year`. */
export function fullMoonDates(year, timeZone = 'Asia/Colombo') {
  const fmt = new Intl.DateTimeFormat('en-CA', { timeZone, year: 'numeric', month: '2-digit', day: '2-digit' });
  const dates = [];
  let k = Math.floor((year - 2000) * 12.3685) - 2;
  for (let i = 0; i < 16; i++, k++) {
    const day = fmt.format(fullMoon(k));
    if (day.startsWith(`${year}-`)) dates.push(day);
  }
  return dates;
}
