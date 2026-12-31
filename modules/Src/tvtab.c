#include "tvtab.mdh"
#include "tvtab.pro"
#include <limits.h>
#include <stdarg.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <unistd.h>

const char* get_color(char* file, const struct stat* sb);
const char* colorize_from_mode(char* file, const struct stat* sb);
const char* colorize_from_name(char* file);
int compile_patterns(char* nam, char** list_colors);
char* ttb_str_build(int n, ...);

/* Indixes into the terminal string arrays. */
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

static char* tv_tab_module_version;

struct pattern {
    Patprog pat;
    char color[128];
};

static int opt_list_type = OPT_INVALID;
static int pat_cnt = 0;
static struct pattern* name_color = NULL;
static char mode_color[NUM_COLS][128];

// TODO: use ZLS_COLORS ?
int compile_patterns(char* nam, char** list_colors)
{
    int i, j;
    // clean old name_color and set pat_cnt = 0
    if (pat_cnt != 0 && name_color != NULL) {
        for (i = 0; i < pat_cnt; i++) {
            if (name_color[i].pat != NULL) {
                freepatprog(name_color[i].pat);
            }
        }
        free(name_color);
        name_color = NULL;
        pat_cnt = 0;
    }
    // initialize mode_color with default value
    for (i = 0; i < NUM_COLS; i++) {
        if (defcols[i]) {
            snprintf(mode_color[i], sizeof(mode_color[i]), "%s", defcols[i]);
        } else {
            mode_color[i][0] = '\0';
        }
    }
    // empty array, just return
    if (list_colors == NULL) {
        return 0;
    }

    // how many pattens?
    while (list_colors[pat_cnt] != NULL) {
        pat_cnt++;
    }
    name_color = zshcalloc(pat_cnt * sizeof(struct pattern));

    for (i = 0; i < pat_cnt; i++) {
        char* pat = ztrdup(list_colors[i]);
        char* color = strrchr(pat, '=');
        if (color == NULL) {
            zsfree(pat);
            continue;
        }
        *color = '\0';
        tokenize(pat);
        remnulargs(pat);

        // mode=color
        bool skip = false;
        for (j = 0; j < NUM_COLS; j++) {
            if (strpfx(colnames[j], list_colors[i])) {
                snprintf(mode_color[j], sizeof(mode_color[j]), "%s", color + 1);
                name_color[i].pat = NULL;
                skip = true;
            }
        }
        if (skip) {
            zsfree(pat);
            continue;
        }

        // name=color
        if ((name_color[i].pat = patcompile(pat, PAT_ZDUP, NULL))) {
            snprintf(name_color[i].color, sizeof(name_color[i].color), "%s", color + 1);
        }

        zsfree(pat);
    }
    return 0;
}

static char get_suffix(char* file, const struct stat* sb)
{
    struct stat sb2;
    mode_t filemode = sb->st_mode;

    if (S_ISLNK(filemode))
        if (strpfx(mode_color[COL_LN], "target")) {
            if (stat(file, &sb2) == -1) {
                return '@';
            }
            return get_suffix(file, &sb2);
        } else {
            return '@';
        }
    else
        return file_type(filemode);
}

const char* get_color(char* file, const struct stat* sb)
{
    // no list-colors, return NULL
    if (pat_cnt == 0) {
        return NULL;
    }
    const char* ret;
    if ((ret = colorize_from_mode(file, sb)) || (ret = colorize_from_name(file))) {
        return ret;
    }
    return mode_color[COL_FI];
}

const char* colorize_from_name(char* file)
{
    int i;
    for (i = 0; i < pat_cnt; i++) {
        if (name_color && name_color[i].pat && pattry(name_color[i].pat, file)) {
            return name_color[i].color;
        }
    }
    return NULL;
}

