#!/usr/bin/env python3
"""Comprehensive offline verification for StandPulse Xcode project, Swift sources, audio assets, and HTML simulator."""

import json
import os
import plistlib
import re
import subprocess
import tempfile
import wave
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SIMULATOR_HTML = Path(
    "/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/1527f60d-f448-48e2-b54b-e50dfc634cf5/standpulse_simulator.html"
)


def assert_true(cond, msg):
    if not cond:
        raise AssertionError(msg)


def verify_wav_files():
    expected = [
        ROOT / "StandPulseWatch" / "Resources" / "stand_reminder.wav",
        ROOT / "StandPulseWatch" / "Resources" / "stand_complete.wav",
        ROOT / "StandPulseiOS" / "Resources" / "stand_reminder.wav",
        ROOT / "StandPulseiOS" / "Resources" / "stand_complete.wav",
    ]
    for path in expected:
        assert_true(path.exists(), f"Missing WAV: {path}")
        with wave.open(str(path), "rb") as wf:
            assert_true(wf.getnchannels() == 1, f"{path}: expected mono")
            assert_true(wf.getsampwidth() == 2, f"{path}: expected 16-bit")
            assert_true(wf.getframerate() == 44100, f"{path}: expected 44100 Hz")
            assert_true(wf.getnframes() > 20000, f"{path}: unexpected short frame count {wf.getnframes()}")
    print(f"[PASS] Verified {len(expected)} WAV audio files.")


def verify_plists_and_json():
    plists = list(ROOT.rglob("*.plist")) + list(ROOT.rglob("*.entitlements"))
    for p in plists:
        with open(p, "rb") as f:
            data = plistlib.load(f)
        assert_true(isinstance(data, dict), f"Invalid plist dict: {p}")

    watch_info = plistlib.loads((ROOT / "StandPulseWatch" / "Info.plist").read_bytes())
    assert_true(watch_info.get("WKApplication") is True, "Watch Info.plist missing WKApplication = true")
    assert_true("alarm" in watch_info.get("WKBackgroundModes", []), "Watch Info.plist missing WKBackgroundModes alarm")
    assert_true(bool(watch_info.get("NSMotionUsageDescription")), "Watch Info.plist missing NSMotionUsageDescription")

    for js in ROOT.rglob("Contents.json"):
        json.loads(js.read_text(encoding="utf-8"))

    schemes = list((ROOT / "StandPulse.xcodeproj" / "xcshareddata" / "xcschemes").glob("*.xcscheme"))
    assert_true(len(schemes) == 3, f"Expected 3 schemes, found {len(schemes)}")
    for sc in schemes:
        ET.parse(sc)

    print(f"[PASS] Verified {len(plists)} plists/entitlements, asset JSONs, and {len(schemes)} Xcode schemes.")


def strip_swift_comments_and_strings(text: str):
    """Return text with comments and string literals neutralized for structural brace checks."""
    out = []
    i = 0
    n = len(text)
    in_line_comment = False
    block_comment_depth = 0
    in_string = False
    in_multiline_string = False

    while i < n:
        ch = text[i]
        nxt = text[i : i + 2]
        tri = text[i : i + 3]

        if in_line_comment:
            if ch == "\n":
                in_line_comment = False
                out.append("\n")
            i += 1
            continue

        if block_comment_depth > 0:
            if nxt == "/*":
                block_comment_depth += 1
                i += 2
            elif nxt == "*/":
                block_comment_depth -= 1
                i += 2
            else:
                if ch == "\n":
                    out.append("\n")
                i += 1
            continue

        if in_multiline_string:
            if tri == '"""':
                in_multiline_string = False
                i += 3
            elif ch == "\\":
                i += 2
            else:
                if ch == "\n":
                    out.append("\n")
                i += 1
            continue

        if in_string:
            if ch == "\\":
                i += 2
            elif ch == '"':
                in_string = False
                i += 1
            else:
                assert_true(ch != "\n", "Unterminated single-line Swift string literal")
                i += 1
            continue

        if nxt == "//":
            in_line_comment = True
            i += 2
        elif nxt == "/*":
            block_comment_depth = 1
            i += 2
        elif tri == '"""':
            in_multiline_string = True
            i += 3
        elif ch == '"':
            in_string = True
            i += 1
        else:
            out.append(ch)
            i += 1

    assert_true(block_comment_depth == 0, "Unclosed block comment")
    assert_true(not in_string and not in_multiline_string, "Unclosed string literal")
    return "".join(out)


