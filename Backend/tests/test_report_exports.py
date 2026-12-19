from app.routers.reports import safe_csv_text


def test_csv_text_sanitizes_spreadsheet_formulas():
    assert safe_csv_text("=1+1") == "'=1+1"
    assert safe_csv_text("+SUM(A1:A2)") == "'+SUM(A1:A2)"
    assert safe_csv_text("@cmd") == "'@cmd"


def test_csv_text_preserves_normal_text_and_empty_values():
    assert safe_csv_text("Employee One") == "Employee One"
    assert safe_csv_text(None) == ""
