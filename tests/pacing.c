#include "../Mac/Pacing.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    Pacing p = {0};
    int scale = 100;
    for (int n = 0; n < 100; ++n)
        assert(adaptiveScale(&p, scale, n%2 ? 120 : 70, 120) == 100);
    for (int n = 0; n < 30; ++n) {
        scale = adaptiveScale(&p, scale, 65, 120);
        assert(scale >= 60 && scale <= 100);
    }
    assert(scale == 60);
    for (int n = 0; n < 11; ++n)
        assert(adaptiveScale(&p, scale, 60, 60) == 60);
    for (int n = 0; n < 50; ++n)
        scale = adaptiveScale(&p, scale, 60, 60);
    assert(scale == 100);
    assert(adaptiveScale(&p, scale, 0, 60) == 100);
    puts("Frame pacing tests passed");
}
