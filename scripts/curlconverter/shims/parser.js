// Replaces curlconverter's shell/Parser.js. The package only ships a native
// tree-sitter parser (Node) and a browser parser that needs top-level await and
// fetch. JavaScriptCore has neither, so the host calls init() with the wasm
// binaries and waits for the returned promise before parsing.
import Parser from "web-tree-sitter";

let realParser = null;

export async function initParser(coreWasm, bashWasm) {
  await Parser.init({ wasmBinary: coreWasm });
  const bash = await Parser.Language.load(bashWasm);
  const parser = new Parser();
  parser.setLanguage(bash);
  realParser = parser;
}

export default {
  parse(input) {
    if (realParser === null) {
      throw new Error("curlconverter parser is not initialized");
    }
    return realParser.parse(input);
  },
};
