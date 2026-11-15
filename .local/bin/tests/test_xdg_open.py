"""Run: uv run python3 -m unittest discover -s .local/bin/tests -p test_xdg_open.py"""

import json
import os
import shlex
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "xdg-open.symlink"
DESKTOP = SCRIPT.parent.parent / "share/applications/firefox-host.desktop.symlink"


class XdgOpenRoutingTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="xdg-open-routing-")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.log = self.root / "calls.jsonl"
        self.bin = self.root / "bin"
        self.bin.mkdir()
        self.system_opener = self.bin / "system-xdg-open"
        stub = (
            f"#!{sys.executable}\n"
            "import json, os, sys\n"
            "with open(os.environ['ROUTING_LOG'], 'a') as log:\n"
            "    log.write(json.dumps([os.path.basename(sys.argv[0]), sys.argv[1:]]) + '\\n')\n"
            "sys.exit(int(os.environ.get('ROUTING_EXIT_CODE', '0')))\n"
        )
        for name in ("system-xdg-open", "distrobox-host-exec", "flatpak-spawn"):
            executable = self.bin / name
            executable.write_text(stub)
            executable.chmod(0o755)
        # Redirect only external effects; run the routing logic unchanged with /bin/sh.
        source = SCRIPT.read_text().replace(
            "/usr/bin/xdg-open", shlex.quote(str(self.system_opener))
        )
        source = source.replace(
            'log="/tmp/xdg-open-gh-browser.log"',
            f"log={shlex.quote(str(self.root / 'routing.log'))}",
        )
        self.script = self.root / "xdg-open"
        self.script.write_text(source)
        self.environment = os.environ.copy()
        for name in ("CONTAINER_ID", "FLATPAK_ID", "BROWSER", "ROUTING_EXIT_CODE"):
            self.environment.pop(name, None)
        self.environment.update(
            PATH=f"{self.bin}:/usr/bin:/bin", ROUTING_LOG=str(self.log)
        )

    def invoke(
        self, arguments, *, container="ubuntu", browser=None, flatpak=None, code=0
    ):
        environment = self.environment.copy()
        if container is not None:
            environment["CONTAINER_ID"] = container
        if browser is not None:
            environment["BROWSER"] = browser
        if flatpak is not None:
            environment["FLATPAK_ID"] = flatpak
        environment["ROUTING_EXIT_CODE"] = str(code)
        self.log.unlink(missing_ok=True)
        result = subprocess.run(
            ["/bin/sh", str(self.script), *arguments],
            cwd="/",
            env=environment,
            capture_output=True,
            text=True,
            check=False,
            timeout=5,
        )
        self.assertEqual(result.returncode, code, result.stderr)
        self.assertEqual(result.stdout, "")
        self.assertEqual(result.stderr, "")
        calls = [json.loads(line) for line in self.log.read_text().splitlines()]
        self.assertEqual(len(calls), 1)
        return calls[0]

    def assert_local(self, arguments, **environment):
        self.assertEqual(
            self.invoke(arguments, **environment), ["system-xdg-open", arguments]
        )

    def test_ubuntu_http_and_https_always_use_host_defaults(self):
        for url in ("http://example.com/", "https://example.com/"):
            for browser in (None, "", "distrobox-host-exec xdg-open", "google-chrome"):
                with self.subTest(url=url, browser=browser):
                    self.assertEqual(
                        self.invoke([url], browser=browser),
                        ["distrobox-host-exec", [str(self.system_opener), url]],
                    )

    def test_url_scheme_is_case_insensitive(self):
        for url in (
            "HTTP://example.com/",
            "HTTPS://example.com/",
            "hTtPs://example.com/",
        ):
            with self.subTest(url=url):
                self.assertEqual(
                    self.invoke([url]),
                    ["distrobox-host-exec", [str(self.system_opener), url]],
                )

    def test_url_is_passed_as_one_literal_argument(self):
        url = 'https://example.com/?q=a%20b&literal=$HOME;"quoted"#fragment'
        self.assertEqual(
            self.invoke([url]),
            ["distrobox-host-exec", [str(self.system_opener), url]],
        )

    def test_ubuntu_files_stay_local_with_or_without_browser(self):
        for browser in (None, "", "distrobox-host-exec xdg-open"):
            for path in (
                "/project with spaces/README.md",
                "relative.py",
                "file:///project/example.lua",
                "https-not-a-url.txt",
            ):
                with self.subTest(browser=browser, path=path):
                    self.assert_local([path], browser=browser)

    def test_other_schemes_and_help_stay_local(self):
        for argument in (
            "mailto:example@example.com",
            "claude-cli://callback",
            "--help",
        ):
            with self.subTest(argument=argument):
                self.assert_local([argument])

    def test_work_dev_and_other_containers_keep_local_dispatch(self):
        for container in ("work-dev", "another-container", "", None):
            for browser in (None, "distrobox-host-exec xdg-open"):
                with self.subTest(container=container, browser=browser):
                    self.assert_local(
                        ["https://example.com/"], container=container, browser=browser
                    )

    def test_slack_keeps_work_dev_chrome_route(self):
        url = "https://example.com/"
        self.assertEqual(
            self.invoke([url], flatpak="com.slack.Slack"),
            [
                "flatpak-spawn",
                [
                    "--host",
                    "timeout",
                    "10",
                    "/usr/bin/distrobox-enter",
                    "-n",
                    "work-dev",
                    "--",
                    "/usr/bin/google-chrome-stable",
                    url,
                ],
            ],
        )

    def test_other_flatpaks_do_not_take_the_slack_route(self):
        url = "https://example.com/"
        self.assertEqual(
            self.invoke([url], flatpak="other.Application"),
            ["distrobox-host-exec", [str(self.system_opener), url]],
        )

    def test_dispatch_failures_are_propagated(self):
        for argument in ("https://example.com/", "relative.py"):
            with self.subTest(argument=argument):
                self.invoke([argument], code=42)

    def test_no_arguments_are_forwarded_to_local_usage(self):
        self.assert_local([])

    def test_firefox_desktop_entry_uses_host_defaults_not_a_missing_binary(self):
        entry = DESKTOP.read_text()
        self.assertIn("Exec=distrobox-host-exec /usr/bin/xdg-open %u\n", entry)
        self.assertNotIn("Exec=distrobox-host-exec firefox ", entry)


if __name__ == "__main__":
    unittest.main()
