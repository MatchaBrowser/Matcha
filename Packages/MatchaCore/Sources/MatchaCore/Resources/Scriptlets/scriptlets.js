// Matcha's scriptlets: what the blocklists ask a page to change before its own scripts run (names and arguments as
// documented by uBlock Origin). Body of a function given 'calls': [[name, ...arguments], ...]. Runs in the page's world.
const { parse, stringify } = JSON;
const nothing = () => {};
const token = Math.random().toString(36).slice(2);

// A text, or an expression between slashes; "!" in front: anything else.
const matcher = (pattern = '') => {
    const isNegated = pattern.startsWith('!');
    const text = isNegated ? pattern.slice(1) : pattern;
    const expression = toExpression(text);
    const matches = (value) => (expression ? expression.test(value) : text === '*' || value.includes(text));
    return isNegated ? (value) => !matches(value) : matches;
};

const toExpression = (text, flags = /[gy]/g) => {
    const parts = /^\/(.+)\/([a-z]*)$/s.exec(text);
    try {
        return parts && new RegExp(parts[1], parts[2].replace(flags, ''));
    } catch {
        return null;
    }
};

const replacer = (pattern, replacement) => {
    const searched = toExpression(pattern, /^$/) || pattern;
    return (text) => (pattern === '*' ? replacement : text.replace(searched, replacement));
};

// Still reads as the browser's own function.
const wrap = (owner, name, apply) => {
    if (typeof owner?.[name] === 'function') {
        owner[name] = new Proxy(owner[name], { apply });
    }
};

const abort = () => {
    throw new ReferenceError(token);
};
addEventListener('error', (event) => {
    if (event.message?.includes(token)) {
        event.preventDefault();
        event.stopImmediatePropagation();
    }
}, true);

// Calls define(object, name) for the last name of the path, now or once the objects before it exist.
const reach = (object, path, define) => {
    const dot = path.indexOf('.');
    if (dot < 0) {
        define(object, path);
        return;
    }
    const name = path.slice(0, dot);
    const rest = path.slice(dot + 1);
    const isObject = (value) => value !== null && (typeof value === 'object' || typeof value === 'function');
    const own = Object.getOwnPropertyDescriptor(object, name);
    let value = object[name];
    if (isObject(value)) {
        reach(value, rest, define);
        return;
    }
    if (own && !own.configurable) {
        return;
    }
    Object.defineProperty(object, name, {
        configurable: true,
        enumerable: true,
        get: () => (own?.get ? own.get.call(object) : value),
        set(next) {
            value = next;
            own?.set?.call(object, next);
            if (isObject(next)) {
                reach(next, rest, define);
            }
        },
    });
};

const guard = (path, read, write) => reach(window, path, (object, name) => {
    const own = Object.getOwnPropertyDescriptor(object, name);
    if (own && !own.configurable) {
        return;
    }
    let value = object[name];
    Object.defineProperty(object, name, {
        configurable: true,
        get() {
            read();
            return own?.get ? own.get.call(this) : value;
        },
        set(next) {
            write();
            value = next;
            own?.set?.call(this, next);
        },
    });
});

const constants = {
    undefined, null: null, true: true, false: false, '': '', emptyStr: '', yes: 'yes', no: 'no', on: 'on', off: 'off',
    noopFunc: nothing, trueFunc: () => true, falseFunc: () => false, throwFunc: abort,
    noopPromiseResolve: () => Promise.resolve(new Response()), noopPromiseReject: () => Promise.reject(),
};
const isConstant = (text) => Object.hasOwn(constants, text) || /^-?\d{1,5}(\.\d+)?$/.test(text);
const constant = (text) => {
    switch (text) {
    case 'emptyArr': case '[]': return [];
    case 'emptyObj': case '{}': return {};
    default: return Object.hasOwn(constants, text) ? constants[text] : Number(text);
    }
};

