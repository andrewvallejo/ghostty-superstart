"""Print a VS Code settings.json with any missing Ghostty Superstart settings added.

Usage: python3 merge-vscode-settings.py <our settings> <existing settings.json>

Settings that already exist are never changed, and existing comments and
formatting are kept. Exits with an error, printing nothing, if either file
can't be understood.
"""
import json
import re
import sys

# VS Code allows comments and trailing commas in settings.json; plain JSON doesn't.
# Matching strings first means a "//" inside one (like a URL) isn't seen as a comment.
STRING = r'"(?:\\.|[^"\\])*"'
COMMENT = r"//[^\r\n]*|/\*.*?\*/"
TRAILING_COMMA = r",(?=\s*[}\]])"


def blank_out(pattern, text):
    """Replace matches outside strings with spaces, so positions don't shift."""
    return re.sub(
        f"{STRING}|(?P<blank>{pattern})",
        lambda m: " " * len(m[0]) if m["blank"] else m[0],
        text,
        flags=re.DOTALL,
    )


def read_settings(path):
    """Return the file's text, its text without comments, and its settings."""
    with open(path, encoding="utf-8", newline="") as file:
        text = file.read()
    no_comments = blank_out(COMMENT, text)
    try:
        settings = json.loads(blank_out(TRAILING_COMMA, no_comments))
    except ValueError as error:
        sys.exit(f"Could not read {path}: {error}")
    if not isinstance(settings, dict):
        sys.exit(f"Could not read {path}: expected a {{ ... }} object")
    return text, no_comments, settings


_, _, ours = read_settings(sys.argv[1])
text, no_comments, existing = read_settings(sys.argv[2])

for key in ours:
    if key in existing and existing[key] != ours[key]:
        print(f"Keeping your existing {key}", file=sys.stderr)

missing = {key: value for key, value in ours.items() if key not in existing}
if missing:
    # Add the new settings just before the final brace, with a comma after the
    # last existing setting if it needs one.
    brace = no_comments.rindex("}")
    last = len(no_comments[:brace].rstrip())
    comma = "" if no_comments[last - 1] in "{," else ","
    added = json.dumps(missing, indent=2, ensure_ascii=False)[2:-2]
    text = f"{text[:last]}{comma}{text[last:brace].rstrip()}\n{added}\n{text[brace:]}"

sys.stdout.buffer.write(text.encode("utf-8"))
