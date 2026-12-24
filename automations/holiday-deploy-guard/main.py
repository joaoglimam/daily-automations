"""Block a deploy (exit 1) when the date is a public holiday, using the Nager.Date API."""

import argparse
import re
import sys
from dataclasses import dataclass
from datetime import date
from typing import Any, Protocol

import requests

API = "https://date.nager.at/api/v3/PublicHolidays/{year}/{country}"

# Exit codes a pipeline step can branch on.
ALLOWED, BLOCKED, USAGE, API_ERROR = 0, 1, 2, 3


class HttpSession(Protocol):
    """The part of requests.Session this script uses, so tests can pass a fake."""

    def get(self, url: str, timeout: float) -> Any: ...


@dataclass(frozen=True)
class Holiday:
    day: date
    name: str
    regions: tuple[str, ...]  # Empty for a national holiday.
    public: bool

    @classmethod
    def from_api(cls, item: dict[str, Any]) -> "Holiday":
        return cls(
            day=date.fromisoformat(item["date"]),
            name=item["name"],
            regions=() if item.get("global", True) else tuple(item.get("counties") or ()),
            # Bank-only and optional days (for example Carnival in Brazil) do not block.
            public="Public" in (item.get("types") or ["Public"]),
        )


def fetch_holidays(year: int, country: str, session: HttpSession, timeout: float) -> list[Holiday]:
    """Download the holidays of one year. Raises requests.RequestException, ValueError or TypeError."""
    response = session.get(API.format(year=year, country=country), timeout=timeout)
    response.raise_for_status()  # 404 means the API has no data for that country.
    items = response.json()
    if not isinstance(items, list):
        raise TypeError("the API did not return a list of holidays")
    return [Holiday.from_api(item) for item in items]


def find_holiday(holidays: list[Holiday], day: date, region: str | None) -> Holiday | None:
    """Return the public holiday on `day`: national ones, plus those of `region` if given."""
    for holiday in holidays:
        if holiday.day != day or not holiday.public:
            continue
        if not holiday.regions or (region is not None and region in holiday.regions):
            return holiday
    return None


def today() -> date:
    return date.today()


def country_code(text: str) -> str:
    code = text.upper()
    if not re.fullmatch(r"[A-Z]{2}", code):
        raise argparse.ArgumentTypeError("use a two-letter ISO 3166-1 code, for example BR")
    return code


def region_code(text: str) -> str:
    code = text.upper()
    if not re.fullmatch(r"[A-Z]{2}-[A-Z0-9]{1,3}", code):
        raise argparse.ArgumentTypeError("use an ISO 3166-2 code, for example BR-SP")
    return code


def main(argv: list[str] | None = None, session: HttpSession | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--country", required=True, type=country_code, help="for example BR")
    parser.add_argument(
        "--region", type=region_code, help="also block regional holidays, e.g. BR-SP"
    )
    parser.add_argument("--date", type=date.fromisoformat, help="YYYY-MM-DD (default: today)")
    parser.add_argument("--timeout", type=float, default=10.0, help="seconds (default: 10)")
    parser.add_argument(
        "--allow-on-error",
        action="store_true",
        help="let the deploy go when the API cannot be reached (default: block)",
    )
    args = parser.parse_args(argv)
    if args.region and not args.region.startswith(f"{args.country}-"):
        parser.error(f"--region {args.region} is not in --country {args.country}")
    day = args.date or today()

    try:
        holidays = fetch_holidays(
            day.year, args.country, session or requests.Session(), args.timeout
        )
    except (requests.RequestException, ValueError, KeyError, TypeError) as error:
        print(f"ERROR: could not check the holidays for {args.country}: {error}", file=sys.stderr)
        if args.allow_on_error:
            print("WARNING: --allow-on-error is set, so the deploy is allowed.", file=sys.stderr)
            return ALLOWED
        return API_ERROR

    holiday = find_holiday(holidays, day, args.region)
    where = args.region or args.country
    if holiday:
        print(f"BLOCKED: {day} is {holiday.name} ({where}). Deploy on the next working day.")
        return BLOCKED
    print(f"OK: {day} is not a public holiday in {where}.")
    return ALLOWED


if __name__ == "__main__":
    sys.exit(main())