// Paths in data: "[]" any item, "{}" or "*" any property, "[-]" and "{-}" those that hold the rest, removed whole.
const find = (value, path, removes) => {
    if (value === null || typeof value !== 'object') {
        return false;
    }
    const dot = path.indexOf('.');
    const name = dot < 0 ? path : path.slice(0, dot);
    const rest = dot < 0 ? '' : path.slice(dot + 1);
    if (name === '[-]' || name === '{-}') {
        const found = Object.keys(value).reverse().filter((key) => find(value[key], rest, false));
        if (removes) {
            found.forEach((key) => (Array.isArray(value) ? value.splice(key, 1) : delete value[key]));
        }
        return found.length > 0;
    }
    if (name === '[]' || name === '{}' || name === '*') {
        return Object.keys(value).filter((key) => find(value[key], rest, removes)).length > 0;
    }
    if (!Object.hasOwn(value, name)) {
        return false;
    }
    if (rest) {
        return find(value[name], rest, removes);
    }
    return removes ? delete value[name] : true;
};
const words = (text = '') => text.split(/\s+/).filter(Boolean);
const pruner = (paths, needed) => (data) => {
    if (words(needed).every((path) => find(data, path, false))) {
        return words(paths).filter((path) => find(data, path, true)).length > 0;
    }
    return false;
};
const prunedText = (prune) => (text) => {
    try {
        const data = parse(text);
        return prune(data) ? stringify(data) : text;
    } catch {
        return text;
    }
};

// "url:/ads/ method:POST", or a text of the address alone.
const requestMatcher = (text) => {
    const tests = words(text).map((word) => {
        const [, name, pattern] = /^(url|method|mode|credentials|type):(.+)$/.exec(word) || [null, 'url', word];
        return { name, matches: matcher(pattern) };
    });
    return (request) => tests.length > 0 && tests.every(({ name, matches }) => matches(String(request[name] ?? '')));
};
// "propsToMatch, url" after the other arguments.
const option = (options, name) => options[options.indexOf(name) + 1 || options.length];

const fetchBlocks = [];
const fetchEdits = [];
const patchFetch = () => {
    if (fetchBlocks.length + fetchEdits.length > 1) {
        return;
    }
    wrap(window, 'fetch', async (target, self, args) => {
        const [input, options] = args;
        const request = input instanceof Request ? input : { url: String(input), method: 'GET' };
        const asked = { url: request.url, method: options?.method ?? request.method };
        const block = fetchBlocks.find(({ matches }) => matches(asked));
        if (block) {
            const response = new Response(block.body);
            Object.defineProperty(response, 'url', { value: asked.url });
            return response;
        }
        const response = await Reflect.apply(target, self, args);
        const edits = fetchEdits.filter(({ matches }) => matches(asked));
        if (!edits.length || !response.ok) {
            return response;
        }
        try {
            const before = await response.clone().text();
            const after = edits.reduce((text, { edit }) => edit(text), before);
            if (after === before) {
                return response;
            }
            const { status, statusText, headers } = response;
            const edited = new Response(after, { status, statusText, headers });
            for (const name of ['url', 'type', 'redirected']) {
                Object.defineProperty(edited, name, { value: response[name] });
            }
            return edited;
        } catch {
            return response;
        }
    });
};

