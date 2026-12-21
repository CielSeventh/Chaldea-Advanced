import tempfile
import unittest
from pathlib import Path

from check_release_tag import check_release_tag, package_version


class ReleaseTagTest(unittest.TestCase):
    def test_upstream_merge_and_advanced_revisions(self):
        with tempfile.TemporaryDirectory() as folder:
            repo = Path(folder)
            pubspec = repo / 'pubspec.yaml'
            advanced = repo / 'advanced_build.txt'
            pubspec.write_text('version: 2.6.3+993\n')
            advanced.write_text('ADVANCED_BUILD_NUMBER = 1\n')
            self.assertEqual(package_version(repo), ('2.6.3', 1))
            check_release_tag('v2.6.3-001', *package_version(repo), ['v2.6.2'])
            pubspec.write_text('version: 2.6.4+994\n')
            self.assertEqual(package_version(repo), ('2.6.4', 1))
            advanced.write_text('ADVANCED_BUILD_NUMBER = 2\n')
            check_release_tag('v2.6.4-002', *package_version(repo), ['v2.6.3-001'])
            advanced.write_text('ADVANCED_BUILD_NUMBER = 3\n')
            check_release_tag('v2.6.4-003', *package_version(repo), ['v2.6.4-002'])
            check_release_tag('v2.10.0-1000', '2.10.0', 1000, ['v2.9.0-999'])

    def test_invalid_build_files(self):
        with tempfile.TemporaryDirectory() as folder:
            repo = Path(folder)
            pubspec = repo / 'pubspec.yaml'
            advanced = repo / 'advanced_build.txt'
            pubspec.write_text('version: 2.6.3+993\n')
            with self.assertRaises(FileNotFoundError):
                package_version(repo)
            for number in ['', '0', '001', '-1', '1.2', '1\nOTHER = 2']:
                advanced.write_text(f'ADVANCED_BUILD_NUMBER = {number}\n')
                with self.subTest(number=number), self.assertRaises(ValueError):
                    package_version(repo)
            advanced.write_text('ADVANCED_BUILD_NUMBER = 1\n')
            pubspec.write_text('version: 2.6.3\n')
            with self.assertRaises(ValueError):
                package_version(repo)

    def test_rejects_tag_mismatch(self):
        for tag in ['v2.6.3', 'v2.6.3-1', 'v2.6.3-0001', 'v2.6.4-001', 'v2.6.3-002', 'v2.6.3-993']:
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                check_release_tag(tag, '2.6.3', 1, [])

    def test_rejects_build_reuse_and_upstream_downgrade(self):
        for previous in ['v2.6.3-002', 'v2.6.2-003', 'v2.7.0-001']:
            with self.subTest(previous=previous), self.assertRaises(ValueError):
                check_release_tag('v2.6.3-002', '2.6.3', 2, [previous])
