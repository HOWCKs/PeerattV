#!/usr/bin/env python3
"""Emit a bounded log excerpt as GitHub Actions error annotations."""

from __future__ import annotations

import argparse
from pathlib import Path


def escape(value: str) -> str:
    return value.replace("%", "%25").replace("\r", "%0D").replace("\n", "%0A")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--directory", type=Path, required=True)
    parser.add_argument("--file", required=True)
    parser.add_argument("--tail", type=int, default=12000)
    parser.add_argument("--chunk", type=int, default=1000)
    args = parser.parse_args()

    if args.tail < 1 or args.chunk < 1:
        parser.error("--tail and --chunk must be positive")

    path = args.directory / args.file
    if not path.is_file():
        print(f"::error title=CI log inspector::Arquivo não encontrado: {path}")
        files = sorted(
            str(item.relative_to(args.directory))
            for item in args.directory.rglob("*")
            if item.is_file()
        )
        print("::error title=CI log inspector::Arquivos disponíveis: " + (", ".join(files) or "nenhum"))
        return 0

    text = path.read_text(encoding="utf-8", errors="replace")
    excerpt = text[-args.tail :]
    for index in range(0, len(excerpt), args.chunk):
        part = index // args.chunk + 1
        chunk = escape(excerpt[index : index + args.chunk])
        print(f"::error title=CI log {path.name} part {part}::{chunk}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
