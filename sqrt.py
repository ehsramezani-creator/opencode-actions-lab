#!/usr/bin/env python3
"""Read a number from the user and print its square root."""

import math
import sys


def main():
    try:
        raw = input("Enter a number: ")
    except (EOFError, KeyboardInterrupt):
        print("\nNo input provided.", file=sys.stderr)
        return 1

    try:
        value = float(raw.strip())
    except ValueError:
        print(f"Error: '{raw.strip()}' is not a valid number.", file=sys.stderr)
        return 1

    if math.isnan(value) or math.isinf(value):
        print("Error: input must be a finite real number.", file=sys.stderr)
        return 1

    if value < 0:
        print("Error: cannot calculate the square root of a negative number.", file=sys.stderr)
        return 1

    if value == 0:
        value = 0.0

    print(f"Square root of {raw.strip()} is {math.sqrt(value)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
