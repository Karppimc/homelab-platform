#!/usr/bin/env python3
"""Check the Alertmanager configuration and the Discord message templates.

The configuration and the templates live in the kube-prometheus-stack values
(alertmanager.config and alertmanager.templateFiles). The script writes them
out as Alertmanager would see them and runs:

1. checks on the Alertmanager resource the operator builds the pods from
   (alertmanagerSpec), which no render in CI shows: every Secret a receiver
   reads a file from is mounted, and the container has a memory request and
   limit and the part-of label the policies require. Without them the
   operator's update of the StatefulSet is denied, or Alertmanager starts
   without its webhook URL and sends nothing,
2. `amtool check-config`, with a placeholder for the webhook URL file,
3. `amtool config routes test` for the alerts in ROUTES: each reaches the
   receiver it is meant for. The heartbeat receiver must not send resolved
   notifications: a stopped Prometheus would look like a healthy ping,
4. `amtool template render` of the Discord receiver's title and message for
   every case in tests/alertmanager/*.json (Alertmanager's notification data),
   compared with <case>.title.txt and <case>.message.txt next to it.

A broken template does not fail at deploy time: Alertmanager fails to send the
notification, so the alert never arrives. This is the only place that shows it.
It also checks Discord's limits: a title of at most 256 and a message of at
most 4096 characters.

Needs amtool and PyYAML. To rewrite the expected files after an intended change:

    scripts/check-alertmanager.py --update
"""

import argparse
import difflib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parent.parent
VALUES = REPO_ROOT / "platform/monitoring/kube-prometheus-stack-values.yaml"
CASES = REPO_ROOT / "tests/alertmanager"
LIMITS = {"title": 256, "message": 4096}
ROUTES = [
    ({"alertname": "Watchdog", "severity": "none"}, "heartbeat"),
    ({"alertname": "InfoInhibitor", "severity": "none"}, "null"),
    ({"alertname": "CPUThrottlingHigh", "severity": "info"}, "null"),
    ({"alertname": "KubePodCrashLooping", "severity": "warning"}, "discord"),
    ({"alertname": "ProxmoxNodeDown", "severity": "critical"}, "discord"),
    ({"alertname": "AlertmanagerFailedToSendAlerts", "severity": "warning", "integration": "discord"}, "discord"),
]


def fail(message):
    print(f"ERROR: {message}", file=sys.stderr)
    sys.exit(1)


def check_spec(config, spec):
    """The parts of alertmanagerSpec that the receivers and the policies depend on."""
    problems = []
    mounted = set(spec.get("secrets") or [])
    used = set(re.findall(r"/etc/alertmanager/secrets/([^/]+)/", yaml.safe_dump(config)))
    for name in sorted(used - mounted):
        problems.append(f"a receiver reads /etc/alertmanager/secrets/{name}/ but alertmanagerSpec.secrets "
                        f"does not mount {name}")
    resources = spec.get("resources") or {}
    if not (resources.get("requests") or {}).get("memory") or not (resources.get("limits") or {}).get("memory"):
        problems.append("alertmanagerSpec.resources needs a memory request and limit (require-memory-limits)")
    labels = ((spec.get("podMetadata") or {}).get("labels") or {})
    if not labels.get("app.kubernetes.io/part-of"):
        problems.append("alertmanagerSpec.podMetadata.labels needs app.kubernetes.io/part-of "
                        "(require-standard-labels)")
    return problems


