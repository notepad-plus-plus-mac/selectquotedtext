/*
 * SelectQuotedText plugin for Notepad++ macOS
 * Ported from SelectQuotedText by Frank Fesevur
 *
 * When the cursor is inside a string literal, selects the string contents
 * (excluding the quotes). When not in a string, selects the current word.
 * Uses Scintilla lexer styles to determine string boundaries.
 *
 * Original: https://github.com/ffes/selectquotedtext
 * License: GPLv2
 */

#include "NppPluginInterfaceMac.h"
#include "Scintilla.h"
#include "SciLexer.h"

#import <Cocoa/Cocoa.h>
#include <cstring>
#include <string>

// ── Plugin state ────────────────────────────────────────────────────────

static const char *PLUGIN_NAME = "SelectQuotedText";
static const int NB_FUNC = 3;
static FuncItem funcItem[NB_FUNC];
static NppData nppData;

// ── Forward declarations ────────────────────────────────────────────────

static void selectQuotedText();
static void showAboutDlg();

// ── Helpers ─────────────────────────────────────────────────────────────

static NppHandle getCurScintilla()
{
    int which = -1;
    nppData._sendMessage(nppData._nppHandle, NPPM_GETCURRENTSCINTILLA, 0, (intptr_t)&which);
    if (which == -1) return 0;
    return (which == 0) ? nppData._scintillaMainHandle : nppData._scintillaSecondHandle;
}

static intptr_t sci(NppHandle h, uint32_t msg, uintptr_t w = 0, intptr_t l = 0)
{
    return nppData._sendMessage(h, msg, w, l);
}

// ── Lexer-aware string style check ──────────────────────────────────────

