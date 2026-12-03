"""Puts the uploaded pictures on the plan issues, between the design-pictures markers.
   python3 place_pics.py urls.txt
urls.txt has one line per picture: `<NNN>-<File>.png <https://github.com/user-attachments/assets/...>`.
NNN is the issue number. A second picture for the same issue is added under the first.
"""
import collections
import json
import pathlib
import re
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import pages as P  # noqa: E402

REPO = "mishka-group/mishka_commerce"
NAME = {P.PAGE_NO[p[0]]: p[1] for p in P.PAGES}
NAME[P.DESIGN] = "How the pages connect"
MARK = re.compile(r"<!-- design-pictures:start -->.*?<!-- design-pictures:end -->", re.S)


def gh(*a, inp=None):
    r = subprocess.run(["gh", *a], capture_output=True, text=True, input=inp, cwd="/tmp")
    if r.returncode:
        sys.exit("gh %s\n%s" % (" ".join(a[:4]), r.stderr))
    return r.stdout.strip()


def main(path):
    assert gh("repo", "view", REPO, "--json", "isPrivate", "-q", ".isPrivate") == "true", "the repo is not private"
    pics = collections.OrderedDict()
    for line in pathlib.Path(path).read_text().split("\n"):
        if not line.strip():
            continue
        name, url = line.split()
        assert re.fullmatch(r"https://github\.com/user-attachments/assets/[0-9a-f-]{36}", url), line
        pics.setdefault(int(name[:3]), []).append(url)
    for n, urls in pics.items():
        body = json.loads(gh("issue", "view", str(n), "-R", REPO, "--json", "body"))["body"]
        assert MARK.search(body), "no markers on #%d" % n
        imgs = "\n\n".join('<img width="1440" alt="%s" src="%s" />' % (NAME[n], u) for u in urls)
        block = "<!-- design-pictures:start -->\n## The design\n\n%s\n<!-- design-pictures:end -->" % imgs
        gh("issue", "edit", str(n), "-R", REPO, "-F", "-", inp=MARK.sub(lambda _: block, body))
        print("pictures on", n, len(urls))
        time.sleep(0.8)


if __name__ == "__main__":
    main(sys.argv[1])
