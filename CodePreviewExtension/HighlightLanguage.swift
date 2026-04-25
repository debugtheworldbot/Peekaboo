import Foundation

enum HighlightLanguage {

    static func detect(from url: URL) -> String {
        let ext = url.pathExtension.lowercased()
        if !ext.isEmpty, let mapped = extensionMap[ext] {
            return mapped
        }

        let name = url.lastPathComponent.lowercased()
        if let mapped = filenameMap[name] {
            return mapped
        }

        return "plaintext"
    }

    private static let extensionMap: [String: String] = [
        // Swift / Apple
        "swift": "swift",
        "m": "objectivec",
        "mm": "objectivec",
        "h": "objectivec",
        "hpp": "cpp",
        "hxx": "cpp",
        "hh": "cpp",

        // C family
        "c": "c",
        "cpp": "cpp",
        "cc": "cpp",
        "cxx": "cpp",
        "cs": "csharp",

        // Web
        "js": "javascript",
        "mjs": "javascript",
        "cjs": "javascript",
        "jsx": "javascript",
        "ts": "typescript",
        "tsx": "typescript",
        "html": "xml",
        "htm": "xml",
        "xml": "xml",
        "svg": "xml",
        "css": "css",
        "scss": "scss",
        "less": "less",
        "vue": "xml",

        // JVM
        "java": "java",
        "kt": "kotlin",
        "kts": "kotlin",
        "scala": "scala",
        "groovy": "groovy",
        "gradle": "groovy",

        // Scripting
        "py": "python",
        "pyw": "python",
        "rb": "ruby",
        "php": "php",
        "pl": "perl",
        "lua": "lua",
        "r": "r",

        // Systems
        "go": "go",
        "rs": "rust",
        "zig": "zig",

        // Shell
        "sh": "bash",
        "bash": "bash",
        "zsh": "bash",
        "fish": "bash",
        "ps1": "powershell",
        "bat": "dos",
        "cmd": "dos",

        // Config / data
        "json": "json",
        "yaml": "yaml",
        "yml": "yaml",
        "toml": "ini",
        "ini": "ini",
        "conf": "ini",
        "plist": "xml",
        "env": "bash",

        // Markup
        "md": "markdown",
        "markdown": "markdown",
        "tex": "latex",
        "rst": "plaintext",

        // SQL / DB
        "sql": "sql",

        // Misc
        "dockerfile": "dockerfile",
        "makefile": "makefile",
        "mk": "makefile",
        "diff": "diff",
        "patch": "diff",
        "graphql": "graphql",
        "gql": "graphql",
        "proto": "protobuf",
        "dart": "dart",
        "ex": "elixir",
        "exs": "elixir",
        "erl": "erlang",
        "hrl": "erlang",
        "elm": "elm",
        "clj": "clojure",
        "cljs": "clojure",
        "hs": "haskell",
        "ml": "ocaml",
        "fs": "fsharp",
        "vim": "vim",
    ]

    private static let filenameMap: [String: String] = [
        "dockerfile": "dockerfile",
        "makefile": "makefile",
        "gnumakefile": "makefile",
        "cmakelists.txt": "cmake",
        "podfile": "ruby",
        "gemfile": "ruby",
        "rakefile": "ruby",
        "package.json": "json",
        ".bashrc": "bash",
        ".zshrc": "bash",
        ".gitignore": "bash",
        ".gitconfig": "ini",
    ]
}
