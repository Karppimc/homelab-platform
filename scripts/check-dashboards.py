#!/usr/bin/env python3
"""Check the Grafana dashboards in platform/dashboards/.

Grafana skips a broken dashboard with a line in its log, and a panel with a wrong
data source or query just stays empty, so the mistakes are caught here:

1. every JSON file is listed in kustomization.yaml, otherwise it is never deployed,
2. valid JSON with a title and a uid, both unique, and no numeric id,
3. every panel, query and variable names its data source by a known UID,
4. every query is valid PromQL (promtool check rules on the queries, with
   Grafana's variables replaced by example values).

Whether a query returns anything is not checked: that needs the live Prometheus.

Needs promtool and PyYAML. Run from anywhere:

    scripts/check-dashboards.py
"""

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

import yaml

REPO_ROOT = Path(__file__).resolve().parent.parent
DASHBOARDS_DIR = REPO_ROOT / "platform/dashboards"
# The UIDs in Grafana: the chart's defaults, and Loki from additionalDataSources
DATASOURCES = {"prometheus": "prometheus", "alertmanager": "alertmanager", "loki": "loki"}
# Durations first: the rest of the variables are only used inside label matchers
VARIABLES = [
    (re.compile(r"\$(__rate_interval|__range|__interval)\b"), "5m"),
    (re.compile(r"\$\{?\w+(:\w+)?\}?"), "x"),
]


def panels(dashboard):
    """Every panel, also the ones inside collapsed rows."""
    for panel in dashboard.get("panels", []):
        yield panel
        yield from panel.get("panels", [])


def check_datasource(where, datasource, errors):
    uid = datasource.get("uid") if isinstance(datasource, dict) else datasource
    if uid not in DATASOURCES:
        errors.append(f"{where}: data source {datasource!r} is not one of the UIDs {sorted(DATASOURCES)}")
    elif datasource.get("type") != DATASOURCES[uid]:
        errors.append(f"{where}: data source {uid} has type {datasource.get('type')!r}")


def check_dashboard(name, dashboard, errors):
    """Check one dashboard; return its PromQL queries as (where, expression)."""
    for key in ("title", "uid"):
        if not dashboard.get(key):
            errors.append(f"{name}: no {key}")
    if dashboard.get("id") is not None:
        errors.append(f"{name}: remove the numeric id (an export leaves it in); Grafana assigns its own")
    queries = []
    for panel in panels(dashboard):
        if panel.get("type") in ("row", "text"):
            continue
        where = f"{name}: panel '{panel.get('title')}'"
        check_datasource(where, panel.get("datasource"), errors)
        if not panel.get("targets"):
            errors.append(f"{where}: no query")
        for target in panel.get("targets", []):
            datasource = target.get("datasource")
            check_datasource(f"{where} query {target.get('refId')}", datasource, errors)
            if isinstance(datasource, dict) and datasource.get("type") == "prometheus":
                queries.append((f"{where} query {target.get('refId')}", target.get("expr") or ""))
    for variable in dashboard.get("templating", {}).get("list", []):
        if variable.get("type") == "query":
            check_datasource(f"{name}: variable '{variable.get('name')}'", variable.get("datasource"), errors)
    return queries


def check_promql(queries, errors):
    """One rule file per query, so that promtool's answer names the panel."""
    with tempfile.TemporaryDirectory() as tmp:
        files = {}
        for number, (where, expression) in enumerate(queries):
            for pattern, value in VARIABLES:
                expression = pattern.sub(value, expression)
            path = Path(tmp) / f"{number}.yaml"
            rule = {"record": "dashboard:query", "expr": expression}
            path.write_text(yaml.safe_dump({"groups": [{"name": "dashboard", "rules": [rule]}]}))
            files[str(path)] = where
        result = subprocess.run(["promtool", "check", "rules", *files], capture_output=True, text=True, check=False)
        if result.returncode == 0:
            return
        # stdout lists every file, stderr only the errors
        output = result.stderr or result.stdout
        for path, where in files.items():
            output = output.replace(path, where)
        errors.append(f"invalid PromQL:\n{output.strip()}")


def main():
    errors, queries, seen = [], [], {}
    files = sorted(DASHBOARDS_DIR.glob("*.json"))
    kustomization = yaml.safe_load((DASHBOARDS_DIR / "kustomization.yaml").read_text())
    listed = [name for entry in kustomization["configMapGenerator"] for name in entry["files"]]
    for path in files:
        if path.name not in listed:
            errors.append(f"{path.name}: not listed in kustomization.yaml, so it is never deployed")
        try:
            dashboard = json.loads(path.read_text())
        except json.JSONDecodeError as error:
            errors.append(f"{path.name}: not valid JSON: {error}")
            continue
        queries += check_dashboard(path.name, dashboard, errors)
        for key in ("title", "uid"):
            other = seen.setdefault((key, dashboard.get(key)), path.name)
            if other != path.name:
                errors.append(f"{path.name}: same {key} as {other}")
    if not queries:
        errors.append(f"no PromQL query found in {DASHBOARDS_DIR}; the check would pass without checking anything")
    else:
        check_promql(queries, errors)
    for error in errors:
        print(f"ERROR: {error}", file=sys.stderr)
    if errors:
        sys.exit(1)
    print(f"{len(files)} dashboards with {len(queries)} queries checked.")


if __name__ == "__main__":
    main()
