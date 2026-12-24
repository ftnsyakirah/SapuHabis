import io
import uuid

import httpx
from reportlab.pdfgen import canvas


def make_test_pdf(label):
    buffer = io.BytesIO()
    pdf = canvas.Canvas(buffer)
    pdf.drawString(72, 750, "SapuHabis TEST DOCUMENT")
    pdf.drawString(72, 720, label)
    pdf.drawString(72, 690, "Dummy data only - not a real certificate")
    pdf.save()
    return buffer.getvalue()


test_id = uuid.uuid4().hex[:8]
email = f"sapuhabis-test-{test_id}@example.com"

data = {
    "account_type": "food_business",
    "company_name": "SapuHabis Test Business",
    "registration_no": f"TEST-{test_id}",
    "business_type": "Bakery",
    "address": "Test Address, Johor",
    "contact_person": "Test User",
    "phone": "0123456789",
    "email": email,
    "password": "TestPassword123",
}

document_fields = [
    "ssm_certificate",
    "business_licence",
    "owner_id",
    "halal_certificate",
]

files = {
    field: (
        f"{field}.pdf",
        make_test_pdf(field),
        "application/pdf",
    )
    for field in document_fields
}

print("Testing registration:", email)

try:
    response = httpx.post(
        "http://127.0.0.1:8000/api/register",
        data=data,
        files=files,
        timeout=60,
    )

    print("Status:", response.status_code)
    print("Response:", response.text)

except httpx.RequestError as exc:
    print("Request failed:", exc)