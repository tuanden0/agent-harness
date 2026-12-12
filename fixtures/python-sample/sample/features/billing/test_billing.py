from sample.features.billing.billing import total


def test_total():
    assert total([100, 250]) == 350
    assert total([]) == 0
