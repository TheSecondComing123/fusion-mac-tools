// SPDX-License-Identifier: AGPL-3.0-only
#import "Tuning.h"
#import <dlfcn.h>

// Use the current objects every time. Unity can replace the pipeline and
// the game can replace its configuration when a new profile loads.
static void *(*invoke)(const void *, void *, void **, void **);
static void *(*unbox)(void *);
static void *(*objectClass)(void *);
static const void *(*method)(void *, const char *, int);
static void *(*field)(void *, const char *);
static void (*getStatic)(void *, void *);
static void (*getField)(void *, void *, void *);
static void (*setField)(void *, void *, void *);
static int (*typeCode)(const void *);
static const void *(*fieldType)(void *);
static int (*flags)(void *);
static void *config;
static const void *pipeline;

void connectTuning(void *lib, const void **list, size_t count) {
    const void *(*image)(const void *) = dlsym(lib, "il2cpp_assembly_get_image");
    void *(*find)(const void *, const char *, const char *) = dlsym(lib, "il2cpp_class_from_name");
    invoke = dlsym(lib, "il2cpp_runtime_invoke");
    unbox = dlsym(lib, "il2cpp_object_unbox");
    method = dlsym(lib, "il2cpp_class_get_method_from_name");
    objectClass = dlsym(lib, "il2cpp_object_get_class");
    field = dlsym(lib, "il2cpp_class_get_field_from_name");
    fieldType = dlsym(lib, "il2cpp_field_get_type");
    typeCode = dlsym(lib, "il2cpp_type_get_type");
    flags = dlsym(lib, "il2cpp_field_get_flags");
    getStatic = dlsym(lib, "il2cpp_field_static_get_value");
    getField = dlsym(lib, "il2cpp_field_get_value");
    setField = dlsym(lib, "il2cpp_field_set_value");
    if (!invoke || !unbox || !method || !objectClass || !image || !find) return;
    for (size_t i = 0; i < count; ++i) {
        const void *module = image(list[i]);
        void *graphics = find(module, "UnityEngine.Rendering", "GraphicsSettings");
        if (graphics) pipeline = method(graphics, "get_currentRenderPipeline", 0);
        void *app = find(module, "", "GameAPP");
        if (app && field && fieldType && flags && typeCode && getStatic && getField && setField) {
            void *candidate = field(app, "config");
            // ECMA-335 static reference type, never an inline struct.
            if (candidate && (flags(candidate) & 0x10) && typeCode(fieldType(candidate)) == 0x12)
                config = candidate;
        }
    }
}

bool configFlag(const char *name, bool *value, bool write) {
    if (!config) return false;
    void *instance = NULL;
    getStatic(config, &instance);
    if (!instance) return false;
    void *slot = field(objectClass(instance), name);
    if (!slot || (flags(slot) & 0x10) || typeCode(fieldType(slot)) != 0x02) return false;
    bool requested = *value;
    if (write) setField(instance, slot, &requested);
    getField(instance, slot, value);
    return !write || *value == requested;
}

static void *asset(void) {
    if (!pipeline) return NULL;
    void *error = NULL;
    void *result = invoke(pipeline, NULL, NULL, &error);
    return error ? NULL : result;
}

static float readNumber(void *instance, const void *getter) {
    if (!getter) return NAN;
    void *error = NULL;
    void *result = invoke(getter, instance, NULL, &error);
    return error || !result ? NAN : *(float *)unbox(result);
}

static bool writeNumber(void *instance, const void *setter, float value) {
    if (!setter || !isfinite(value)) return false;
    void *error = NULL;
    void *args[] = {&value};
    invoke(setter, instance, args, &error);
    return !error;
}

float renderScale(void) {
    void *obj = asset();
    return obj ? readNumber(obj, method(objectClass(obj), "get_renderScale", 0)) : NAN;
}

bool changeScale(float value) {
    void *obj = asset();
    return obj && value >= 0.5f && value <= 1.0f &&
        writeNumber(obj, method(objectClass(obj), "set_renderScale", 1), value) &&
        fabsf(renderScale() - value) < 0.01f;
}
