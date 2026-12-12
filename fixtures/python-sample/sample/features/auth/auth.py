from sample.internal.text import normalize


def valid(user: str, password: str) -> bool:
    return normalize(user) != "" and password != ""
