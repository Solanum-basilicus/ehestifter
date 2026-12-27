from __future__ import annotations

import importlib.util
import os
import shlex
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

INSTALLER_PATH = Path(__file__).resolve().parents[2] / "systemd" / "install_systemd.py"
SPEC = importlib.util.spec_from_file_location("install_systemd", INSTALLER_PATH)
assert SPEC and SPEC.loader
installer = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = installer
SPEC.loader.exec_module(installer)

SCHEDULE_CONFIG = {
    "timezone": "Europe/Berlin",
    "retry": {"maxRetries": 2, "retryIntervalMinutes": 17, "retryWindowMinutes": 95},
    "dailyDiscovery": {"schedule": "09:15"},
    "catalogRefresh": {"schedule": "06:45", "weekday": "Saturday"},
}


class InstallerTests(unittest.TestCase):
    def test_render_uses_operator_schedule_and_retry_policy(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp) / "scanner"
            template_source = INSTALLER_PATH.parent
            target_templates = root / "ops/systemd"
            target_templates.mkdir(parents=True)
            for name in installer.UNIT_NAMES:
                source = template_source / (name + ".in")
                if not source.exists():
                    source = template_source / name
                (target_templates / source.name).write_text(source.read_text(encoding="utf-8"), encoding="utf-8")
            output = Path(temp) / "rendered"
            with mock.patch.object(installer, "__file__", str(target_templates / "install_systemd.py")):
                installer.render_templates(root, output, "alice", "users", Path("/usr/bin/python3"), SCHEDULE_CONFIG)
            discovery = (output / "ehestifter-ats-discovery.service").read_text()
            timer = (output / "ehestifter-ats-discovery.timer").read_text()
            catalog_timer = (output / "ehestifter-ats-catalog-refresh.timer").read_text()
            self.assertIn("StartLimitIntervalSec=95min", discovery)
            self.assertIn("StartLimitBurst=3", discovery)
            self.assertIn("RestartSec=17min", discovery)
            self.assertIn("OnCalendar=*-*-* 09:15:00 Europe/Berlin", timer)
            self.assertIn("OnCalendar=Sat *-*-* 06:45:00 Europe/Berlin", catalog_timer)
            self.assertNotIn("@", discovery + timer + catalog_timer)

    def test_rendered_services_keep_python3_link_after_version_change(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            first = root / "python3.14"
            second = root / "python3.15"
            link = root / "python3"
            first.symlink_to(sys.executable)
            second.symlink_to(sys.executable)
            link.symlink_to(first.name)
            output = root / "rendered"
            with mock.patch.object(installer, "SYSTEM_PYTHON_PATHS", (link,)):
                selected = installer.system_python_path()
                self.assertEqual(selected, link)
                installer.render_templates(root, output, "alice", "users", selected, SCHEDULE_CONFIG)

                # Replace the link target and remove the old version.
                link.unlink()
                link.symlink_to(second.name)
                first.unlink()
                self.assertEqual(installer.system_python_path(), link)

            for name in ("ehestifter-ats-discovery.service", "ehestifter-ats-catalog-refresh.service"):
                text = (output / name).read_text(encoding="utf-8")
                exec_start = next(line for line in text.splitlines() if line.startswith("ExecStart="))
                executable = shlex.split(exec_start.removeprefix("ExecStart="))[0]
                self.assertEqual(executable, str(link))
                result = subprocess.run([executable, "-c", "print('ready')"], check=True, capture_output=True, text=True)
                self.assertEqual(result.stdout.strip(), "ready")

    def test_system_python_selection_ignores_path_and_uses_first_executable(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            missing = root / "missing"
            broken = root / "broken"
            broken.symlink_to(missing)
            directory = root / "directory"
            directory.mkdir()
            non_executable = root / "non-executable"
            non_executable.touch(mode=0o600)
            first = root / "preferred-python3"
            first.symlink_to(sys.executable)
            second = root / "fallback-python3"
            second.symlink_to(sys.executable)
            custom = root / "python3"
            custom.symlink_to(sys.executable)
            with mock.patch.dict(os.environ, {"PATH": str(root)}), mock.patch.object(
                installer, "SYSTEM_PYTHON_PATHS", (missing, broken, directory, non_executable, first, second)
            ):
                self.assertEqual(installer.system_python_path(), first)
                first.unlink()
                self.assertEqual(installer.system_python_path(), second)
                second.unlink()
                with self.assertRaisesRegex(SystemExit, "no executable system python3 found"):
                    installer.system_python_path()

    def test_install_and_render_use_the_same_system_python_selection(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            link = root / "python3"
            link.symlink_to(sys.executable)
            output = root / "rendered"
            with (
                mock.patch.object(installer, "SYSTEM_PYTHON_PATHS", (link,)),
                mock.patch.object(installer, "load_config", return_value=SCHEDULE_CONFIG),
                mock.patch.object(installer, "invoking_user", return_value=("alice", "users")),
                mock.patch.object(installer.os, "geteuid", return_value=0),
                mock.patch.object(installer, "render_templates", wraps=installer.render_templates) as render,
                mock.patch.object(installer, "verify_units"),
                mock.patch.object(installer.shutil, "copy2"),
                mock.patch.object(installer.os, "chmod"),
                mock.patch.object(installer, "run") as run,
                mock.patch.object(sys, "argv", ["install_systemd.py", "render", str(output), "--scanner-root", str(root)]),
            ):
                self.assertEqual(installer.main(), 0)
                installer.install(root, enable=False, explicit_user="alice")
                self.assertEqual(render.call_count, 2)
                for call in render.call_args_list:
                    self.assertEqual(call.args[4], link)
                run.assert_called_once_with(["systemctl", "daemon-reload"])

    def test_install_and_render_fail_before_writing_units_without_system_python(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            with (
                mock.patch.object(installer, "SYSTEM_PYTHON_PATHS", (root / "missing",)),
                mock.patch.object(installer, "load_config", return_value=SCHEDULE_CONFIG),
                mock.patch.object(installer, "invoking_user", return_value=("alice", "users")),
                mock.patch.object(installer.os, "geteuid", return_value=0),
                mock.patch.object(installer, "render_templates") as render,
                mock.patch.object(installer.shutil, "copy2") as copy,
                mock.patch.object(installer, "run") as run,
                mock.patch.object(sys, "argv", ["install_systemd.py", "render", str(root / "rendered"), "--scanner-root", str(root)]),
            ):
                with self.assertRaisesRegex(SystemExit, "no executable system python3 found"):
                    installer.main()
                with self.assertRaisesRegex(SystemExit, "no executable system python3 found"):
                    installer.install(root, enable=False, explicit_user="alice")
                render.assert_not_called()
                copy.assert_not_called()
                run.assert_not_called()

    def test_catalog_service_does_not_block_discovery_retry_chain(self):
        text = (INSTALLER_PATH.parent / "ehestifter-ats-catalog-refresh.service.in").read_text()
        self.assertNotIn("Before=ehestifter-ats-discovery.service", text)
        self.assertNotIn("Requires=docker.service", text)
        self.assertIn("Restart=on-failure", text)


if __name__ == "__main__":
    unittest.main()
