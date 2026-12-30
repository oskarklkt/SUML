from pathlib import Path

from streamlit.testing.v1 import AppTest

from features import FEATURES

APP_PATH = Path(__file__).parent.parent / "app.py"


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
