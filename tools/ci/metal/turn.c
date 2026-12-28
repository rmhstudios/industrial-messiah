/* Loaded beside Godot by ../mac_bake.sh while it packs shaders. Godot runs "/usr/bin/xcrun" by its full path, and Apple's xcrun takes no other
 * compiler than its own. So of all that Godot starts, that one goes to $METAL_XCRUN, the script `xcrun` beside this file. On Linux for tests/metal.sh.
 * And it sees to it that no two threads of Godot get one temporary file. FileAccess::create_temp names a file by date and microsecond, so two that
 * pack the same shader source in the same microsecond share a name: one reads a file that is no longer in its place and packs nothing. It asks the
 * date first and the clock right after, so from the date (localtime_r) on, the next time a thread is told is one no other was told. All else is as it was. */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdatomic.h>
#include <stdint.h>
#include <time.h>
/* Only for Godot: what it starts must not load this again. On a Mac without system protection, as in CI, the shell would die of it. */
__attribute__((constructor)) static void alone(void) { unsetenv("DYLD_INSERT_LIBRARIES"); unsetenv("LD_PRELOAD"); }
static const char FROM[] = "\"/usr/bin/xcrun\"";
static char *turned(const char *c) {
	const char *to = getenv("METAL_XCRUN"); size_t n = sizeof FROM - 1, size; char *r;
	if (!to || !c || strncmp(c, FROM, n)) return NULL;
	size = strlen(to) + strlen(c + n) + 3; if ((r = malloc(size))) snprintf(r, size, "\"%s\"%s", to, c + n);
	return r;
}
static _Thread_local int dated; static _Atomic int any;   /* `any`: the clock is asked before a thread has variables of its own */
static struct tm *mark(struct tm *r) { dated = 1; atomic_store(&any, 1); return r; }
static uint64_t alone_at(uint64_t now, uint64_t apart) {
	static _Atomic uint64_t last; uint64_t was, t;
	if (!atomic_load(&any) || !dated) return now;
	dated = 0; was = atomic_load(&last);
	do t = now > was + apart ? now : was + apart; while (!atomic_compare_exchange_weak(&last, &was, t));
	return t;
}
#ifdef __APPLE__
#include <mach/mach_time.h>
static uint64_t apart = 48;   /* two microseconds */
__attribute__((constructor)) static void steps(void) { mach_timebase_info_data_t b; if (!mach_timebase_info(&b) && b.numer) apart = 2000ull * b.denom / b.numer + 1; }
static uint64_t tick(void) { return alone_at(mach_absolute_time(), apart); }
static struct tm *date(const time_t *t, struct tm *r) { return mark(localtime_r(t, r)); }
static FILE *ours(const char *c, const char *mode) { char *t = turned(c); FILE *f = popen(t ? t : c, mode); free(t); return f; }
__attribute__((used, section("__DATA,__interpose"))) static const struct { const void *by, *old; } swap[] = {
	{ (const void *)ours, (const void *)popen }, { (const void *)tick, (const void *)mach_absolute_time }, { (const void *)date, (const void *)localtime_r } };
#else
#include <dlfcn.h>
FILE *popen(const char *c, const char *mode) {
	FILE *(*real)(const char *, const char *) = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "popen");
	char *t = turned(c); FILE *f = real(t ? t : c, mode); free(t); return f;
}
struct tm *localtime_r(const time_t *t, struct tm *r) {
	struct tm *(*real)(const time_t *, struct tm *) = (struct tm *(*)(const time_t *, struct tm *))dlsym(RTLD_NEXT, "localtime_r"); return mark(real(t, r));
}
int clock_gettime(clockid_t c, struct timespec *s) {
	static int (*real)(clockid_t, struct timespec *); int e; uint64_t t;
	if (!real) real = (int (*)(clockid_t, struct timespec *))dlsym(RTLD_NEXT, "clock_gettime");
	e = real(c, s); if (e || c != CLOCK_MONOTONIC_RAW) return e;
	t = alone_at((uint64_t)s->tv_sec * 1000000000 + (uint64_t)s->tv_nsec, 2000); s->tv_sec = (time_t)(t / 1000000000); s->tv_nsec = (long)(t % 1000000000); return 0;
}
#endif
