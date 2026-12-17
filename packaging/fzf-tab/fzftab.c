/* Downstream of Aloxaf/fzf-tab, MIT. See LICENSE beside this file. */
#define MODULE
#include <zsh/zsh.mdh>
#include <limits.h>
#include <stdint.h>
#include <sys/stat.h>
#include <unistd.h>

/* Indices into the terminal string arrays. */
#define COL_NO 0
#define COL_FI 1
#define COL_DI 2
#define COL_LN 3
#define COL_PI 4
#define COL_SO 5
#define COL_BD 6
#define COL_CD 7
#define COL_OR 8
#define COL_MI 9
#define COL_SU 10
#define COL_SG 11
#define COL_TW 12
#define COL_OW 13
#define COL_ST 14
#define COL_EX 15
#define COL_LC 16
#define COL_RC 17
#define COL_EC 18
#define COL_TC 19
#define COL_SP 20
#define COL_MA 21
#define COL_HI 22
#define COL_DU 23
#define COL_SA 24

#define NUM_COLS 25

/* Names of the terminal strings. */
static char* colnames[] = { "no", "fi", "di", "ln", "pi", "so", "bd", "cd", "or", "mi", "su", "sg",
    "tw", "ow", "st", "ex", "lc", "rc", "ec", "tc", "sp", "ma", "hi", "du", "sa", NULL };

/* Default values. */
static char* defcols[]
    = { "0", "0", "1;31", "1;36", "33", "1;35", "1;33", "1;33", NULL, NULL, "37;41", "30;43",
          "30;42", "34;42", "37;44", "1;32", "\033[", "m", NULL, "0", "0", "7", NULL, NULL, "0" };

static char* fzf_tab_module_version;

struct pattern {
    Patprog pat;
    char *color;
};

static int opt_list_type;
static size_t pattern_count;
static struct pattern *patterns;
static char *mode_color[NUM_COLS];
static int have_colors;

static void clear_colors(void)
{
    for (size_t i = 0; i < pattern_count; ++i) {
        freepatprog(patterns[i].pat);
        zsfree(patterns[i].color);
    }
    free(patterns);
    patterns = NULL;
    pattern_count = 0;
    for (size_t i = 0; i < NUM_COLS; ++i) {
        zsfree(mode_color[i]);
        mode_color[i] = NULL;
    }
    have_colors = 0;
}

static const char *mode_string(size_t i)
{
    return mode_color[i] ? mode_color[i] : defcols[i];
}

static int compile_patterns(char **list)
{
    clear_colors();
    if (!list || !*list)
        return 0;
    patterns = calloc(arrlen(list), sizeof(*patterns));
    if (!patterns)
        return 1;
    for (; *list; ++list) {
        char *key = dupstring(*list);
        char *value = strrchr(key, '=');
        if (!value)
            continue;
        *value++ = '\0';
        size_t j = 0;
        while (j < NUM_COLS && strcmp(key, colnames[j]))
            ++j;
        if (j < NUM_COLS) {
            zsfree(mode_color[j]);
            mode_color[j] = ztrdup(value);
            have_colors = 1;
        } else {
            tokenize(key);
            remnulargs(key);
            Patprog pat = patcompile(key, PAT_ZDUP, NULL);
            if (pat) {
                patterns[pattern_count++] = (struct pattern){pat, ztrdup(value)};
                have_colors = 1;
            }
        }
    }
    return 0;
}

static const char *file_color(const char *file, mode_t mode)
{
    if (!have_colors)
        return NULL;
    if (S_ISDIR(mode)) {
        if ((mode & S_ISVTX) && (mode & S_IWOTH)) return mode_string(COL_TW);
        if (mode & S_ISVTX) return mode_string(COL_ST);
        if (mode & S_IWOTH) return mode_string(COL_OW);
        return mode_string(COL_DI);
    }
    if (S_ISFIFO(mode)) return mode_string(COL_PI);
    if (S_ISSOCK(mode)) return mode_string(COL_SO);
    if (S_ISBLK(mode)) return mode_string(COL_BD);
    if (S_ISCHR(mode)) return mode_string(COL_CD);
    if (mode & S_ISUID) return mode_string(COL_SU);
    if (mode & S_ISGID) return mode_string(COL_SG);
    if (mode & (S_IXUSR | S_IXGRP | S_IXOTH)) return mode_string(COL_EX);
    const char *name = strrchr(file, '/');
    name = name ? name + 1 : file;
    const char *ext = strrchr(name, '.');
    if (ext && ext != name && ext[1] && sufaliastab->getnode(sufaliastab, ext + 1))
        return mode_string(COL_SA);
    for (size_t i = 0; i < pattern_count; ++i)
        if (pattry(patterns[i].pat, (char *)name))
            return patterns[i].color;
    return mode_string(COL_FI);
}

