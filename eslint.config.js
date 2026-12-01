"use strict"

const js = require("@eslint/js")

const common = {
    ...js.configs.recommended,
    languageOptions: {
        ecmaVersion: 2022,
        sourceType: "commonjs",
        globals: {
            console: "readonly",
            global: "readonly",
            module: "writable",
            process: "readonly",
            require: "readonly",
        },
    },
}

module.exports = [
    { ignores: ["build/**", ".clickable/**", "node_modules/**"] },
    {
        ...common,
        files: ["qml/core/**/*.js"],
        languageOptions: {
            ...common.languageOptions,
            // QML's JS engine runs these files; XMLHttpRequest is provided by Qt.
            globals: { ...common.languageOptions.globals, XMLHttpRequest: "readonly" },
        },
        rules: {
            ...common.rules,
            // Catch bindings are deliberately unused in request error paths.
            "no-unused-vars": ["error", { caughtErrors: "none" }],
            // The input validation regexes spell out escapes and control ranges.
            "no-control-regex": "off",
            "no-useless-escape": "off",
        },
    },
    {
        ...common,
        files: ["tests/**/*.js"],
        rules: {
            ...common.rules,
            // Tests use bare assertions; unused helpers are fine while iterating.
            "no-unused-vars": ["error", { argsIgnorePattern: "^_" }],
        },
    },
    {
        files: ["eslint.config.js"],
        ...common,
    },
]
