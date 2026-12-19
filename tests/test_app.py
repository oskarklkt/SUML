from pathlib import Path

from streamlit.testing.v1 import AppTest

from predictor import FEATURES, load_model, predict_risk

APP_PATH = Path(__file__).parent.parent / "app.py"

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


def test_app_shows_prediction():
    app = AppTest.from_file(str(APP_PATH), default_timeout=60).run()
    assert not app.exception
    assert app.title[0].value == "Czy studia Cię przytłaczają?"

    app.button[0].click().run()
    assert not app.exception
    assert app.metric[0].label == "Prawdopodobieństwo zagrożenia"


def test_form_has_all_questions():
    app = AppTest.from_file(str(APP_PATH), default_timeout=60).run()
    labels = [w.label for w in [*app.slider, *app.number_input]]
    assert sorted(labels) == sorted(f.question for f in FEATURES)
