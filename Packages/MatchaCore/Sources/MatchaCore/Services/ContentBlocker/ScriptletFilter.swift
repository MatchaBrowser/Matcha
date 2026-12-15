import Foundation

/// The filters that change what a page's scripts find (“example.com##+js(set-constant, ads, false)”), with the scriptlets
/// Matcha has (`Resources/Scriptlets`). Pure type.
nonisolated struct ScriptletFilter: Sendable {
    /// As JSON arrays: the scriptlet's name, then its arguments.
    private var calls = FilterTexts()
    private var exceptions = FilterTexts()

    /// `call`: what is in the parentheses; `isTrusted`: from a list that may rewrite a page's scripts and data. False: the
    /// scriptlet isn't known, or not allowed.
    mutating func read(domains: Substring, isException: Bool, call: Substring, isTrusted: Bool) -> Bool {
        let websites = domains.lowercased().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        let arguments = Self.arguments(of: call)
        guard let first = arguments.first, !first.isEmpty else {
            // “#@#+js()”: none at all.
            websites.forEach { exceptions.insert("", for: $0) }
            return isException
        }
        let written = first.hasSuffix(".js") ? String(first.dropLast(3)) : first
        let name = Self.aliases[written] ?? written
        guard Self.known.contains(name) || (isTrusted && Self.trusted.contains(name)),
              let data = try? JSONEncoder().encode([name] + arguments.dropFirst()), let text = String(bytes: data, encoding: .utf8)
        else {
            return false
        }
        for website in websites {
            if website.hasPrefix("~") {
                exceptions.insert(text, for: String(website.dropFirst()))
            } else if isException {
                exceptions.insert(text, for: website)
            } else {
                calls.insert(text, for: website)
            }
        }
        return true
    }

    mutating func merge(_ other: ScriptletFilter) {
        calls.merge(other.calls)
        exceptions.merge(other.exceptions)
    }

    func calls(for host: FilterHosts.Host) -> [String] {
        let exceptions = exceptions.texts(for: host)
        return exceptions.contains("") ? [] : calls.texts(for: host).subtracting(exceptions).sorted()
    }

    /// Separated by commas; “\\,” is a comma, and quotes around an argument are left out.
    static func arguments(of call: Substring) -> [String] {
        var arguments = [""]
        var isEscaped = false
        for character in call {
            if character == ",", !isEscaped {
                arguments.append("")
            } else {
                if character == ",", isEscaped {
                    arguments[arguments.count - 1].removeLast()
                }
                arguments[arguments.count - 1].append(character)
            }
            isEscaped = character == "\\" && !isEscaped
        }
        return arguments.map { argument in
            let text = argument.trimmingCharacters(in: .whitespaces)
            guard text.count > 1, let quote = text.first, "'\"`".contains(quote), text.last == quote else {
                return text
            }
            return String(text.dropFirst().dropLast())
        }
    }

    private static let known: Set<String> = [
        "set-constant", "abort-on-property-read", "abort-on-property-write", "abort-on-stack-trace", "abort-current-script",
        "no-window-open-if", "no-setTimeout-if", "no-setInterval-if", "adjust-setTimeout", "adjust-setInterval",
        "addEventListener-defuser", "no-fetch-if", "no-xhr-if", "json-prune", "json-prune-fetch-response",
        "json-prune-xhr-response", "set-local-storage-item", "set-session-storage-item", "set-cookie", "remove-cookie",
        "remove-attr", "remove-class", "set-attr", "remove-node-text", "no-eval-if", "nowebrtc",
    ]

    private static let trusted: Set<String> = [
        "replace-node-text", "trusted-replace-fetch-response", "trusted-replace-xhr-response", "trusted-prevent-dom-bypass",
    ]

    private static let aliases = [
        "set": "set-constant", "aopr": "abort-on-property-read", "aopw": "abort-on-property-write",
        "aost": "abort-on-stack-trace", "acs": "abort-current-script", "acis": "abort-current-script",
        "abort-current-inline-script": "abort-current-script", "nowoif": "no-window-open-if",
        "window.open-defuser": "no-window-open-if", "prevent-window-open": "no-window-open-if",
        "nostif": "no-setTimeout-if", "prevent-setTimeout": "no-setTimeout-if", "setTimeout-defuser": "no-setTimeout-if",
        "nosiif": "no-setInterval-if", "prevent-setInterval": "no-setInterval-if", "setInterval-defuser": "no-setInterval-if",
        "nano-stb": "adjust-setTimeout", "nano-setTimeout-booster": "adjust-setTimeout", "nano-sib": "adjust-setInterval",
        "nano-setInterval-booster": "adjust-setInterval", "aeld": "addEventListener-defuser",
        "prevent-addEventListener": "addEventListener-defuser", "prevent-fetch": "no-fetch-if", "prevent-xhr": "no-xhr-if",
        "cookie-remover": "remove-cookie", "ra": "remove-attr", "rc": "remove-class", "rmnt": "remove-node-text",
        "noeval-if": "no-eval-if", "prevent-eval-if": "no-eval-if", "rpnt": "replace-node-text",
        "trusted-rpnt": "replace-node-text", "trusted-replace-node-text": "replace-node-text",
        "trusted-rpfr": "trusted-replace-fetch-response",
    ]
}
