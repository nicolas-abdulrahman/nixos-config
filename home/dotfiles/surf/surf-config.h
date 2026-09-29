/* See LICENSE file for copyright and license details. */

/* modifier 0 means no modifier */
static int surfuseragent    = 1;  /* Append Surf version to default WebKit user agent */
static char *fulluseragent  = ""; /* Or override the whole user agent string */
static char *scriptfile     = "~/.surf/script.js";
static char *styledir       = "~/.surf/styles/";
static char *certdir        = "~/.surf/certificates/";
static char *cachedir       = "~/.surf/cache/";
static char *cookiefile     = "~/.surf/cookies.txt";

/* Webkit default features */
static Parameter defconfig[ParameterLast] = {
	/* parameter                    Arg value       priority */
	[AccessMicrophone]    =       { { .i = 0 },     },
	[AccessWebcam]        =       { { .i = 0 },     },
	[Certificate]         =       { { .i = 0 },     },
	[CaretBrowsing]       =       { { .i = 0 },     },
	[CookiePolicies]      =       { { .v = "@Aa" }, },
	[DarkMode]            =       { { .i = 1 },     },
	[DefaultCharset]      =       { { .v = "UTF-8" }, },
	[DiskCache]           =       { { .i = 1 },     },
	[DNSPrefetch]         =       { { .i = 0 },     },
	[Ephemeral]           =       { { .i = 0 },     },
	[FileURLsCrossAccess] =       { { .i = 0 },     },
	[FontSize]            =       { { .i = 12 },    },
	[Geolocation]         =       { { .i = 0 },     },
	[HideBackground]      =       { { .i = 0 },     },
	[Inspector]           =       { { .i = 1 },     },
	[JavaScript]          =       { { .i = 1 },     },
	[KioskMode]           =       { { .i = 0 },     },
	[LoadImages]          =       { { .i = 1 },     },
	[MediaManualPlay]     =       { { .i = 1 },     },
	[PDFJSviewer]         =       { { .i = 1 },     },
	[PreferredLanguages]  =       { { .v = (char *[]){ NULL } }, },
	[RunInFullscreen]     =       { { .i = 0 },     },
	[ScrollBars]          =       { { .i = 1 },     },
	[ShowIndicators]      =       { { .i = 1 },     },
	[SiteQuirks]          =       { { .i = 1 },     },
	[SmoothScrolling]     =       { { .i = 1 },     },
	[SpellChecking]       =       { { .i = 0 },     },
	[SpellLanguages]      =       { { .v = ((char *[]){ "en_US", NULL }) }, },
	[StrictTLS]           =       { { .i = 1 },     },
	[Style]               =       { { .i = 1 },     },
	[WebGL]               =       { { .i = 1 },     },
	[ZoomLevel]           =       { { .f = 1.0 },   },
};

static UriParameters uriparams[] = {
	{ "(://|\\.)suckless\\.org(/|$)", {
	  [JavaScript] = { { .i = 0 }, 1 },
	}, },
};

/* default window size: width, height */
static int winsize[] = { 1024, 768 };

static WebKitFindOptions findopts = WEBKIT_FIND_OPTIONS_CASE_INSENSITIVE |
                                    WEBKIT_FIND_OPTIONS_WRAP_AROUND;

#define PROMPT_GO   "Go:"
#define PROMPT_FIND "Find:"

#define SETPROP(r, s, p) { \
        .v = (const char *[]){ "/bin/sh", "-c", \
             "prop=\"$(printf '%b' \"$(xprop -id $1 "r" " \
             "| sed -e 's/^"r"(UTF8_STRING) = \"\\(.*\\)\"/\\1/' " \
             "      -e 's/\\\\\\(.\\)/\\1/g')\" " \
             "| dmenu -p '"p"' -w $1)\" " \
             "&& xprop -id $1 -f "s" 8u -set "s" \"$prop\"", \
             "surf-setprop", winid, NULL \
        } \
}

#define SEARCH_PROMPT { \
        .v = (const char *[]){ "surf-search", winid, NULL } \
}

#define GO_PROMPT { \
        .v = (const char *[]){ "surf-go", winid, NULL } \
}

#define CONFIG_EDIT { \
        .v = (const char *[]){ "surf-config-menu", winid, NULL } \
}

#define BOOKMARK_ADD { \
        .v = (const char *[]){ "surf-bookmark", "add", winid, NULL } \
}

#define BOOKMARK_OPEN { \
        .v = (const char *[]){ "surf-bookmark", "open", winid, NULL } \
}

#define DOWNLOAD(u, r) { \
        .v = (const char *[]){ "st", "-e", "/bin/sh", "-c",\
             "curl -g -L -J -O -A \"$1\" -b \"$2\" -c \"$2\"" \
             " -e \"$3\" \"$4\"; read", \
             "surf-download", useragent, cookiefile, r, u, NULL \
        } \
}

#define PLUMB(u) {\
        .v = (const char *[]){ "/bin/sh", "-c", \
             "xdg-open \"$0\"", u, NULL \
        } \
}

