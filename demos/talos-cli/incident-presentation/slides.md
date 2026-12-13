---
theme: default
colorSchema: dark
title: Nie ma SSH. Jest awaria. Jak diagnozować Kubernetes na Talos Linux?
info: |
  Mateusz Urbanek. Krótka prezentacja z demonstracją awarii kubelet na Talos v1.14.2.
fonts:
  provider: none
---

<div class="eyebrow">Talos Linux v1.14.2 · demo operatorskie · 15–20 minut</div>

# Nie ma SSH.<br>Jest awaria.

## Jak diagnozować Kubernetes na Talos Linux?

<p class="byline">Mateusz Urbanek</p>

<!--
0:30. Nie zaczynaj od historii Talosa. Zaczynamy od awarii workera.
Talos nie ma wbudowanego SSH ani powłoki hosta; diagnozę wykonujemy przez API.
Zapowiedź: popsujemy konfigurację kubelet, odczytamy przyczynę i sprawdzimy naprawę.
-->

---

# Dwa API. Dwa źródła dowodów.

<div class="choices">
  <div><span class="number">01</span><b>Kubernetes -> kubectl</b><span>Co widzi klaster? Node, Pod, zdarzenia.</span></div>
  <div><span class="number">02</span><b>Talos -> talosctl</b><span>Co dzieje się na węźle? Usługi, logi, runtime.</span></div>
</div>

<p class="takeaway">Node NotReady != niedostępny system.</p>

<!--
1:00. Nie utożsamiaj NotReady z awarią Kubernetes API ani utratą maszyny.
Talos API może działać, gdy kubelet lub Kubernetes API nie działa.
Brak SSH nie oznacza braku uprzywilejowanego dostępu do hosta: API jest potężne.
-->

---

# Mały lab. Jedna kontrolowana awaria.

<div class="split">
  <div><span class="label blue">Control plane + worker</span><p>Talos v1.14.2 w Dockerze. Heartbeat przypięty do workera.</p></div>
  <div><span class="label coral">Błędny argument kubelet</span><p>Psujemy tylko usługę na workerze. Control plane pozostaje dostępny.</p></div>
</div>

<p class="small muted">Kontenery Talosa współdzielą jądro hosta. To nie jest demonstracja bootowania VM ani awarii dysku.</p>

<!--
1:00. Przed pokazem: z demos/talos-cli/ uruchom make lab incident-prepare. Przygotuj drugi terminal.
Skrypty wymagają lokalnego markera własności, jawnego workera i konfiguracji tego labu.
Nie wykonujemy mutacji na cudzym klastrze. Ten konkretny scenariusz działa wyłącznie z backendem Docker.
-->

---

# Najpierw potwierdź cel

```bash
# Z katalogu demos/talos-cli/incident-presentation
DEMO=../demos/06-no-ssh-incident
source "$DEMO/common.sh"
assert_worker
t version
k get nodes
```

<p class="small muted"><code>t</code> i <code>k</code> wskazują wyłącznie ten lab. Endpoint przyjmuje połączenie Talos; node jest celem żądania.</p>

<!--
1:00. To fragment objaśniający, nie dodatkowa instrukcja ręcznego wstrzykiwania awarii.
common.sh definiuje t i k: t ustawia --talosconfig, --endpoints i --nodes, k ustawia --kubeconfig.
Endpoint to control plane, NODE to worker. Żadne z poleceń nie polega na domyślnym kontekście operatora.
Preflight porównuje IP workera w Kubernetes i nazwę węzła, odrzuca control plane.
-->

---

# Poprawny YAML. Niedziałający kubelet.

```yaml
# fault.yaml — tylko jednorazowy worker
apiVersion: v1alpha1
kind: KubeletConfig
extraArgs:
  sysops-demo-invalid-flag: "true"
```

<p class="warning">Schema nie sprawdza, czy kubelet zna każdy argument CLI.</p>
<p class="small muted">Skrypt podgląda patch, stosuje go w trybie <code>no-reboot</code> i czeka na Ready=False lub Unknown.</p>

