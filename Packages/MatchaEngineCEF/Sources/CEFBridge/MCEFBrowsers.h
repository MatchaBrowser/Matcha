// The browsers CEF made and hasn't closed yet, so that CEF stops only once every page is gone.
#pragma once

#include <vector>

#include "include/cef_browser.h"

namespace mcef {

std::vector<CefRefPtr<CefBrowser>>& LiveBrowsers();
void BrowserCreated(CefRefPtr<CefBrowser> browser);
void BrowserClosed(CefRefPtr<CefBrowser> browser);
/// The app is quitting: every browser closes without asking the page's events (`DoClose`).
bool IsQuitting();
void SetQuitting();

}  // namespace mcef
