import streamlit as st
from sklearn.ensemble import RandomForestClassifier

from features import FEATURES, Feature
from predictor import load_model, predict_risk

RISK_THRESHOLD = 0.5


@st.cache_resource
def get_model() -> RandomForestClassifier:
    return load_model()


def ask(feature: Feature) -> float:
    """Pokazuje pytanie jako suwak albo pole liczbowe i zwraca odpowiedź."""
    is_integer = float(feature.step).is_integer()
    cast = int if is_integer else float
    options = {
        "label": feature.question,
        "min_value": cast(feature.min_value),
        "max_value": cast(feature.max_value),
        "value": cast(feature.default),
        "step": cast(feature.step),
        "help": feature.help or None,
    }
    if feature.widget == "number":
        return st.number_input(**options)
    number_format = "%d" if is_integer else "%.1f"
    return st.slider(**options, format=number_format + feature.unit.replace("%", "%%"))


def main() -> None:
    st.set_page_config(page_title="Ryzyko na studiach", page_icon="🎓")
    st.title("Czy studia Cię przytłaczają?")
    st.write(
        "Odpowiedz na kilka pytań, a model oszacuje, "
        "czy jesteś w grupie podwyższonego ryzyka problemów na studiach."
    )

    with st.form("student_form"):
        answers = {feature.name: ask(feature) for feature in FEATURES}
        submitted = st.form_submit_button("Sprawdź wynik", type="primary")

    if submitted:
        risk = predict_risk(get_model(), answers)

        st.metric("Prawdopodobieństwo zagrożenia", f"{risk:.0%}")
        st.progress(risk)

        if risk >= RISK_THRESHOLD:
            st.error(
                "Twoje odpowiedzi wskazują na podwyższone ryzyko. "
                "Warto porozmawiać z kimś zaufanym albo skorzystać "
                "z pomocy psychologicznej na uczelni."
            )
        else:
            st.success("Twoje odpowiedzi nie wskazują na podwyższone ryzyko.")

        st.caption("To przykładowa aplikacja na zaliczenie, a nie diagnoza.")


if __name__ == "__main__":
    main()
