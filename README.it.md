# HoloTelemetry — overlay olografico della telemetria di Star Citizen

**HoloTelemetry** mostra la telemetria di *Star Citizen* in tempo reale — parametri vitali del personaggio, la nave che stai pilotando, scudi, alimentazione, armi, assistenze di volo, atterraggio, viaggio quantico e altro — come **widget olografici a MFD** sopra il gioco. È il compagno di [HoloInput](https://github.com/xGattoMattox/HoloInput): stesso aspetto, stesse skin, stesso modo di disporre i widget, ma al posto dei controller mostra quello che il gioco comunica.

*English: [README.md](README.md)* · *Novità: [CHANGELOG.md](CHANGELOG.md)*

> **This is an unofficial Star Citizen fansite, not affiliated with the Cloud Imperium group of companies. All content on this site not authored by its host or users are property of their respective owners.**
>
> *(Questo è un sito non ufficiale di Star Citizen, non affiliato con il gruppo di società Cloud Imperium. Tutti i contenuti di questo sito non creati dal suo autore o dai suoi utenti sono proprietà dei rispettivi titolari.)*
>
> Sito ufficiale di Star Citizen: [robertsspaceindustries.com](https://robertsspaceindustries.com)

---

## Stato della telemetria del gioco

HoloTelemetry legge il **servizio di telemetria locale ufficiale** che Star Citizen pubblica dalla versione **5.0** (gRPC su `127.0.0.1`). Che il servizio sia attivo dipende dalla build rilasciata da Cloud Imperium: in alcune build PTU è spento dal lato del gioco, e allora HoloTelemetry semplicemente aspetta (*IN ATTESA DATI TELEMETRICI*). Le versioni LIVE 4.x non sono supportate.

Finché la telemetria non è disponibile puoi comunque provare tutti i widget con dati simulati: avvia il programma con l'opzione `TestApp` (vedi *Opzioni da riga di comando*).

## Caratteristiche

- **14 widget**, ognuno disegnato come uno schermo multifunzione (MFD) da cockpit:

  | Widget | Cosa mostra |
  |---|---|
  | Parametri vitali | Salute, ossigeno, fame e sete a colonne di segmenti, temperatura corporea, gravità, traccia ECG con il battito, scudo del crime stat (0–5). Lo schermo lampeggia nel colore di un valore quando scende al 50%, al 20% e al 10% |
  | Strumenti di volo | HUD con i nastri di velocità e quota, velocità verticale, G-meter, rotta, idrogeno, quantum e riserva del boost, spie carrello / boost / atterrato |
  | Stato della nave | Facce dello scudo attorno alla sagoma della nave o del veicolo (vedi *Sagome delle navi*), scafo, nome e costruttore |
  | Alimentazione | Reattore e sistemi alimentati |
  | Spie della nave | Spie di avviso e di allarme del pannello, master caution |
  | Armi | Preset, armi pronte, decoy e noise |
  | Assistenze di volo | Interruttori IFCS (coupled, ESP, G-safe, cruise, …), modalità master, motore quantico, luce amplificata |
  | Atterraggio | Carrello, VTOL, quota radar, velocità verticale |
  | Ambiente | Dosimetro delle radiazioni, aria respirabile, temperatura esterna, pressione, gravità, intossicazione, posizione, giurisdizione e zona di armistizio |
  | Diagnostica | Tipo di veicolo, scafo, porte, luci, modalità master, modalità operativa, riepilogo dei guasti |
  | Registro eventi | Spawn, morte, a terra ferito, respawn, salita a bordo, contratto e obiettivi, entrata e uscita dall'armistizio, cambi del crime stat, saldo aUEC (nascondibile per le dirette) |
  | Viaggio quantico | Destinazione, stato del motore, carica e calibrazione, tempo all'arrivo, distanza e avanzamento del tragitto |
  | Contratto | Contratto tracciato, committente, obiettivo corrente, obiettivi completati, tempo rimasto |
  | Prestazioni | FPS del client e del server, tempi di frame, ping, pacchetti persi, memoria video, pacchetti della telemetria persi, grafico degli FPS (serve la riga `displayinfo` in `user.cfg`, che la configurazione del gioco aggiunge — vedi sotto) |

- **MFD singoli o multipli**: un MFD mostra un widget, oppure più pagine che si cambiano con i tasti sulla cornice in basso.
- **MFD quadrati o rettangolari**: un MFD singolo può essere *rettangolare*, largo il doppio, con due schermi affiancati che mostrano due widget insieme.
- **Configurazioni dei widget**: salvi l'elenco degli MFD e il layout con un nome e li ricarichi quando vuoi, così passi da una disposizione all'altra.
- **Visibilità per MFD**: *Sempre visibile* (attenuato con una spiegazione quando non ci sono dati, es. *NESSUNA NAVE — SIEDITI AI COMANDI PER ATTIVARE*) oppure *Visibile se ci sono dati*. Con il menu del gioco aperto gli MFD si attenuano con *MENU DI GIOCO*.
- **Quattro stili dei widget**: *Pannello*, *MFD* (cornice di metallo in rilievo con i tasti), *MFD – Metallo fresato* (cornice smussata con le viti) e *MFD – Corazzato militare* (corpo corazzato ad angoli tagliati, maniglia sul lato rivolto verso il centro dello schermo, rivetti, strisce di pericolo e tasti in gomma).
- **10 skin** ispirate ai costruttori di *Star Citizen* (RSI, Origin, Drake, Anvil, Aegis, MISC, Crusader, ARGO, CNOU, Tumbril) e una **skin automatica** che prende i colori del costruttore della nave su cui sei seduto.
- **Layout**: orizzontale (in basso o in alto), verticale (a sinistra o a destra), **Cockpit** (due blocchi ai lati dello schermo, il predefinito) oppure **personalizzato**: sblocca il layout e sposta e ridimensiona gli MFD liberamente, con le guide verdi di allineamento e i bordi magnetici, come in HoloInput. Ridimensionando un MFD tutto il contenuto si scala.
- **Overlay che lascia passare i click**: da bloccato non toglie mai il fuoco al gioco ed esce dalla barra delle applicazioni: resta solo un'icona nell'area di notifica, e un doppio click sull'icona sblocca il layout.
- **Configurazione del gioco al primo avvio**: HoloTelemetry cerca Star Citizen sui dischi e propone di aggiungere a `user.cfg` le righe che attivano la telemetria (vedi sotto).
- **Lingue**: italiano e inglese inclusi; ogni scritta si può tradurre con un semplice file `.ini`.
- **Aggiornamenti automatici**, come in HoloInput: all'avvio HoloTelemetry controlla le release ufficiali su GitHub; quando esce una nuova versione te lo chiede, la scarica con una barra di avanzamento, ne verifica lo SHA-256 e si riavvia aggiornato.
- **Avviso legale e pagina Info**, come in HoloInput: al primo avvio leggi e accetti l'avviso legale (scegliendo lingua e skin); *Setup → Info* mostra il Citizen Dossier dell'autore, le informazioni sul software e l'avviso di progetto di fan non ufficiale.

## Requisiti

- Windows 10 o 11 a 64 bit.
- *Star Citizen* 5.0 o successivo, con il servizio di telemetria disponibile in quella build.
- Il gioco deve girare in modalità **finestra senza bordi**. Nessun overlay può essere disegnato sopra un gioco a schermo intero esclusivo.

## Installazione

1. Scarica lo zip più recente dalla pagina [Releases](https://github.com/xGattoMattox/HoloTelemetry/releases).
2. Estrailo in una cartella **in cui puoi scrivere**, per esempio `Documenti\HoloTelemetry`. Evita `Programmi`: HoloTelemetry salva le impostazioni in `HoloTelemetry.ini` accanto all'eseguibile.
3. Avvia `HoloTelemetry.exe`. Al primo avvio accetti l'avviso legale e scegli lingua e skin; poi HoloTelemetry cerca il gioco (vedi sotto).

Non viene installato nulla nel sistema e non ci sono voci nel registro. Per disinstallare basta cancellare la cartella (e, se vuoi, le righe aggiunte al `user.cfg` del gioco).

### Avvisi di sicurezza di Windows

`HoloTelemetry.exe` **non è firmato digitalmente** (i certificati di firma costano troppo per un progetto amatoriale gratuito), quindi la prima volta Windows potrebbe avvisarti:

- **SmartScreen** ("Windows ha protetto il PC"): fai clic su **Ulteriori informazioni → Esegui comunque**.
- **Controllo intelligente delle app** (Windows 11) può bloccare le app non firmate senza l'opzione "Esegui comunque". Per usare HoloTelemetry devi disattivarlo in *Sicurezza di Windows → Controllo app e browser → Controllo intelligente delle app*. Leggi le note di Microsoft prima di farlo.

**Verifica il download:** ogni release ha accanto allo zip un file `.sha256` con il suo **SHA-256**. Controllalo con `certutil -hashfile HoloTelemetry-v<versione>-win64.zip SHA256` (oppure `Get-FileHash` in PowerShell): il valore deve coincidere. Se preferisci, compila tu l'exe dal codice sorgente (vedi *Compilare dal sorgente*).

### Aggiornamenti

All'avvio HoloTelemetry controlla se nella pagina [Releases](https://github.com/xGattoMattox/HoloTelemetry/releases) è stata pubblicata una versione più recente. Se c'è, prima te lo chiede mostrando le **novità** (le sezioni corrispondenti di `CHANGELOG.md`): scegli **Aggiorna** per scaricarla (con una barra di avanzamento) oppure **Più tardi**. Il download viene verificato con il file SHA-256 della release; poi HoloTelemetry sostituisce il proprio eseguibile e si riavvia con la nuova versione. Le tue impostazioni (`HoloTelemetry.ini`), le tue configurazioni dei widget (cartella `Configurazioni`) e il tuo `sagome.txt` restano invariati.

- *Setup → Info* ha il pulsante **Controlla aggiornamenti** e la casella **Controlla all'avvio** per disattivare il controllo automatico (chiave `ControllaAggiornamenti` in `[Generale]`, attiva di default).
- Il controllo non ti interrompe mai mentre il Setup o la finestra di configurazione del gioco sono aperti: te lo richiede al prossimo avvio.
- La cartella deve essere scrivibile (un altro motivo per evitare `Programmi`). Se l'aggiornamento non riesce, HoloTelemetry propone di aprire la pagina della release per scaricarlo a mano.
- Si scaricano solo file pubblicati nelle release di questo repository: gli indirizzi devono iniziare con `https://github.com/xGattoMattox/HoloTelemetry/releases/download/`. Una release senza il file `.sha256`, uno zip oltre 200 MB o un file di checksum oltre 64 KB annullano l'aggiornamento.

## Attivare la telemetria del gioco

La telemetria si attiva con quattro righe nel file `user.cfg` del canale del gioco che usi (per esempio `...\StarCitizen\LIVE\user.cfg` oppure `...\StarCitizen\PTU\user.cfg`):

```
grpc.client.server.enabled = 1
grpc.client.server.port = 2942
server.game.telemetry.enabled = 1
server.game.telemetry.debug.displayinfo = 1
```

L'ultima riga aggiunge le statistiche di prestazioni e di rete (FPS, tempi del frame e dei thread, memoria video, ping, pacchetti persi, prestazioni del server), aggiornate una volta al secondo: senza di essa l'MFD **Prestazioni** resta vuoto. Nel gioco corrisponde anche all'opzione delle informazioni di debug tra le opzioni della *Telemetria di gioco*.

Al primo avvio (o con il pulsante **Gioco** della barra comandi) HoloTelemetry cerca Star Citizen nei percorsi abituali di ogni disco fisso, mostra la versione di ogni canale trovato e chiede prima di aggiungere le righe che mancano. Quando una nuova versione di HoloTelemetry ha bisogno di altre righe, ripropone questo controllo una volta al successivo avvio. Non cambia nient'altro nel file, ne salva prima una copia (`user.cfg.holotelemetry.bak`, creata una sola volta) e non aggiunge mai `grpc.client.server.external`: il server resta raggiungibile solo dal tuo PC. Se il gioco è in esecuzione quando le righe vengono aggiunte, riavvialo.

Se Windows non permette di scrivere nella cartella del gioco (per esempio sotto `Programmi`), HoloTelemetry chiede se vuoi dare al tuo utente il permesso di modificare **solo `user.cfg`**: Windows chiede allora la conferma da amministratore. HoloTelemetry non viene mai eseguito come amministratore.

### Passphrase della telemetria

Il gioco può proteggere la telemetria con una passphrase. Nel gioco apri *Opzioni* e cerca *Passphrase telemetria di gioco*: selezionala per copiarla, poi in HoloTelemetry vai in *Setup → Telemetria* e premi **Incolla**. Se nel gioco premi *Rigenera*, va copiata di nuovo. Se la passphrase manca o è sbagliata lo dice la barra comandi.

## Uso

- **Barra comandi** (in basso al centro dello schermo scelto): *Setup*, *Gioco* (configurazione della telemetria nel gioco), *Blocca / Sblocca layout*, *Esci* e lo stato della connessione (*TELEMETRIA ATTIVA · n PKT/S*, *IN ATTESA DATI TELEMETRICI*, *PASSPHRASE ERRATA*, …).
- **Bloccare / sbloccare**: *Blocca layout* nella barra comandi blocca: la barra sparisce e HoloTelemetry esce dalla barra delle applicazioni (e da Alt+Tab) e si riduce a un'**icona nell'area di notifica** (accanto all'orologio), il cui suggerimento mostra lo stato della telemetria; per sbloccare **fai doppio click sull'icona**. **Ctrl+Alt+F8** (tasto rapido globale) funziona in entrambi i sensi. Da sbloccato puoi spostare e ridimensionare gli MFD; spostandone uno il layout diventa *Personalizzato*. Gli MFD che si toccano si spostano insieme; tieni premuto **Ctrl** mentre trascini per staccarne uno.
- **Setup**:
  - *Generale*: skin e skin automatica, opacità, layout, margine, spaziatura, schermo, sempre in primo piano, avvio bloccato, animazioni, saldo aUEC, stile dei widget, lingua.
  - *Widget*: l'elenco degli MFD — singolo o multiplo, formato di un MFD singolo (quadrato o rettangolare, con il widget di sinistra e di destra), il widget o le pagine di ognuno, visibilità, larghezza e altezza (0 = automatiche), ordine. In *Configurazioni dei widget* puoi **salvare** l'elenco attuale con un nome (un file `.ini` nella cartella `Configurazioni` accanto all'exe, con gli MFD, le loro impostazioni, le posizioni sullo schermo e il layout), **caricare** una configurazione salvata o **azzerare** l'elenco; Carica e Azzera si applicano con *Salva*.
  - *Telemetria*: porta (predefinita 2942), passphrase, cartella del gioco (vuota = ricerca automatica).
  - *Info*: autore, versione, licenza, avviso di progetto di fan non ufficiale, link alla pagina del progetto e al sito ufficiale di Star Citizen, pulsante **Controlla aggiornamenti** e casella **Controlla all'avvio**.
  - *Default* ripristina aspetto, disposizione ed elenco predefinito degli MFD; la configurazione del gioco resta.

## Opzioni da riga di comando

| Opzione | Effetto |
|---|---|
| `HoloTelemetry.exe -o TestApp` | Dati simulati, senza il gioco: un ciclo di 60 secondi seduti in una nave (le navi cambiano ogni pochi secondi, viaggio quantico, atterraggio) e a piedi (zona di armistizio, menu di gioco aperto, eventi). |
| `HoloTelemetry.exe -o FirstBoot` | Ripete la procedura del primo avvio anche se `HoloTelemetry.ini` esiste. |

## File delle impostazioni

- `HoloTelemetry.ini` (accanto all'exe): tutte le impostazioni e l'elenco degli MFD. Viene scritto salvando il Setup, bloccando il layout o uscendo.
- `Configurazioni\<nome>.ini` (accanto all'exe): le configurazioni dei widget salvate in *Setup → Widget*.
- `HoloTelemetry.campi.ini` (facoltativo): corregge i numeri dei campi dei messaggi della telemetria, sezione `[Campi]`, una riga per campo (es. `InSpeed=1`), nel caso una futura build del gioco li rinumeri. Di norma non serve.
- `LANG\<lingua>.ini` (facoltativo): una traduzione che ha la precedenza su quella incorporata.

## Sagome delle navi (`sagome.txt`)

### A cosa serve

Il widget **Stato della nave** disegna le facce dello scudo attorno alla sagoma vista dall'alto della nave o del veicolo su cui sei seduto, colorata secondo lo stato dello scafo; il widget **Diagnostica** mostra la stessa sagoma nell'angolo in alto a destra. La telemetria comunica a HoloTelemetry solo il *nome della classe* del veicolo (per esempio `AEGS_Avenger_Titan`): le forme vengono da un file facoltativo, `sagome.txt`, messo **accanto a `HoloTelemetry.exe`**.

Il file è ricavato dai dati del gioco, quindi **non viene distribuito** con HoloTelemetry (né in questo repository né nelle release). Senza il file lo Stato della nave usa una sagoma generica, la Diagnostica non mostra la sagoma e tutto il resto funziona allo stesso modo. Se ne crei uno tuo, tienilo per uso personale: le forme sono contenuti di Star Citizen.

### Formato

Un file `.ini` di solo testo ASCII, letto una volta al primo utilizzo (dopo averlo cambiato riavvia HoloTelemetry). Le righe che iniziano con `;` sono commenti.

- **`[Classi]`**: una riga per classe di veicolo, `nome della classe = nome della sagoma`. Più classi possono usare la stessa sagoma (varianti, versioni IA ed evento dello stesso scafo). I nomi delle classi si confrontano senza badare a maiuscole e minuscole.
- **Una sezione per sagoma**, con il nome usato in `[Classi]`, che contiene:
  - `Larghezza` e `Lunghezza`: le misure reali in metri, usate per le proporzioni del disegno;
  - `Punti`: i vertici del contorno, in ordine, come coppie `x,y` separate da spazi, con il punto come separatore decimale. Le coordinate sono normalizzate da 0 a 1 nel rettangolo larghezza × lunghezza; `y = 0` è il **muso** e `y = 1` la coda. Servono almeno tre punti.

Le sagome senza misure o con meno di tre punti vengono ignorate, e così le classi che rimandano a una sagoma che non c'è.

```ini
; esempio con un veicolo inventato (uno scafo semplice a freccia)
[Classi]
XMPL_Arrow=xmpl_arrow
XMPL_Arrow_Racer=xmpl_arrow

[xmpl_arrow]
Larghezza=12
Lunghezza=20
Punti=0.5000,0.0000 0.7000,0.4500 1.0000,0.9000 0.6000,1.0000 0.4000,1.0000 0.0000,0.9000 0.3000,0.4500
```

### Come si trova la classe

Il nome della classe inviato dal gioco si cerca in `[Classi]`: prima uguale; altrimenti la classe **più lunga** con cui il nome comincia (nomi con suffissi in più, es. `XMPL_Arrow_Racer_PU_AI` → `XMPL_Arrow_Racer`); altrimenti la classe **più corta** che comincia con il nome (nomi abbreviati). Se non si trova nulla si usa la sagoma generica.

## Tradurre

I testi sono in `LANG\italiano.ini` e `LANG\english.ini` (UTF-8, `chiave=testo`). Per aggiungere una lingua copia un file, traduci i testi e dagli un nuovo nome (es. `LANG\deutsch.ini`): compare in *Setup → Generale → Lingua*. Mantieni i segnaposto `%d` / `%s` nello stesso ordine.

Per gli sviluppatori: `python TOOLS/lang_extract.py` rigenera `LANG/italiano.ini` dalle scritte del codice e `python TOOLS/lang_extract.py --check LANG/english.ini` elenca le chiavi mancanti o in più in una traduzione. Dopo aver cambiato un file di lingua incorporato, rigenera `HoloObj.res` (vedi sotto).

## Compilare dal sorgente

- **Embarcadero Delphi 13 (basta la Community Edition)**, FireMonkey, piattaforma **Windows 64 bit**.
- Apri `HoloTelemetry.dproj`, scegli *Release – Windows 64-bit* e compila. Non servono pacchetti di terze parti.
- `HoloObj.res` (le lingue incorporate) è già nel repository. Dopo aver cambiato `LANG\*.ini` rigeneralo con `TOOLS\build_res.bat` (serve `brcc32`, dal *RAD Studio Command Prompt*) oppure con `python TOOLS/build_res.py`.
- Avvia con `-o TestApp` (*Run → Parameters*) per vedere i widget senza il gioco.

### Struttura del codice

| Percorso | Contenuto |
|---|---|
| `HoloTelemetry.dpr` | Programma; widget e skin si registrano da soli nella sezione `initialization`, quindi basta aggiungere qui la unit |
| `Holo.Main` | Finestra dell'overlay, barra comandi, layout, primo avvio, Setup |
| `Holo.Setup`, `Holo.Dialog`, `Holo.UI` | Finestra di Setup, finestre di dialogo, controlli comuni e schermi |
| `Holo.Config` | Impostazioni, `HoloTelemetry.ini` e configurazioni dei widget |
| `Holo.Grpc`, `Holo.Proto`, `Holo.Telemetry` | Client HTTP/2 + gRPC scritto a mano per `127.0.0.1`, lettore protobuf, modello e decodifica della telemetria |
| `Holo.GameSetup` | Ricerca dei canali del gioco e configurazione di `user.cfg` |
| `Holo.Widget` | Classe base dei widget, cornice degli MFD (stili, pagine, attenuazione, lampeggio d'allarme), spostamento / ridimensionamento / bordi magnetici |
| `Holo.Ships` | Sagome di navi e veicoli per nome della classe, lette dal file facoltativo `sagome.txt` (non distribuito) |
| `Holo.Disclaimer`, `Holo.About` | Avviso legale del primo avvio, pagina Info del Setup (autore, software, avviso per i fan) |
| `Holo.Updater` | Aggiornamenti automatici dalle release di GitHub (controllo, novità, download, SHA-256, sostituzione e riavvio) |
| `Holo.TestData` | Dati simulati per `TestApp` |
| `Holo.Lang`, `LANG\`, `HoloObj.rc` | Traduzioni e lingue incorporate |
| `Holo.Skins`, `SKINS\` | Skin colore |
| `PILOTA\` | Widget del personaggio: parametri vitali, ambiente, registro eventi, contratto, prestazioni |
| `VOLO\` | Widget del volo: strumenti, assistenze, atterraggio, viaggio quantico |
| `NAVE\` | Widget della nave: stato, alimentazione, spie, armi, diagnostica |
| `TOOLS\` | Strumenti per lingue e risorse |
| `ARTWORK\` | Sorgenti dell'icona |

Il codice segue le convenzioni di HoloInput: nomi e commenti in italiano, un'intestazione prima di ogni routine (*Autore, Nome, Parametri, Scopo, Data Ultima Modifica, Funzionamento*), prefissi del tipo in minuscolo (`s` stringa, `i` intero, `d` virgola mobile, `b` booleano, `e` enumerato, `r` record, `a` array, `o` oggetto, `m` puntatore a metodo), `F` per i campi, `A` per i parametri e `G` per le variabili globali.

## Sicurezza

- Per la telemetria HoloTelemetry si collega **solo a `127.0.0.1`** (il server della telemetria del gioco sul tuo PC) e non invia nulla da nessuna parte.
- L'unico accesso a internet è il **controllo degli aggiornamenti** (disattivabile): una richiesta all'API di GitHub per l'ultima release di questo repository e, se accetti, il download dello zip e del suo file `.sha256`, accettati solo da `https://github.com/xGattoMattox/HoloTelemetry/releases/download/`, verificati con SHA-256 e salvati con un nome temporaneo fisso, con limiti di dimensione.
- **Legge** soltanto quello che il gioco pubblica con il suo servizio di telemetria: non si inserisce nel gioco, non ne legge la memoria e non invia comandi.
- `user.cfg` viene modificato solo con il tuo consenso, solo aggiungendo le righe che mancano, dopo averne salvato una copia; il server non viene mai aperto alla rete locale.
- Le librerie di Windows vengono caricate solo dalla cartella di sistema (`Holo.SafeDll`).

## Licenza

HoloTelemetry è software libero, distribuito con la **GNU General Public License v3** e alcuni termini aggiuntivi (attribuzione all'autore, versioni modificate riconoscibili, nomi e contenuti di Star Citizen): vedi [LICENSE](LICENSE). L'avatar dell'autore (`ARTWORK/avatar.*`) non è coperto dalla GPL.

Star Citizen®, Squadron 42®, Roberts Space Industries® e Cloud Imperium® sono marchi di Cloud Imperium Rights LLC; i nomi dei costruttori, delle navi e dei veicoli e tutti gli altri contenuti di Star Citizen appartengono a Cloud Imperium Rights LLC e Cloud Imperium Rights Limited.

## Autore

**Citizen GattoMatto** — [RSI Citizen Dossier](https://robertsspaceindustries.com/en/citizens/GattoMatto)