static bool checkInString(int lexer, int style)
{
    switch (lexer)
    {
        case SCLEX_ADA:
            return (style == SCE_ADA_STRING || style == SCE_ADA_STRINGEOL);
        case SCLEX_ASM:
            return (style == SCE_ASM_STRING || style == SCE_ASM_STRINGEOL);
        case SCLEX_AU3:
            return (style == SCE_AU3_STRING);
        case SCLEX_BASH:
            return (style == SCE_SH_STRING || style == SCE_SH_BACKTICKS ||
                    style == SCE_SH_HERE_DELIM || style == SCE_SH_HERE_Q);
        case SCLEX_BATCH:
            return false;
        case SCLEX_CAML:
            return (style == SCE_CAML_CHAR || style == SCE_CAML_STRING);
        case SCLEX_CMAKE:
            return (style == SCE_CMAKE_STRINGDQ || style == SCE_CMAKE_STRINGLQ ||
                    style == SCE_CMAKE_STRINGRQ);
        case SCLEX_COBOL:
            return false;
        case SCLEX_COFFEESCRIPT:
            return (style == SCE_COFFEESCRIPT_STRING || style == SCE_COFFEESCRIPT_STRINGEOL ||
                    style == SCE_COFFEESCRIPT_REGEX || style == SCE_COFFEESCRIPT_STRINGRAW);
        case SCLEX_CPP:
            return (style == SCE_C_STRING || style == SCE_C_CHARACTER ||
                    style == SCE_C_STRINGEOL || style == SCE_C_REGEX ||
                    style == SCE_C_STRINGRAW || style == SCE_C_HASHQUOTEDSTRING);
        case SCLEX_CSS:
            return (style == SCE_CSS_DOUBLESTRING || style == SCE_CSS_SINGLESTRING);
        case SCLEX_D:
            return (style == SCE_D_STRING || style == SCE_D_STRINGEOL ||
                    style == SCE_D_STRINGB || style == SCE_D_STRINGR);
        case SCLEX_DIFF:
            return false;
        case SCLEX_F77:
        case SCLEX_FORTRAN:
            return (style == SCE_F_STRING1 || style == SCE_F_STRING2 ||
                    style == SCE_F_STRINGEOL);
        case SCLEX_GUI4CLI:
            return (style == SCE_GC_STRING);
        case SCLEX_HASKELL:
            return (style == SCE_HA_STRING || style == SCE_HA_CHARACTER);
        case SCLEX_HTML:
        case SCLEX_XML:
            return (style == SCE_H_DOUBLESTRING || style == SCE_H_SINGLESTRING ||
                    style == SCE_HBA_STRING || style == SCE_HB_STRING ||
                    style == SCE_HB_STRINGEOL || style == SCE_HJA_DOUBLESTRING ||
                    style == SCE_HJA_SINGLESTRING || style == SCE_HJA_STRINGEOL ||
                    style == SCE_HJ_DOUBLESTRING || style == SCE_HJ_SINGLESTRING ||
                    style == SCE_HJ_STRINGEOL || style == SCE_HPA_CHARACTER ||
                    style == SCE_HPA_STRING || style == SCE_HPA_TRIPLE ||
                    style == SCE_HPA_TRIPLEDOUBLE || style == SCE_HPHP_COMPLEX_VARIABLE ||
                    style == SCE_HPHP_HSTRING || style == SCE_HPHP_HSTRING_VARIABLE ||
                    style == SCE_HPHP_SIMPLESTRING || style == SCE_HP_CHARACTER ||
                    style == SCE_HP_STRING || style == SCE_HP_TRIPLE ||
                    style == SCE_HP_TRIPLEDOUBLE);
        case SCLEX_INNOSETUP:
            return (style == SCE_INNO_STRING_DOUBLE || style == SCE_INNO_STRING_SINGLE);
        case SCLEX_KIX:
            return (style == SCE_KIX_STRING1 || style == SCE_KIX_STRING2);
        case SCLEX_LISP:
            return (style == SCE_LISP_STRING || style == SCE_LISP_STRINGEOL);
        case SCLEX_LUA:
            return (style == SCE_LUA_STRING || style == SCE_LUA_STRINGEOL ||
                    style == SCE_LUA_CHARACTER || style == SCE_LUA_LITERALSTRING);
        case SCLEX_MAKEFILE:
            return false;
        case SCLEX_MATLAB:
            return (style == SCE_MATLAB_STRING || style == SCE_MATLAB_DOUBLEQUOTESTRING);
        case SCLEX_NSIS:
            return (style == SCE_NSIS_STRINGDQ || style == SCE_NSIS_STRINGLQ ||
                    style == SCE_NSIS_STRINGRQ);
        case SCLEX_PASCAL:
            return (style == SCE_PAS_STRING || style == SCE_PAS_STRINGEOL ||
                    style == SCE_PAS_CHARACTER);
        case SCLEX_PERL:
            return (style == SCE_PL_STRING || style == SCE_PL_CHARACTER ||
                    style == SCE_PL_STRING_Q || style == SCE_PL_STRING_QQ ||
                    style == SCE_PL_STRING_QX || style == SCE_PL_STRING_QR ||
                    style == SCE_PL_STRING_QW);
        case SCLEX_POWERSHELL:
            return (style == SCE_POWERSHELL_STRING || style == SCE_POWERSHELL_CHARACTER);
        case SCLEX_PROPERTIES:
            return false;
        case SCLEX_PS:
            return (style == SCE_PS_TEXT || style == SCE_PS_HEXSTRING ||
                    style == SCE_PS_BASE85STRING || style == SCE_PS_BADSTRINGCHAR);
        case SCLEX_PYTHON:
            return (style == SCE_P_STRING || style == SCE_P_STRINGEOL ||
                    style == SCE_P_TRIPLE || style == SCE_P_TRIPLEDOUBLE);
        case SCLEX_R:
            return (style == SCE_R_STRING || style == SCE_R_STRING2);
        case SCLEX_RUBY:
            return (style == SCE_RB_STRING || style == SCE_RB_STRING_Q ||
                    style == SCE_RB_STRING_QQ || style == SCE_RB_STRING_QX ||
                    style == SCE_RB_STRING_QR || style == SCE_RB_STRING_QW);
        case SCLEX_SMALLTALK:
            return (style == SCE_ST_STRING || style == SCE_ST_CHARACTER);
        case SCLEX_SQL:
            return (style == SCE_SQL_STRING || style == SCE_SQL_QUOTEDIDENTIFIER);
        case SCLEX_TCL:
            return (style == SCE_TCL_IN_QUOTE || style == SCE_TCL_WORD_IN_QUOTE);
        case SCLEX_TEX:
            return (style == SCE_TEX_TEXT);
        case SCLEX_VB:
            return (style == SCE_B_STRING || style == SCE_B_STRINGEOL);
        case SCLEX_VERILOG:
            return (style == SCE_V_STRING);
        case SCLEX_VHDL:
            return (style == SCE_VHDL_STRING || style == SCE_VHDL_STRINGEOL);
        case SCLEX_YAML:
            return (style == SCE_YAML_TEXT);
        case SCLEX_JSON:
            return (style == SCE_JSON_STRING || style == SCE_JSON_STRINGEOL);
        case SCLEX_RUST:
            return (style == SCE_RUST_STRING || style == SCE_RUST_STRINGR ||
                    style == SCE_RUST_CHARACTER || style == SCE_RUST_BYTESTRING ||
                    style == SCE_RUST_BYTESTRINGR || style == SCE_RUST_BYTECHARACTER);
        default:
            return false;
    }
}

// ── Core functionality ──────────────────────────────────────────────────

