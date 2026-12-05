// The scheme of the pages of the app's own (the notes editor), known to every process of CEF: the app's and the helpers'
// (Helper/helper_main.cc). The same name as the core's `NoteEditorResources.scheme`.
#pragma once

#include "include/cef_scheme.h"

namespace mcef {

inline constexpr char kAppPageScheme[] = "matcha-note";

inline void RegisterSchemes(CefRawPtr<CefSchemeRegistrar> registrar) {
  registrar->AddCustomScheme(kAppPageScheme, CEF_SCHEME_OPTION_STANDARD | CEF_SCHEME_OPTION_SECURE |
                                                 CEF_SCHEME_OPTION_CORS_ENABLED | CEF_SCHEME_OPTION_FETCH_ENABLED);
}

}  // namespace mcef
