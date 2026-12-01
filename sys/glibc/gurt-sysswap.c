/* gurt-sysswap: put a new C library in place without ever leaving a half-installed one.
 *
 * built -static (it needs no libc.so at all), so it keeps working when the libc it's installing is broken.
 * gurt runs it from inside the libc package it's installing:
 *
 *   gurt-sysswap --root / --stage <unpacked package> --manifest <list of files> --backup <dir>
 *                [--preflight <new ld.so> <new libdir>] [--verify "<command>"]...
 *
 * 0. preflight: the NEW loader runs /usr/bin/true and /bin/sh with the NEW libs, before anything is touched
 * 1. prepare:   each file gets copied next to where it goes (.gurt-new.<name>, same folder = same filesystem),
 *               and the file it replaces gets copied to the backup folder
 * 2. swap:      rename(2) each one over the old one (atomic per file, all of them back to back)
 * 3. verify:    every --verify command has to work with the new files in place
 * any failure in 2 or 3 puts every old file back (and removes the new-only ones).
 *
 * exit: 0 done · 1 bad usage · 2 nothing changed (preflight or prepare failed) · 3 rolled back · 4 rollback failed
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#define MAXF 65536
static char *rels[MAXF];
static int had_old[MAXF], swapped[MAXF];
static int nf;
static const char *root = "/", *stage, *manifest, *backup, *pre_ld, *pre_lib;
static const char *verifies[32];
static int nverify;

static void say(const char *fmt, const char *a, const char *b) {
    fprintf(stderr, "gurt-sysswap: ");
    fprintf(stderr, fmt, a ? a : "", b ? b : "");
    fputc('\n', stderr);
}

static void join(char *out, const char *a, const char *b) {
    snprintf(out, PATH_MAX, "%s%s%s", a, (a[strlen(a) - 1] == '/' || b[0] == '/') ? "" : "/", b);
}

static int mkdirs(const char *path) { /* mkdir -p of path's parent folder */
    char p[PATH_MAX];
    snprintf(p, sizeof p, "%s", path);
    for (char *s = p + 1; *s; s++) {
        if (*s != '/') continue;
        *s = 0;
        if (mkdir(p, 0755) != 0 && errno != EEXIST) return -1;
        *s = '/';
    }
    return 0;
}

static int copy_entry(const char *from, const char *to) { /* a file (bytes + mode, fsynced) or a symlink */
    struct stat st;
    if (lstat(from, &st) != 0) return -1;
    unlink(to);
    if (S_ISLNK(st.st_mode)) {
        char t[PATH_MAX];
        ssize_t n = readlink(from, t, sizeof t - 1);
        if (n < 0) return -1;
        t[n] = 0;
        return symlink(t, to);
    }
    if (!S_ISREG(st.st_mode)) return -1;
    int in = open(from, O_RDONLY | O_CLOEXEC), out = -1;
    if (in < 0) return -1;
    out = open(to, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, st.st_mode & 07777);
    if (out < 0) { close(in); return -1; }
    char buf[1 << 16];
    ssize_t r;
    while ((r = read(in, buf, sizeof buf)) > 0) {
        for (ssize_t w = 0; w < r;) {
            ssize_t k = write(out, buf + w, (size_t)(r - w));
            if (k < 0) { if (errno == EINTR) continue; close(in); close(out); return -1; }
            w += k;
        }
    }
    int ok = r == 0 && fchmod(out, st.st_mode & 07777) == 0 && fsync(out) == 0;
    close(in);
    if (close(out) != 0) ok = 0;
    return ok ? 0 : -1;
}

static void sibling(char *out, const char *path, const char *tag) { /* /a/b/c → /a/b/.gurt-<tag>.c */
    const char *slash = strrchr(path, '/');
    snprintf(out, PATH_MAX, "%.*s/.gurt-%s.%s", (int)(slash - path), path, tag, slash + 1);
}

static int run(char *const argv[]) { /* 0 = it ran and exited 0 within 30 seconds */
    pid_t p = fork();
    if (p < 0) return -1;
    if (p == 0) {
        int nul = open("/dev/null", O_RDWR);
        if (nul >= 0) { dup2(nul, 0); dup2(nul, 1); }
        execv(argv[0], argv);
        _exit(127);
    }
    for (int i = 0; i < 300; i++) {
        int status;
        pid_t w = waitpid(p, &status, WNOHANG);
        if (w == p) return WIFEXITED(status) && WEXITSTATUS(status) == 0 ? 0 : -1;
        struct timespec ts = {0, 100 * 1000 * 1000};
        nanosleep(&ts, NULL);
    }
    kill(p, SIGKILL);
    waitpid(p, NULL, 0);
    return -1;
}

