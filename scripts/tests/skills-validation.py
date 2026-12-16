#!/usr/bin/env python3
"""In-memory fixtures; never edit the checkout's skills or Nix module."""

import runpy
import unittest
from pathlib import Path

validate = runpy.run_path(str(Path(__file__).resolve().parents[1] / "check-skills.py"))[
    "validate"
]
MODULE = """
skills.prompt.sources.user_config = {
  advertise = "allowlist";
  ids = [ "public" # "stale"
    /* "gone" */ "native" ];
};
other.ids = [ "unrelated" ];
"""
PUBLIC = Path("public/SKILL.md")
NATIVE = Path("local/SKILL.md")


class SkillsValidation(unittest.TestCase):
    def setUp(self):
        self.shared = {
            PUBLIC: "---\nname: public\ndescription: Shared skill\n---\n![image](assets/test.png)",
            Path("public/assets/test.png"): "",
            Path("_shared/rules.md"): "# Rules\n",
        }
        self.native = {
            NATIVE: "---\nname: local\nid: native\ndescription: Local skill\n---\n"
            "[rules](../_shared/rules.md#rules) [external](https://example.org)\n"
            "`[sample](url)`\n```sh\nbash <skill-directory>/scripts/run.sh\n```",
            Path("local/scripts/run.sh"): "",
        }
        self.trees = {"agents": self.shared, "bcode": self.native}

    def test_join_and_explicit_id(self):
        self.assertEqual(validate(self.trees, MODULE), [])

    def test_missing_assets(self):
        del self.shared[Path("public/assets/test.png")]
        del self.native[Path("local/scripts/run.sh")]
        errors = "\n".join(validate(self.trees, MODULE))
        self.assertIn("missing relative target assets/test.png", errors)
        self.assertIn("missing relative target scripts/run.sh", errors)

    def test_nested_and_shared_references(self):
        self.shared[Path("_shared/rules.md")] = "[missing](other.md#details)"
        self.shared[PUBLIC] += "\n`../local/SKILL.md`"
        errors = "\n".join(validate(self.trees, MODULE))
        self.assertIn("rules.md:1: missing relative target other.md", errors)
        self.assertIn("missing relative target ../local/SKILL.md", errors)

    def test_bad_metadata(self):
        valid = self.shared[PUBLIC]
        for bad in (
            "description:",
            "description: [bad",
            "description: ''",
            "bad line",
            "description: valid\nname: public",
            "description: ok\ndisable-model-invocation: yes",
        ):
            with self.subTest(bad=bad):
                self.shared[PUBLIC] = valid.replace("description: Shared skill", bad)
                self.assertTrue(
                    validate(self.trees, MODULE)[0].startswith(
                        "configs/agents/skills/public/"
                    )
                )

    def test_duplicate_id(self):
        self.native[NATIVE] = self.native[NATIVE].replace("id: native", "id: public")
        self.assertIn("duplicate ID public", validate(self.trees, MODULE)[0])

    def test_hidden(self):
        for flag in ("disable-model-invocation", "disable_model_invocation"):
            with self.subTest(flag=flag):
                self.shared[PUBLIC] = (
                    f"---\nname: public\ndescription: Test\n{flag}: true\n---\n"
                )
                self.assertIn(
                    "public disables model invocation", validate(self.trees, MODULE)[0]
                )

    def test_bad_allowlist(self):
        for entry, reason in [
            ('"missing"', "unknown advertised ID"),
            ('"public"', "duplicate advertisement"),
            ("variable", "literal allowlist ids"),
        ]:
            with self.subTest(entry=entry):
                self.assertIn(
                    reason, validate(self.trees, MODULE.replace('"native"', entry))[0]
                )
        self.assertIn("user_config allowlist", validate(self.trees, "")[0])


if __name__ == "__main__":
    unittest.main()
