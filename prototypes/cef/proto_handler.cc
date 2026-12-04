// The prototype's checks (task 15.1). The app's world is made through the DevTools protocol, the only way CEF offers:
// Page.addScriptToEvaluateOnNewDocument with a worldName runs the script in an isolated world of every document, and
// Runtime.addBinding with the same executionContextName gives that world, and no other, a function that reaches the
// app (Runtime.bindingCalled). Frames of other sites live in other processes: Target.setAutoAttach (flat sessions)
// reaches them, each one set up the same way before it runs.
#include "proto_handler.h"

#include <cstdio>
#include <cstdlib>

#include "include/base/cef_callback.h"
#include "include/cef_app.h"
#include "include/cef_parser.h"
#include "include/wrapper/cef_closure_task.h"
#include "include/wrapper/cef_helpers.h"

namespace {

const char kWorld[] = "MatchaProto";
const char kBinding[] = "matchaPost";

// The app's script, in its world: posts where it runs, and keeps a function the app calls back.
const char kWorldScript[] = R"JS(
(() => {
  const post = globalThis.matchaPost;
  if (typeof post !== 'function') {
    console.log('WORLD no binding in ' + location.href);
    return;
  }
  globalThis.__matchaReply = (value) => post(JSON.stringify({ reply: value, top: window.top === window }));
  post(JSON.stringify({ href: location.href, top: window.top === window }));
})();
)JS";

void Print(const std::string& line) {
  std::printf("PROTO %s\n", line.c_str());
  std::fflush(stdout);
}

std::string Str(CefRefPtr<CefDictionaryValue> dict, const char* key) {
  return dict && dict->HasKey(key) ? dict->GetString(key).ToString() : std::string();
}

}  // namespace

ProtoHandler::ProtoHandler(std::string url) : url_(url.empty() ? "http://localhost:8765/main.html" : url) {}

int ProtoHandler::Send(const std::string& session, const std::string& method, CefRefPtr<CefDictionaryValue> params) {
  CefRefPtr<CefDictionaryValue> message = CefDictionaryValue::Create();
  const int id = next_id_++;
  if (!session.empty()) {
    Print("send " + std::to_string(id) + " " + method + " to other process");
  }
  message->SetInt("id", id);
  message->SetString("method", method);
  message->SetDictionary("params", params ? params : CefDictionaryValue::Create());
  if (!session.empty()) {
    message->SetString("sessionId", session);
  }
  CefRefPtr<CefValue> value = CefValue::Create();
  value->SetDictionary(message);
  const std::string json = CefWriteJSON(value, JSON_WRITER_DEFAULT).ToString();
  const bool sent = browser_->GetHost()->SendDevToolsMessage(json.data(), json.size());
  if (!sent) {
    Print("not sent: " + method);
  }
  return id;
}

void ProtoHandler::SetUpSession(const std::string& session) {
  Send(session, "Runtime.enable", nullptr);
  Send(session, "Page.enable", nullptr);
  CefRefPtr<CefDictionaryValue> binding = CefDictionaryValue::Create();
  binding->SetString("name", kBinding);
  binding->SetString("executionContextName", kWorld);
  Send(session, "Runtime.addBinding", binding);
  CefRefPtr<CefDictionaryValue> script = CefDictionaryValue::Create();
  script->SetString("source", kWorldScript);
  script->SetString("worldName", kWorld);
  const int id = Send(session, "Page.addScriptToEvaluateOnNewDocument", script);
  if (session.empty()) {
    script_message_ = id;
  } else {
    CefRefPtr<CefDictionaryValue> auto_attach = CefDictionaryValue::Create();
    auto_attach->SetBool("autoAttach", true);
    auto_attach->SetBool("waitForDebuggerOnStart", std::getenv("PROTO_NESTED_PAUSE") != nullptr);
    auto_attach->SetBool("flatten", true);
    Send(session, "Target.setAutoAttach", auto_attach);
    Send(session, "Runtime.runIfWaitingForDebugger", nullptr);
  }
}

void ProtoHandler::OnAfterCreated(CefRefPtr<CefBrowser> browser) {
  CEF_REQUIRE_UI_THREAD();
  browser_ = browser;
  const cef_runtime_style_t style = browser->GetHost()->GetRuntimeStyle();
  Print(std::string("style ") + (style == CEF_RUNTIME_STYLE_ALLOY ? "alloy" : style == CEF_RUNTIME_STYLE_CHROME ? "chrome" : "default"));
  registration_ = browser->GetHost()->AddDevToolsMessageObserver(this);
  CefRefPtr<CefDictionaryValue> auto_attach = CefDictionaryValue::Create();
  auto_attach->SetBool("autoAttach", true);
  auto_attach->SetBool("waitForDebuggerOnStart", std::getenv("PROTO_PAUSE") != nullptr);
  auto_attach->SetBool("flatten", true);
  Send("", "Target.setAutoAttach", auto_attach);
  SetUpSession("");
  CefPostDelayedTask(TID_UI, base::BindOnce(&ProtoHandler::Finish, this), 12000);
}