const char* colorize_from_mode(char* file, const struct stat* sb)
{
    struct stat sb2;

    switch (sb->st_mode & S_IFMT) {
    case S_IFDIR:
        return mode_color[COL_DI];
    case S_IFLNK: {
        if (strpfx(mode_color[COL_LN], "target")) {
            if (stat(file, &sb2) == -1) {
                return mode_color[COL_OR];
            }
            return get_color(file, &sb2);
        } else {
          return mode_color[COL_LN];
        }
    }
    case S_IFIFO:
        return mode_color[COL_PI];
    case S_IFSOCK:
        return mode_color[COL_SO];
    case S_IFBLK:
        return mode_color[COL_BD];
    case S_IFCHR:
        return mode_color[COL_CD];
    default:
        break;
    }

    if (sb->st_mode & S_ISUID) {
        return mode_color[COL_SU];
    } else if (sb->st_mode & S_ISGID) {
        return mode_color[COL_SG];
        // tw ow st ??
    } else if (sb->st_mode & S_IXUSR) {
        return mode_color[COL_EX];
    }

    /* Check for suffix alias */
    size_t len = strlen(file);
    /* shortest valid suffix format is a.b */
    if (len > 2) {
        const char* suf = file + len - 1;
        while (suf > file + 1) {
            if (suf[-1] == '.') {
                if (sufaliastab->getnode(sufaliastab, suf)) {
                    return mode_color[COL_SA];
                }
                break;
            }
            suf--;
        }
    }

    return NULL;
}

struct {
    char** array;
    size_t len;
    size_t size;
} ttb_compcap;

// Usage:
// initialize               tv-tab-generate-compcap -i
// output to _ttb_compcap   tv-tab-generate-compcap -o
// add a entry              tv-tab-generate-compcap word desc opts
static int bin_tv_tab_compcap_generate(char* nam, char** args, Options ops, UNUSED(int func))
{
    int i;

    if (OPT_ISSET(ops, 'o')) {
        // write final result to _ttb_compcap
        if (ttb_compcap.array == NULL) {
            setaparam("_ttb_compcap", zshcalloc(sizeof(char*)));
            return 0;
        }
        ttb_compcap.array[ttb_compcap.len] = NULL;
        setaparam("_ttb_compcap", ttb_compcap.array);
        ttb_compcap.array = NULL;
        ttb_compcap.len = 0;
        ttb_compcap.size = 0;
        return 0;
    } else if (OPT_ISSET(ops, 'i')) {
        // init
        if (ttb_compcap.array) {
            for (size_t k = 0; k < ttb_compcap.len; k++) {
                zsfree(ttb_compcap.array[k]);
            }
            zfree(ttb_compcap.array, ttb_compcap.size * sizeof(char*));
        }
        ttb_compcap.array = zshcalloc(1024 * sizeof(char*));
        ttb_compcap.len = 0, ttb_compcap.size = 1024;
        return 0;
    }
    if (ttb_compcap.array == NULL) {
        zwarnnam(nam, "please initialize it first");
        return 1;
    }

    // get paramaters
    char **words = getaparam(args[0]), **dscrs = getaparam(args[1]), *opts = getsparam(args[2]);
    if (!words || !dscrs || !opts) {
        zwarnnam(nam, "wrong argument");
        return 1;
    }

    char *bs = metafy("\2", 1, META_DUP), *nul = metafy("\0word\0", 6, META_DUP);
    size_t dscrs_cnt = arrlen(dscrs);

    for (i = 0; words[i]; i++) {
        char* dscr = NULL;
        int dscr_allocated = 0;
        if ((size_t)i < dscrs_cnt) {
            dscr = dscrs[i];
            if (strchr(dscr, '\n')) {
                char *new_dscr = ztrdup(dscr);
                char *p = new_dscr, *q = new_dscr;
                while (*p) {
                    if (*p != '\n') {
                        *q++ = *p;
                    }
                    p++;
                }
                *q = '\0';
                dscr = new_dscr;
                dscr_allocated = 1;
            }
        } else {
            dscr = ztrdup(words[i]);
            parse_subst_string(dscr);
            remnulargs(dscr);
            untokenize(dscr);
            dscr_allocated = 1;
        }
        char *buffer = ttb_str_build(5, dscr, bs, opts, nul, words[i]);
        if (dscr_allocated) zsfree(dscr);
        ttb_compcap.array[ttb_compcap.len++] = buffer;

        if (ttb_compcap.len == ttb_compcap.size) {
            size_t old_size = ttb_compcap.size;
            ttb_compcap.size += 1024;
            ttb_compcap.array
                = zrealloc(ttb_compcap.array, ttb_compcap.size * sizeof(char*));
            memset(ttb_compcap.array + old_size, 0, 1024 * sizeof(char*));
        }
    }

    zsfree(bs);
    zsfree(nul);

    return 0;
}

// build a new string from n strings
char* ttb_str_build(int n, ...)
{
    va_list valist;
    int i;
    size_t len = 0;

    va_start(valist, n);
    for (i = 0; i < n; i++) {
        char* src = va_arg(valist, char*);
        if (src != NULL) len += strlen(src);
    }
    va_end(valist);

    char* final = zalloc(len + 1);
    char* dst = final;

    va_start(valist, n);
    for (i = 0; i < n; i++) {
        char* src = va_arg(valist, char*);
        if (src != NULL) {
            size_t slen = strlen(src);
            memcpy(dst, src, slen);
            dst += slen;
        }
    }
    va_end(valist);
    *dst = '\0';
    return final;
}