<!--
1:00. Faktyczny fault.yaml przechodzi talosctl validate po scaleniu z pełną konfiguracją, a potem kubelet odrzuca nieznaną flagę.
To celowo sztuczna, mała awaria: jednoznaczny komunikat zamiast losowych usterek sieci.
W Talos v1.14.2 service kubelet stop jest odrzucane przez API. Dlatego nie używamy stop/start jako scenariusza.
Mutację wykonuje demo.sh z pułapką naprawiającą konfigurację na EXIT/INT/TERM, nie ręcznie z tej planszy.
-->

---

# Nie restartuj w ciemno. Przeczytaj błąd.

```bash
t service kubelet
t logs kubelet --tail 15
t containers --namespace cri
```

<p class="takeaway">Szukamy: <code>unknown flag</code>.</p>
<p class="small muted">Kubelet może nie działać, choć istniejące kontenery nadal pracują.</p>

<!--
1:00. Oczekiwany dowód: service pokazuje Waiting / Health Fail oraz komunikat z nieznaną flagą.
Log zawiera failed to parse kubelet flag: unknown flag: --sysops-demo-invalid-flag.
Lista CRI pokazuje runtime bez pytania Kubernetes API. cri to selektor runtime w Talos CLI, nie namespace Kubernetes.
dmesg jest przydatnym narzędziem dla problemów jądra, ale nie uruchamiamy go na scenie: lab Docker współdzieli jądro hosta.
-->

---

# Napraw przyczynę. Potwierdź wynik.

```yaml
# recover.yaml — null wyłącza ten argument CLI
apiVersion: v1alpha1
kind: KubeletConfig
extraArgs:
  sysops-demo-invalid-flag: null
```

<p class="small muted">Podgląd -> patch <code>no-reboot</code>-> Node Ready -> rollout i logi heartbeat.</p>
<p class="warning">Sukces RPC nie jest dowodem odzyskania sprawności.</p>

<!--
1:00. null wyłącza dany argument w Talos Args: kubelet nie dostaje tej flagi. Klucz pozostaje jako wyłączony override; nie obiecujemy identyczności bajtowej konfiguracji.
Nie nadpisujemy obrazu kubelet ani innych extraArgs. Nie trzeba rebootować węzła.
Skrypt czeka do 180 s na Ready, sprawdza rollout, rozmieszczenie podów oraz odczyt logów heartbeat.
To weryfikacja konkretnego workloadu, nie dowód sprawności dowolnej aplikacji.
-->

---

# Teraz terminal

<div class="big-command">make incident</div>

<p>Z katalogu <code>demos/talos-cli/</code>. DemoMagic pokazuje i wykonuje rzeczywiste polecenia.</p>
<p class="small muted">Błędny argument -> NotReady -> logi przez Talos -> naprawa -> Ready i heartbeat.</p>
<p class="warning">Awaria przerwała pokaz? <code>make incident-cleanup</code></p>

<!--
4:00. Przełącz na przygotowany terminal w demos/talos-cli/ i uruchom make incident.
Domyślnie przebieg jest automatyczny. Aby dodać symulowane wpisywanie, uruchom DEMO_TYPING_SPEED=30 make incident; wymagane jest pv. Skrypt nie czeka na Enter między poleceniami.
Skrypt ma ograniczone oczekiwanie i potrafi obsłużyć Ready False oraz Unknown. Talos pozostaje osiągalny, a Kubernetes API nie jest psute.
Wskazuj przyczynę w logu, nie czytaj wszystkich linii. Pułapka naprawy działa best effort: nie przeżyje SIGKILL ani utraty hosta/API.
Ręczny recovery: make incident-cleanup. W razie niedostępności API użyj kanału poza pasmem.
-->

---

# Odkrywaj zasoby. Nie zgaduj aliasów.

```bash
t get rd kubeletstatuses.kubernetes.talos.dev
t get kubeletstatuses.kubernetes.talos.dev
```

