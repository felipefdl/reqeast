// Polyfills for a bare JavaScriptCore JSContext.
//
// TextEncoder: curlconverter instantiates one at load time. UTF-8 encoding
// only; lone surrogates become U+FFFD.
if (typeof globalThis.TextEncoder === "undefined") {
  globalThis.TextEncoder = class TextEncoder {
    get encoding() {
      return "utf-8";
    }

    encode(input = "") {
      const bytes = [];
      for (const ch of String(input)) {
        let cp = ch.codePointAt(0);
        if (cp >= 0xd800 && cp <= 0xdfff) cp = 0xfffd;
        if (cp < 0x80) {
          bytes.push(cp);
        } else if (cp < 0x800) {
          bytes.push(0xc0 | (cp >> 6), 0x80 | (cp & 0x3f));
        } else if (cp < 0x10000) {
          bytes.push(0xe0 | (cp >> 12), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f));
        } else {
          bytes.push(0xf0 | (cp >> 18), 0x80 | ((cp >> 12) & 0x3f), 0x80 | ((cp >> 6) & 0x3f), 0x80 | (cp & 0x3f));
        }
      }
      return new Uint8Array(bytes);
    }
  };
}

// JSContext resolves WebAssembly.instantiate on a run loop task, so the host would
// have to spin a run loop to finish initialization. Compile synchronously
// instead: the returned promise is already settled and resolves within the same
// evaluateScript call.
if (typeof WebAssembly !== "undefined") {
  WebAssembly.instantiate = function (source, imports) {
    try {
      if (source instanceof WebAssembly.Module) {
        return Promise.resolve(new WebAssembly.Instance(source, imports));
      }
      const module = new WebAssembly.Module(source);
      return Promise.resolve({ module, instance: new WebAssembly.Instance(module, imports) });
    } catch (error) {
      return Promise.reject(error);
    }
  };
}
