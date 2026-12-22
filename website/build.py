#!/usr/bin/env python3
"""Builds kabshare.com into website/_site (no packages needed): python3 website/build.py

Pages are the .html files here, put inside one layout. The privacy policy and the terms come
from app/assets/legal/, the same files the app shows, so the two can't say different things.
"""
import html, pathlib, re, shutil

HERE = pathlib.Path(__file__).parent
ROOT = HERE.parent
OUT = HERE / "_site"

LAYOUT = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{description}">
<link rel="icon" href="icon.png">
<link rel="stylesheet" href="style.css">
</head>
<body>
<header><a class="logo" href="index.html">KAB</a>
<nav><a href="privacy.html">Privacy</a><a href="terms.html">Terms</a><a href="delete-account.html">Delete account</a></nav></header>
{body}
<footer><a href="privacy.html">Privacy policy</a><a href="terms.html">Terms of use</a><a href="delete-account.html">Delete your account</a><a href="mailto:support@kabshare.com">support@kabshare.com</a></footer>
</body>
</html>
"""


def inline(text):
    text = html.escape(text, quote=False)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    return re.sub(r"[\w.+-]+@[\w-]+\.[\w.]*\w", lambda m: f'<a href="mailto:{m[0]}">{m[0]}</a>', text)


def markdown(source):
    """Only what the legal documents use: # and ## headings, "- " bullets, **bold**, paragraphs."""
    out, in_list = [], False
    for line in source.splitlines():
        line = line.strip()
        if in_list and not line.startswith("- "):
            out.append("</ul>")
            in_list = False
        if line.startswith("- "):
            if not in_list:
                out.append("<ul>")
                in_list = True
            out.append(f"<li>{inline(line[2:])}</li>")
        elif line.startswith("## "):
            out.append(f"<h2>{inline(line[3:])}</h2>")
        elif line.startswith("# "):
            out.append(f"<h1>{inline(line[2:])}</h1>")
        elif line:
            out.append(f"<p>{inline(line)}</p>")
    if in_list:
        out.append("</ul>")
    return "<main>\n" + "\n".join(out) + "\n</main>"


def page(name, title, description, body):
    (OUT / name).write_text(LAYOUT.format(title=title, description=description, body=body), encoding="utf-8")


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    (OUT / "fonts").mkdir(parents=True)
    for name in ("index", "delete-account"):
        source = (HERE / f"{name}.html").read_text(encoding="utf-8")
        head = dict(re.findall(r"<!-- (title|description): (.*?) -->\n", source))
        page(f"{name}.html", head["title"], head["description"], re.sub(r"<!-- .*? -->\n", "", source))
    for name, file, title in (("privacy", "privacy-policy.md", "KAB privacy policy"),
                              ("terms", "terms-of-use.md", "KAB terms of use")):
        text = (ROOT / "app/assets/legal" / file).read_text(encoding="utf-8")
        page(f"{name}.html", title, title, markdown(text))
    shutil.copy(HERE / "style.css", OUT)
    shutil.copy(ROOT / "app/ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png", OUT / "icon.png")
    for font in (ROOT / "app/assets/fonts").iterdir():  # the fonts and their licences
        if font.suffix in (".ttf", ".txt"):
            shutil.copy(font, OUT / "fonts")
    print("Built", ", ".join(sorted(p.name for p in OUT.glob("*.html"))))


main()
