// SPDX-License-Identifier: AGPL-3.0-only
#import <Foundation/Foundation.h>

void connectTuning(void *library, const void **assemblies, size_t count);
float renderScale(void);
bool changeScale(float value);
bool configFlag(const char *name, bool *value, bool write);