static int run_line(const char *line) { /* "cmd arg arg" (split on spaces) */
    char buf[PATH_MAX], *argv[16];
    int n = 0;
    snprintf(buf, sizeof buf, "%s", line);
    for (char *t = strtok(buf, " "); t && n < 15; t = strtok(NULL, " ")) argv[n++] = t;
    argv[n] = NULL;
    return n ? run(argv) : -1;
}

static int rollback(void) {
    int bad = 0;
    char dst[PATH_MAX], bk[PATH_MAX], tmp[PATH_MAX];
    for (int i = nf - 1; i >= 0; i--) {
        if (!swapped[i]) continue;
        join(dst, root, rels[i]);
        if (had_old[i]) {
            join(bk, backup, rels[i]);
            sibling(tmp, dst, "old");
            if (copy_entry(bk, tmp) != 0 || rename(tmp, dst) != 0) { say("couldn't put back %s", dst, NULL); bad = 1; }
        } else if (unlink(dst) != 0 && errno != ENOENT) { say("couldn't remove the new %s", dst, NULL); bad = 1; }
    }
    sync();
    return bad ? 4 : 3;
}

int main(int argc, char **argv) {
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "--root") && i + 1 < argc) root = argv[++i];
        else if (!strcmp(argv[i], "--stage") && i + 1 < argc) stage = argv[++i];
        else if (!strcmp(argv[i], "--manifest") && i + 1 < argc) manifest = argv[++i];
        else if (!strcmp(argv[i], "--backup") && i + 1 < argc) backup = argv[++i];
        else if (!strcmp(argv[i], "--preflight") && i + 2 < argc) { pre_ld = argv[++i]; pre_lib = argv[++i]; }
        else if (!strcmp(argv[i], "--verify") && i + 1 < argc && nverify < 32) verifies[nverify++] = argv[++i];
        else { say("unknown argument %s", argv[i], NULL); return 1; }
    }
    if (!stage || !manifest || !backup) { say("usage: --root / --stage DIR --manifest FILE --backup DIR [--preflight LD LIBDIR] [--verify CMD]...", NULL, NULL); return 1; }

    /* the list of files (what's in the package, relative paths) */
    FILE *m = fopen(manifest, "r");
    if (!m) { say("can't read %s", manifest, NULL); return 1; }
    char line[PATH_MAX];
    while (fgets(line, sizeof line, m) && nf < MAXF) {
        line[strcspn(line, "\n")] = 0;
        if (!line[0] || strstr(line, "..") || line[0] == '/') continue;
        rels[nf++] = strdup(line);
    }
    fclose(m);

    /* 0. does the new loader run anything with the new libs? */
    if (pre_ld) {
        char *t1[] = {(char *)pre_ld, "--library-path", (char *)pre_lib, "/usr/bin/true", NULL};
        char *t2[] = {(char *)pre_ld, "--library-path", (char *)pre_lib, "/bin/sh", "-c", "true", NULL};
        if (run(t1) != 0 || run(t2) != 0) { say("the new C library can't run programs, so nothing was changed", NULL, NULL); return 2; }
    }

    /* 1. prepare: new copies next to their targets, old ones into the backup */
    char src[PATH_MAX], dst[PATH_MAX], bk[PATH_MAX], tmp[PATH_MAX];
    struct stat st;
    for (int i = 0; i < nf; i++) {
        join(src, stage, rels[i]); join(dst, root, rels[i]); join(bk, backup, rels[i]);
        sibling(tmp, dst, "new");
        if (mkdirs(dst) != 0 || copy_entry(src, tmp) != 0) goto prep_fail;
        if (lstat(dst, &st) == 0) {
            if (mkdirs(bk) != 0 || copy_entry(dst, bk) != 0) goto prep_fail;
            had_old[i] = 1;
        }
        continue;
    prep_fail:
        say("couldn't get %s ready, so nothing was changed", dst, NULL);
        for (int j = 0; j <= i; j++) { join(dst, root, rels[j]); sibling(tmp, dst, "new"); unlink(tmp); }
        return 2;
    }
    sync();

    /* 2. swap, back to back */
    for (int i = 0; i < nf; i++) {
        join(dst, root, rels[i]);
        sibling(tmp, dst, "new");
        if (rename(tmp, dst) != 0) {
            say("couldn't swap in %s, putting the old files back", dst, NULL);
            for (int j = i; j < nf; j++) { join(dst, root, rels[j]); sibling(tmp, dst, "new"); unlink(tmp); }
            return rollback();
        }
        swapped[i] = 1;
    }
    sync();

    /* 3. does everything still run? */
    for (int i = 0; i < nverify; i++) {
        if (run_line(verifies[i]) != 0) {
            say("'%s' failed with the new files, putting the old ones back", verifies[i], NULL);
            return rollback();
        }
    }
    return 0;
}
