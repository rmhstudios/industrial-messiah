"""What .github/workflows/nightly.yml needs besides the tests themselves.
plan LIST    the suites of `tests/all.sh --changed ""`, each with how often it runs, and the long ones that no merge waits for
holes        known holes in the Rust libraries of native/Cargo.lock, by osv.dev. Fails if there are any
health       how long the builds of the last day took, waited and failed, as Markdown
report DIR   what became of every suite, by the files the jobs left in DIR. Writes one issue if something failed, and closes it once all is well"""
import concurrent.futures, datetime, glob, json, os, re, subprocess, sys, urllib.request

REPO = os.environ.get("GITHUB_REPOSITORY", "rmhstudios/industrial-messiah")
TITLE = "Nightly run: something fails on main"
TIMES = 3  # a test that fails once in three goes unseen for weeks otherwise
ONCE = ["load", "words", "workflows", "releases", "rust"]  # nothing in them can depend on luck
LONG = [
    ("Raids at every rank", "tests/raid.sh all"),
    ("Every kind of defence", "tests/defence.sh all"),
    ("Eight people in a late world", "FULL=1 tests/net.sh"),
    ("Two play together on a bad line", "LAG=75 tests/crew.sh"),
    ("How long the campaign takes", "tests/balance.sh"),
]
REPORT_ONLY = ["How long the campaign takes"]  # no length is wrong, see CLAUDE.md


def gh(path, *args):
    out = subprocess.run(["gh", "api", f"repos/{REPO}/{path}", *args], check=True, capture_output=True, text=True).stdout
    return json.loads(out) if out else None


def plan(suites):
    rows = [{"name": s["name"], "half": s["half"], "times": 1 if s["run"] in ONCE else TIMES, "command": f"tests/all.sh {s['run']}"} for s in json.loads(suites)]
    rows += [{"name": name, "half": "", "times": 1, "command": command} for name, command in LONG]
    for i, row in enumerate(rows):
        row["id"] = i
        row["report_only"] = row["name"] in REPORT_ONLY
    print(json.dumps(rows))


def holes():
    lock = open("native/Cargo.lock", encoding="utf-8").read()
    crates = re.findall(r'name = "(.*?)"\nversion = "(.*?)"\nsource', lock)
    ask = {"queries": [{"package": {"name": n, "ecosystem": "crates.io"}, "version": v} for n, v in crates]}
    request = urllib.request.Request("https://api.osv.dev/v1/querybatch", json.dumps(ask).encode(), {"Content-Type": "application/json"})
    found = json.load(urllib.request.urlopen(request, timeout=60))["results"]
    assert len(found) == len(crates) > 0
    bad = [f"{n} {v}: https://osv.dev/{hole['id']}" for (n, v), r in zip(crates, found) for hole in r.get("vulns", [])]
    print("\n".join(bad) or f"No known holes in {len(crates)} libraries")
    return bool(bad)


def minutes(start, end):
    a, b = (datetime.datetime.fromisoformat(t.replace("Z", "+00:00")) for t in (start, end))
    return max(0.0, (b - a).total_seconds() / 60)


def at(values, share):
    values = sorted(values)
    return values[min(len(values) - 1, int(len(values) * share))] if values else 0.0


