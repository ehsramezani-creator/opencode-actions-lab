import json
import os
import time
import unittest
from pathlib import Path


def current_task_id():
    event_path = os.environ.get("GITHUB_EVENT_PATH")
    if not event_path:
        return ""
    event = json.loads(Path(event_path).read_text(encoding="utf-8"))
    return event.get("client_payload", {}).get("task_id", "")


class Group2AcceptanceTests(unittest.TestCase):
    def test_runner_acceptance(self):
        task_id = current_task_id()

        if task_id.startswith("group2-fail"):
            self.fail("Intentional Group 2 failure test")

        if task_id.startswith("group2-timeout"):
            time.sleep(605)

        self.assertTrue(True)


if __name__ == "__main__":
    unittest.main()
