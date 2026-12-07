#!/usr/bin/env python3
"""ci.yml'in "run:" adımlarını push olayı gibi sırayla çalıştırır.

Bilinen ifadeler dışında bir ${{ ... }} görülürse sessizce geçmez, durur: yerel koşu ile
GitHub'daki koşu birbirinden habersizce ayrışmasın.
"""

import os
import pathlib
import subprocess
import sys
import tempfile

import yaml

WORKFLOW = pathlib.Path(".github/workflows/ci.yml")
# PR'a özel adımlar push olayında atlanır; ölçümler bilgi amaçlı ayrıca koşulur.
SKIPPED_CONDITIONS = {"github.event_name == 'pull_request'", "always()"}
EXPRESSIONS = {
    "${{ github.base_ref }}": "",
    "${{ github.event.before }}": os.environ.get("CI_BASE", ""),
}


def resolve(value):
    text = str(value)
    for expression, replacement in EXPRESSIONS.items():
        text = text.replace(expression, replacement)
    if "${{" in text:
        sys.exit(f"ci-local: bilinmeyen ifade: {text}")
    return text


def main():
    workflow = yaml.safe_load(WORKFLOW.read_text(encoding="utf-8"))
    temp = tempfile.mkdtemp()
    ran = []
    for job in workflow["jobs"].values():
        for step in job["steps"]:
            name = step.get("name", step.get("uses", "?"))
            if "run" not in step:
                continue
            if step.get("if") in SKIPPED_CONDITIONS:
                print(f"== atlandı (yalnız PR): {name}", flush=True)
                continue
            if "if" in step:
                sys.exit(f"ci-local: bilinmeyen koşul: {step['if']}")
            env = dict(os.environ, RUNNER_TEMP=temp, GITHUB_OUTPUT=f"{temp}/output")
            env.update({key: resolve(value) for key, value in step.get("env", {}).items()})
            print(f"== adım: {name}", flush=True)
            result = subprocess.run(["bash", "-eo", "pipefail", "-c", resolve(step["run"])], env=env)
            if result.returncode != 0:
                sys.exit(f"ci-local: BAŞARISIZ: {name} (çıkış {result.returncode})")
            ran.append(name)
    print("== performans (bilgi amaçlı)", flush=True)
    subprocess.run(["bash", "scripts/verify.sh", "bench"], env=dict(os.environ, GODOT="godot"))
    print(f"ci-local: TAMAM ({len(ran)} adım)")


if __name__ == "__main__":
    main()
