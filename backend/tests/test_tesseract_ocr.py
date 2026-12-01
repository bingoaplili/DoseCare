import unittest

from app.services.tesseract_ocr import choose_languages, has_bengali, parse_tsv, read_image

HEAD = "level\tpage_num\tblock_num\tpar_num\tline_num\tword_num\tleft\ttop\twidth\theight\tconf\ttext"


def row(block, par, line, word, conf, text):
    return f"5\t1\t{block}\t{par}\t{line}\t{word}\t0\t0\t10\t10\t{conf}\t{text}"


class ParseTests(unittest.TestCase):
    def test_groups_words_into_lines_with_confidence(self):
        tsv = "\n".join([HEAD, row(1, 1, 1, 1, 96, "Napa"), row(1, 1, 1, 2, 90, "500"), row(1, 1, 1, 3, 94, "mg"),
                          row(1, 1, 2, 1, 30, "Seclo"), row(1, 1, 2, 2, 40, "20mg")])
        lines = parse_tsv(tsv)
        self.assertEqual([l.text for l in lines], ["Napa 500 mg", "Seclo 20mg"])
        self.assertFalse(lines[0].uncertain)
        self.assertTrue(lines[1].uncertain)  # low confidence is flagged, not hidden
        self.assertAlmostEqual(lines[0].confidence, 93.3, places=1)

    def test_empty_and_bad_input(self):
        self.assertEqual(parse_tsv(""), [])
        self.assertEqual(parse_tsv("not a tsv"), [])
        self.assertEqual(parse_tsv(HEAD + "\n" + row(1, 1, 1, 1, -1, "")), [])

    def test_bengali_detection_and_language_choice(self):
        self.assertTrue(has_bengali("প্যারাসিটামল 500 mg"))
        self.assertFalse(has_bengali("Napa 500 mg"))
        self.assertEqual(choose_languages(("eng", "osd", "ben")), "ben+eng")
        self.assertEqual(choose_languages(("eng", "osd")), "eng")
        self.assertEqual(choose_languages(("osd",)), "")

    def test_garbage_image_does_not_crash(self):
        result = read_image(b"this is not an image")
        self.assertIn(result.available, (True, False))  # either a clean 'unavailable' or an empty read
        if result.available:
            self.assertEqual(result.text.strip(), "")


if __name__ == "__main__":
    unittest.main()