def verify_swift_files():
    swift_files = sorted(ROOT.rglob("*.swift"))
    assert_true(len(swift_files) >= 25, f"Expected >=25 Swift files, found {len(swift_files)}")

    for path in swift_files:
        rel = path.relative_to(ROOT).as_posix()
        text = path.read_text(encoding="utf-8")

        assert_true("TODO" not in text and "FIXME" not in text, f"Found placeholder marker in {rel}")

        cleaned = strip_swift_comments_and_strings(text)
        # Check balanced delimiters
        stack = []
        pairs = {"}": "{", ")": "(", "]": "["}
        for idx, ch in enumerate(cleaned):
            if ch in "{([":
                stack.append(ch)
            elif ch in "})]":
                assert_true(stack and stack[-1] == pairs[ch], f"Unbalanced {ch} in {rel} at stripped index {idx}")
                stack.pop()
        assert_true(not stack, f"Unclosed delimiters {stack} in {rel}")

        # Check platform isolation imports
        if rel.startswith("Shared/"):
            assert_true("import WatchKit" not in text, f"Shared file {rel} must not import WatchKit")
            assert_true("import UIKit" not in text, f"Shared file {rel} must not import UIKit")
        elif rel.startswith("StandPulseWatch/") or rel.startswith("StandPulseWatchWidgets/"):
            assert_true("import UIKit" not in text, f"Watch file {rel} must not import UIKit")
        elif rel.startswith("StandPulseiOS/"):
            assert_true("import WatchKit" not in text, f"iOS file {rel} must not import WatchKit")

    print(f"[PASS] Verified {len(swift_files)} Swift files (balanced syntax, no placeholders, strict platform imports).")


def verify_pbxproj():
    pbx_path = ROOT / "StandPulse.xcodeproj" / "project.pbxproj"
    text = pbx_path.read_text(encoding="utf-8")

    # Verify balanced delimiters outside comments/strings
    brace = 0
    paren = 0
    in_str = False
    i = 0
    while i < len(text):
        if text[i : i + 2] == "/*" and not in_str:
            end = text.find("*/", i + 2)
            assert_true(end != -1, "Unclosed pbxproj comment")
            i = end + 2
            continue
        if text[i] == '"' and (i == 0 or text[i - 1] != "\\"):
            in_str = not in_str
        elif not in_str:
            if text[i] == "{":
                brace += 1
            elif text[i] == "}":
                brace -= 1
            elif text[i] == "(":
                paren += 1
            elif text[i] == ")":
                paren -= 1
            assert_true(brace >= 0 and paren >= 0, "Negative delimiter balance in pbxproj")
        i += 1
    assert_true(brace == 0 and paren == 0 and not in_str, "Unbalanced pbxproj structure")

    # Verify every 24-hex object reference resolves to a defined object
    defined_ids = set(re.findall(r"^\t\t([0-9A-F]{24})\b", text, flags=re.MULTILINE))
    referenced_ids = set(re.findall(r"\b([0-9A-F]{24})\b", text))
    missing = referenced_ids - defined_ids
    assert_true(not missing, f"Dangling pbxproj object IDs: {missing}")

    # Verify all Swift files on disk appear in pbxproj
    for sf in ROOT.rglob("*.swift"):
        assert_true(sf.name in text, f"Swift file {sf.name} not referenced in project.pbxproj")

    # Verify project.yml exists and references existing dirs
    yml_text = (ROOT / "project.yml").read_text(encoding="utf-8")
    for folder in ("Shared", "StandPulseiOS", "StandPulseWatch", "StandPulseWatchWidgets", "StandPulseTests"):
        assert_true(folder in yml_text, f"{folder} missing in project.yml")

    print(f"[PASS] Verified StandPulse.xcodeproj ({len(defined_ids)} objects, zero dangling IDs, all Swift files included).")


def verify_simulator_html():
    assert_true(SIMULATOR_HTML.exists(), f"Simulator HTML missing: {SIMULATOR_HTML}")
    html = SIMULATOR_HTML.read_text(encoding="utf-8")
    assert_true("https://www.gstatic.com/antigravity/web/dev/tailwindcss.min.js" in html, "Missing allowlisted Tailwind CDN")
    assert_true("--vscode-" not in html and "--app-" not in html, "Forbidden host internal variable token in simulator")
    assert_true(":root" not in html, "Forbidden :root override in simulator")

    scripts = re.findall(r"<script(?![^>]*src=)[^>]*>(.*?)</script>", html, flags=re.DOTALL)
    assert_true(len(scripts) == 1, f"Expected 1 inline script block, found {len(scripts)}")

    with tempfile.NamedTemporaryFile("w", suffix=".js", delete=False) as tf:
        tf.write(scripts[0])
        tmp_js = tf.name
    try:
        res = subprocess.run(["node", "--check", tmp_js], capture_output=True, text=True)
        assert_true(res.returncode == 0, f"node --check failed:\n{res.stderr}")
    finally:
        os.unlink(tmp_js)

    print("[PASS] Verified standpulse_simulator.html syntax (node --check) and generative_ui compliance.")


def main():
    verify_wav_files()
    verify_plists_and_json()
    verify_swift_files()
    verify_pbxproj()
    verify_simulator_html()
    print("\nALL VERIFICATION CHECKS PASSED.")


if __name__ == "__main__":
    main()