def check_routes(amtool, config, config_file):
    """Every alert in ROUTES reaches its receiver, and the heartbeat stops when Watchdog does."""
    problems = []
    for labels, expected in ROUTES:
        result = subprocess.run(
            [amtool, "config", "routes", "test", f"--config.file={config_file}",
             *(f"{key}={value}" for key, value in labels.items())],
            capture_output=True, text=True, check=False)
        got = result.stdout.strip()
        if result.returncode != 0 or got != expected:
            problems.append(f"{labels['alertname']}: expected receiver {expected}, got {got or result.stderr.strip()}")
        else:
            print(f"{labels['alertname']} ({labels['severity']}): {got}")
    heartbeat = [c for r in config["receivers"] if r["name"] == "heartbeat" for c in r.get("webhook_configs") or []]
    if len(heartbeat) != 1:
        problems.append(f"the heartbeat receiver needs exactly one webhook_configs entry, found {len(heartbeat)}")
    elif heartbeat[0].get("send_resolved") is not False:
        problems.append("the heartbeat receiver needs send_resolved: false (a resolved Watchdog would be a healthy ping)")
    return problems


def render(amtool, templates, data, text):
    result = subprocess.run(
        [amtool, "template", "render", f"--template.glob={templates}",
         f"--template.data={data}", f"--template.text={text}"],
        capture_output=True, text=True, check=False)
    if result.returncode != 0:
        fail(f"rendering {data.name} failed:\n{result.stderr}")
    return result.stdout


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--update", action="store_true", help="rewrite the expected output files")
    args = parser.parse_args()

    amtool = shutil.which("amtool")
    if amtool is None:
        fail("amtool is not on PATH (it ships in the Alertmanager release tarball)")
    alertmanager = yaml.safe_load(VALUES.read_text())["alertmanager"]
    config, template_files = alertmanager["config"], alertmanager.get("templateFiles") or {}

    print("=== alertmanagerSpec")
    problems = check_spec(config, alertmanager.get("alertmanagerSpec") or {})
    for problem in problems:
        print(problem)
    if problems:
        fail("alertmanagerSpec is missing what the receivers or the policies need")
    print("secrets, memory and labels: ok")
    discord = [c for r in config["receivers"] for c in r.get("discord_configs") or []]
    if len(discord) != 1:
        fail(f"expected exactly one discord_configs entry, found {len(discord)}")
    discord = discord[0]

    cases = sorted(CASES.glob("*.json"))
    if not cases:
        fail(f"no test cases (*.json) in {CASES}")

    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for name, content in template_files.items():
            (work / name).write_text(content)
        templates = str(work / "*.tmpl")
        # The real webhook URL is a secret in the cluster; amtool only needs a file
        url_file = work / "webhook-url"
        url_file.write_text("https://discord.com/api/webhooks/0/placeholder\n")
        discord["webhook_url_file"] = str(url_file)
        config["templates"] = [templates]
        (work / "alertmanager.yaml").write_text(yaml.safe_dump(config))

        print("=== amtool check-config")
        check = subprocess.run([amtool, "check-config", str(work / "alertmanager.yaml")],
                               capture_output=True, text=True, check=False)
        print((check.stdout + check.stderr).strip())
        if check.returncode != 0:
            fail("amtool check-config failed")

        print("=== routes")
        problems = check_routes(amtool, config, work / "alertmanager.yaml")
        for problem in problems:
            print(problem)
        if problems:
            fail("an alert does not reach the receiver it is meant for")

        print("=== Discord messages")
        failed = False
        for case in cases:
            for part in ("title", "message"):
                got = render(amtool, templates, case, discord[part])
                if len(got) > LIMITS[part]:
                    print(f"{case.stem} {part}: {len(got)} characters, Discord allows {LIMITS[part]}")
                    failed = True
                expected_file = case.with_suffix(f".{part}.txt")
                if args.update:
                    expected_file.write_text(got)
                    continue
                expected = expected_file.read_text() if expected_file.exists() else None
                if got != expected:
                    failed = True
                    print(f"{case.stem} {part}: differs from {expected_file.name}")
                    sys.stdout.writelines(difflib.unified_diff(
                        (expected or "").splitlines(keepends=True), got.splitlines(keepends=True),
                        "expected", "rendered"))
                else:
                    print(f"{case.stem} {part}: ok ({len(got)} characters)")
        if failed:
            fail("the Discord messages are not as expected (run with --update after an intended change)")


if __name__ == "__main__":
    main()
