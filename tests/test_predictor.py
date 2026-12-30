from types import SimpleNamespace

import numpy as np
import pytest

from features import FEATURES
from predictor import load_model, predict_risk

GOOD_STUDENT = {
    "gpa_score_avg": 90,
    "attendance_rate": 98,
    "missed_submissions_count": 0,
    "burnout_score": 2,
    "stress_level_scale": 2,
    "anxiety_score": 2,
    "study_hours_per_week": 30,
    "sleep_hours_per_day": 8,
}
STRUGGLING_STUDENT = {
    "gpa_score_avg": 40,
    "attendance_rate": 50,
    "missed_submissions_count": 10,
    "burnout_score": 9,
    "stress_level_scale": 9,
    "anxiety_score": 9,
    "study_hours_per_week": 5,
    "sleep_hours_per_day": 5,
}


def test_model_matches_features():
    model = load_model()
    assert set(model.feature_names_in_) == {f.name for f in FEATURES}


def test_risk_is_higher_for_struggling_student():
    model = load_model()
    good = predict_risk(model, GOOD_STUDENT)
    bad = predict_risk(model, STRUGGLING_STUDENT)
    assert good < 0.5 < bad


def test_prediction_uses_model_feature_order():
    model = load_model()
    reversed_values = dict(reversed(list(GOOD_STUDENT.items())))
    assert predict_risk(model, reversed_values) == pytest.approx(
        predict_risk(model, GOOD_STUDENT), abs=1e-12
    )


def test_prediction_selects_risk_class_by_label():
    model = SimpleNamespace(
        feature_names_in_=["score"],
        classes_=[1, 0],
        predict_proba=lambda row: np.array([[0.8, 0.2]]),
    )
    assert predict_risk(model, {"score": 50}) == 0.8
