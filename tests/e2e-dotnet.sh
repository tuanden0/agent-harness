#!/bin/sh
# .NET stack gates on fixtures/dotnet-sample in a temp dir. Kit gates are in tests/e2e.sh.
root=$(cd "$(dirname "$0")/.." && pwd)
stack=dotnet
. "$root/tests/lib.sh"

cs() { printf '%b' "$2" > "$r/$1"; }  # cs <path> <C# source>
want="BOUNDARY: features/Auth references features/Billing"

setup
expect "clean repo" ok "check: ok"

setup; dotnet add "$r/features/Auth/Auth.csproj" reference "$r/features/Billing/Billing.csproj" >/dev/null
expect "feature project references another feature" fail "$want"

setup; dotnet add "$r/features/Auth.Tests/Auth.Tests.csproj" reference "$r/features/Billing/Billing.csproj" >/dev/null
expect "test project references another feature" fail "$want"

setup; printf '<Project>\n  <ItemGroup Condition="%s">\n    <ProjectReference Include="$(MSBuildThisFileDirectory)features/Billing/Billing.csproj" />\n  </ItemGroup>\n</Project>\n' "'\$(MSBuildProjectName)' == 'Auth'" > "$r/Directory.Build.props"
expect "reference injected by Directory.Build.props" fail "$want"

setup; sed -i 's#<ProjectReference Include="..\\..\\internal\\Text\\Text.csproj" />#&<ProjectReference Include="$(MSBuildProjectDirectory)\\..\\Billing\\Billing.csproj" />#' "$r/features/Auth/Auth.csproj"
expect "reference through an MSBuild property" fail "$want"

plain=$r; r="$work/uni Ж+&'/repo"  # MSBuild's JSON escapes these characters
setup; (cd "$r" && dotnet add features/Auth/Auth.csproj reference features/Billing/Billing.csproj >/dev/null)
expect "repo path with non-ASCII and + & ' characters" fail "$want"
r=$plain

setup; dotnet add "$r/internal/Text/Text.csproj" reference "$r/features/Billing/Billing.csproj" >/dev/null
expect "internal references a feature" fail "BOUNDARY: internal references features/Billing"

setup; sed -i 's#<ProjectReference Include="..\\..\\internal\\Text\\Text.csproj" />#&<ProjectReference Include="..\\..\\Features\\Billing\\Billing.csproj" />#' "$r/features/Auth/Auth.csproj"
expect "reference with different letter case" fail "$want"

setup; sed -i 's#<ProjectReference Include="..\\..\\internal\\Text\\Text.csproj" />#&<Compile Include="..\\Billing\\Invoice.cs" Link="Invoice.cs" />#' "$r/features/Auth/Auth.csproj"
expect "linked source file from another feature" fail "$want"

setup; cp -r "$r/features/Auth.Tests" "$r/features/Auth.IntegrationTests" && mv "$r/features/Auth.IntegrationTests/Auth.Tests.csproj" "$r/features/Auth.IntegrationTests/Auth.IntegrationTests.csproj" && sed -i 's/namespace Auth.Tests/namespace Auth.IntegrationTests/' "$r/features/Auth.IntegrationTests/CredentialsTests.cs" && dotnet sln "$r/Sample.sln" add "$r/features/Auth.IntegrationTests/Auth.IntegrationTests.csproj" >/dev/null
expect "Auth.IntegrationTests references its own feature" ok "check: ok"

setup; cp -r "$r/features/Billing" "$r/features/Extra" && mv "$r/features/Extra/Billing.csproj" "$r/features/Extra/Extra.csproj"
expect "project missing from the solution" fail "SLN: features/Extra/Extra.csproj is not in"

setup; cp "$r/Sample.sln" "$r/Other.sln"
expect "two solutions at the root" fail "STACK: need exactly one .sln or .slnx"

setup; cs features/Auth/Leak.cs 'namespace Auth;\n\npublic static class Leak\n{\n    public static int T() => Billing.Invoice.Total([1]);\n}\n'
expect "feature uses another feature without a reference (compiler refuses)" fail "error CS0103"

setup; cs features/Billing/Warn.cs 'namespace Billing;\n\npublic static class Warn\n{\n    public static void M()\n    {\n        int x;\n    }\n}\n'
expect "compiler warning" fail "CS0168"

setup; cs features/Billing/Ugly.cs 'namespace Billing;\n\npublic static class Ugly\n{\n        public static int A => 1;\n}\n'
expect "unformatted file" fail "FORMAT:"

setup; cs features/Billing/Note.cs 'namespace Billing;\n\npublic static class Note\n{\n    // Discount is not ready.\n    public static int Discount => 0;\n}\n'
expect "line comment in a feature" fail "COMMENT: features/Billing/Note.cs:5: // Discount is not ready."

setup; cs internal/Text/Doc.cs 'namespace Text;\n\n/// <summary>Trim keeps tabs.</summary>\npublic static class Doc\n{\n    public static bool Tabs => true;\n}\n'
expect "XML doc comment in internal" fail "COMMENT: internal/Text/Doc.cs:3: /// <summary>"

setup; cs features/Billing/Block.cs 'namespace Billing;\n\npublic static class Block\n{\n    /* tabs\n       kept */\n    public static bool Tabs => true;\n}\n'
expect "multi-line block comment" fail "COMMENT: features/Billing/Block.cs:5: /* tabs"

