/* See LICENSE file for copyright and license details. */

/* appearance */
static const char font[]        = "monospace:size=10";
static const char* normbgcolor  = "#1a1b26";
static const char* normfgcolor  = "#a9b1d6";
static const char* selbgcolor   = "#7aa2f7";
static const char* selfgcolor   = "#1a1b26";
static const char* urgbgcolor   = "#f7768e";
static const char* urgfgcolor   = "#1a1b26";
static const char before[]      = "<";
static const char after[]       = ">";
static const char titletrim[]   = "...";
static const int  tabwidth      = 200;
static const Bool foreground    = True;
static       Bool urgentswitch  = False;

/*
 * Where to place a new tab when it is opened. When npisrelative is True,
 * then the current position is changed + newposition. If npisrelative
 * is False, then newposition is an absolute position.
 */
static int  newposition   = 0;
static Bool npisrelative  = False;

#define SETPROP(p) { \
        .v = (char *[]){ "/bin/sh", "-c", \
                "prop=\"`xwininfo -children -id $1 | grep '^     0x' |" \
                "sed -e's@^ *\\(0x[0-9a-f]*\\) \"\\([^\"]*\\)\".*@\\1 \\2@' |" \
                "xargs -0 printf %b | dmenu -l 10 -w $1`\" &&" \
                "xprop -id $1 -f $0 8s -set $0 \"$prop\"", \
                p, winid, NULL \
        } \
}

/* Mod1Mask is the Alt key */
#define MODKEY Mod1Mask

static const Key keys[] = {
	/* modifier             key        function     argument */
	/* Alt+n: new tab */
	{ MODKEY,               XK_n,      focusonce,   { 0 } },
	{ MODKEY,               XK_n,      spawn,       { 0 } },

	/* Alt+h / Alt+l: tab left / tab right */
	{ MODKEY,               XK_h,      rotate,      { .i = -1 } },
	{ MODKEY,               XK_l,      rotate,      { .i = +1 } },
	{ MODKEY|ShiftMask,     XK_h,      movetab,     { .i = -1 } },
	{ MODKEY|ShiftMask,     XK_l,      movetab,     { .i = +1 } },
	{ MODKEY,               XK_Tab,    rotate,      { .i = 0 } },

	/* Tab switching by number */
	{ MODKEY,               XK_1,      move,        { .i = 0 } },
	{ MODKEY,               XK_2,      move,        { .i = 1 } },
	{ MODKEY,               XK_3,      move,        { .i = 2 } },
	{ MODKEY,               XK_4,      move,        { .i = 3 } },
	{ MODKEY,               XK_5,      move,        { .i = 4 } },
	{ MODKEY,               XK_6,      move,        { .i = 5 } },
	{ MODKEY,               XK_7,      move,        { .i = 6 } },
	{ MODKEY,               XK_8,      move,        { .i = 7 } },
	{ MODKEY,               XK_9,      move,        { .i = 8 } },
	{ MODKEY,               XK_0,      move,        { .i = 9 } },

	/* Alt+q: kill tab / pane */
	{ MODKEY,               XK_q,      killclient,  { 0 } },

	{ MODKEY,               XK_u,      focusurgent, { 0 } },
	{ MODKEY|ShiftMask,     XK_u,      toggle,      { .v = (void*) &urgentswitch } },

	{ 0,                    XK_F11,    fullscreen,  { 0 } },
};
