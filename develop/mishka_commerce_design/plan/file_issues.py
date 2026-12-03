"""Files out/NNN-*.md as issues #NNN of the private plan repo, in order, and stops at the first number that does not match.
   python3 file_issues.py create     make the issues (resumes after the highest one that exists)
   python3 file_issues.py link       make stages, needs, research and design sub-issues of the plan, pages sub-issues of their stage
   python3 file_issues.py update N.. write the body of the draft again over issue N (after a draft changed)
"""
import json
import pathlib
import re
import subprocess
import sys
import time

sys.path.insert(0, str(pathlib.Path(__file__).parent))
import pages as P  # noqa: E402

REPO = "mishka-group/mishka_commerce"
OUT = pathlib.Path(__file__).parent / "out"
LABEL = {"plan": "plan", "research": "research", "design": "design", "stage": "stage", "needs": "needs", "page": "page"}


def gh(*a, inp=None):
    r = subprocess.run(["gh", *a], capture_output=True, text=True, input=inp, cwd="/tmp")
    if r.returncode:
        sys.exit("gh %s\n%s" % (" ".join(a[:4]), r.stderr))
    return r.stdout.strip()


def drafts():
    d = {}
    for f in sorted(OUT.glob("[0-9][0-9][0-9]-*.md")):
        n = int(f.name[:3]); kind = f.name[4:].split("-")[0].split(".")[0]
        t = f.read_text(); title, _, body = t.partition("\n---\n")
        assert "\n" not in title and body, f.name
        d[n] = (title.strip(), body.strip() + "\n", LABEL[kind], f.name)
    return d


def private():
    assert gh("repo", "view", REPO, "--json", "isPrivate", "-q", ".isPrivate") == "true", "the repo is not private"


def create():
    private(); d = drafts()
    assert sorted(d) == list(range(1, 70)), "drafts missing: %s" % sorted(set(range(1, 70)) - set(d))
    have = gh("issue", "list", "-R", REPO, "--state", "all", "--limit", "200", "--json", "number", "-q", "[.[].number] | max // 0")
    start = int(have or 0) + 1
    for n in range(start, 70):
        title, body, label, name = d[n]
        url = gh("issue", "create", "-R", REPO, "-t", title, "-l", label, "-F", "-", inp=body)
        got = int(url.rsplit("/", 1)[1])
        print(got, name)
        if got != n:
            sys.exit("number %d was expected for %s, GitHub gave %d: stop" % (n, name, got))
        time.sleep(1.2)


def node(n):
    return gh("api", "repos/%s/issues/%d" % (REPO, n), "-q", ".id")


def link():
    private()
    parent = {n: P.PLAN for n in [P.RESEARCH, P.DESIGN] + list(P.STAGE_NO.values()) + list(P.NEED.values())}
    for p in P.PAGES:
        parent[P.PAGE_NO[p[0]]] = P.STAGE_NO[p[3]]
    for child, par in sorted(parent.items()):
        r = subprocess.run(["gh", "api", "-X", "POST", "repos/%s/issues/%d/sub_issues" % (REPO, par), "-F", "sub_issue_id=%s" % node(child)], capture_output=True, text=True, cwd="/tmp")
        print(par, "<-", child, "ok" if r.returncode == 0 else r.stderr.strip()[:120])
        time.sleep(0.6)


def update(nums):
    private(); d = drafts()
    for n in nums:
        title, body, label, name = d[n]
        cur = json.loads(gh("issue", "view", str(n), "-R", REPO, "--json", "body,title"))
        m = re.search(r"<!-- design-pictures:start -->.*?<!-- design-pictures:end -->", cur["body"], re.S)
        if m and "<img" in m.group(0):  # keep the pictures that are already on the issue
            body = re.sub(r"<!-- design-pictures:start -->.*?<!-- design-pictures:end -->", lambda _: m.group(0), body, flags=re.S)
        gh("issue", "edit", str(n), "-R", REPO, "-t", title, "-F", "-", inp=body); print("updated", n, name)
        time.sleep(0.8)


if __name__ == "__main__":
    {"create": create, "link": link, "update": lambda: update([int(x) for x in sys.argv[2:]])}[sys.argv[1]]()
