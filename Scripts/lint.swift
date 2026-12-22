#!/usr/bin/env swift
// Globe Time's zero-dependency Swift linter.
//
// Usage:
//   swift Scripts/lint.swift [--xcode] [paths...]
//
// Without paths it lints GlobeTime/, GlobeTimeTests/ and GlobeTimeUITests/.
// With --xcode, findings are printed in Xcode's "file:line: warning:" format so
// they appear inline in the editor during the Lint build phase.
// Exit status is 1 when any finding is reported (so `make lint` fails CI).

import Foundation

struct Finding: CustomStringConvertible {
    let file: String
    let line: Int
    let rule: String
    let message: String

    var description: String { "\(file):\(line): \(rule): \(message)" }
    var xcodeDescription: String { "\(file):\(line): warning: [\(rule)] \(message)" }
}

struct Rule {
    let name: String
    let check: (_ lines: [String], _ path: String) -> [(line: Int, message: String)]
}

let maxLineLength = 150
let maxFileLength = 600
let maxFunctionLength = 80

func isTestFile(_ path: String) -> Bool {
    path.contains("Tests/")
}

/// Strips string literals and comments so token rules do not fire inside them.
func codeOnly(_ line: String) -> String {
    var result = ""
    var inString = false
    var previous: Character = " "
    var iterator = line.makeIterator()
    while let character = iterator.next() {
        if inString {
            if character == "\"" && previous != "\\" { inString = false }
            previous = character
            continue
        }
        if character == "\"" {
            inString = true
            result.append(" ")
        } else if character == "/" && previous == "/" {
            result.removeLast()
            break
        } else {
            result.append(character)
        }
        previous = character
    }
    return result
}

