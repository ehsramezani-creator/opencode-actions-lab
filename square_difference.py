"""Calculate the difference of two squares from user-supplied numbers."""

from decimal import Decimal, InvalidOperation


def parse_number(prompt):
    """Return the numeric value entered by the user, or exit with an error."""
    try:
        raw = input(prompt).strip()
    except (EOFError, KeyboardInterrupt):
        raise SystemExit("\nError: no input provided.")
    try:
        value = Decimal(raw)
    except InvalidOperation:
        raise SystemExit("Error: please enter a valid number.")
    if not value.is_finite():
        raise SystemExit("Error: please enter a finite number.")
    return value


def format_number(value):
    """Render a Decimal without exponent notation or redundant zeros."""
    text = format(value.normalize(), "f")
    if "." in text:
        text = text.rstrip("0").rstrip(".")
    return text


def main():
    first_number = parse_number("Enter the first number: ")
    second_number = parse_number("Enter the second number: ")

    result = first_number ** 2 - second_number ** 2
    print(f"Result: {format_number(result)}")


if __name__ == "__main__":
    main()