#define VIDEOPLAY(u) {\
        .v = (const char *[]){ "/bin/sh", "-c", \
             "mpv --really-quiet \"$0\"", u, NULL \
        } \
}

static SiteSpecific styles[] = {
	{ ".*", "default.css" },
};

static SiteSpecific certs[] = {
	{ "://suckless\\.org/", "suckless.org.crt" },
};

/* Modifier is Alt */
#define MODKEY GDK_MOD1_MASK

#undef CLEANMASK
#define CLEANMASK(mask) (mask & (GDK_MOD1_MASK | GDK_CONTROL_MASK | GDK_SHIFT_MASK))

static Key keys[] = {
	/* modifier              keyval          function    arg */
	/* Alt+g: Go to URL */
	{ MODKEY,                GDK_KEY_g,          spawn,      GO_PROMPT },

	/* Alt+space: Search */
	{ MODKEY,                GDK_KEY_space,      spawn,      SEARCH_PROMPT },

	/* Find on page */
	{ MODKEY,                GDK_KEY_slash,      spawn,      SETPROP("_SURF_FIND", "_SURF_FIND", PROMPT_FIND) },
	{ MODKEY,                GDK_KEY_f,          spawn,      SETPROP("_SURF_FIND", "_SURF_FIND", PROMPT_FIND) },
	{ GDK_CONTROL_MASK,      GDK_KEY_f,          spawn,      SETPROP("_SURF_FIND", "_SURF_FIND", PROMPT_FIND) },

	{ 0,                     GDK_KEY_Escape,     stop,       { 0 } },
	{ MODKEY,                GDK_KEY_c,          stop,       { 0 } },

	/* Alt+r: Reload */
	{ MODKEY,                GDK_KEY_r,          reload,     { .i = 0 } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_r,          reload,     { .i = 1 } },

	/* Alt+j / Alt+k: Scrolling (vim-style) */
	{ MODKEY,                GDK_KEY_j,          scrollv,    { .i = +10 } },
	{ MODKEY,                GDK_KEY_k,          scrollv,    { .i = -10 } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_j,          scrollv,    { .i = +50 } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_k,          scrollv,    { .i = -50 } },
	{ MODKEY,                GDK_KEY_d,          scrollv,    { .i = +50 } },
	{ MODKEY,                GDK_KEY_u,          scrollv,    { .i = -50 } },
	{ MODKEY,                GDK_KEY_i,          scrollh,    { .i = +10 } },

	/* History navigation */
	{ MODKEY,                GDK_KEY_Left,       navigate,   { .i = -1 } },
	{ MODKEY,                GDK_KEY_Right,      navigate,   { .i = +1 } },
	{ MODKEY,                GDK_KEY_bracketleft, navigate,  { .i = -1 } },
	{ MODKEY,                GDK_KEY_bracketright, navigate, { .i = +1 } },

	/* Alt+e: Open configuration */
	{ MODKEY,                GDK_KEY_e,          spawn,      CONFIG_EDIT },

	/* Bookmarks */
	{ MODKEY,                GDK_KEY_m,          spawn,      BOOKMARK_ADD },
	{ MODKEY,                GDK_KEY_b,          spawn,      BOOKMARK_OPEN },

	/* Zoom */
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_plus,       zoom,       { .i = +1 } },
	{ MODKEY,                GDK_KEY_equal,      zoom,       { .i = +1 } },
	{ MODKEY,                GDK_KEY_minus,      zoom,       { .i = -1 } },
	{ MODKEY,                GDK_KEY_0,          zoom,       { .i = 0  } },

	/* Clipboard */
	{ MODKEY,                GDK_KEY_p,          clipboard,  { .i = 1 } },
	{ MODKEY,                GDK_KEY_y,          clipboard,  { .i = 0 } },

	/* Find navigation */
	{ MODKEY,                GDK_KEY_n,          find,       { .i = +1 } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_n,          find,       { .i = -1 } },

	/* Standalone kill (when not running inside tabbed) */
	{ MODKEY,                GDK_KEY_q,          stop,       { 0 } },

	/* Print & Inspector */
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_p,          print,      { 0 } },
	{ 0,                     GDK_KEY_F11,        togglefullscreen, { 0 } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_o,          toggleinspector, { 0 } },

	/* Toggles */
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_s,          toggle,     { .i = JavaScript } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_i,          toggle,     { .i = LoadImages } },
	{ MODKEY|GDK_SHIFT_MASK, GDK_KEY_d,          toggle,     { .i = DarkMode } },
};

static Button buttons[] = {
	{ OnLink,       0,              2,      clicknewwindow, { .i = 0 },     1 },
	{ OnLink,       MODKEY,         2,      clicknewwindow, { .i = 1 },     1 },
	{ OnLink,       MODKEY,         1,      clicknewwindow, { .i = 1 },     1 },
	{ OnAny,        0,              8,      clicknavigate,  { .i = -1 },    1 },
	{ OnAny,        0,              9,      clicknavigate,  { .i = +1 },    1 },
	{ OnMedia,      MODKEY,         1,      clickexternplayer, { 0 },       1 },
};
