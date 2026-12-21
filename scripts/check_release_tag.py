"""Check the Advanced release tag before building packages."""

import re
import sys
from pathlib import Path


def package_version(repo: Path) -> tuple[str, int]:
    pubspec = (repo / 'pubspec.yaml').read_text(encoding='utf-8')
    match = re.search(r'^version: *(\d+\.\d+\.\d+)\+([1-9][0-9]*) *$', pubspec, re.MULTILINE)
    if not match:
        raise ValueError('Expected upstream version: X.Y.Z+N in pubspec.yaml')

    config = (repo / 'advanced_build.txt').read_text(encoding='utf-8').strip()
    number = re.fullmatch(r'ADVANCED_BUILD_NUMBER[ \t]*=[ \t]*([1-9][0-9]*)', config)
    if not number:
        raise ValueError('Expected ADVANCED_BUILD_NUMBER = 1 or higher in advanced_build.txt')
    return match.group(1), int(number.group(1))


def check_release_tag(tag, version, build, published_tags):
    expected = f'v{version}-{build:03d}'
    if tag != expected:
        raise ValueError(f'Expected tag {expected} from pubspec.yaml and advanced_build.txt')

    for previous in published_tags:
        match = re.fullmatch(r'v(\d+\.\d+\.\d+)-(\d{3,})', previous)
        if not match:
            continue
        previous_version, previous_build = match.groups()
        if build <= int(previous_build):
            raise ValueError(f'Advanced build must be higher than {previous}')
        if tuple(map(int, version.split('.'))) < tuple(map(int, previous_version.split('.'))):
            raise ValueError(f'Upstream version cannot be lower than {previous}')


if __name__ == '__main__':
    try:
        version, build = package_version(Path.cwd())
        if len(sys.argv) > 1:
            check_release_tag(sys.argv[1], version, build, sys.stdin.read().splitlines())
        print(f'version_name={version}')
        print(f'build_number={build}')
    except (ValueError, OSError) as error:
        sys.exit(f'::error::{error}')