let rules: [Rule] = [
    Rule(name: "line_length") { lines, _ in
        lines.enumerated().compactMap { index, line in
            line.count > maxLineLength ? (index + 1, "line is \(line.count) characters (max \(maxLineLength))") : nil
        }
    },
    Rule(name: "trailing_whitespace") { lines, _ in
        lines.enumerated().compactMap { index, line in
            (line.hasSuffix(" ") || line.hasSuffix("\t")) ? (index + 1, "trailing whitespace") : nil
        }
    },
    Rule(name: "tabs") { lines, _ in
        lines.enumerated().compactMap { index, line in
            line.contains("\t") ? (index + 1, "use spaces, not tabs") : nil
        }
    },
    Rule(name: "file_length") { lines, _ in
        lines.count > maxFileLength ? [(lines.count, "file has \(lines.count) lines (max \(maxFileLength))")] : []
    },
    Rule(name: "trailing_newline") { lines, _ in
        guard let last = lines.last else { return [] }
        return last.isEmpty ? [] : [(lines.count, "file should end with a single newline")]
    },
    Rule(name: "force_try") { lines, path in
        guard !isTestFile(path) else { return [] }
        return lines.enumerated().compactMap { index, line in
            codeOnly(line).range(of: #"\btry!"#, options: .regularExpression) != nil ? (index + 1, "avoid try! outside tests") : nil
        }
    },
    Rule(name: "force_cast") { lines, _ in
        lines.enumerated().compactMap { index, line in
            codeOnly(line).range(of: #"\bas!"#, options: .regularExpression) != nil ? (index + 1, "avoid as! force casts") : nil
        }
    },
    Rule(name: "force_unwrap") { lines, path in
        guard !isTestFile(path) else { return [] }
        return lines.enumerated().compactMap { index, line in
            let code = codeOnly(line)
            // identifier! followed by a delimiter, e.g. `value!.x`, `foo!)`, `bar! `
            let pattern = #"[A-Za-z0-9_\)\]]![\s\.\)\],;:]"#
            if let range = code.range(of: pattern, options: .regularExpression) {
                let snippet = code[range]
                if !snippet.contains("!=") {
                    return (index + 1, "avoid force unwrapping (\(snippet.trimmingCharacters(in: .whitespaces))); use if let / guard let")
                }
            }
            if code.range(of: #"[A-Za-z0-9_\)\]]!$"#, options: .regularExpression) != nil {
                return (index + 1, "avoid force unwrapping at end of line")
            }
            return nil
        }
    },
    Rule(name: "print_statement") { lines, path in
        guard !isTestFile(path) else { return [] }
        return lines.enumerated().compactMap { index, line in
            codeOnly(line).range(of: #"(^|[^\w.])print\("#, options: .regularExpression) != nil ? (index + 1, "remove debug print()") : nil
        }
    },
    Rule(name: "todo") { lines, _ in
        lines.enumerated().compactMap { index, line in
            line.range(of: #"\b(TODO|FIXME|XXX)\b"#, options: .regularExpression) != nil ? (index + 1, "resolve TODO/FIXME before shipping") : nil
        }
    },
    Rule(name: "function_length") { lines, _ in
        var findings: [(Int, String)] = []
        var depth = 0
        var functionStart: Int?
        var functionDepth = 0
        for (index, rawLine) in lines.enumerated() {
            let line = codeOnly(rawLine)
            if functionStart == nil, line.range(of: #"^\s*(?:[a-z]+\s+)*func\s"#, options: .regularExpression) != nil, line.contains("{") {
                functionStart = index + 1
                functionDepth = depth
            }
            depth += line.filter { $0 == "{" }.count
            depth -= line.filter { $0 == "}" }.count
            if let start = functionStart, depth <= functionDepth {
                let length = index + 1 - start
                if length > maxFunctionLength {
                    findings.append((start, "function body is \(length) lines (max \(maxFunctionLength)); split it up"))
                }
                functionStart = nil
            }
        }
        return findings
    },
    Rule(name: "hardcoded_color") { lines, path in
        // UI code should draw its colors from Palette so the pastel look stays consistent.
        guard !path.hasSuffix("Palette.swift"), !path.contains("/Globe/GlobeScene.swift"), !isTestFile(path) else { return [] }
        return lines.enumerated().compactMap { index, line in
            let code = codeOnly(line)
            if code.range(of: #"\b(UI)?Color\((red|hex|white):"#, options: .regularExpression) != nil {
                return (index + 1, "use Palette instead of hardcoded colors")
            }
            return nil
        }
    },
    Rule(name: "fixed_font") { lines, path in
        // Fixed point sizes ignore the reader's text size setting (Dynamic Type), which the App Store
        // Larger Text label promises. Typography.swift is the one place allowed to build them.
        guard !path.hasSuffix("Typography.swift"), !isTestFile(path) else { return [] }
        return lines.enumerated().compactMap { index, line in
            if codeOnly(line).range(of: #"\.system\(size:"#, options: .regularExpression) != nil {
                return (index + 1, "use .appFont or .scaledFont so text follows the text size setting")
            }
            return nil
        }
    },
    Rule(name: "low_contrast_coral") { lines, path in
        // Pastel coral is 2.2:1 on white: fine as a fill, too light for words, icons, or white button text.
        guard !isTestFile(path) else { return [] }
        return lines.enumerated().compactMap { index, line in
            let code = codeOnly(line)
            guard code.contains("Palette.coral.color") else { return nil }
            if code.range(of: #"foreground|tint\(|BubbleButtonStyle"#, options: .regularExpression) != nil {
                return (index + 1, "use Palette.coralDeep for words, icons, and buttons (Sufficient Contrast)")
            }
            return nil
        }
    },
    Rule(name: "empty_count") { lines, _ in
        lines.enumerated().compactMap { index, line in
            codeOnly(line).range(of: #"\.count\s*(==|!=|>)\s*0\b"#, options: .regularExpression) != nil ? (index + 1, "prefer isEmpty over comparing count to 0") : nil
        }
    },
    Rule(name: "implicit_main_actor_timer") { lines, _ in
        lines.enumerated().compactMap { index, line in
            codeOnly(line).contains("DispatchQueue.main.asyncAfter") ? (index + 1, "prefer Task.sleep / structured concurrency over asyncAfter") : nil
        }
    },
]

func swiftFiles(in roots: [String]) -> [String] {
    var files: [String] = []
    let manager = FileManager.default
    for root in roots {
        var isDirectory: ObjCBool = false
        guard manager.fileExists(atPath: root, isDirectory: &isDirectory) else { continue }
        if !isDirectory.boolValue {
            if root.hasSuffix(".swift") { files.append(root) }
            continue
        }
        guard let enumerator = manager.enumerator(atPath: root) else { continue }
        for case let relative as String in enumerator where relative.hasSuffix(".swift") {
            files.append((root as NSString).appendingPathComponent(relative))
        }
    }
    return files.sorted()
}

var arguments = Array(CommandLine.arguments.dropFirst())
let xcodeFormat = arguments.contains("--xcode")
arguments.removeAll { $0 == "--xcode" }
let roots = arguments.isEmpty ? ["GlobeTime", "GlobeTimeTests", "GlobeTimeUITests"] : arguments

var findings: [Finding] = []
let files = swiftFiles(in: roots)
for file in files {
    guard let contents = try? String(contentsOfFile: file, encoding: .utf8) else {
        findings.append(Finding(file: file, line: 1, rule: "unreadable", message: "could not read file as UTF-8"))
        continue
    }
    let lines = contents.components(separatedBy: "\n")
    for rule in rules {
        for hit in rule.check(lines, file) {
            findings.append(Finding(file: file, line: hit.line, rule: rule.name, message: hit.message))
        }
    }
}

for finding in findings {
    print(xcodeFormat ? finding.xcodeDescription : finding.description)
}
print("lint: \(files.count) file(s), \(findings.count) finding(s)")
exit(findings.isEmpty ? 0 : 1)