struct file_color {
    char *fc_begin;
    char *fc_end;
    char *sc;
    char *suffix;
};

// accept an
static struct file_color* tv_tab_colorize(char* file)
{
    struct file_color *fc = zalloc(sizeof(struct file_color));

    char *unmetaed = unmeta(file);

    struct stat sb;
    if (lstat(unmetaed, &sb) == -1) {
        zfree(fc, sizeof(struct file_color));
        return NULL;
    }

    char suffix[2] = {0};
    if (opt_list_type != OPT_INVALID && isset(opt_list_type)) {
        suffix[0] = get_suffix(unmetaed, &sb);
        // file_type() returns ' ' for a plain file: no suffix, like the
        // zsh fallback (otherwise every file gets a trailing space)
        if (suffix[0] == ' ')
            suffix[0] = '\0';
    }
    const char* color = get_color(unmetaed, &sb);

    char* symlink = NULL;
    const char* symcolor = "";
    if ((sb.st_mode & S_IFMT) == S_IFLNK) {
        symlink = zshcalloc(PATH_MAX + 1);
        ssize_t end = readlink(unmetaed, symlink, PATH_MAX);
        if (end < 0) {
            symlink[0] = '\0';
        } else {
            symlink[end] = '\0';
        }
        if (stat(unmetaed, &sb) == -1) {
            symcolor = mode_color[COL_OR];
        } else {
            symcolor = get_color(unmetaed, &sb);
        }
    }

    if (color != NULL) {
        fc->fc_begin = ttb_str_build(3, mode_color[COL_LC], color, mode_color[COL_RC]);
        fc->fc_end = ttb_str_build(3, mode_color[COL_LC], "0", mode_color[COL_RC]);
    } else {
        fc->fc_begin = ztrdup("");
        fc->fc_end = ztrdup("");
    }

    fc->suffix = ztrdup(suffix);

    if (symlink != NULL) {
        fc->sc = ttb_str_build(7, mode_color[COL_LC], symcolor, mode_color[COL_RC],
                              symlink, mode_color[COL_LC], "0", mode_color[COL_RC]);
        zsfree(symlink);
    } else {
        fc->sc = ztrdup("");
    }

    fc->fc_begin = metafy(fc->fc_begin, -1, META_REALLOC);
    fc->fc_end = metafy(fc->fc_end, -1, META_REALLOC);
    fc->sc = metafy(fc->sc, -1, META_REALLOC);
    fc->suffix = metafy(fc->suffix, -1, META_REALLOC);

    return fc;
}