const xhrBlocks = [];
const xhrEdits = [];
const patchXHR = () => {
    if (xhrBlocks.length + xhrEdits.length > 1) {
        return;
    }
    const requests = new WeakMap();
    const prototype = XMLHttpRequest.prototype;
    wrap(prototype, 'open', (target, self, args) => {
        requests.set(self, { method: String(args[0]), url: String(args[1]) });
        return Reflect.apply(target, self, args);
    });
    wrap(prototype, 'send', (target, self, args) => {
        const asked = requests.get(self);
        if (!asked || !xhrBlocks.some((matches) => matches(asked))) {
            return Reflect.apply(target, self, args);
        }
        const answer = { readyState: 4, status: 200, statusText: 'OK', responseURL: asked.url };
        if (self.responseType === '' || self.responseType === 'text') {
            answer.responseText = '';
        }
        answer.response = self.responseType === 'json' ? {} : '';
        for (const [name, value] of Object.entries(answer)) {
            Object.defineProperty(self, name, { configurable: true, value });
        }
        setTimeout(() => ['readystatechange', 'load', 'loadend'].forEach((type) => self.dispatchEvent(new Event(type))), 1);
        return undefined;
    });
    const edited = new WeakMap();
    for (const name of ['response', 'responseText']) {
        const own = Object.getOwnPropertyDescriptor(prototype, name);
        Object.defineProperty(prototype, name, {
            ...own,
            get() {
                const value = own.get.call(this);
                const asked = requests.get(this);
                const edits = asked && this.readyState === 4 ? xhrEdits.filter(({ matches }) => matches(asked)) : [];
                const isData = this.responseType === 'json';
                if (!edits.length || value === null || (typeof value !== 'string' && !isData)) {
                    return value;
                }
                if (edited.get(this)?.value !== value) {
                    const text = isData ? stringify(value) : value;
                    const after = edits.reduce((result, { edit }) => edit(result), text);
                    edited.set(this, { value, result: after === text ? value : isData ? parse(after) : after });
                }
                return edited.get(this).result;
            },
        });
    }
};

// Elements, as they come.
const watch = (selector, change) => {
    const run = () => document.querySelectorAll(selector).forEach(change);
    const start = () => {
        run();
        new MutationObserver(run).observe(document, { childList: true, subtree: true, attributes: true });
    };
    if (document.readyState === 'loading') {
        addEventListener('DOMContentLoaded', start, { once: true });
    } else {
        start();
    }
};
// Texts of elements, scripts before they run.
const watchTexts = (name, change) => new MutationObserver((changes) => {
    for (const node of changes.flatMap(({ addedNodes }) => [...addedNodes])) {
        const element = node.nodeType === 3 ? node.parentNode : node;
        if (element && (element.nodeName.toLowerCase() === name.toLowerCase() || toExpression(name)?.test(element.nodeName))) {
            change(element);
        }
    }
}).observe(document, { childList: true, subtree: true });

const timer = (name, pattern, delay, change) => {
    if (!pattern && !delay) {
        return;
    }
    const matches = matcher(pattern);
    const isNegated = delay?.startsWith('!');
    const expected = Number(isNegated ? delay.slice(1) : delay);
    wrap(window, name, (target, self, args) => {
        const isDelay = !delay || delay === '*' || (Number(args[1] ?? 0) === expected) !== Boolean(isNegated);
        return Reflect.apply(target, self, isDelay && matches(String(args[0])) ? change(args) : args);
    });
};
const defused = (args) => [nothing, ...args.slice(1)];
const hurried = (boost) => ([action, delay, ...rest]) => [action, delay * Math.min(Math.max(Number(boost) || 0.05, 0.001), 50), ...rest];

const store = (storage, name, text) => {
    if (text === '$remove$') {
        storage.removeItem(name);
    } else if (isConstant(text) || /^(emptyArr|emptyObj|\[\]|\{\})$/.test(text)) {
        const value = constant(text);
        storage.setItem(name, typeof value === 'object' && value ? stringify(value) : String(value));
    }
};