static void selectQuotedText()
{
    NppHandle h = getCurScintilla();
    if (!h) return;

    // Get current position
    int pos = (int)sci(h, SCI_GETCURRENTPOS);

    // Get lexer and style at current position
    int lexer = (int)sci(h, SCI_GETLEXER);
    int style = (int)sci(h, SCI_GETSTYLEAT, (uintptr_t)pos);

    int start = pos, end = pos;

    if (checkInString(lexer, style))
    {
        // Walk backwards while same style
        while ((int)sci(h, SCI_GETSTYLEAT, (uintptr_t)(start - 1)) == style)
            start--;
        // Skip opening quote character
        start++;

        // Walk forwards while same style
        while ((int)sci(h, SCI_GETSTYLEAT, (uintptr_t)(end + 1)) == style)
            end++;
        // end is now at the last string char (before closing quote)
    }
    else
    {
        // Style-based detection failed (unmapped language or plain text).
        // Try a character-level quote-pair search on the current line:
        // scan for matched ", ', or ` pairs and check if the cursor is
        // inside one. This handles JSON, Rust, plain text, and any other
        // file type where checkInString has no case.
        int line = (int)sci(h, SCI_LINEFROMPOSITION, (uintptr_t)pos);
        int lineStart = (int)sci(h, SCI_POSITIONFROMLINE, (uintptr_t)line);
        int lineLen = (int)sci(h, SCI_LINELENGTH, (uintptr_t)line);
        int posInLine = pos - lineStart;

        bool found = false;

        if (lineLen > 0 && lineLen <= 10000 && posInLine >= 0) {
            std::string buf(lineLen + 1, '\0');
            sci(h, SCI_GETLINE, (uintptr_t)line, (intptr_t)buf.data());

            int contentLen = lineLen;
            while (contentLen > 0 && (buf[contentLen - 1] == '\n' || buf[contentLen - 1] == '\r'))
                contentLen--;

            const char quoteChars[] = "\"'`";
            for (int qi = 0; quoteChars[qi] && !found; qi++) {
                char qc = quoteChars[qi];
                int openIdx = -1;
                for (int p = 0; p < contentLen; p++) {
                    if (buf[p] != qc) continue;
                    if (p > 0 && buf[p - 1] == '\\') continue;

                    if (openIdx < 0) {
                        openIdx = p;
                    } else {
                        if (posInLine > openIdx && posInLine <= p) {
                            start = lineStart + openIdx + 1;
                            end = lineStart + p;
                            found = true;
                            break;
                        }
                        openIdx = -1;
                    }
                }
            }
        }

        if (!found) {
            start = (int)sci(h, SCI_WORDSTARTPOSITION, (uintptr_t)pos, 1);
            end = (int)sci(h, SCI_WORDENDPOSITION, (uintptr_t)pos, 1);
        }
    }

    // Nothing to select?
    if (start == end)
        return;

    // Set the selection
    sci(h, SCI_SETSELECTIONSTART, (uintptr_t)start);
    sci(h, SCI_SETSELECTIONEND, (uintptr_t)end);
}

// ── About dialog ────────────────────────────────────────────────────────

static void showAboutDlg()
{
    @autoreleasepool {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = @"About SelectQuotedText";
        alert.informativeText =
            @"SelectQuotedText v1.0\n\n"
             "Select the text within quotes.\n"
             "When in a string: selects string contents.\n"
             "Otherwise: selects the current word.\n\n"
             "Author: Frank Fesevur\n"
             "License: GPLv2\n"
             "macOS port";
        [alert addButtonWithTitle:@"OK"];
        [alert runModal];
    }
}

// ── Plugin exports ──────────────────────────────────────────────────────

extern "C" NPP_EXPORT void setInfo(NppData data)
{
    nppData = data;

    // Menu item 0: Select quoted text (with shortcut Alt+')
    strlcpy(funcItem[0]._itemName, "Select quoted text", NPP_MENU_ITEM_SIZE);
    funcItem[0]._pFunc = selectQuotedText;
    funcItem[0]._init2Check = false;
    funcItem[0]._pShKey = new ShortcutKey{false, true, false, false, '\''};

    // Separator: host treats _pFunc == nullptr as NSMenuItem separatorItem
    funcItem[1]._itemName[0] = '\0';
    funcItem[1]._pFunc = nullptr;
    funcItem[1]._init2Check = false;
    funcItem[1]._pShKey = nullptr;

    // Menu item 2: About
    strlcpy(funcItem[2]._itemName, "About...", NPP_MENU_ITEM_SIZE);
    funcItem[2]._pFunc = showAboutDlg;
    funcItem[2]._init2Check = false;
    funcItem[2]._pShKey = nullptr;
}

extern "C" NPP_EXPORT const char *getName()
{
    return PLUGIN_NAME;
}

extern "C" NPP_EXPORT FuncItem *getFuncsArray(int *nbF)
{
    *nbF = NB_FUNC;
    return funcItem;
}

extern "C" NPP_EXPORT void beNotified(SCNotification *notifyCode)
{
    switch (notifyCode->nmhdr.code) {
        case NPPN_SHUTDOWN:
            // Clean up shortcut keys
            for (int i = 0; i < NB_FUNC; i++) {
                if (funcItem[i]._pShKey) {
                    delete funcItem[i]._pShKey;
                    funcItem[i]._pShKey = nullptr;
                }
            }
            break;
        default:
            break;
    }
}

extern "C" NPP_EXPORT intptr_t messageProc(uint32_t /*msg*/, uintptr_t /*wParam*/, intptr_t /*lParam*/)
{
    return 1;
}
