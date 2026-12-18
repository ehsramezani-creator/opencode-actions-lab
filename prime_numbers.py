#!/usr/bin/env python3
"""Read two integers and print all prime numbers in the inclusive range."""

import sys


def parse_integer(prompt):
    """Return the integer entered by the user, or exit with an error."""
    try:
        raw = input(prompt)
    except (EOFError, KeyboardInterrupt):
        raise SystemExit("\nError: no input provided.")

    text = raw.strip()
    try:
        return int(text)
    except ValueError:
        raise SystemExit(f"Error: '{text}' is not a valid integer.")


def is_prime(number):
    """Return True if number is a prime number."""
    if number < 2:
        return False
    if number in (2, 3):
        return True
    if number % 2 == 0 or number % 3 == 0:
        return False

    divisor = 5
    while divisor * divisor <= number:
        if number % divisor == 0 or number % (divisor + 2) == 0:
            return False
        divisor += 6
    return True


def main():
    first_number = parse_integer("Enter the first integer: ")
    second_number = parse_integer("Enter the second integer: ")

    lower = min(first_number, second_number)
    upper = max(first_number, second_number)

    primes = [number for number in range(lower, upper + 1) if is_prime(number)]

    print(f"Prime numbers between {lower} and {upper} (inclusive):")
    if primes:
        print(", ".join(str(number) for number in primes))
    else:
        print("No prime numbers were found in this range.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
