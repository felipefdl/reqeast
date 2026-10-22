import "./shims/jsc-polyfills.js";
import { initParser } from "./shims/parser.js";
import coreWasm from "web-tree-sitter/tree-sitter.wasm";
import bashWasm from "curlconverter/dist/tree-sitter-bash.wasm";
// Only import the JSON generator to avoid pulling in the other code generators
import { supportedArgs, _toJsonObject } from "curlconverter/dist/src/generators/json.js";
import { parse, getFirst } from "curlconverter/dist/src/parse.js";

// Resolves once the tree-sitter wasm runtime and bash grammar are ready.
export function init() {
  return initParser(coreWasm, bashWasm);
}

// curlconverter's JSON `data` is a guess: a parsed object for JSON or form
// content types, or a string. Hand the host the verbatim body as `body` instead
// and keep `data` for multipart text fields only.
export function toJsonString(curlCommand) {
  const requests = parse(curlCommand, supportedArgs);
  const json = _toJsonObject(requests);
  const request = getFirst(requests, []);
  if (request.data) {
    json.body = request.data.toString();
    delete json.data;
  }
  return JSON.stringify(json);
}