const scriptlets = {
    'set-constant'(path, text) {
        if (!isConstant(text) && !/^(emptyArr|emptyObj|\[\]|\{\})$/.test(text)) {
            return;
        }
        const value = constant(text);
        reach(window, path, (object, name) => {
            const current = object[name];
            const own = Object.getOwnPropertyDescriptor(object, name);
            const differs = (current ?? value ?? null) !== null && (value ?? null) !== null && typeof current !== typeof value;
            if (own?.configurable === false || (current !== undefined && current !== null && differs)) {
                return;
            }
            Object.defineProperty(object, name, { configurable: true, enumerable: own?.enumerable ?? true, get: () => value, set: nothing });
        });
    },
    'abort-on-property-read': (path) => guard(path, abort, nothing),
    'abort-on-property-write': (path) => guard(path, nothing, abort),
    'abort-on-stack-trace'(path, pattern) {
        const matches = matcher(pattern);
        const check = () => matches(new Error().stack ?? '') && abort();
        guard(path, check, check);
    },
    'abort-current-script'(path, pattern, source) {
        const [matches, fromSource] = [matcher(pattern), matcher(source)];
        const own = document.currentScript;
        const check = () => {
            const script = document.currentScript;
            if (script instanceof HTMLScriptElement && script !== own && (!source || fromSource(script.src)) && matches(script.textContent)) {
                abort();
            }
        };
        guard(path, check, check);
    },
    'no-window-open-if'(...args) {
        // Older form: "1" or "0" (the others) before the address.
        const [pattern, isNegated] = /^[01]$/.test(args[0] ?? '') ? [args[1], args[0] === '0'] : [args[0], false];
        const matches = matcher(pattern);
        wrap(window, 'open', (target, self, call) => (
            matches(String(call[0] ?? '')) !== isNegated ? null : Reflect.apply(target, self, call)
        ));
    },
    'no-setTimeout-if': (pattern, delay) => timer('setTimeout', pattern, delay, defused),
    'no-setInterval-if': (pattern, delay) => timer('setInterval', pattern, delay, defused),
    'adjust-setTimeout': (pattern, delay = '1000', boost = '') => timer('setTimeout', pattern, delay, hurried(boost)),
    'adjust-setInterval': (pattern, delay = '1000', boost = '') => timer('setInterval', pattern, delay, hurried(boost)),
    'addEventListener-defuser'(type, pattern) {
        if (!type && !pattern) {
            return;
        }
        const [isType, matches] = [matcher(type), matcher(pattern)];
        wrap(EventTarget.prototype, 'addEventListener', (target, self, args) => {
            const listener = String(args[1]?.handleEvent ?? args[1]);
            return isType(String(args[0])) && matches(listener) ? undefined : Reflect.apply(target, self, args);
        });
    },
    'no-fetch-if'(request, body = '') {
        fetchBlocks.push({ matches: requestMatcher(request), body: { emptyArr: '[]', emptyObj: '{}', true: 'true' }[body] ?? '' });
        patchFetch();
    },
    'no-xhr-if'(request) {
        xhrBlocks.push(requestMatcher(request));
        patchXHR();
    },
    'json-prune'(paths, needed) {
        const prune = pruner(paths, needed);
        const change = (data) => {
            prune(data);
            return data;
        };
        wrap(JSON, 'parse', (target, self, args) => change(Reflect.apply(target, self, args)));
        wrap(Response.prototype, 'json', (target, self, args) => Reflect.apply(target, self, args).then(change));
    },
    'json-prune-fetch-response'(paths, needed, ...options) {
        fetchEdits.push({ matches: requestMatcher(option(options, 'propsToMatch') ?? '*'), edit: prunedText(pruner(paths, needed)) });
        patchFetch();
    },
    'json-prune-xhr-response'(paths, needed, ...options) {
        xhrEdits.push({ matches: requestMatcher(option(options, 'propsToMatch') ?? '*'), edit: prunedText(pruner(paths, needed)) });
        patchXHR();
    },
    'trusted-replace-fetch-response'(pattern, replacement = '', request = '*') {
        fetchEdits.push({ matches: requestMatcher(request), edit: replacer(pattern, replacement) });
        patchFetch();
    },
    'trusted-replace-xhr-response'(pattern, replacement = '', request = '*') {
        xhrEdits.push({ matches: requestMatcher(request), edit: replacer(pattern, replacement) });
        patchXHR();
    },
    // A frame the page adds would give it back the functions changed here.
    'trusted-prevent-dom-bypass'(path, property) {
        if (path !== 'Node.prototype.appendChild' || !property) {
            return;
        }
        wrap(Node.prototype, 'appendChild', (target, self, args) => {
            const node = Reflect.apply(target, self, args);
            if (node instanceof HTMLIFrameElement && node.contentWindow) {
                try {
                    node.contentWindow[property] = window[property];
                } catch {
                    // Another website's.
                }
            }
            return node;
        });
    },
    'set-local-storage-item': (name, text) => store(localStorage, name, text),
    'set-session-storage-item': (name, text) => store(sessionStorage, name, text),
    'set-cookie'(name, value, path = '/') {
        if (/^(\d{1,5}|true|false|yes|no|y|n|ok|on|off|accept(ed)?|reject(ed)?|allow(ed)?|den(y|ied)|necessary|required|essential|dismiss(ed)?|hidden?|closed?|done)$/i.test(value)) {
            document.cookie = encodeURIComponent(name) + '=' + value + '; path=' + path;
        }
    },
    'remove-cookie'(pattern) {
        const matches = matcher(pattern);
        const remove = () => document.cookie.split(';').map((cookie) => cookie.split('=')[0].trim()).filter(matches).forEach((name) => {
            const end = '=; path=/; expires=Thu, 01 Jan 1970 00:00:00 GMT';
            document.cookie = name + end;
            location.hostname.split('.').forEach((_, index, labels) => {
                document.cookie = name + end + '; domain=' + labels.slice(index).join('.');
            });
        });
        remove();
        addEventListener('beforeunload', remove);
    },
    'remove-attr'(names, selector) {
        const list = names.split(/\s*\|\s*|\s+/).filter(Boolean);
        watch(selector || list.map((name) => '[' + CSS.escape(name) + ']').join(), (element) => list.forEach((name) => {
            if (element.hasAttribute(name)) {
                element.removeAttribute(name);
            }
        }));
    },
    'remove-class'(names, selector) {
        const list = names.split(/\s*\|\s*|\s+/).filter(Boolean);
        watch(selector || list.map((name) => '.' + CSS.escape(name)).join(), (element) => {
            if (list.some((name) => element.classList.contains(name))) {
                element.classList.remove(...list);
            }
        });
    },
    'set-attr'(selector, name, value = '') {
        if (/^(\d{0,5}|true|false)$/.test(value) && !/^on|^src|^href/i.test(name)) {
            watch(selector, (element) => element.getAttribute(name) !== value && element.setAttribute(name, value));
        }
    },
    'remove-node-text'(name, pattern) {
        const matches = matcher(pattern);
        watchTexts(name, (element) => {
            if (element.textContent && matches(element.textContent)) {
                element.textContent = '';
            }
        });
    },
    'replace-node-text'(name, pattern, replacement = '', ...options) {
        const replace = replacer(pattern, replacement);
        const condition = matcher(option(options, 'condition') ?? '');
        watchTexts(name, (element) => {
            const before = element.textContent;
            const after = condition(before) ? replace(before) : before;
            if (after !== before) {
                element.textContent = after;
            }
        });
    },
    'no-eval-if'(pattern) {
        const matches = matcher(pattern);
        wrap(window, 'eval', (target, self, args) => (matches(String(args[0])) ? undefined : Reflect.apply(target, self, args)));
    },
    nowebrtc() {
        const answer = new Proxy(nothing, { get: (_, name) => (name === 'then' ? undefined : answer), apply: () => answer });
        if (window.RTCPeerConnection) {
            window.RTCPeerConnection = new Proxy(window.RTCPeerConnection, { construct: () => answer });
        }
    },
};

for (const [name, ...args] of calls) {
    try {
        scriptlets[name]?.(...args);
    } catch {
        // The page goes on without this one.
    }
}
