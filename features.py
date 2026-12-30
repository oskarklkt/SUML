from dataclasses import dataclass
from typing import Literal


@dataclass(frozen=True)
class Feature:
    name: str
    question: str
    min_value: float
    max_value: float
    default: float
    step: float = 1
    widget: Literal["slider", "number"] = "slider"
    help: str = ""
    unit: str = ""


# Kolejność pytań w formularzu; model otrzymuje cechy według nazw.
FEATURES = [
    Feature(
        name="gpa_score_avg",
        question="Jaka jest Twoja aktualna średnia ocen?",
        min_value=0,
        max_value=100,
        default=70,
        widget="number",
        help="w skali 0-100, w takiej skali uczono model",
    ),
    Feature(
        name="attendance_rate",
        question=(
            "Jaki procent zajęć, na które jesteś zapisany/a, "
            "udało Ci się dotychczas odbyć?"
        ),
        min_value=0,
        max_value=100,
        default=85,
        unit="%",
    ),
    Feature(
        name="missed_submissions_count",
        question=(
            "Ile obowiązkowych prac, zadań lub projektów nie zostało przez "
            "Ciebie oddanych w bieżącym semestrze?"
        ),
        min_value=0,
        max_value=20,
        default=0,
        widget="number",
    ),
    Feature(
        name="study_hours_per_week",
        question=(
            "Ile godzin tygodniowo średnio poświęcasz na naukę "
            "poza obowiązkowymi zajęciami?"
        ),
        min_value=0,
        max_value=60,
        default=15,
        unit=" h",
    ),
    Feature(
        name="sleep_hours_per_day",
        question="Ile godzin średnio śpisz na dobę?",
        min_value=3,
        max_value=12,
        default=7,
        step=0.5,
        unit=" h",
    ),
    Feature(
        name="stress_level_scale",
        question="Jak oceniasz swój obecny poziom stresu związany ze studiami?",
        min_value=0,
        max_value=10,
        default=5,
        help="0 - bardzo niski poziom stresu, 10 - bardzo wysoki poziom stresu",
    ),
    Feature(
        name="burnout_score",
        question=(
            "Jak oceniasz poziom wyczerpania i przeciążenia obowiązkami akademickimi?"
        ),
        min_value=0,
        max_value=10,
        default=5,
        help="0 - brak, 10 - bardzo wysoki",
    ),
    Feature(
        name="anxiety_score",
        question=(
            "Jak często odczuwasz niepokój lub nadmierne zamartwianie się "
            "w związku ze studiami i codziennymi obowiązkami?"
        ),
        min_value=0,
        max_value=10,
        default=5,
        help="0 - wcale, 10 - bardzo często",
    ),
]
