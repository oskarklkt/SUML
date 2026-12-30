# SUML — ryzyko problemów na studiach

Repozytorium wdrożeniowe: https://github.com/oskarklkt/SUML — fork projektu zespołu https://github.com/hannakoltuniak/SUML.

**Działająca aplikacja:** [Otwórz aplikację w Azure](https://suml-student-risk.happyglacier-9d3df9ed.germanywestcentral.azurecontainerapps.io).

Aplikacja Streamlit zbiera osiem odpowiedzi i wyświetla prawdopodobieństwo klasy 1 z zapisanego modelu Random Forest. Wynik jest demonstracją edukacyjną, nie diagnozą. Model znajduje się w `model/student_risk_model.pkl`; scikit-learn pozostaje przypięty do wersji 1.6.1 zgodnej z artefaktem. Nie zastępuj go przypadkową wersją z globalnego środowiska Python.

## Uruchomienie lokalne

Wymagany Python 3.13:

```bash
python3.13 -m venv .venv
source .venv/bin/activate
pip install -r requirements-dev.txt
pytest
ruff check .
ruff format --check .
streamlit run app.py
```

## Docker

```bash
docker build -t suml:local .
docker run --rm --name suml-local -p 8501:8501 suml:local
```

Otwórz http://localhost:8501. Obraz działa jako użytkownik bez uprawnień root i ma healthcheck `/_stcore/health`. Dockerfile kopiuje tylko kod, model i zależności. Azure wymaga obrazu `linux/amd64`; GitHub Actions buduje go na tej architekturze.

## Architektura wdrożenia

`GitHub main → testy/Ruff → budowa i test kontenera → GHCR → Azure Container Apps → HTTPS`

Terraform tworzy grupę zasobów, środowisko Container Apps Consumption, aplikację, Log Analytics oraz tożsamość zaufaną dla GitHub Actions przez OIDC. Tożsamość ma rolę Container Apps Contributor tylko na tej aplikacji. Infrastruktura jest zarządzana przez Terraform lokalnie, a kolejne wersje obrazu wdraża GitHub Actions. Zmiany obrazu są celowo wyłączone z późniejszych porównań Terraform (`ignore_changes`), aby apply nie cofnął wydania. Azure normalizuje też domyślne schematy HTTP sond, domyślne interwały skalowania i mapowanie ruchu Single do pustych wartości w odpowiedzi API; AzureRM 4.81 odczytuje je jako puste/0. Dla tych konkretnych pól ustawiono wąskie `ignore_changes`. Porty, ścieżki, progi sond, CPU/RAM i liczba replik nadal są zarządzane przez Terraform. Jeżeli w przyszłości zmieniasz domyślne protokoły lub interwały, przejrzyj te wyjątki.

Używamy istniejącego GHCR zamiast dodatkowego płatnego rejestru ACR. Obraz musi być publiczny. Oznacza to publiczną dostępność kodu aplikacji i modelu zawartych w obrazie; nie umieszczaj tam sekretów ani danych użytkowników.

## Pierwsze wdrożenie — kolejność ma znaczenie

1. Aktywuj subskrypcję Azure. Jeśli masz uprawnienia studenckie, sprawdź [Azure for Students](https://azure.microsoft.com/free/students/). Konto Microsoft bez aktywnej subskrypcji nie wystarcza. Przed tworzeniem zasobów sprawdź limity i ustaw budżet w Cost Management.
2. Zainstaluj [Azure CLI](https://learn.microsoft.com/cli/azure/install-azure-cli) i [Terraform](https://developer.hashicorp.com/terraform/install). Lokalne kontrole wykonano Terraform 1.14.3. Potrzebujesz prawa tworzenia zasobów i przypisywania ról (np. Owner w wybranej subskrypcji); sam Contributor nie wystarczy do utworzenia przypisania roli dla pipeline.
3. Wprowadź zmiany do repozytorium i uruchom workflow CI/CD na `main`. Etap Deploy będzie pominięty do chwili ustawienia zmiennych Azure. Sprawdź, że testy i publikacja obrazu przeszły.
4. W GitHub otwórz profil właściciela repozytorium → Packages → `suml` → Package settings → Change visibility → Public. Publiczne repozytorium samo nie zapewnia publiczności pakietu. Połącz pakiet z repozytorium `oskarklkt/SUML` (Connect repository). W Manage Actions access zapewnij temu repozytorium dostęp Write, jeżeli nie dziedziczy go automatycznie. Jeśli organizacja blokuje publikowanie pakietów lub wymaga zgody, właściciel musi ją nadać. Zweryfikuj pobranie obrazu bez logowania, np. na innym komputerze albo w Azure Cloud Shell.
5. Skopiuj digest `sha256:...` z logu kroku Publish image. Adres obrazu ma postać `ghcr.io/oskarklkt/suml@sha256:...`. Nie używaj przykładowego placeholdera ani `latest`.
6. Zaloguj się do właściwej subskrypcji:

```bash
az login
az account list -o table
az account set --subscription TWOJ_SUBSCRIPTION_ID
az extension add --name containerapp --upgrade
az provider register --namespace Microsoft.App --wait
az provider register --namespace Microsoft.OperationalInsights --wait
az provider register --namespace Microsoft.ManagedIdentity --wait
```

7. Przygotuj lokalne zmienne (plik jest ignorowany przez Git):

```bash
cp terraform/terraform.tfvars.example terraform/terraform.tfvars
```

W `terraform.tfvars` wpisz identyfikator subskrypcji i rzeczywisty digest publicznego obrazu. `github_repository` musi odpowiadać dokładnej nazwie repozytorium, łącznie z wielkością liter. Domyślny `germanywestcentral` został potwierdzony jako dozwolony w używanej subskrypcji Azure for Students. W innej subskrypcji sprawdź politykę Allowed resource deployment regions przed apply. Provider nie rejestruje automatycznie pozostałych usług; wymagane trzy przestrzenie nazw rejestrują polecenia powyżej.

8. Utwórz infrastrukturę po przejrzeniu planu:

```bash
terraform -chdir=terraform init
terraform -chdir=terraform fmt -check
terraform -chdir=terraform validate
terraform -chdir=terraform plan -out=deploy.tfplan
terraform -chdir=terraform apply deploy.tfplan
terraform -chdir=terraform output -raw app_url
terraform -chdir=terraform output -json github_variables
```

Plan zawiera infrastrukturę, tożsamość, federację i przypisanie roli. Nie powinien usuwać istniejących zasobów. Zachowaj `.terraform.lock.hcl` w Git. Stan jest lokalny: zabezpiecz kopię `terraform.tfstate` i nie uruchamiaj apply z kilku komputerów niezależnie. Utrata stanu komplikuje aktualizacje i sprzątanie. Nie commituj stanu, planów ani własnego tfvars. W większym zespole przenieś stan do współdzielonego backendu Azure Storage z blokowaniem.

9. W repozytorium GitHub → Settings → Secrets and variables → Actions → Variables dodaj pięć wartości z `github_variables`: `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `AZURE_RESOURCE_GROUP`, `AZURE_CONTAINER_APP`. To identyfikatory, nie hasło klienta. Pipeline korzysta z krótkotrwałego tokenu OIDC, nie wymaga `AZURE_CLIENT_SECRET`. Wymagane są uprawnienia do ustawień repozytorium.
10. Uruchom ponownie workflow na `main`. Etap Deploy musi się wykonać, nowa rewizja musi być Healthy, a jej adres jest zapisywany w podsumowaniu workflow. Propagacja uprawnień Azure po pierwszym apply może potrwać kilka minut; w razie błędu autoryzacji odczekaj i ponów workflow.
11. Otwórz aplikację w przeglądarce, wypełnij formularz i wyświetl wynik. Healthcheck potwierdza działanie serwera; test formularza potwierdza działanie modelu. Po kolejnym pushu sprawdź nową rewizję — to dowód działającego CD.

## Monitoring, koszty i utrzymanie

Azure ma sondy startup/readiness/liveness, HTTPS, maksymalnie jedną replikę, 0.5 CPU i 1 GiB RAM. Domyślne `min_replicas = 0` pozwala usypiać aplikację; pierwsze wejście może trwać dłużej. Na prezentację można ustawić 1 i wykonać apply, licząc się z kosztem stałej repliki. Brak ruchu nie gwarantuje zerowego rachunku. Log Analytics ma retencję 30 dni i dzienny limit ingestii 0.1 GB; to ograniczenie logów, nie limit całego kosztu Azure.

Sprawdzaj w Azure Portal: stan rewizji, restarty, CPU/RAM, błędy żądań i logi kontenera. Z CLI (podstaw nazwy z output Terraform):

```bash
az containerapp revision list -g rg-suml-student-risk -n suml-student-risk -o table
az containerapp logs show -g rg-suml-student-risk -n suml-student-risk --type console --tail 50
```

Odpowiedzi studentów nie są celowo zapisywane. Nie dodawaj ich do logów. Monitoring infrastruktury nie mierzy jakości predykcji ani dryfu; do tego potrzebne są dane referencyjne i późniejsze etykiety, których w repozytorium nie ma. Repo zawiera test porównujący dwa przykłady, nie pełną ocenę jakości modelu. Do obrony projektu zespół powinien wyjaśnić źródło danych, trening, walidację, metryki i ograniczenia artefaktu; tych informacji nie da się wiarygodnie odtworzyć z samego pliku `.pkl`.

Aby cofnąć wadliwą wersję, ustaw `IMAGE` na poprzedni sprawdzony digest i wykonaj `bash scripts/deploy.sh` ze zmiennymi `RESOURCE_GROUP` i `CONTAINER_APP`, po `az login`. Następnie napraw kod w Git, aby kolejne wdrożenie nie przywróciło błędu.

Po zakończeniu oceny usuń zasoby zarządzane przez ten stan:

```bash
terraform -chdir=terraform plan -destroy
terraform -chdir=terraform destroy
```

## Wymagania kursu i status

| Wymaganie | Realizacja | Co potwierdzić przy oddaniu |
| --- | --- | --- |
| Frontend | Streamlit, formularz, predykcja modelu | Wynik po wysłaniu formularza |
| Docker | Dockerfile, użytkownik non-root, healthcheck | Udana budowa i start kontenera |
| Chmura | Azure Container Apps, HTTPS | Publiczny działający adres po apply |
| CI/CD | GitHub Actions, testy, GHCR, wdrożenie OIDC | Zielony workflow wraz z Deploy i nowa rewizja |
| Terraform | Infrastruktura i uprawnienia opisane w `.tf` | Zakończony apply i zgodny stan |

Aplikacja jest wdrożona w Azure Container Apps w regionie `germanywestcentral`: https://suml-student-risk.happyglacier-9d3df9ed.germanywestcentral.azurecontainerapps.io. Publiczny formularz i predykcja zostały sprawdzone na przykładowych, domyślnych odpowiedziach (wynik 2%). To przykład testowy, a nie dane członka zespołu.

![Predykcja w aplikacji wdrożonej w Azure](docs/deployment/azure-app.jpg)

Materiały L08–L15 zostały przejrzane jako materiał referencyjny. L08 wyjaśnia Git i CI/CD; L09 lokalne kontrole jakości; L10–L12 są podstawą wdrożenia chmury, Terraform i pipeline. L13 opisuje monitoring oraz różnicę między dostępnością usługi a jakością modelu. L14–L15 dotyczą aplikacji LLM i testowania promptów; ta aplikacja używa Random Forest i nie wymaga dodawania LLM. Zachowujemy GitHub Actions i GHCR z pracy zespołu zamiast przenosić projekt do Azure DevOps.

Skrypt wdrożenia aktualizuje tylko obraz w pełnym szablonie kontenera przez ARM JSON Merge Patch; zachowuje sondy, limity i regułę skalowania z Terraform. Konfiguracja jawnie wybiera profil Consumption, maksymalnie jedną replikę i regułę HTTP z progiem 10 równoczesnych żądań.

Zgodnie z wymaganiami przekazanymi przez prowadzącego zgłoszenie do 1 stycznia 2027 powinno zawierać link do repozytorium, link do działającej aplikacji oraz imiona i nazwiska wszystkich członków zespołu. Do wiadomości należy dopisać imiona i nazwiska wszystkich członków zespołu; działający URL jest podany powyżej. Nie usuwaj zasobów przed oceną/prezentacją.

Dokumentacja: [GitHub Actions → Container Apps](https://learn.microsoft.com/azure/container-apps/github-actions), [OIDC do Azure](https://learn.microsoft.com/azure/developer/github/connect-from-azure-openid-connect), [Terraform Container App](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/container_app).

## Weryfikacja lokalna przed konfiguracją konta Azure

- Końcowy obraz `linux/amd64` zbudowany poprawnie z przypiętych `requirements.txt`.
- W tym obrazie wykonano wszystkie 4 testy (zgodność cech, predykcje dwóch profili, formularz, wynik aplikacji): 4 passed, bez ostrzeżeń o wersji modelu.
- Ruff 0.17.6: lint i formatowanie przeszły wewnątrz kontenera.
- Uruchomiona aplikacja: HTTP 200 na `/` i `/_stcore/health`.
- Terraform 1.14.3 z AzureRM 4.81.0: `init`, `fmt -check` i `validate` zakończone poprawnie; lockfile dostarczony w repozytorium.
- Skrypt wdrożenia przeszedł `bash -n`; workflow przeszedł odczyt YAML. Stan rzeczywistego wdrożenia jest opisany poniżej.

## Weryfikacja wdrożenia Azure

- Terraform utworzył 7 zasobów w regionie `germanywestcentral` dozwolonym przez politykę Azure for Students.
- Aktywny obraz pochodzi z forka: `ghcr.io/oskarklkt/suml@sha256:6061dc81b3a10e3ed19270d7c2ce904ca7164faf6656b4d0dfc154cf48241b56` (kod aplikacji z commita `534ceba`).
- Pakiet GHCR jest publiczny, powiązany z `oskarklkt/SUML`; workflow repozytorium ma uprawnienie Write do publikacji następnych wersji.
- Pięć zmiennych Azure jest ustawionych w GitHub Actions. Federacja OIDC ufa wyłącznie `repo:oskarklkt/SUML:ref:refs/heads/main`.
- Skrypt wdrożenia potwierdził aktywną, zdrową rewizję z oczekiwanym digestem obrazu i odpowiedź HTTPS `ok`. Ponowne wdrożenie tej samej wersji poprawionym skryptem ARM również przeszło.
- Końcowy `terraform plan -detailed-exitcode` zakończył się kodem 0: `No changes. Your infrastructure matches the configuration.`
- Publiczny formularz działa przez WebSocket; kliknięcie Sprawdź wynik wyświetliło predykcję 2% dla danych domyślnych.
- Pierwsze wydanie opublikowano i wdrożono lokalnie z powodu [incydentu z opóźnieniami runnerów GitHub Actions](https://www.githubstatus.com/) w trakcie wdrożenia. To nie jest jeszcze dowód udanego przebiegu CI/CD przez GitHub. Po uruchomieniu runnerów trzeba sprawdzić zielony workflow wraz z etapem Deploy.