static int bin_tv_tab_candidates_generate(char* nam, char** args, Options ops, UNUSED(int func))
{
    int i, j;

    if (OPT_ISSET(ops, 'i')) {
        // compile list_colors pattern
        if (*args == NULL) {
            zwarnnam(nam, "please specify an array");
            return 1;
        } else {
            char** array = getaparam(*args);
            return compile_patterns(nam, array);
        }
    }

    char **ttb_compcap = getaparam("_ttb_compcap"), **group_colors = getaparam("group_colors"),
         *default_color = getsparam("default_color"), *prefix = getsparam("prefix");

    if (!ttb_compcap) {
        setaparam("tcandidates", zshcalloc(sizeof(char*)));
        setiparam("same_word", 1);
        return 0;
    }

    size_t group_colors_len = group_colors ? arrlen(group_colors) : 0;
    size_t ttb_compcap_len = arrlen(ttb_compcap);

    char *bs = metafy("\b", 1, META_DUP), *nul = metafy("\0", 1, META_DUP),
         *soh = metafy("\2", 1, META_DUP);

    char **candidates = zshcalloc(sizeof(char*) * (ttb_compcap_len + 1));
    char *filepath = NULL, *dpre = NULL, *dsuf = NULL;

    char* first_word = NULL;
    int same_word = 1;

    for (i = 0; i < ttb_compcap_len; i++) {
        char *word = "", *group = NULL, *realdir = NULL;

        // extract all the variables what we need
        char** compcap = sepsplit(ttb_compcap[i], soh, 1, 0);
        if (!compcap || !compcap[0]) {
            if (compcap) freearray(compcap);
            candidates[i] = ztrdup("");
            continue;
        }
        char* desc = compcap[0];
        char** info = compcap[1] ? sepsplit(compcap[1], nul, 1, 0) : NULL;

        for (j = 0; info && info[j]; j += 2) {
            if (info[j + 1] == NULL) break;  // guard against odd-length array
            if (!strcmp(info[j], "word")) {
                word = info[j + 1];
                // unquote word
                parse_subst_string(word);
                remnulargs(word);
                untokenize(word);
            } else if (!strcmp(info[j], "group")) {
                group = info[j + 1];
            } else if (!strcmp(info[j], "realdir")) {
                realdir = info[j + 1];
            }
        }

        // check if all the words are the same
        if (first_word == NULL) {
            first_word = ztrdup(word);
        } else if (same_word && strcmp(word, first_word) != 0) {
            same_word = 0;
        }

        // add character and color to describe the type of the files
        if (realdir) {
            filepath = ttb_str_build(2, realdir, word);
            struct file_color *fc = tv_tab_colorize(filepath);
            if (fc != NULL) {
                dpre = ttb_str_build(2, fc->fc_end, fc->fc_begin);
                if (fc->sc[0] != '\0') {
                    dsuf = ttb_str_build(4, fc->fc_end, fc->suffix, " -> ", fc->sc);
                } else {
                    dsuf = ttb_str_build(2, fc->fc_end, fc->suffix);
                }
                if (dpre[0] != '\0') {
                    setiparam("colorful", 1);
                }
                zsfree(fc->fc_begin);
                zsfree(fc->fc_end);
                zsfree(fc->sc);
                zsfree(fc->suffix);
                zfree(fc, sizeof(struct file_color));
            }
        }

        char* result = NULL;

        // add color to description if they have group index
        if (group) {
            char *endptr;
            long group_long = strtol(group, &endptr, 10);
            int group_index = (*endptr == '\0' && group_long > 0 && group_long <= INT_MAX) ? (int)group_long : 0;
            char* color = (group_index <= 0 || (size_t)group_index > group_colors_len)
                ? ""
                : group_colors[group_index - 1];
            // add prefix
            result = ttb_str_build(11, group, bs, color, prefix, dpre ? dpre : "", nul, group, bs, desc, nul, dsuf ? dsuf : "");
        } else {
            result = ttb_str_build(6, default_color, dpre ? dpre : "", nul, desc, nul, dsuf ? dsuf : "");
        }
        candidates[i] = result;

        if (info) freearray(info);
        freearray(compcap);
        zsfree(filepath); filepath = NULL;
        zsfree(dpre); dpre = NULL;
        zsfree(dsuf); dsuf = NULL;
    }

    setaparam("tcandidates", candidates);
    setiparam("same_word", same_word);
    zsfree(first_word);
    zsfree(bs);
    zsfree(nul);
    zsfree(soh);

    return 0;
}

static struct builtin bintab[] = {
    BUILTIN("tv-tab-compcap-generate", 0, bin_tv_tab_compcap_generate, 0, -1, 0, "io", NULL),
    BUILTIN("tv-tab-candidates-generate", 0, bin_tv_tab_candidates_generate, 0, -1, 0, "i", NULL),
};

static struct paramdef patab[] = {
    STRPARAMDEF("FZF_TAB_MODULE_VERSION", &tv_tab_module_version),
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
    tv_tab_module_version = ztrdup("0.3.0");
    // different zsh version may have different value of list_type's index
    // so query it dynamically
    opt_list_type = optlookup("list_types");
    return 0;
}

int cleanup_(UNUSED(Module m)) { return setfeatureenables(m, &module_features, NULL); }

int finish_(UNUSED(Module m))
{
    int i;
    if (name_color != NULL) {
        for (i = 0; i < pat_cnt; i++) {
            if (name_color[i].pat != NULL) {
                freepatprog(name_color[i].pat);
            }
        }
        free(name_color);
        name_color = NULL;
        pat_cnt = 0;
    }
    if (tv_tab_module_version) {
        zsfree(tv_tab_module_version);
        tv_tab_module_version = NULL;
    }
    if (ttb_compcap.array) {
        for (size_t k = 0; k < ttb_compcap.len; k++) {
            zsfree(ttb_compcap.array[k]);
        }
        zfree(ttb_compcap.array, ttb_compcap.size * sizeof(char*));
        ttb_compcap.array = NULL;
        ttb_compcap.len = 0;
        ttb_compcap.size = 0;
    }
    return 0;
}
