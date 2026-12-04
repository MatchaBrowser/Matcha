#include "MCEFBrowsers.h"

#include <algorithm>

namespace mcef {

std::vector<CefRefPtr<CefBrowser>>& LiveBrowsers() {
  static std::vector<CefRefPtr<CefBrowser>> browsers;
  return browsers;
}

void BrowserCreated(CefRefPtr<CefBrowser> browser) {
  LiveBrowsers().push_back(browser);
}

void BrowserClosed(CefRefPtr<CefBrowser> browser) {
  auto& browsers = LiveBrowsers();
  browsers.erase(std::remove_if(browsers.begin(), browsers.end(),
                                [&](const CefRefPtr<CefBrowser>& live) { return live->IsSame(browser); }),
                 browsers.end());
}

namespace {
bool quitting = false;
}  // namespace

bool IsQuitting() {
  return quitting;
}

void SetQuitting() {
  quitting = true;
}

}  // namespace mcef
