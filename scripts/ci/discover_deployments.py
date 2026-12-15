"""List opted-in deployments, or resolve one exact workflow target offline."""

import argparse
import json
import re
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
        if not workdir.is_dir() or workdir.resolve() != workdir:
            raise ValueError(f"missing or linked working directory for {name}")
        names.add(name)
        directories.add(directory)
        if not directory.startswith("apps/"):
            continue

        path = workdir.parent / "_ansible" / "host_vars" / f"{name}.yml"
        if path not in hosts:
            continue
        hosts.remove(path)
        metadata = read_yaml(path)
        region = metadata.get("aws_region")
        instance = metadata.get("lightsail_instance_name", name)
        if (
            metadata.keys() - {"aws_region", "lightsail_instance_name"}
            or region != "us-west-2"
            or not isinstance(instance, str)
            or not re.fullmatch(NAME, instance)
            or instance in instances
        ):
            raise ValueError(f"invalid metadata or duplicate instance: {path}")
        instances.add(instance)
        deployments[name] = {"aws_region": region, "lightsail_instance_name": instance}

    if hosts or not deployments:
        raise ValueError(f"unmatched host files or no deployments: {sorted(hosts)}")
    return deployments


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--target")
    target = parser.parse_args().target
    try:
        deployments = discover()
    except (OSError, TypeError, ValueError, yaml.YAMLError) as error:
        parser.error(str(error))
    if target is not None and target not in deployments:
        parser.error("unknown deployment")
    print(json.dumps(deployments if target is None else deployments[target]))
