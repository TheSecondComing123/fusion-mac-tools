// SPDX-License-Identifier: AGPL-3.0-only
#pragma once

// Sample at one-second intervals. Avoid changing render targets during a
// single hitch. Back off if a recovery probe immediately starts dropping frames.
typedef struct {
    int low, high, cooldown, recovery;
} Pacing;

static inline int adaptiveScale(Pacing *p, int current, double fps, int target) {
    if (target <= 0 || fps <= 0) return current;
    if (p->cooldown > 0) {
        p->cooldown--;
        return current;
    }
    p->low = fps < target * .86 ? p->low + 1 : 0;
    p->high = fps >= target * .97 ? p->high + 1 : 0;
    if (p->low >= 2 && current > 60) {
        p->low = 0;
        p->cooldown = 2;
        p->recovery = 12;
        return current - 10;
    }
    if (p->high >= (p->recovery ? p->recovery : 6) && current < 100) {
        p->high = 0;
        p->cooldown = 2;
        p->recovery = 0;
        return current + 10;
    }
    return current;
}
