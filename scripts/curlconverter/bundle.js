const esbuild = require("esbuild");
const path = require("path");

// curlconverter's shell/Parser.js wraps native tree-sitter, which cannot run in
// JavaScriptCore. Swap it for a shim backed by web-tree-sitter (wasm).
const swapParser = {
  name: "swap-parser",
  setup(build) {
    build.onResolve({ filter: /(^|\/)Parser\.js$/ }, (args) => {
      if (!args.importer.includes(`${path.sep}curlconverter${path.sep}`)) return undefined;
      return { path: path.join(__dirname, "shims/parser.js") };
    });
  },
};

esbuild
  .build({
    entryPoints: [path.join(__dirname, "entry.js")],
    bundle: true,
    minify: true,
    format: "iife",
    globalName: "CurlConverter",
    platform: "neutral",
    target: "es2020",
    mainFields: ["module", "main"],
    loader: { ".wasm": "binary" },
    alias: {
      fs: path.join(__dirname, "shims/empty.js"),
      path: path.join(__dirname, "shims/empty.js"),
    },
    plugins: [swapParser],
    outfile: path.join(__dirname, "../../Reqeast/Resources/curlconverter.bundle.js"),
  })
  .then(() => {
    console.log("curlconverter bundle created successfully");
  })
  .catch((err) => {
    console.error("Bundle failed:", err);
    process.exit(1);
  });