bool ProtoHandler::OnDevToolsMessage(CefRefPtr<CefBrowser> browser, const void* message, size_t message_size) {
  CefRefPtr<CefValue> value = CefParseJSON(message, message_size, JSON_PARSER_RFC);
  CefRefPtr<CefDictionaryValue> dict = value ? value->GetDictionary() : nullptr;
  if (!dict) {
    return true;
  }
  const std::string session = Str(dict, "sessionId");
  if (dict->HasKey("id")) {
    if (!session.empty()) {
      Print("other process answer to " + std::to_string(dict->GetInt("id")) + (dict->HasKey("error") ? " (error)" : ""));
    }
    if (dict->HasKey("error")) {
      Print("error for message " + std::to_string(dict->GetInt("id")) + ": " + Str(dict->GetDictionary("error"), "message"));
    }
    if (dict->GetInt("id") == script_message_ && !loaded_) {
      loaded_ = true;
      Print("loading " + url_);
      browser->GetMainFrame()->LoadURL(url_);
    }
    return true;
  }
  const std::string method = Str(dict, "method");
  CefRefPtr<CefDictionaryValue> params = dict->GetDictionary("params");
  if ((!session.empty() && method.rfind("Network.", 0) != 0) || method.rfind("Target.", 0) == 0) {
    Print((session.empty() ? "event " : "other process event ") + method);
  }
  if (method == "Target.attachedToTarget") {
    CefRefPtr<CefDictionaryValue> info = params->GetDictionary("targetInfo");
    Print("attached " + Str(info, "type") + " " + Str(info, "url") + " waiting=" +
          (params->HasKey("waitingForDebugger") && params->GetBool("waitingForDebugger") ? "yes" : "no"));
    SetUpSession(Str(params, "sessionId"));
  } else if (method == "Runtime.executionContextCreated") {
    CefRefPtr<CefDictionaryValue> context = params->GetDictionary("context");
    CefRefPtr<CefDictionaryValue> aux = context->GetDictionary("auxData");
    Context entry{session, Str(context, "name"), Str(aux, "type"), Str(aux, "frameId"),
                  aux && aux->HasKey("isDefault") && aux->GetBool("isDefault")};
    contexts_[session + "/" + std::to_string(context->GetInt("id"))] = entry;
    if (!session.empty()) {
      Print("context in other process: '" + entry.name + "' " + entry.type + " origin " + Str(context, "origin"));
    }
  } else if (method == "Runtime.bindingCalled") {
    const int context_id = params->GetInt("executionContextId");
    const Context context = contexts_[session + "/" + std::to_string(context_id)];
    const std::string payload = Str(params, "payload");
    Print("message from world '" + context.name + "' (" + context.type + (context.is_default ? ", default" : "") +
          ") frame " + context.frame + (session.empty() ? "" : " [other process]") + ": " + payload);
    CefRefPtr<CefValue> body = CefParseJSON(payload, JSON_PARSER_RFC);
    CefRefPtr<CefDictionaryValue> fields = body ? body->GetDictionary() : nullptr;
    const std::string href = Str(fields, "href");
    if (fields && fields->HasKey("reply")) {
      reply_seen_ = fields->GetInt("reply") == 42 && context.name == kWorld && !context.is_default;
      return true;
    }
    const bool top = fields && fields->HasKey("top") && fields->GetBool("top");
    if (context.is_default || context.name != kWorld) {
      message_from_page_world_ = true;
    } else if (top && session.empty()) {
      main_frame_message_ = true;
      main_frame_from_isolated_world_ = context.type == "isolated";
      CefRefPtr<CefDictionaryValue> reply = CefDictionaryValue::Create();
      reply->SetString("expression", "globalThis.__matchaReply(42)");
      reply->SetInt("contextId", context_id);
      Send(session, "Runtime.evaluate", reply);
    } else if (href == "about:srcdoc" || href.find("/same.html") != std::string::npos) {
      same_origin_frame_message_ = true;
    } else if (href.find("127.0.0.1") != std::string::npos) {
      other_site_frame_message_ = true;
    }
  }
  return true;
}

bool ProtoHandler::OnConsoleMessage(CefRefPtr<CefBrowser> browser,
                                    cef_log_severity_t level,
                                    const CefString& message,
                                    const CefString& source,
                                    int line) {
  const std::string text = message.ToString();
  Print("console: " + text);
  if (text.rfind("PAGE sees ", 0) == 0) {
    page_view_ = text.substr(10);
  }
  return true;
}

void ProtoHandler::OnLoadError(CefRefPtr<CefBrowser> browser,
                               CefRefPtr<CefFrame> frame,
                               ErrorCode error_code,
                               const CefString& error_text,
                               const CefString& failed_url) {
  Print("load error " + std::to_string(error_code) + " " + error_text.ToString() + " for " + failed_url.ToString());
}

void ProtoHandler::OnLoadEnd(CefRefPtr<CefBrowser> browser, CefRefPtr<CefFrame> frame, int http_status_code) {
  Print("loaded " + frame->GetURL().ToString() + " (" + std::to_string(http_status_code) + ")");
}

void ProtoHandler::OnTitleChange(CefRefPtr<CefBrowser> browser, const CefString& title) {
  Print("title: " + title.ToString());
}

void ProtoHandler::Finish() {
  auto result = [](const char* name, bool ok) { std::printf("RESULT %-48s %s\n", name, ok ? "yes" : "NO"); };
  result("message from the main frame's app world", main_frame_message_);
  result("  that world is isolated (not the page's)", main_frame_from_isolated_world_);
  result("app's answer reached the world", reply_seen_);
  result("message from a same-origin frame", same_origin_frame_message_);
  result("message from another site's frame (other process)", other_site_frame_message_);
  result("page never posted to the app (WB2)", !message_from_page_world_);
  result("page sees neither function nor world (WB2)", page_view_ == "undefined/undefined");
  std::printf("RESULT page view: %s\n", page_view_.c_str());
  std::fflush(stdout);
  registration_ = nullptr;
  browser_->GetHost()->CloseBrowser(true);
  // A page in a view of ours may not report its closing: quit anyway.
  CefPostDelayedTask(TID_UI, base::BindOnce([] { CefQuitMessageLoop(); }), 2000);
}

void ProtoHandler::OnBeforeClose(CefRefPtr<CefBrowser> browser) {
  browser_ = nullptr;
  CefQuitMessageLoop();
}