setup; cs features/Billing/Warn.cs 'namespace Billing;\n\npublic static class Warn\n{\n    public static void M()\n    {\n#pragma warning disable CS0168\n        int x;\n    }\n}\n'
expect "#pragma warning disable" fail "SUPPRESS: features/Billing/Warn.cs:7"

setup; cat > "$r/features/Billing/Strs.cs" <<'EOF'
namespace Billing;

public static class Strs
{
    public const string Url = "http://x/*y*/";
    public const string Escaped = "a\" // still a string";
    public const string Verbatim = @"C:\dir\"" // still a string";
    public const string Raw = """
        // not a comment
        """;
    public const char Quote = '"';
    public const string AfterChar = "//";
    public static string Interp(int n) => $"{n} // text";
    public static string Nested(string s) => $"{s.Replace("\"", "'")} // not a comment";
    public static string Holes(int n) => $@"{n switch { 1 => "a", _ => "b" }} {{ // }}";
    public static string RawHole(int n) => $$"""{"x": {{n}}} // text""";
    public const string Words = "x! dynamic";
    public static bool Not(bool x) { return !x; }
    public static bool Differ(int a) => a != 1;
}
EOF
expect "comment-like strings, verbatim, raw, char and interpolated" ok "check: ok"

setup; cat > "$r/features/Billing/Hidden.cs" <<'EOF'
namespace Billing;

public static class Hidden
{
    public static string M(string s) => $"{s.Replace("\"", "'")}"; // hidden
}
EOF
expect "comment after a string nested in an interpolation hole" fail "COMMENT: features/Billing/Hidden.cs:5: // hidden"

setup; printf '\357\273\277#pragma warning disable CS0168\nnamespace Billing;\n\npublic static class Bom\n{\n}\n' > "$r/features/Billing/Bom.cs"
expect "#pragma on line 1 of a file with a BOM" fail "SUPPRESS: features/Billing/Bom.cs:1"

setup; cs features/Billing/Lic.cs '// Copyright 2026 Example Inc.\n// Licensed under the MIT License.\n\nnamespace Billing;\n\npublic static class Lic\n{\n    public static bool Licensed => true;\n}\n'
expect "license header" ok "check: ok"

setup; cs features/Billing/Head.cs '// Licensed under the MIT License.\n\nnamespace Billing;\n\npublic static class Head\n{\n}\n'
expect "header without a license marker" fail "COMMENT: features/Billing/Head.cs:1"

setup; cs features/Billing/Bang.cs 'namespace Billing;\n\npublic static class Bang\n{\n    public static string S(string? s) => s!;\n    public static bool Ok(bool a, int b) => !a && b != 1;\n}\n'
expect "null-forgiving !" fail "HATCH: features/Billing/Bang.cs:5"

setup; cs features/Billing/Dyn.cs 'namespace Billing;\n\npublic static class Dyn\n{\n    public static int N(dynamic d) => d.Count;\n}\n'
expect "dynamic" fail "HATCH: features/Billing/Dyn.cs:5"

setup; cs features/Billing/Dyn2.cs 'namespace Billing;\n\npublic static class Dyn2\n{\n    public static object A(object o) => o as dynamic;\n    public static System.Func<dynamic, int>? F;\n}\n'
expect "dynamic before ; and ," fail "HATCH: features/Billing/Dyn2.cs:5"

setup; cs features/Billing/OnlyHeader.cs '// Copyright 2026 Example Inc.\n'
expect "file holding only a license line, no blank after it" fail "COMMENT: features/Billing/OnlyHeader.cs:1"

setup; cs features/Billing/Off.cs '#nullable disable\nnamespace Billing;\n\npublic static class Off\n{\n}\n'
expect "#nullable disable" fail "HATCH: features/Billing/Off.cs:1"

setup; sed -i 's#<Nullable>enable</Nullable>##' "$r/features/Billing/Billing.csproj"
expect "project without Nullable enable" fail "HATCH: features/Billing/Billing.csproj has Nullable"

setup; cs features/Billing/RawBang.cs 'namespace Billing;\n\npublic static class RawBang\n{\n    public static string R(string? s) => $"""{s!}""";\n}\n'
expect "! inside a raw interpolated hole" fail "HATCH: features/Billing/RawBang.cs:5"

setup; cs features/Billing/Lic2.cs '// Copyright 2026 Example Inc.\n// Why this file exists.\nnamespace Billing;\n\npublic static class Lic2\n{\n}\n'
expect "license comment attached to code" fail "COMMENT: features/Billing/Lic2.cs:1"

setup; sed -i 's#<Nullable>enable</Nullable>#<Nullable>Enable</Nullable>#' "$r/features/Billing/Billing.csproj"
expect "Nullable Enable (any case)" ok "check: ok"

setup; cs features/Billing/Region.cs 'namespace Billing;\n\npublic static class Region\n{\n    #region Why this bypasses the rule\n    public static int A => 1;\n    #endregion\n}\n'
expect "#region text" fail "COMMENT: features/Billing/Region.cs:5"

setup
expect_missing "STACK: dotnet not found" dotnet

finish
