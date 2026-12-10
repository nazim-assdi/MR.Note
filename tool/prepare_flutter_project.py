from pathlib import Path

# flutter create generates a starter counter widget test when adding platform
# runners. It belongs to the template app, not MR. Note's own test suite.
template_test = Path("test/widget_test.dart")
if template_test.exists():
    template_test.unlink()