/* Scratch strings belong to the current zsh heap. Only a completed candidate
 * or capture record is copied into storage owned by a shell parameter. */
static char *join_parts(const char *const *parts, size_t count)
{
    size_t len = 0;
    for (size_t i = 0; i < count; ++i) {
        size_t n = parts[i] ? strlen(parts[i]) : 0;
        if (n > INT_MAX - 1 - len)
            return NULL;
        len += n;
    }
    char *result = zhalloc(len + 1), *out = result;
    for (size_t i = 0; i < count; ++i) {
        if (parts[i]) {
            size_t n = strlen(parts[i]);
            memcpy(out, parts[i], n);
            out += n;
        }
    }
    *out = '\0';
    return result;
}
#define JOIN(...) join_parts((const char *const[]){__VA_ARGS__}, \
    sizeof((const char *const[]){__VA_ARGS__}) / sizeof(const char *))

static char *link_text(const char *path)
{
    for (size_t size = 256; size <= INT_MAX / 4; size *= 2) {
        char *buf = zhalloc(size);
        ssize_t used = readlink(path, buf, size);
        if (used < 0)
            return NULL;
        if ((size_t)used < size)
            return metafy(buf, (int)used, META_HEAPDUP);
    }
    return NULL;
}

static int decorate_file(char *file, char **before, char **after)
{
    if (!have_colors && !isset(opt_list_type))
        return 0;
    char *path = unmetafy(dupstring(file), NULL);
    struct stat st, target;
    if (lstat(path, &st) < 0)
        return 0;

    char suffix[2] = {0};
    const char *color = NULL, *target_color = NULL;
    char *link = NULL;
    if (S_ISLNK(st.st_mode)) {
        int exists = stat(path, &target) == 0;
        if (have_colors) {
            link = link_text(path);
            target_color = exists ? file_color(link ? link : file, target.st_mode) : mode_string(COL_OR);
            color = !exists && mode_string(COL_OR) ? mode_string(COL_OR) :
                !strcmp(mode_string(COL_LN), "target") ? target_color : mode_string(COL_LN);
        }
        suffix[0] = exists && !strcmp(mode_string(COL_LN), "target") ?
            file_type(target.st_mode) : '@';
    } else {
        color = file_color(file, st.st_mode);
        suffix[0] = file_type(st.st_mode);
    }

    if (!isset(opt_list_type))
        suffix[0] = '\0';
    const char *reset = color ? JOIN(mode_string(COL_LC), "0", mode_string(COL_RC)) : "";
    if (!reset) return 1;
    if (color)
        *before = JOIN(reset, mode_string(COL_LC), color, mode_string(COL_RC));
    if (link)
        *after = JOIN(reset, suffix, " -> ", mode_string(COL_LC), target_color,
                      mode_string(COL_RC), nicedupstring(link),
                      mode_string(COL_LC), "0", mode_string(COL_RC));
    else
        *after = JOIN(reset, suffix);
    return !*before || !*after;
}

static char **capture;
static size_t capture_len, capture_size;

static void clear_capture(void)
{
    if (capture) freearray(capture);
    capture = NULL;
    capture_len = capture_size = 0;
}

static int capture_words(char *nam, char **args, Options ops, UNUSED(int func))
{
    if (OPT_ISSET(ops, 'i')) {
        clear_capture();
        capture_size = 64;
        capture = zshcalloc(capture_size * sizeof(*capture));
        return 0;
    }
    if (!capture) {
        zwarnnam(nam, "capture not initialized");
        return 1;
    }
    if (OPT_ISSET(ops, 'o')) {
        char **result = capture;
        capture = NULL;
        capture_len = capture_size = 0;
        return setaparam("_ftb_compcap", result) ? 0 : 1;
    }
    if (arrlen(args) != 3)
        return 1;
    char **words = getaparam(args[0]), **descs = getaparam(args[1]);
    char *options = getsparam(args[2]);
    if (!words || !descs || !options)
        return 1;
    size_t ndesc = arrlen(descs);
    char *sep = metafy("\2", 1, META_HEAPDUP), *key = metafy("\0word\0", 6, META_HEAPDUP);
    pushheap();
    int rc = 0;
    for (size_t i = 0; words[i]; ++i) {
        freeheap();
        /* Escape only the display text. A raw word may contain LF or STX. */
        char *desc = nicedupstring(i < ndesc && *descs[i] ? descs[i] : words[i]);
        char *record = JOIN(desc, sep, options, key, words[i]);
        if (!record) { rc = 1; break; }
        if (capture_len + 1 >= capture_size) {
            if (capture_size > SIZE_MAX / sizeof(*capture) / 2) { rc = 1; break; }
            capture_size *= 2;
            capture = zrealloc(capture, capture_size * sizeof(*capture));
        }
        capture[capture_len++] = ztrdup(record);
        capture[capture_len] = NULL;
    }
    popheap();
    return rc;
}

