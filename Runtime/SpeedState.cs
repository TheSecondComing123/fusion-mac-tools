// SPDX-License-Identifier: AGPL-3.0-only
namespace FusionMac
{
    public sealed class SpeedState
    {
        static readonly float[] Rates = { 0.25f, 0.5f, 1f, 1.5f, 2f, 3f, 4f };
        float original;
        float applied;

        // A pause, cutscene or another controller can take ownership at any time.
        public float Change(float current, int direction)
        {
            if (current != applied) applied = 0;
            if (direction == 0)
            {
                float result = applied > 0 ? original : current;
                applied = 0;
                return result;
            }
            if (!(current > 0) || current > Rates[Rates.Length - 1]) return current;
            float next = current;
            foreach (float rate in Rates)
            {
                if (direction < 0 && rate < current) next = rate;
                if (direction > 0 && rate > current)
                {
                    next = rate;
                    break;
                }
            }
            if (next == current) return current;
            if (applied == 0) original = current;
            applied = next;
            return next;
        }
    }
}
