/* Loaded beside Godot by ../mac_bake.sh while it packs shaders. Godot runs "/usr/bin/xcrun" by its full path, and Apple's xcrun takes no other
 * compiler than its own. So of all that Godot starts, that one goes to $METAL_XCRUN, the script `xcrun` beside this file. On Linux for tests/metal.sh. */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
/* Only for Godot: what it starts must not load this again. On a Mac without system protection, as in CI, the shell would die of it. */
__attribute__((constructor)) static void alone(void) { unsetenv("DYLD_INSERT_LIBRARIES"); unsetenv("LD_PRELOAD"); }
static const char FROM[] = "\"/usr/bin/xcrun\"";
static char *turned(const char *c) {
	const char *to = getenv("METAL_XCRUN"); size_t n = sizeof FROM - 1, size; char *r;
	if (!to || !c || strncmp(c, FROM, n)) return NULL;
	size = strlen(to) + strlen(c + n) + 3; if ((r = malloc(size))) snprintf(r, size, "\"%s\"%s", to, c + n);
	return r;
}
#ifdef __APPLE__
static FILE *ours(const char *c, const char *mode) { char *t = turned(c); FILE *f = popen(t ? t : c, mode); free(t); return f; }
__attribute__((used, section("__DATA,__interpose"))) static const struct { const void *by, *old; } swap = { (const void *)ours, (const void *)popen };
#else
#include <dlfcn.h>
FILE *popen(const char *c, const char *mode) {
	FILE *(*real)(const char *, const char *) = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "popen");
	char *t = turned(c); FILE *f = real(t ? t : c, mode); free(t); return f;
}
#endif