static int generate_candidates(char *nam, char **args, Options ops, UNUSED(int func))
{
    if (OPT_ISSET(ops, 'i')) {
        if (arrlen(args) != 1) return 1;
        return compile_patterns(getaparam(args[0]));
    }
    char **records = getaparam("_ftb_compcap"), **colors = getaparam("group_colors");
    if (!records || !colors) { zwarnnam(nam, "missing completion arrays"); return 1; }
    size_t count = arrlen(records), ncolors = arrlen(colors);
    if (count >= SIZE_MAX / sizeof(char *)) return 1;
    char **candidates = zshcalloc((count + 1) * sizeof(*candidates));
    const char *default_color = getsparam("default_color"), *prefix = getsparam("prefix");
    char *bs = metafy("\b", 1, META_HEAPDUP), *nul = metafy("\0", 1, META_HEAPDUP);
    char *sep = metafy("\2", 1, META_HEAPDUP);
    char *first_word = NULL;
    int same_word = 1, colorful = 0, rc = 0;

    pushheap();
    for (size_t i = 0; i < count; ++i) {
        freeheap();
        char *desc = dupstring(records[i]);
        char *payload = strstr(desc, sep);
        if (!payload) { rc = 1; break; }
        *payload = '\0';
        payload += strlen(sep);
        char **info = sepsplit(payload, nul, 1, 1);
        char *word = NULL, *dir = NULL, *group = NULL;
        for (size_t j = 0; info[j] && info[j+1]; j += 2) {
            if (!strcmp(info[j], "word")) word = info[j+1];
            else if (!strcmp(info[j], "realdir")) dir = info[j+1];
            else if (!strcmp(info[j], "group")) group = info[j+1];
        }
        if (!word) { rc = 1; break; }
        if (!first_word) first_word = ztrdup(word);
        else if (strcmp(first_word, word)) same_word = 0;
        char *before = "", *after = "";
        if (dir && (have_colors || isset(opt_list_type))) {
            if (parse_subst_string(word)) { rc = 1; break; }
            remnulargs(word);
            untokenize(word);
            char *file = JOIN(dir, word);
            if (!file || decorate_file(file, &before, &after)) { rc = 1; break; }
            colorful |= *before != '\0';
        }
        char *result;
        if (group) {
            char *end;
            unsigned long index = strtoul(group, &end, 10);
            const char *color = *group && !*end && index && index <= ncolors ? colors[index-1] : "";
            result = JOIN(group, bs, color, prefix, before, nul, group, bs, desc, nul, after);
        } else {
            result = JOIN(default_color, before, nul, desc, nul, after);
        }
        if (!result) { rc = 1; break; }
        candidates[i] = ztrdup(result);
    }
    popheap();
    zsfree(first_word);
    if (rc) {
        freearray(candidates);
        return 1;
    }
    setiparam("same_word", same_word);
    if (colorful) setiparam("colorful", 1);
    return setaparam("tcandidates", candidates) ? 0 : 1;
}

static struct builtin bintab[] = {
    BUILTIN("fzf-tab-compcap-generate", 0, capture_words, 0, -1, 0, "io", NULL),
    BUILTIN("fzf-tab-candidates-generate", 0, generate_candidates, 0, -1, 0, "i", NULL),
};

static struct paramdef patab[] = {
    STRPARAMDEF("FZF_TAB_MODULE_VERSION", &fzf_tab_module_version),
};

// clang-format off
static struct features module_features = {
    bintab, sizeof(bintab) / sizeof(*bintab),
    NULL, 0,
    NULL, 0,
    patab, sizeof(patab) / sizeof(*patab),
    0,
};
// clang-format on

int setup_(UNUSED(Module m)) { return 0; }

int features_(Module m, char*** features)
{
    *features = featuresarray(m, &module_features);
    return 0;
}

int enables_(Module m, int** enables) { return handlefeatures(m, &module_features, enables); }

int boot_(UNUSED(Module m))
{
    fzf_tab_module_version = ztrdup("0.2.4-zsh-pro");
    // different zsh version may have different value of list_type's index
    // so query it dynamically
    opt_list_type = optlookup("list_types");
    return 0;
}

int cleanup_(UNUSED(Module m)) { return setfeatureenables(m, &module_features, NULL); }

int finish_(UNUSED(Module m))
{
    clear_colors();
    clear_capture();
    return 0;
}
