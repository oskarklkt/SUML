from pathlib import Path

import joblib
import pandas as pd
from sklearn.ensemble import RandomForestClassifier

MODEL_PATH = Path(__file__).parent / "model" / "student_risk_model.pkl"


def load_model(path: Path = MODEL_PATH) -> RandomForestClassifier:
    """Wczytuje zapisany model predykcji ryzyka."""
    return joblib.load(path)


def predict_risk(model: RandomForestClassifier, values: dict[str, float]) -> float:
    """Zwraca prawdopodobieństwo klasy 1, zachowując kolejność cech modelu."""
    row = pd.DataFrame([values], columns=model.feature_names_in_)
    risk_class_index = list(model.classes_).index(1)
    return float(model.predict_proba(row)[0, risk_class_index])