<p class="small muted">Samo <code>t get rd</code> pokazuje katalog typów. Pełna nazwa unika kolizji krótkich aliasów.</p>
<p class="takeaway">Zasób statusu != pełna konfiguracja z sekretami.</p>

<!--
0:45. Ten krok jest też w skrypcie przed naprawą. Wspieramy odkrywanie zamiast kucia aliasów na pamięć.
KubeletStatus pokazuje obraz, ale sam w sobie nie potwierdza zdrowia procesu: zestawiamy go z service/logs i stanem Node.
Nie pokazujemy pełnego machineconfig: zawiera sekrety. Skrypt dry-run pokazuje ograniczony diff, nie cały dokument.
Pokazujemy też KubeNodeConfig z etykietą sysops-demo: inspected wyłącznie jako dry-run. Ta etykieta nie naprawia kubelet.
-->

---

# Gdy nie odpowiada API Kubernetes

```bash
t containers --namespace cri
t logs --namespace cri "$CONTAINER_ID" --tail 30
```

<p class="small muted">Wybierz ID kontenera z listy na właściwym węźle. Kontenerów control plane szukaj na control plane, nie na workerze.</p>
<p class="takeaway">To osobna gałąź diagnozy, nie awaria z naszego demo.</p>

<!--
0:45. Nie twierdzimy, że przećwiczyliśmy awarię Kubernetes API: celowo uszkodziliśmy kubelet workera.
Ten slajd pokazuje, gdzie szukać dowodów, jeśli API Kubernetes naprawdę nie działa, a Talos odpowiada.
CONTAINER_ID to rzeczywisty identyfikator z listy, nie nazwa poda. Dla control plane trzeba świadomie zmienić cel; helper t jest przypięty do workera.
-->

---

# Gdy nie odpowiada API Talosa

<div class="split">
  <div><span class="label blue">Najpierw dostęp</span><p>Endpoint, trasa, port API, poświadczenia, inny dostępny endpoint.</p></div>
  <div><span class="label yellow">Potem poza pasmem</span><p>Konsola VM, konsola szeregowa albo BMC. Bez obietnicy zdalnej naprawy przez niedostępne API.</p></div>
</div>

<p class="small muted"><code>--insecure</code> wybiera maintenance service. Nie omija uwierzytelniania skonfigurowanego węzła.</p>

<!--
0:45. Odróżnij timeout sieciowy od błędu uwierzytelnienia. Gdy padł jeden endpoint, inny może pośredniczyć; gdy węzeł nie ma sieci, też może go nie osiągnąć.
Ta gałąź jest omówieniem, a nie przetestowanym scenariuszem labu. Konsola nie daje automatycznie powłoki.
Uprzywilejowane debugowanie: talosctl debug może uruchomić kontener z obrazu lub lokalnego archiwum. Nie tworzy archiwum; jest mutujące i nie jest pierwszym krokiem tego pokazu.
-->

---

# Dowód przed zmianą. Dowód po zmianie.

<div class="workflow"><span>Cel</span><span>Dostępne API</span><span>Usługa + log</span><span>Mała poprawka</span><span>Node + workload</span></div>

<p class="takeaway">Brak SSH zmienia narzędzia.<br>Nie zmienia obowiązku diagnozy.</p>

<div class="sources"><a href="https://github.com/siderolabs/talos/blob/v1.14.2/website/content/v1.14/reference/cli.md">CLI v1.14.2</a> · <a href="https://github.com/paxtonhare/demo-magic">DemoMagic</a> · <a href="https://sli.dev">Slidev</a></div>

<!--
0:30 plus pytania. Zostaw odbiorcom jedną procedurę, nie listę wszystkich narzędzi.
Awaria w tym pokazie: zły argument kubelet, nie utrata hosta, dysku, control plane ani etcd.
Etap prezentacji i skrypty są wersjonowane razem. Przed pokazem ponów lab rehearsal na tej samej wersji.
-->
