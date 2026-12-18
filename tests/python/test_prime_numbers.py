import contextlib
import io
import unittest
from unittest.mock import patch

import prime_numbers


class TestIsPrime(unittest.TestCase):
    def test_prime_numbers(self):
        for number in (2, 3, 5, 7, 11, 97):
            with self.subTest(number=number):
                self.assertTrue(prime_numbers.is_prime(number))

    def test_non_prime_numbers(self):
        for number in (-5, 0, 1, 4, 9, 25, 100):
            with self.subTest(number=number):
                self.assertFalse(prime_numbers.is_prime(number))


class TestParseInteger(unittest.TestCase):
    @patch("builtins.input", return_value=" 42 ")
    def test_valid_integer(self, mock_input):
        self.assertEqual(prime_numbers.parse_integer("Number: "), 42)

    @patch("builtins.input", return_value="abc")
    def test_invalid_integer(self, mock_input):
        with self.assertRaises(SystemExit):
            prime_numbers.parse_integer("Number: ")

    @patch("builtins.input", side_effect=EOFError)
    def test_missing_input(self, mock_input):
        with self.assertRaises(SystemExit):
            prime_numbers.parse_integer("Number: ")


class TestMain(unittest.TestCase):
    def run_main(self, first, second):
        output = io.StringIO()
        with patch("builtins.input", side_effect=[str(first), str(second)]):
            with contextlib.redirect_stdout(output):
                result = prime_numbers.main()
        return result, output.getvalue()

    def test_normal_range(self):
        result, output = self.run_main(10, 20)
        self.assertEqual(result, 0)
        self.assertIn("11, 13, 17, 19", output)

    def test_reversed_range(self):
        result, output = self.run_main(20, 10)
        self.assertEqual(result, 0)
        self.assertIn("11, 13, 17, 19", output)

    def test_range_without_primes(self):
        result, output = self.run_main(14, 16)
        self.assertEqual(result, 0)
        self.assertIn("No prime numbers were found", output)

    def test_single_prime_endpoint(self):
        result, output = self.run_main(2, 2)
        self.assertEqual(result, 0)
        self.assertIn("2", output)

    def test_negative_range(self):
        result, output = self.run_main(-5, 5)
        self.assertEqual(result, 0)
        self.assertIn("2, 3, 5", output)


if __name__ == "__main__":
    unittest.main()
