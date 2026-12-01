import unittest

from app.services.prescription_parser import parse_prescription_text

TEXT = "Dr. A. Rahman MBBS\nRx\n1. Tab. Napa500 mg 1+0+1 5 days\n2. Cap. Seclo20 mg 1+0+0 14 days\n3. Tab. Ace 500 mg 0+0+1 after meal"


class OcrGlueTests(unittest.TestCase):
    """Real Tesseract output often drops the space between a name and its strength."""

    def test_glued_strength_is_split(self):
        items = parse_prescription_text(TEXT, lambda *a, **k: []).items
        self.assertEqual([(i.name, i.strength) for i in items], [("Napa", "500 mg"), ("Seclo", "20 mg"), ("Ace", "500 mg")])
        self.assertEqual(items[0].duration_days, 5)
        self.assertEqual(items[1].duration_days, 14)


    def test_preserves_numbered_cream_soap_and_alternative_names(self):
        prescription = """Dr. M. Gopinath
① Cap. Itaspor 200mg x 10 days
② Episent Cream for Morning
③ Lamifun Cream for Night
④ Nizoclin Soap
⑤ Tab. Lejet / Safecet 5mg x 15 days"""

        result = parse_prescription_text(prescription, lambda *a, **k: [])
        self.assertEqual(len(result.items), 5)
        self.assertEqual(
            [item.name for item in result.items],
            ["Itaspor", "Episent", "Lamifun", "Nizoclin", "Lejet / Safecet"],
        )
        self.assertEqual(result.items[1].form, "topical")
        self.assertEqual(result.items[2].form, "topical")
        self.assertEqual(result.items[3].form, "topical")
        self.assertEqual(result.items[4].strength, "5mg")
        self.assertTrue(all(item.needs_review for item in result.items))


    def test_unknown_medicines_with_strength_are_kept_for_review(self):
        prescription = """Amoxicillin 500mg caps
Paracetamol 500mg PRN"""
        result = parse_prescription_text(prescription, lambda *a, **k: [])
        self.assertEqual(
            [item.name for item in result.items],
            ["Amoxicillin", "Paracetamol"],
        )
        self.assertEqual(
            [item.strength for item in result.items],
            ["500mg", "500mg"],
        )
        self.assertTrue(all(item.needs_review for item in result.items))

    def test_iv_dextrose_and_ors_are_kept_for_review(self):
        prescription = """10 5% Dextrose (IV) stat.
ORS 2 sachets."""
        result = parse_prescription_text(prescription, lambda *a, **k: [])
        self.assertEqual(
            [item.name for item in result.items],
            ["Dextrose", "ORS"],
        )
        self.assertEqual(result.items[0].strength, "5%")
        self.assertTrue(all(item.needs_review for item in result.items))

    def test_dosage_only_line_is_not_a_medicine(self):
        result = parse_prescription_text(
            "1 cap PO TTD x 7 days",
            lambda *a, **k: [],
        )
        self.assertEqual(result.items, [])


if __name__ == "__main__":
    unittest.main()
