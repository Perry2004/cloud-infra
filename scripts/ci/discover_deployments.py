"""List opted-in deployments, or resolve one exact workflow target offline."""

import argparse
import json
import re
import subprocess
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
NAME = r"[a-z0-9]+(?:-[a-z0-9]+)*"


class UniqueLoader(yaml.SafeLoader):
    def construct_mapping(self, node, deep=False):
        result = super().construct_mapping(node, deep=deep)
        if len(result) != len(node.value):
            raise ValueError(f"duplicate YAML key at {node.start_mark}")
        return result


def read_yaml(path):
    if path.resolve() != path or not path.is_file():
        raise ValueError(f"invalid file: {path}")
    data = yaml.load(path.read_text(encoding="utf-8"), Loader=UniqueLoader)
    if not isinstance(data, dict):
        raise TypeError(f"expected a mapping: {path}")
    return data


def discover():
    entries = read_yaml(ROOT / "workspace/datasource/workspaces.yml").get("workspaces")
    if not isinstance(entries, list) or not entries:
        raise ValueError("expected a nonempty workspace list")

    names, directories, instances = set(), set(), set()
    hosts = set(ROOT.glob("apps/*/_ansible/host_vars/*"))
    deployments = {}
    for entry in entries:
        if not isinstance(entry, dict):
            raise TypeError("expected a workspace mapping")
        name = entry.get("name")
        directory = entry.get("working_directory")
        if not isinstance(name, str) or not re.fullmatch(NAME, name) or name in names:
            raise ValueError(f"invalid or duplicate workspace: {name!r}")
        if (
            not isinstance(directory, str)
            or not re.fullmatch(rf"(?:common/{NAME}|apps/{NAME}/{NAME})", directory)
            or directory in directories
        ):
            raise ValueError(f"invalid or duplicate working directory for {name}")
        workdir = ROOT / directory
        if workdir.is_symlink() or workdir.resolve() != workdir:
            raise ValueError(f"linked working directory for {name}")
        names.add(name)
        directories.add(directory)
        if not workdir.exists():
            continue
        if not workdir.is_dir():
            raise ValueError(f"non-directory working directory for {name}")
        if not directory.startswith("apps/"):
            continue

        path = workdir.parent / "_ansible" / "host_vars" / f"{name}.yml"
        if path not in hosts:
            continue
        hosts.remove(path)
        metadata = read_yaml(path)
        region = metadata.get("aws_region")
        instance = metadata.get("lightsail_instance_name", name)
        playbook = path.parent.parent / "playbook.yml"
        if playbook.is_symlink() or (playbook.exists() and not playbook.is_file()):
            raise ValueError(f"invalid playbook: {playbook}")
        if (
            not isinstance(metadata.pop("deployment", {}), dict)
            or metadata.keys() - {"aws_region", "lightsail_instance_name"}
            or not isinstance(region, str)
            or len(region) > 63
            or not re.fullmatch(r"[a-z]{2}(?:-[a-z]+)+-[1-9][0-9]*", region)
            or not isinstance(instance, str)
            or not re.fullmatch(NAME, instance)
            or (region, instance) in instances
        ):
            raise ValueError(f"invalid metadata or duplicate instance: {path}")
        instances.add((region, instance))
        deployments[name] = {
            "target": name,
            "aws_region": region,
            "lightsail_instance_name": instance,
            "playbook": str(playbook.relative_to(ROOT)) if playbook.is_file() else None,
        }

    if hosts or not deployments:
        raise ValueError(f"unmatched host files or no deployments: {sorted(hosts)}")
    return deployments


def resolve(target: str, operation: str):
    item = discover().get(target)
    if item is None or operation not in ("ping", "deploy"):
        raise ValueError("unknown deployment or operation")
    if operation == "deploy" and not item["playbook"]:
        raise ValueError("this workspace is ping-only")
    return item


def affected(before: str):
    if not re.fullmatch(r"[0-9a-f]{40}", before):
        raise ValueError("invalid base revision")
    diff = subprocess.check_output(
        [
            "git",
            "diff",
            "--name-only",
            "--no-renames",
            "-z",
            before,
            "HEAD",
            "--",
            "apps",
        ],
        cwd=ROOT,
    )
    paths = {Path(name.decode()) for name in diff.split(b"\0") if name}
    selected = []
    for name, item in discover().items():
        if not item["playbook"]:
            continue
        base = Path(item["playbook"]).parent
        # Shared files affect the whole service; host_vars affect just their workspace.
        if any(
            path == base / "host_vars" / f"{name}.yml"
            or (
                path.is_relative_to(base)
                and not path.is_relative_to(base / "host_vars")
            )
            for path in paths
        ):
            selected.append(item)
    return selected


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    selection = parser.add_mutually_exclusive_group()
    selection.add_argument("--target")
    selection.add_argument("--changed-since")
    parser.add_argument("--operation", choices=["ping", "deploy"], default="ping")
    args = parser.parse_args()
    try:
        if args.target is not None:
            targets = [resolve(args.target, args.operation)]
        elif args.changed_since is not None:
            targets = affected(args.changed_since)
        elif args.operation == "deploy":
            parser.error("deploy requires a target")
        else:
            targets = list(discover().values())
        print(json.dumps(targets))
    except (
        OSError,
        subprocess.CalledProcessError,
        TypeError,
        ValueError,
        yaml.YAMLError,
    ) as error:
        parser.error(str(error))