def health():
    since = (datetime.datetime.now(datetime.timezone.utc) - datetime.timedelta(days=1)).strftime("%Y-%m-%dT%H:%M:%SZ")
    runs, page = [], 1
    while page <= 5:
        got = gh(f"actions/workflows/build.yml/runs?status=completed&created=>={since}&per_page=100&page={page}")["workflow_runs"]
        runs += got
        page += 1
        if len(got) < 100:
            break
    wall, work, wait, failed, longest = {}, {}, [], {}, {}
    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        jobs_of = list(pool.map(lambda run: gh(f"actions/runs/{run['id']}/jobs?per_page=100")["jobs"], runs))
    for run, jobs in zip(runs, jobs_of):
        for job in jobs:
            if job["conclusion"] in ("failure", "timed_out") and job["name"] != "ci-passed":
                failed[job["name"]] = failed.get(job["name"], 0) + 1
        ran = [j for j in jobs if j["conclusion"] == "success" and j["started_at"]]
        if run["conclusion"] != "success" or not ran:
            continue
        kind = "merge queue" if run["event"] == "merge_group" else "pull request"
        wall.setdefault(kind, []).append(minutes(run["created_at"], max(j["completed_at"] for j in ran)))
        work.setdefault(kind, []).append(sum(minutes(j["started_at"], j["completed_at"]) for j in ran))
        for job in ran:
            wait.append(minutes(job["created_at"], job["started_at"]))
            longest[job["name"]] = max(longest.get(job["name"], 0), minutes(job["started_at"], job["completed_at"]))
    print(f"### The builds of the last day\n\n{len(runs)} runs. Minutes:\n\n| | Runs | Middle | Slowest tenth | Machine time, middle |\n|---|---|---|---|---|")
    for kind in sorted(wall):
        print(f"| {kind} | {len(wall[kind])} | {at(wall[kind], 0.5):.0f} | {at(wall[kind], 0.9):.0f} | {at(work[kind], 0.5):.0f} |")
    print(f"| one job waits for a machine | {len(wait)} | {at(wait, 0.5):.1f} | {at(wait, 0.9):.1f} | |")
    slow = sorted(((t, n) for n, t in longest.items() if t >= 7 and "mac" not in n.lower()), reverse=True)
    print("\nSuites over 7 minutes, to be made faster or shared out: " + (", ".join(f"{n} ({t:.1f})" for t, n in slow) or "none"))
    print("\nFailed: " + (", ".join(f"{n} ({k} times)" for n, k in sorted(failed.items(), key=lambda x: -x[1])) or "none"))


def report(folder):
    jobs = json.loads(os.environ["PLAN"])
    left = {}
    for path in glob.glob(f"{folder}/**/result.json", recursive=True):
        row = json.load(open(path, encoding="utf-8"))
        left[row["id"]] = row
    bad = []
    print("### Suites\n\n| | Passed | Seconds each |\n|---|---|---|")
    for job in jobs:
        row = left.get(job["id"])
        said = f"{row['passed']} of {job['times']}" if row else "did not finish"
        print(f"| {job['name']} | {said} | {', '.join(map(str, row['seconds'])) if row else ''} |")
        if not job["report_only"] and (not row or row["passed"] < job["times"]):
            bad.append(f"- **{job['name']}**: {said}. `{job['command']}`")
    if os.environ.get("HOLES") != "success":
        bad.append("- **Rust libraries**: a known hole, or they could not be checked")
    url = f"https://github.com/{REPO}/actions/runs/{os.environ['GITHUB_RUN_ID']}"
    if os.environ.get("GITHUB_REF") != "refs/heads/main":
        return
    there = [i for i in gh("issues?state=open&creator=github-actions%5Bbot%5D&per_page=100") if i["title"] == TITLE]
    text = f"[This run]({url}) tested `{os.environ['GITHUB_SHA'][:8]}`. What fails now and then is broken, too: mend it before anything else, see \"Checks in CI\" in CLAUDE.md. The logs are on the page of the run for 7 days.\n\n" + "\n".join(bad)
    if bad and there:
        gh(f"issues/{there[0]['number']}/comments", "-f", f"body={text}")
    elif bad:
        gh("issues", "-f", f"title={TITLE}", "-f", f"body={text}")
    elif there:
        gh(f"issues/{there[0]['number']}/comments", "-f", f"body=All is well again in [this run]({url}).")
        gh(f"issues/{there[0]['number']}", "-X", "PATCH", "-f", "state=closed")


if __name__ == "__main__":
    sys.exit({"plan": plan, "holes": holes, "health": health, "report": report}[sys.argv[1]](*sys.argv[2:]))
