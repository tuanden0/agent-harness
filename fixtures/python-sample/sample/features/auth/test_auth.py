import pytest

from sample.features.auth.auth import valid


@pytest.mark.parametrize(
    ("user", "password", "want"),
    [("alice", "pw", True), ("  ", "pw", False), ("alice", "", False)],
)
def test_valid(user, password, want):
    assert valid(user, password) is want
