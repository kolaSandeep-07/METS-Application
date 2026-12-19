from datetime import date

import pytest
from pydantic import ValidationError

from app.schemas.approval import RejectRequest
from app.schemas.visit import VisitCreate, VisitUpdate


def test_visit_requires_exactly_one_customer_or_retailer():
    base = {
        "visit_date": date(2026, 12, 18),
        "purpose": "Product demonstration",
    }

    assert VisitCreate(**base, customer_id=1).customer_id == 1
    assert VisitCreate(**base, retailer_id=2).retailer_id == 2

    with pytest.raises(ValidationError):
        VisitCreate(**base)

    with pytest.raises(ValidationError):
        VisitCreate(**base, customer_id=1, retailer_id=2)


def test_visit_rejects_short_purpose():
    with pytest.raises(ValidationError):
        VisitCreate(
            customer_id=1,
            visit_date=date(2026, 12, 18),
            purpose="Hi",
        )


def test_visit_update_rejects_unknown_fields_and_explicit_nulls():
    with pytest.raises(ValidationError):
        VisitUpdate(status="approved")

    with pytest.raises(ValidationError):
        VisitUpdate(purpose=None)


def test_rejection_reason_is_trimmed_and_must_be_meaningful():
    request = RejectRequest(reason="  Insufficient visit evidence  ")
    assert request.reason == "Insufficient visit evidence"

    with pytest.raises(ValidationError):
        RejectRequest(reason="     ")



@pytest.mark.parametrize("party", [{"customer_id": 0}, {"retailer_id": -1}])
def test_visit_rejects_non_positive_party_identifiers(party):
    with pytest.raises(ValidationError):
        VisitCreate(
            **party,
            visit_date=date(2026, 12, 18),
            purpose="Product demonstration",
        )
