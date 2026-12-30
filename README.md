# Ryzyko na studiach

**[Otwórz aplikację w chmurze](https://suml-student-risk.happyglacier-9d3df9ed.germanywestcentral.azurecontainerapps.io)**

Aplikacja szacuje ryzyko problemów na studiach na podstawie ośmiu odpowiedzi dotyczących nauki, frekwencji, snu i samopoczucia. Wynik oblicza model Random Forest. Aplikacja ma charakter edukacyjny i nie służy do diagnozy.

## Technologie

- **Python 3.13, Streamlit** — interfejs aplikacji.
- **scikit-learn, pandas, joblib** — model i predykcja.
- **Docker** — konteneryzacja.
- **Azure Container Apps, Terraform** — infrastruktura chmurowa.
- **GitHub Actions, GHCR** — CI/CD i rejestr obrazów.
- **pytest, Ruff** — testy i kontrola jakości kodu.

## Uruchomienie lokalne

W katalogu projektu, z zainstalowanym Pythonem 3.13:

```bash
python3.13 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
streamlit run app.py
```

W PowerShell zamiast `source .venv/bin/activate` użyj `.venv\Scripts\Activate.ps1`.

Otwórz **http://localhost:8501**.
