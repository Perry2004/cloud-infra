"""Run a fixed operation on one validated Lightsail deployment using temporary SSH credentials."""

import json
import os
import re
import shlex
import subprocess
import sys
from ipaddress import IPv4Address
from pathlib import Path
from tempfile import TemporaryDirectory

import boto3
from botocore.config import Config
from cryptography.hazmat.primitives import serialization as ssh

from discover_deployments import ROOT, resolve


def host_key(host: dict) -> str:
    # Lightsail may return the base64 blob alone or an OpenSSH public key.
    algorithm = host["algorithm"]
    public = host["publicKey"].strip()
    if len(public.splitlines()) != 1 or not re.fullmatch(r"[a-z0-9-]+", algorithm):
        raise ValueError("Invalid host key")
    if len(public.split()) == 1:
        public = f"{algorithm} {public}"
    key = ssh.load_ssh_public_key(public.encode())
    canonical = key.public_bytes(
        ssh.Encoding.OpenSSH, ssh.PublicFormat.OpenSSH
    ).decode()
    if canonical.split() != public.split()[:2] or not canonical.startswith(
        algorithm + " "
    ):
        raise ValueError("Unexpected host key format")
    return canonical


def write_identity(path: Path, private: str, cert: str | None) -> None:
    raw = private.strip().encode() + b"\n"
    if raw.startswith(b"-----BEGIN OPENSSH PRIVATE KEY-----"):
        key = ssh.load_ssh_private_key(raw, password=None)
    else:
        key = ssh.load_pem_private_key(raw, password=None)
    with path.open("xb") as file:
        os.fchmod(file.fileno(), 0o600)
        file.write(raw)
    if cert is not None and cert != "":
        identity = ssh.load_ssh_public_identity(cert.strip().encode())
        if (
            not isinstance(identity, ssh.SSHCertificate)
            or identity.type != ssh.SSHCertificateType.USER
            or identity.public_key() != key.public_key()
        ):
            raise ValueError("Invalid SSH user certificate")
        # OpenSSH discovers the matching certificate alongside the private key.
        path.with_name("key-cert.pub").write_bytes(identity.public_bytes() + b"\n")


def run(target: str, operation: str) -> None:
    deployment = resolve(target, operation)
    instance = deployment["lightsail_instance_name"]
    client = boto3.client(
        "lightsail",
        region_name=deployment["aws_region"],
        config=Config(
            connect_timeout=5, read_timeout=10, retries={"total_max_attempts": 3}
        ),
    )
    response = client.get_instance_access_details(instanceName=instance, protocol="ssh")
    details = response["accessDetails"]
    if details["instanceName"] != instance or details["protocol"] != "ssh":
        raise ValueError("Unexpected Lightsail response")
    ip = IPv4Address(str(details["ipAddress"]))
    if ip.is_loopback or ip.is_unspecified or ip.is_multicast or ip.is_link_local:
        raise ValueError("Invalid Lightsail address")
    user = details["username"]
    if not re.fullmatch(r"[a-z_][a-z0-9_-]*", user) or not details["hostKeys"]:
        raise ValueError("Invalid SSH username or missing host keys")

    with TemporaryDirectory() as tmp:
        directory = Path(tmp)
        known_hosts = directory / "known_hosts"
        known_hosts.write_text(
            "".join(f"{ip} {host_key(host)}\n" for host in details["hostKeys"])
        )
        key = directory / "key"
        write_identity(key, details["privateKey"], details.get("certKey"))
        # Use the workspace as inventory_hostname so playbook-adjacent host_vars load.
        inventory = directory / "inventory.yml"
        inventory.write_text(
            json.dumps({"all": {"hosts": {target: {"ansible_host": str(ip)}}}})
        )
        connection = [
            "-i",
            str(inventory),
            "-u",
            user,
            "--private-key",
            str(key),
            "--timeout",
            "10",
        ]
        deploy = operation == "deploy"
        command = (
            ["ansible-playbook", *connection, str(ROOT / deployment["playbook"])]
            if deploy
            else ["ansible", "all", *connection, "-m", "ansible.builtin.ping"]
        )
        # Do not pass AWS or GitHub credentials through to Ansible or SSH.
        result = subprocess.run(
            command,
            cwd=directory,
            env={
                "PATH": os.environ["PATH"],
                "HOME": tmp,
                "ANSIBLE_INVENTORY_UNPARSED_FAILED": "true",
                "ANSIBLE_HOST_KEY_CHECKING": "true",
                "ANSIBLE_PIPELINING": "true",
                "ANSIBLE_SSH_RETRIES": "2",
                "ANSIBLE_SSH_ARGS": (
                    "-F /dev/null -o BatchMode=yes -o IdentitiesOnly=yes "
                    "-o StrictHostKeyChecking=yes -o GlobalKnownHostsFile=/dev/null "
                    f"-o UpdateHostKeys=no -o UserKnownHostsFile={shlex.quote(str(known_hosts))}"
                ),
            },
            stdin=subprocess.DEVNULL,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            timeout=1000 if deploy else 90,
            check=True,
        )
        if deploy:
            # Emit only the numeric recap, never task output or connection details.
            recap = re.search(
                rb"(?m)^" + target.encode() + rb"\s+: ok=\d+\s+changed=(\d+)",
                result.stdout,
            )
            if not recap:
                raise ValueError("Missing play recap")
            print(f"Ansible deployment succeeded: changed={int(recap[1])}")
        else:
            print("Ansible ping succeeded.")


if __name__ == "__main__":
    try:
        run(sys.argv[1], sys.argv[2])
    except Exception as error:
        # SystemExit prints just this message, not sensitive SDK or subprocess details.
        raise SystemExit(
            "Ansible failed; check the selected target, SSH access and service readiness."
        ) from error
