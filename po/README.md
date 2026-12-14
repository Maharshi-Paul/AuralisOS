# Translating AuralisOS

The desktop apps use [GNU gettext](https://www.gnu.org/software/gettext/).
All apps share one translation domain, `auralis`. Right now only
`auralis-welcome` is prepared; the other apps will follow (see issue #35).

You need the `gettext` tools (`sudo apt install gettext` on Debian/Ubuntu/Mint).

## Supported Languages

| Code | Language |
| :--- | :--- |
| `en` | English (default) |
| `or` | Odia (ଓଡ଼ିଆ) |
| `hi` | Hindi (हिन्दी) |
| `hi_Latn` | Hinglish (Hindi + English) |
| `or_Latn` | Onglish (Odia + English) |
| `bn` | Bangla (বাংলা) |
| `te` | Telugu (తెలుగు) |
| `ta` | Tamil (தமிழ்) |
| `ml` | Malayalam (മലയാളം) |
| `ja` | Japanese (日本語) |
| `ko` | Korean (한국어) |

## Add a new language

```bash
make -C po pot                     # refresh po/auralis.pot from the source code
make -C po new LANG_CODE=hi        # creates po/hi.po and adds "hi" to po/LINGUAS
```

Open `po/hi.po` in a text editor (or Poedit) and fill in every `msgstr ""`.
Keep placeholders such as `%d` and line breaks (`\n`) exactly as in `msgid`.

## Test your translation without building an ISO

```bash
make -C po mo                                   # compiles to po/build/
make -C src/auralis-welcome clean all
LANGUAGE=hi AURALIS_LOCALEDIR=$PWD/po/build ./src/auralis-welcome/auralis-welcome
```

`LANGUAGE` picks the translation, and `AURALIS_LOCALEDIR` points the app at the
freshly compiled files instead of `/usr/share/locale`.

## After changing strings in the code

```bash
make -C po update                  # regenerates the template and merges it into every .po
```

New or changed strings show up as empty or `#, fuzzy` entries in each `.po` file.

## How it reaches the ISO

Both ISO builds run `make -C po install`, which places
`/usr/share/locale/<lang>/LC_MESSAGES/auralis.mo` into the image.
Set `LANG` (for example `LANG=hi_IN.UTF-8`) to use the language on the desktop.

## Wrapping strings in C

```c
#include <glib/gi18n.h>
gtk_label_new(_("Next Step →"));                 /* direct use */
static const char *items[] = { N_("Close Active Window") };
gtk_label_new(_(items[i]));                      /* arrays: N_() to mark, _() to show */
```

Add the file to `po/POTFILES`, then run `make -C po update`.
