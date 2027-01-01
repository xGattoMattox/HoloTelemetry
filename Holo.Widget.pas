//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Widget
//** Scopo: Widget della telemetria (pagine), MFD che li contengono, registro delle classi e
//**        contenitore degli MFD creati a runtime.
//** Data Ultima Modifica: 29/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   TTelemetryWidget  contenuto di un widget, cioe' una PAGINA di un MFD.
//**                     Non e' un controllo: disegna (PaintContent, scritto
//**                     dalla sottoclasse) nella sua area di progetto, che
//**                     misura quanto il widget predefinito senza titolo e
//**                     margini (rDesignSize). Il contenuto non si sposta ne'
//**                     ruota; si muove solo cio' che segue i dati (barre,
//**                     indicatori, spie che lampeggiano). A ogni pacchetto
//**                     riceve i dati
//**                     (UpdateFromTelemetry); a ogni tick (Advance, ~60 fps)
//**                     i valori mostrati si avvicinano a quelli ricevuti
//**                     (Animate).
//**   Disegno 2D        i widget disegnano in un riquadro di riferimento di
//**                     DESIGN_W x DESIGN_H unita' (le stesse delle anteprime
//**                     approvate): oBeginDesign lo scala e lo centra
//**                     nell'area ricevuta, EndDesign rimette il canvas
//**                     com'era. Funzioni comuni: testo con la linea di base
//**                     (DrawTextAt), riquadri, linee, spie (DrawStateLamp),
//**                     celle (DrawCells) e barre (DrawLevelBar); i colori
//**                     fissi COLOR_* sono un codice (allarme, freddo,
//**                     pronto...) e non seguono la skin.
//**   Saldo aUEC        SetWidgetShowBalance riporta ai widget l'opzione del
//**                     Setup "mostra il saldo aUEC" (bWidgetShowBalance).
//**   Comandi           (dalla PTU 5.0.205, opzione "Comandi dagli MFD" del
//**                     Setup, SetWidgetCommands) una pagina puo' rendere
//**                     cliccabili alcuni elementi che disegna, ad esempio
//**                     gli interruttori delle assistenze di volo: dichiara
//**                     quanti sono (iCommandCount), il loro riquadro in
//**                     coordinate di progetto (rCommandRect, vuoto = non
//**                     disponibile ora), l'azione del gioco da inviare
//**                     (sCommandAction, '' = nessuna ora), il testo della
//**                     targhetta (sCommandHint) e lo stato dei dati che il
//**                     comando cambia (iCommandState). Funzionano solo con
//**                     il layout bloccato, con i dati presenti e il menu del
//**                     gioco chiuso. Con il mouse sopra l'MFD gli elementi
//**                     comandabili mostrano quattro angoli sottili; quello
//**                     sotto il mouse ha angoli bianchi, una leggera
//**                     evidenziazione e una targhetta con l'azione. Il clic
//**                     accoda il comando nel TTelemetryStore (il thread di
//**                     rete lo invia): finche' il gioco non conferma e i
//**                     dati non cambiano (o per CMD_CONFIRM_TIME)
//**                     l'elemento e' disabilitato, con strisce diagonali
//**                     grigie e angoli ambra, e non accetta altri clic o
//**                     tocchi (gli altri elementi restano comandabili,
//**                     ognuno con la sua attesa); se il gioco rifiuta diventa rosso
//**                     per CMD_ERROR_TIME e il motivo compare nel titolo
//**                     dell'MFD al posto dello stato. Se il gioco non
//**                     risponde entro CMD_REPLY_TIME, o conferma ma i dati
//**                     non cambiano, l'elemento lampeggia CMD_FLASH_COUNT
//**                     volte con uno sfondo nel colore dei testi, a
//**                     contrasto con lo sfondo dell'MFD.
//**   Tocco             su uno schermo touch (la finestra principale gestisce
//**                     i messaggi WM_POINTER, cosi' Windows non li trasforma
//**                     in movimenti del mouse che il gioco leggerebbe) l'MFD
//**                     riceve il tocco con bTouchDown / TouchUp: un comando
//**                     o un tasto di pagina parte se il dito si alza sopra lo
//**                     stesso elemento (o vicino al punto toccato, entro
//**                     TOUCH_SLOP). Sullo schermo touch gli angoli sugli
//**                     elementi comandabili restano sempre visibili e il
//**                     comando toccato e' evidenziato con la targhetta.
//**   Registro          ogni widget e' una unit in una sottocartella (PILOTA,
//**                     VOLO, NAVE, ...) che dichiara una classe discendente
//**                     da TTelemetryWidget e la registra nella sezione
//**                     "initialization" (RegisterWidget): per aggiungere un
//**                     widget basta aggiungere la unit al progetto.
//**   TMfdFrame         l'MFD sullo schermo: cornice, titolo e stato della
//**                     pagina mostrata, contenuto della pagina e, se le
//**                     pagine sono piu' di una, i tasti per cambiarla.
//**                     Stili: "pannello" (sfondo semitrasparente, cornice,
//**                     staffe agli angoli) e "MFD" come in HoloInput (cornice
//**                     di metallo in rilievo con tasti, schermo scuro
//**                     incassato con righe CRT e riflesso del vetro, LED di
//**                     stato sotto lo schermo), "MFD - Piatto" (come MFD ma
//**                     cornice, incavo e tasti a tinta unita, senza luci
//**                     ne' ombre) e "MFD - Metallo fresato"
//**                     (stesse misure, cornice smussata con la luce
//**                     dall'alto a sinistra, viti agli angoli e schermo
//**                     infossato a gradino) e "MFD - Corazzato militare"
//**                     (angoli tagliati, maniglie ai lati, rivetti, strisce
//**                     di pericolo e tasti in gomma; un lato e' piu' largo
//**                     per la maniglia, ARMOR_GRIP: quello verso il centro
//**                     dello schermo, bGripRight, scelto dalla finestra
//**                     principale).
//**                     Ridimensionando l'MFD tutto si ingrandisce o si
//**                     rimpicciolisce insieme: cornice, tasti, titolo e
//**                     contenuto sono disegnati alla misura automatica e
//**                     scalati in modo uniforme (il minore dei due fattori,
//**                     dFrameScale); nel lato piu' lungo del necessario la
//**                     cornice si allunga e il contenuto resta centrato, cosi'
//**                     gli anelli restano rotondi e le scritte non si
//**                     deformano. Con piu' pagine l'MFD prende la misura
//**                     della pagina piu' grande, cosi' la cornice non cambia
//**                     a ogni pagina.
//**   Pagine            MFD multiplo: nello stile MFD la cornice in basso e'
//**                     piu' alta (MFD_NAV_H) e contiene il tasto "pagina
//**                     precedente" a sinistra, "pagina successiva" a destra
//**                     e, al centro, il LED di stato (come negli MFD
//**                     singoli); nello stile pannello i due tasti stanno in
//**                     una fascia in fondo al pannello. Il titolo mostra anche
//**                     il numero della pagina (es. 2/3). I tasti funzionano
//**                     con il layout bloccato (la finestra principale rende
//**                     cliccabile la loro zona quando il mouse ci passa
//**                     sopra) e sbloccato: un click cambia pagina, un
//**                     trascinamento che parte dal tasto sposta l'MFD.
//**   Formato           un MFD singolo puo' essere quadrato (classico) o
//**                     rettangolare (MFD doppio, bDouble): una sola cornice
//**                     larga il doppio con due schermi affiancati, ognuno
//**                     grande come quello di un MFD singolo, che mostrano
//**                     insieme le due pagine (la prima a sinistra). Fra i due
//**                     schermi c'e' un divisorio (MFD_DOUBLE_GAP, nervatura e
//**                     due viti; nello stile pannello una linea); non ci sono
//**                     tasti di pagina e il LED resta al centro in basso,
//**                     acceso se almeno una delle due pagine ha i dati.
//**                     Rettangolare verticale (bVertical): stessa cosa ma con
//**                     i due schermi uno sopra l'altro (la prima pagina
//**                     sopra), una cornice alta il doppio e il divisorio
//**                     orizzontale; i tasti superiori solo sopra il primo
//**                     schermo.
//**                     Ogni meta' ha titolo, stato, lampeggio, attenuazione e
//**                     scritta "senza dati" della sua pagina: per disegnarle
//**                     Paint imposta iFHalf e rScreenRect / oActivePage
//**                     restituiscono lo schermo e la pagina di quella meta'.
//**   Visibilita'       "sempre visibile": l'MFD c'e' sempre; senza dati
//**                     cornice e contenuto si attenuano (MFD_DIM_ALPHA) e
//**                     sopra compare, a piena luminosita', una scritta che
//**                     spiega perche' (OFFLINE, NESSUNA NAVE, NESSUN DATO);
//**                     "visibile se ci sono dati":
//**                     l'MFD compare (dissolvenza) solo quando almeno una
//**                     delle sue pagine ha i dati, le pagine senza dati
//**                     vengono saltate dai tasti e, se la pagina mostrata
//**                     resta senza dati, si passa alla prima che li ha. Il
//**                     posto nel layout resta riservato, cosi' gli altri MFD
//**                     non si spostano. Con il layout sbloccato gli MFD sono
//**                     sempre visibili, per poterli spostare.
//**   Modifica layout   come in HoloInput: con il layout sbloccato l'MFD si
//**                     trascina (nuova posizione) oppure si ridimensiona
//**                     afferrandone un bordo o un angolo (fascia di
//**                     RESIZE_BORDER pixel). Durante l'operazione l'MFD e'
//**                     disegnato come solo contorno con le misure. Dallo
//**                     spostamento partono, dall'angolo inferiore sinistro,
//**                     due linee guida verdi (verticale e orizzontale) lunghe
//**                     quanto l'overlay (TWidgetGuides): se arrivano a meno
//**                     di SNAP_DIST pixel da un lato di un altro MFD vi si
//**                     agganciano (linea piena). Nel ridimensionamento le
//**                     linee seguono i lati afferrati.
//**                     Aggancio magnetico: avvicinando un lato a meno di
//**                     MAGNET_DIST pixel dal lato opposto di un altro MFD i
//**                     due si attaccano bordo a bordo; gli MFD che si
//**                     toccano formano un gruppo che si sposta insieme.
//**                     Anche i bordi degli schermi (e quelli dell'area di
//**                     lavoro, sopra la barra delle applicazioni) attirano
//**                     gli MFD, sia spostandoli sia ridimensionandoli
//**                     (SetWidgetScreens). Con
//**                     Ctrl premuto si sposta solo quell'MFD, che si stacca
//**                     dal gruppo. Ridimensionando un MFD agganciato, quelli
//**                     attaccati al lato che si muove lo seguono (con Ctrl
//**                     no). Alla fine posizione e dimensioni si allineano a
//**                     una griglia di 4 pixel (non sugli assi agganciati).
//**   TMfdHost          crea gli MFD e le loro pagine a runtime dall'elenco
//**                     della configurazione (allocazione dinamica), ne e'
//**                     proprietario e li libera quando l'elenco cambia o alla
//**                     chiusura; distribuisce dati, colori, tick e modalita'
//**                     di modifica.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Widget;

interface

uses
    System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math,
    System.Generics.Collections,
    FMX.Types, FMX.Controls, FMX.Graphics,
    Holo.Config, Holo.Skins, Holo.Telemetry;

const
    HEADER_H = 22;
    /// durata delle dissolvenze degli MFD "visibili se ci sono dati" (secondi)
    WIDGET_FADE_IN = 0.2;
    WIDGET_FADE_OUT = 0.6;
    /// MFD "sempre visibile" la cui pagina non ha dati: luminosita' della cornice e del contenuto
    /// (1 = normale) e durata del passaggio fra normale e attenuato (secondi)
    MFD_DIM_ALPHA = 0.35;
    /// intensita' massima del lampeggio d'allarme dello schermo (vedi TTelemetryWidget.dScreenFlash)
    MFD_FLASH_ALPHA = 0.55;
    /// colori dei parametri vitali (fissi, non seguono la skin: sono un codice); colorano anche il
    /// lampeggio d'allarme di tutti gli MFD
    VITAL_COLOR_HEALTH = $FFFF4F5E;
    VITAL_COLOR_OXYGEN = $FF3D8EFF;
    VITAL_COLOR_HUNGER = $FF3EE07F;
    VITAL_COLOR_THIRST = $FFFFD23A;
    WIDGET_DIM_TIME = 0.4;
    /// costante di tempo con cui i valori mostrati raggiungono quelli ricevuti (secondi)
    VALUE_SMOOTH_TIME = 0.12;
    /// testo mostrato al posto di un valore non disponibile
    NO_VALUE = '--';
    CONTENT_SIDE = 8;        // margine del contenuto a sinistra e a destra
    CONTENT_TOP = 6;         // spazio fra la linea sotto il titolo e il contenuto
    CONTENT_BOTTOM = 6;      // margine del contenuto in basso
    MFD_SIDE = 34;           // stile MFD: larghezza dei lati della cornice (colonne dei tasti)
    MFD_TOP = 18;            // stile MFD: altezza della cornice sopra lo schermo (tasti superiori)
    MFD_BOTTOM = 18;         // stile MFD: altezza della cornice sotto lo schermo (LED di stato)
    MFD_NAV_H = 30;          // stile MFD, piu' pagine: cornice sotto lo schermo con i tasti di pagina
    MFD_LIP = 4;             // stile MFD: bordo incassato attorno allo schermo
    MFD_BTN_W = 20;          // stile MFD: tasti laterali (larghezza, altezza, spazio minimo fra due)
    MFD_BTN_H = 28;
    MFD_BTN_GAP = 12;
    MFD_BTN_MAX = 5;         // stile MFD: tasti per lato al massimo
    MFD_TOP_BTN_W = 36;      // stile MFD: tasti superiori (larghezza, altezza)
    MFD_TOP_BTN_H = 8;
    MFD_NAV_BTN_W = 58;      // stile MFD: tasti di cambio pagina nella cornice in basso
    MFD_NAV_BTN_H = 18;
    MFD_LED_ON = $FF55FF9A;  // stile MFD: LED con i dati della pagina presenti
    PANEL_NAV_H = 24;        // stile pannello, piu' pagine: fascia in basso con i tasti di pagina
    PANEL_NAV_BTN_W = 44;
    PANEL_NAV_BTN_H = 16;
    MFD_DOUBLE_GAP = 26;     // stile MFD, formato rettangolare: spazio fra i due schermi (divisorio)
    PANEL_DOUBLE_GAP = 12;   // stile pannello, formato rettangolare: spazio fra le due meta'
    MAX_ICON_SHIFT = 28;     // stile pannello: spazio dell'icona "tutto schermo" a destra nel titolo
    MAX_ARROW = 5.5;         // tasto "tutto schermo": mezza lunghezza della freccia (lato del quadrato)
    MFD_SCALE_MIN = 0.25;    // scala minima e massima dell'MFD rispetto alle sue dimensioni automatiche
    MFD_SCALE_MAX = 8;
    RESIZE_BORDER = 8;       // pixel lungo la cornice che afferrano il ridimensionamento
    SNAP_DIST = 10;          // distanza (pixel) entro cui le linee guida si agganciano a un MFD
    MAGNET_DIST = 12;        // distanza (pixel) entro cui due lati affacciati si attaccano
    TOUCH_EPS = 1;           // tolleranza (pixel) per considerare due lati a contatto
    GUIDE_COLOR = $FF39FF6A; // verde delle linee guida durante spostamento e ridimensionamento
    OUTLINE_W = 2;           // spessore della cornice del contorno (spostamento / ridimensionamento)
    EDGE_GRAB_EXTRA = 3;     // pixel in piu' per il lato afferrato dell'MFD che si ridimensiona
    NAV_DRAG_START = 4;      // pixel oltre i quali una pressione su un tasto di pagina diventa uno spostamento
    /// riquadro di riferimento dei disegni 2D dei widget (unita' scalate nell'area del contenuto,
    /// vedi oBeginDesign)
    DESIGN_W = 352;
    DESIGN_H = 298;
    /// kit grafico comune degli MFD (riquadro di riferimento DESIGN_W x DESIGN_H): margine, alto della riga
    /// in basso, dimensioni dei testi (etichetta, valore, valore grande, nota, pulsanti, riga in basso),
    /// raggio degli angoli, angolo tagliato dei comandi singoli, misure dell'interruttore e della pillola
    /// di stato
    KIT_MARGIN = 10;
    KIT_FOOTER_Y = 274;
    KIT_LABEL_SIZE = 9;
    KIT_VALUE_SIZE = 13;
    KIT_HERO_SIZE = 26;
    KIT_NOTE_SIZE = 8;
    KIT_BUTTON_SIZE = 9;
    KIT_FOOTER_SIZE = 9;
    KIT_RADIUS = 3;
    KIT_CUT = 6;
    KIT_SWITCH_W = 108;
    KIT_SWITCH_H = 42;
    KIT_STATUS_H = 16;
    /// colori fissi dei disegni 2D: sono un codice (allarme, freddo, pronto...), non seguono la skin
    COLOR_WHITE = $FFE9FBFF;     // valori in evidenza
    COLOR_RED = $FFFF4F5E;       // allarme
    COLOR_BLUE = $FF3D8EFF;      // freddo
    COLOR_GREEN = $FF3EE07F;     // zona sicura
    COLOR_YELLOW = $FFFFD23A;    // luci, intossicazione
    COLOR_LED = MFD_LED_ON;      // pronto, a posto
    COLOR_AMBER = $FFFFB02E;     // comando inviato, in attesa

type
    /// Aspetto di una spia: spenta, accesa (colore primario), avviso o allarme (colore accento).
    TLampLook = (llOff, llOn, llWarning, llAlert);

    /// Contenuto di un widget: una pagina di un MFD (vedi l'intestazione della unit).
    /// Comando di una pagina inviato al gioco e non ancora concluso (vedi TTelemetryWidget.AdvanceCommand).
    TCommandWait = record
        bOn: Boolean;       // in attesa
        iId: Integer;       // numero della richiesta nel deposito
        iState: Integer;    // stato dell'elemento al momento del clic (iCommandState)
        bOk: Boolean;       // il gioco ha confermato: si aspetta che i dati cambino
        dTime: Single;      // secondi dall'invio
    end;

    TTelemetryWidget = class
    private
        rFColors: TSkinColors;
        bFConnected: Boolean;
        bFHasData: Boolean;
        dFClock: Single;            // secondi dalla creazione (lampeggi)
        oFCanvas: TCanvas;          // canvas su cui disegnare (valido solo dentro PaintTo)
        iFHotCommand: Integer;      // comando sotto il mouse (-1 = nessuno)
        bFShowCommands: Boolean;    // mouse sopra l'MFD: angoli sugli elementi comandabili
        aFWaits: array of TCommandWait; // comandi in attesa del gioco (indice = comando)
        iFErrorCommand: Integer;    // comando rifiutato mostrato in rosso (-1 = nessuno)
        sFErrorText: string;        // motivo del rifiuto (nel titolo dell'MFD)
        dFErrorTime: Single;        // secondi da quando il rifiuto e' mostrato
        iFFlashCommand: Integer;    // comando senza risposta o senza effetto che lampeggia (-1 = nessuno)
        bF3D: Boolean;              // si sta disegnando il contenuto con l'aspetto 3D (vedi PaintTo)
        dFFlashTime: Single;        // secondi dall'inizio dei lampeggi
        function rToDesign(const rAPoint: TPointF): TPointF;
        procedure ShowCommandError(iACommand: Integer; const sAText: string);
        function bCommandWaiting(iACommand: Integer): Boolean;
        function bAnyCommandWaiting: Boolean;
        procedure AdvanceWait(iACommand: Integer; dADeltaT: Single);
        procedure AdvanceCommand(dADeltaT: Single);
        procedure PaintStripes(const rARect: TRectF; dAOpacity: Single);
        procedure PaintCorners(const rARect: TRectF; dALength: Single; iAColor: TAlphaColor; dAOpacity: Single);
        procedure PaintCommandHint(const rABox: TRectF; const sAText: string; dAOpacity: Single);
        procedure PaintCommands(const rARect: TRectF; dAOpacity: Single);
    protected
        rFFrame: TTelemetryFrame;   // ultimo pacchetto ricevuto
        /// Disegna il contenuto del widget nell'area rARect (quella di progetto, vedi rDesignSize).
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); virtual; abstract;
        /// Avvicina i valori mostrati a quelli ricevuti (bAAnimate = False: li copia subito).
        procedure Animate(dADeltaT: Single; bAAnimate: Boolean); virtual;
        /// Testo dello stato in alto a destra quando ci sono dati (default: LIVE).
        function sStatusText: string; virtual;
        /// Comandi della pagina (vedi l'intestazione della unit; default: nessuno): quanti sono, riquadro in
        /// coordinate di progetto (vuoto = non disponibile ora), azione del gioco ('' = nessuna ora), testo
        /// della targhetta e stato dei dati che il comando cambia.
        function iCommandCount: Integer; virtual;
        function rCommandRect(iACommand: Integer): TRectF; virtual;
        function sCommandAction(iACommand: Integer): string; virtual;
        function sCommandHint(iACommand: Integer): string; virtual;
        function iCommandState(iACommand: Integer): Integer; virtual;
        /// Il gioco ha confermato il comando iACommand (esito eseguito). Di base niente; serve ai comandi il
        /// cui stato la telemetria non manda: il widget lo cambia da se' (iCommandState cambia e l'attesa
        /// finisce senza lampeggiare).
        procedure CommandConfirmed(iACommand: Integer); virtual;
        /// Fase dei lampeggi (circa 2 al secondo) per le spie FLASHING.
        function bBlinkOn: Boolean;
        procedure DrawText(const rARect: TRectF; const sAText: string; dASize: Single; iAColor: TAlphaColor;
            eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean = False);
        procedure DrawBar(const rARect: TRectF; dARatio: Single; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawGaugeRow(const rARect: TRectF; const sALabel, sAValue: string; dARatio: Single;
            bAWarning: Boolean; dAOpacity: Single);
        procedure DrawValueBox(const rARect: TRectF; const sALabel, sAValue: string; dAOpacity: Single;
            bAWarning: Boolean = False);
        procedure DrawLamp(const rARect: TRectF; const sAText: string; eALook: TLampLook; dAOpacity: Single);
        /// Inizia un disegno nel riquadro di riferimento DESIGN_W x DESIGN_H, scalato e centrato in
        /// rARect; va chiuso con EndDesign.
        function oBeginDesign(const rARect: TRectF): TCanvasSaveState;
        procedure EndDesign(oAState: TCanvasSaveState);
        /// Colore fra attenuato e testo, per le scritte secondarie.
        function iMidColor: TAlphaColor;
        /// Testo con la linea di base in dABaseline, allineato a sinistra, al centro o a destra di dAX.
        procedure DrawTextAt(dAX, dABaseline: Single; const sAText: string; dASize: Single;
            iAColor: TAlphaColor; eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean = False);
        /// Testo accorciato con "..." finche' non sta in dAMaxWidth (carattere della dimensione indicata).
        function sFitText(const sAText: string; dASize: Single; bABold: Boolean; dAMaxWidth: Single): string;
        procedure FillBox(const rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single);
        /// True mentre si disegna il contenuto con l'aspetto "Contenuto: 3D" (SetWidgetContent3D).
        function b3D: Boolean;
        /// Primitive dell'aspetto 3D (si possono usare anche con l'aspetto piatto).
        procedure FillBoxFlat(const rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single);
        procedure FillBoxGradient(const rARect: TRectF; iATop, iABottom: TAlphaColor; dARadius,
            dAOpacity: Single);
        procedure FillEllipseFlat(const rARect: TRectF; iAColor: TAlphaColor; dAOpacity: Single);
        procedure FillPolygon3D(const aAPoints: array of TPointF; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawSphere3D(dACX, dACY, dARadius: Single; iAColor: TAlphaColor; dAOpacity: Single;
            dAGlow: Single = 0);
        procedure DrawTube3D(const rARect: TRectF; dALevel: Single; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawToggle3D(dACX, dACY: Single; bAOn: Boolean; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawArc3D(const rACenter, rARadius: TPointF; dAStart, dASweep, dAThickness: Single;
            iAColor: TAlphaColor; dAOpacity: Single);
        procedure StrokeBox(const rARect: TRectF; iAColor: TAlphaColor; dAThickness, dARadius,
            dAOpacity: Single);
        procedure DrawSegment(dAX1, dAY1, dAX2, dAY2: Single; iAColor: TAlphaColor; dAThickness,
            dAOpacity: Single);
        /// Spia rettangolare con testo: accesa nel colore indicato, spenta nel colore attenuato.
        procedure DrawStateLamp(const rARect: TRectF; const sAText: string; iAColor: TAlphaColor;
            bAOn: Boolean; dASize, dAOpacity: Single);
        /// Fila di iACount celle, le prime iALit accese.
        procedure DrawCells(const rARect: TRectF; iACount, iALit: Integer; iAColor: TAlphaColor;
            dAOpacity: Single);
        /// Barra di livello semplice (fondo, contorno e riempimento per dARatio).
        procedure DrawLevelBar(const rARect: TRectF; dARatio: Single; iAColor: TAlphaColor; dAOpacity: Single);
        /// Kit grafico comune degli MFD (stesso aspetto in tutti i widget). Testi: etichetta (piccola,
        /// maiuscola), valore (bianco), valore grande (uno per MFD, il dato principale), nota (attenuata).
        procedure DrawLabel(dAX, dABaseline: Single; const sAText: string;
            eAAlign: TTextAlign = TTextAlign.Leading; dAOpacity: Single = 1);
        procedure DrawValue(dAX, dABaseline: Single; const sAText: string; iAColor: TAlphaColor;
            eAAlign: TTextAlign = TTextAlign.Trailing; dAOpacity: Single = 1);
        procedure DrawHero(dAX, dABaseline: Single; const sAText: string; iAColor: TAlphaColor;
            eAAlign: TTextAlign = TTextAlign.Leading; dAOpacity: Single = 1; dASize: Single = KIT_HERO_SIZE);
        procedure DrawNote(dAX, dABaseline: Single; const sAText: string;
            eAAlign: TTextAlign = TTextAlign.Leading; dAOpacity: Single = 1);
        /// Barra con nome e valore dentro: chiari sulla parte vuota, nel colore dello sfondo sulla piena.
        procedure DrawTextBar(const rARect: TRectF; const sALabel, sAValue: string; dARatio: Single;
            iAColor: TAlphaColor; dAOpacity: Single; dALabelSize: Single = 9; dAValueSize: Single = 12);
        /// Interruttore (azione "alterna"): nome in alto, levetta in basso a sinistra, ON / OFF a destra;
        /// non disponibile = riquadro tratteggiato. Stesso aspetto in tutti gli MFD. bAStateText falso = senza
        /// la scritta ON / OFF (quando il nome stesso dice lo stato, es. PORTE APERTE / PORTE CHIUSE).
        procedure DrawSwitch(const rARect: TRectF; const sAText: string; bAOn, bAAvailable, bAData: Boolean;
            dAOpacity: Single; bAStateText: Boolean = True);
        /// Scelta fra piu' valori: segmenti uniti in una barra, quello scelto pieno (-1 = nessuno).
        procedure DrawSelector(const rARect: TRectF; const aAItems: array of string; iASelected: Integer;
            dAOpacity: Single);
        /// Comando singolo (esegue un'azione): bordo spesso, angolo tagliato e freccia.
        procedure DrawAction(const rARect: TRectF; const sAText: string; iAColor: TAlphaColor;
            dAOpacity: Single);
        /// Stato da leggere (non si tocca): pillola senza bordo con pallino e testo; restituisce la larghezza.
        function dDrawStatus(dAX, dATop: Single; const sAText: string; iAColor: TAlphaColor;
            dAOpacity: Single; eAAlign: TTextAlign = TTextAlign.Leading): Single;
        /// Fasi in sequenza (da leggere): punti collegati, la fase attuale evidenziata (-1 = nessuna).
        procedure DrawSteps(dAX, dAY, dAWidth: Single; const aAItems: array of string; iACurrent: Integer;
            iAColor: TAlphaColor; dAOpacity: Single);
        /// Riquadro che raggruppa dati, con il titolo piccolo in alto a sinistra ('' = senza titolo).
        procedure DrawCard(const rARect: TRectF; const sATitle: string; dAOpacity: Single);
        /// Riga in basso comune: linea, a sinistra il contesto, a destra lo stato o l'avviso.
        procedure DrawFooter(const sALeft, sARight: string; iARightColor: TAlphaColor; dAOpacity: Single);
        /// Avvicinamento esponenziale di un valore al suo obiettivo.
        class function dApproach(dACurrent, dATarget, dADeltaT: Single): Single; static;
        /// Come dApproach per un angolo in gradi (passa per la via piu' breve, risultato 0..360).
        class function dApproachAngle(dACurrent, dATarget, dADeltaT: Single): Single; static;
        /// Canvas su cui disegnare (solo dentro PaintContent).
        property Canvas: TCanvas read oFCanvas;
        property rColors: TSkinColors read rFColors;
    public
        constructor Create; virtual;
        /// Identificativo della classe (Id delle pagine nel file .ini).
        class function sId: string; virtual; abstract;
        /// Titolo del widget.
        class function sDisplayName: string; virtual; abstract;
        /// Dimensioni del widget predefinito in stile pannello, titolo compreso (pixel).
        class function iDefaultWidth: Integer; virtual;
        class function iDefaultHeight: Integer; virtual;
        /// Dimensioni dell'area di progetto del contenuto (senza titolo e margini).
        class function rDesignSize: TSizeF;
        /// True se il pacchetto contiene i dati mostrati dal widget.
        class function bHasDataIn(const rAFrame: TTelemetryFrame): Boolean; virtual; abstract;
        /// True se i dati del widget arrivano solo da seduti in una nave o un veicolo (default: no).
        class function bNeedsVehicle: Boolean; virtual;
        /// Scritta e spiegazione mostrate sopra l'MFD attenuato quando la pagina non ha dati.
        function sNoDataTitle: string; virtual;
        function sNoDataHint: string; virtual;
        /// True se il gioco segnala il menu aperto (dalla 5.0.204): l'MFD si attenua come senza dati.
        function bGameMenuOpen: Boolean;
        /// True se il gioco e' nel menu principale o sta caricando: l'MFD si attenua come senza dati.
        function bGameOutOfWorld: Boolean;
        /// Lampeggio d'allarme dello schermo dell'MFD: intensita' 0..1 (0 = nessuno) e colore.
        function dScreenFlash(out iAColor: TAlphaColor): Single; virtual;
        procedure SetColors(const rAColors: TSkinColors);
        /// Nuovo pacchetto (o connessione persa: bAConnected = False).
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); virtual;
        /// Avanzamento di un fotogramma: orologio dei lampeggi e animazione dei valori.
        procedure Advance(dADeltaT: Single; bAAnimate: Boolean);
        /// Disegna il contenuto su oACanvas nell'area rARect (coordinate di progetto).
        procedure PaintTo(oACanvas: TCanvas; const rARect: TRectF; dAOpacity: Single);
        /// Stato da mostrare nel titolo dell'MFD (OFFLINE, NESSUN DATO o sStatusText) e suo colore.
        function sHeaderStatus(out iAColor: TAlphaColor): string;
        /// True se la pagina accetta comandi ora (opzione attiva, dati presenti, menu del gioco chiuso).
        function bCommandsActive: Boolean;
        /// Comando nel punto rAPoint (coordinate dell'area di PaintContent), -1 se nessuno.
        function iCommandAt(const rAPoint: TPointF): Integer;
        /// Mouse sopra l'MFD (bAShow) e comando sotto il mouse (iACommand, -1 = nessuno).
        procedure SetCommandHover(bAShow: Boolean; iACommand: Integer);
        /// Invia al gioco il comando iACommand (clic); ignorato se quel comando e' gia' in attesa.
        procedure ExecuteCommand(iACommand: Integer);
        property bConnected: Boolean read bFConnected;
        property bHasData: Boolean read bFHasData;
    end;
    TTelemetryWidgetClass = class of TTelemetryWidget;

    TResizeEdge = (reLeft, reTop, reRight, reBottom);
    TResizeEdges = set of TResizeEdge;

    /// Tasti di cambio pagina di un MFD multiplo.
    TPageButton = (pbNone, pbPrev, pbNext, pbMax);
    /// Tasto "tutto schermo" dell'MFD (lo decide la finestra principale): nascosto, spento (MFD sul
    /// monitor principale), attivo, oppure "riduci" (gruppo a tutto schermo). Vale anche da sbloccato.
    TMaxButton = (mxHidden, mxOff, mxOn, mxMaximized);

    /// Linee guida dello spostamento: una verticale e una orizzontale che
    /// passano per l'angolo inferiore sinistro dell'MFD trascinato e
    /// attraversano tutto il contenitore. Piena = agganciata.
    TWidgetGuides = class(TControl)
    private
        rFCorner: TPointF;
        bFSnapX, bFSnapY: Boolean;
        bFShowX, bFShowY: Boolean;          // linea verticale / orizzontale visibile
    protected
        procedure Paint; override;
    public
        constructor Create(AOwner: TComponent); override;
        procedure ShowAt(const rACorner: TPointF; bASnapX, bASnapY: Boolean; bAShowX: Boolean = True;
            bAShowY: Boolean = True);
    end;

    /// MFD sullo schermo con le sue pagine (vedi l'intestazione della unit).
    TMfdFrame = class(TControl)
    private
        oFPages: TObjectList<TTelemetryWidget>;
        iFPage: Integer;                    // pagina mostrata
        iFIndex: Integer;                   // posizione dell'MFD nell'elenco della configurazione
        rFColors: TSkinColors;
        eFVisibility: TWidgetVisibility;
        eFStyle: TWidgetStyle;
        dFShow: Single;                     // visibilita' attuale: 1 = visibile, 0 = nascosto
        aFLit: array[0..1] of Single;       // luminosita' attuale dello schermo (MFD doppio: sinistro /
                                            // destro): 1 = normale, MFD_DIM_ALPHA = senza dati
        bFDouble: Boolean;                  // formato rettangolare: le due pagine affiancate
        bFVertical: Boolean;                // rettangolare verticale: le due pagine una sopra l'altra
        iFHalf: Integer;                    // meta' in disegno dell'MFD doppio (0 / 1), -1 = tutto l'MFD
        bFEditMode, bFDragging, bFResizing: Boolean;
        bFOutline: Boolean;                 // disegnato come solo contorno (gruppo che si sposta)
        eFHotButton: TPageButton;           // tasto di pagina sotto il mouse
        eFMaxButton: TMaxButton;            // stato del tasto "tutto schermo"
        bFShowAll: Boolean;                 // visibile e con tutte le pagine come da sbloccato (bShowAll)
        eFDownButton: TPageButton;          // tasto di pagina premuto
        rFDownMouse: TPointF;               // punto (assoluto) della pressione su un tasto di pagina
        iFDownPage: Integer;                // pagina del comando premuto (-1 = nessuno)
        iFDownCommand: Integer;             // comando premuto (layout bloccato)
        bFTouching: Boolean;                // dito appoggiato sull'MFD (schermo touch)
        rFTouchStart: TPointF;              // punto locale in cui il dito si e' appoggiato
        iFTouchPage: Integer;               // pagina del comando toccato (-1 = nessuno)
        iFTouchCommand: Integer;            // comando toccato (-1 = nessuno)
        eFTouchButton: TPageButton;         // tasto di pagina toccato
        bFDownCtrl: Boolean;                // Ctrl premuto con il tasto di pagina
        rFDragMouse: TPointF;               // punto di presa (assoluto) all'inizio dello spostamento
        bFSnapX, bFSnapY: Boolean;          // agganciato in X (linea verticale) / Y (orizzontale)
        eFEdges: TResizeEdges;
        rFStartRect: TRectF;
        rFResizeMouse: TPointF;
        aFGroup: TArray<TMfdFrame>;         // MFD spostati insieme (gruppo magnetico, Self compreso)
        aFGroupStart: TArray<TPointF>;      // loro posizioni all'inizio dell'operazione
        aFFollowX: TArray<Integer>;         // ridimensionamento: lato seguito in X (0 nessuno, 1 sin., 2 des.)
        aFFollowY: TArray<Integer>;         // ridimensionamento: lato seguito in Y (0 nessuno, 1 sup., 2 inf.)
        mFOnMoved: TNotifyEvent;
        mFOnResized: TNotifyEvent;
        mFOnPageChanged: TNotifyEvent;
        mFOnMaximize: TNotifyEvent;
        bFGripRight: Boolean;               // stile corazzato: maniglia a destra (False: a sinistra)
        procedure SetGripRight(bAValue: Boolean);
        procedure SetDouble(bAValue: Boolean);
        procedure SetVertical(bAValue: Boolean);
        function bMulti: Boolean;
        class function rFrameSize(dADesignW, dADesignH: Single; iAPages: Integer;
            eAStyle: TWidgetStyle; bADouble: Boolean = False; bAVertical: Boolean = False): TSizeF;
        function rNaturalSize: TSizeF;
        function dFrameScale: Single;
        function rLayoutRect: TRectF;
        function rFullScreenRect: TRectF;
        function dDoubleGap: Single;
        function rHalfRect(iAHalf: Integer): TRectF;
        function rScreenRect: TRectF;
        function rContentRect: TRectF;
        function dPageBarY: Single;
        function rButtonRect(eAButton: TPageButton): TRectF;
        function eButtonAt(dAPosX, dAPosY: Single): TPageButton;
        function iPageAt(dAPosX, dAPosY: Single; out rAPoint: TPointF): Integer;
        function bCommandAt(dAPosX, dAPosY: Single; out iAPage, iACommand: Integer): Boolean;
        function bPageUsable(iAPage: Integer): Boolean;
        procedure StepPage(iADirection: Integer);
        procedure FillGradient(const rARect: TRectF; iATop, iABottom: TAlphaColor; dARadius, dAOpacity: Single);
        procedure DrawLabel(const rARect: TRectF; const sAText: string; dASize: Single; iAColor: TAlphaColor;
            eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean = False);
        procedure PaintPanel(dAOpacity, dAInnerOpacity: Single);
        procedure PaintMfd(dAOpacity, dAScreenOpacity: Single);
        procedure FillDiagonal(const rARect: TRectF; const aAColors: array of TAlphaColor;
            const aAOffsets: array of Single; dARadius, dAOpacity: Single; bAEllipse: Boolean = False);
        procedure PaintMilledFrame(const rARect, rAScreen: TRectF; dAOpacity: Single);
        procedure PaintMilledButton(const rARect: TRectF; bADown: Boolean; dAOpacity: Single);
        class function dGripSpace(eAStyle: TWidgetStyle): Single; static;
        procedure PaintArmoredFrame(const rARect, rAScreen: TRectF; dAOpacity: Single);
        procedure PaintHazard(const rABody: TRectF; dAOpacity: Single);
        procedure PaintArmoredScreen(const rAScreen: TRectF; dAOpacity: Single);
        procedure PaintArmoredButton(const rARect: TRectF; bADown: Boolean; dAOpacity: Single);
        procedure PaintFlatButton(const rARect: TRectF; bADown: Boolean; dAOpacity: Single);
        procedure PaintScreenWell(const rAScreen: TRectF; dAOpacity: Single);
        procedure PaintDoubleDivider(dAOpacity: Single);
        procedure PaintVerticalDivider(dAOpacity: Single);
        procedure PaintMfdGlass(dAOpacity: Single);
        procedure PaintHeader(dAOpacity: Single);
        procedure PaintPage(dAOpacity: Single);
        procedure PaintLed(dACenterX, dACenterY, dAOpacity: Single);
        procedure PaintPageButton(eAButton: TPageButton; dAOpacity: Single);
        procedure PaintPageBar(dAOpacity: Single);
        procedure PaintMaxButton(dAOpacity: Single);
        function rMaxButtonRect: TRectF;
        function iMaxHalf: Integer;
        function bMaxInHeader: Boolean;
        procedure SetMaxButton(eAValue: TMaxButton);
        procedure DoMaximize;
        procedure PaintNoData(dAOpacity: Single);
        procedure PaintFlash(dAOpacity: Single);
        procedure PaintEditFrame(dAOpacity: Single);
        procedure PaintOutline;
        procedure PaintGrabbedEdges;
        procedure SetEditMode(const bValue: Boolean);
        function eEdgesAt(dAPosX, dAPosY: Single): TResizeEdges;
        procedure UpdateCursor(dAPosX, dAPosY: Single);
        procedure SetOutline(bAValue: Boolean);
        procedure SetGroupOutline(bAValue: Boolean);
        procedure StartDrag(const rAMouse: TPointF; bAAlone: Boolean);
        procedure StartResize(const rAMouse: TPointF; bAAlone: Boolean);
        function oGuides: TWidgetGuides;
        procedure HideGuides;
        procedure SnapPosition(var dALeft, dATop: Single);
        function aGroupOf: TArray<TMfdFrame>;
        function bInGroup(oAFrame: TMfdFrame): Boolean;
        procedure MagnetSnap(var dADeltaX, dADeltaY: Single; out bASnapX, bASnapY: Boolean);
        function aSideGroup(eAEdge: TResizeEdge): TArray<TMfdFrame>;
        procedure StartResizeGroup;
        procedure MoveResizeGroup(const rARect: TRectF);
        procedure SnapResize(var rARect: TRectF);
        procedure ShowResizeGuides(const rARect: TRectF);
    protected
        procedure Paint; override;
        procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
        procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
        procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    public
        constructor Create(AOwner: TComponent); override;
        destructor Destroy; override;
        /// Dimensioni automatiche di un MFD con le pagine aAPages nello stile eAStyle (bADouble: formato
        /// rettangolare, con le due pagine affiancate o, con bAVertical, una sopra l'altra).
        class function rNaturalSizeOf(const aAPages: TArray<string>; eAStyle: TWidgetStyle;
            bADouble: Boolean = False; bAVertical: Boolean = False): TSizeF;
        /// Aggiunge una pagina del tipo sAClassId; False se la classe non e' registrata.
        function bAddPage(const sAClassId: string): Boolean;
        procedure SetColors(const rAColors: TSkinColors);
        procedure SetStyle(eAStyle: TWidgetStyle);
        /// Mostra la pagina iAPage; con bANotify avvisa mOnPageChanged.
        procedure SetPage(iAPage: Integer; bANotify: Boolean = True);
        /// Tasto di pagina sotto il mouse (lo calcola la finestra principale a ogni tick).
        procedure SetHotButton(eAButton: TPageButton);
        /// Tasto di pagina nel punto rAPoint (coordinate della finestra), pbNone se nessuno.
        function eButtonAtForm(const rAPoint: TPointF): TPageButton;
        /// Segue il mouse (rAPoint, coordinate della finestra) per i comandi delle pagine: angoli ed
        /// evidenziazione; bAEnabled = False li spegne; bATouchScreen = schermo touch (angoli sempre
        /// visibili, evidenziato il comando toccato). True se il mouse e' sopra un comando.
        function bTrackCommands(const rAPoint: TPointF; bAEnabled, bATouchScreen: Boolean): Boolean;
        /// Tocco (schermo touch, layout bloccato) nel punto rAPoint (coordinate della finestra): True se il
        /// punto e' sopra l'MFD, che allora segue il dito fino a TouchUp.
        function bTouchDown(const rAPoint: TPointF): Boolean;
        /// Dito alzato nel punto rAPoint: sopra lo stesso comando o tasto di pagina (o vicino al punto
        /// toccato) lo esegue.
        procedure TouchUp(const rAPoint: TPointF);
        /// Tocco annullato da Windows: non esegue nulla.
        procedure TouchCancel;
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
        /// Avanzamento di un fotogramma: pagina con i dati, dissolvenza, animazioni e ridisegno.
        procedure Tick(dADeltaT: Single; bAAnimate: Boolean);
        /// True se in questo momento l'MFD deve essere visibile (secondo la sua opzione).
        function bWantsVisible: Boolean;
        function iPageCount: Integer;
        function oActivePage: TTelemetryWidget;
        property iIndex: Integer read iFIndex write iFIndex;
        property iPage: Integer read iFPage;
        property eVisibility: TWidgetVisibility read eFVisibility write eFVisibility;
        property eStyle: TWidgetStyle read eFStyle;
        property bEditMode: Boolean read bFEditMode write SetEditMode;
        /// Stile corazzato: maniglia sul lato destro (MFD nella meta' sinistra dello schermo) o sinistro.
        property bGripRight: Boolean read bFGripRight write SetGripRight;
        /// Formato rettangolare (MFD doppio): le due pagine affiancate e visibili insieme. Vale solo con
        /// esattamente due pagine: va impostato dopo averle aggiunte.
        property bDouble: Boolean read bFDouble write SetDouble;
        /// Rettangolare verticale: le due pagine dell'MFD doppio una sopra l'altra invece che affiancate.
        property bVertical: Boolean read bFVertical write SetVertical;
        property dShowAlpha: Single read dFShow;
        /// Chiamato al termine di uno spostamento fatto con il mouse.
        property mOnMoved: TNotifyEvent read mFOnMoved write mFOnMoved;
        /// Chiamato al termine di un ridimensionamento fatto con il mouse.
        property mOnResized: TNotifyEvent read mFOnResized write mFOnResized;
        /// Chiamato quando l'utente cambia pagina con i tasti.
        property mOnPageChanged: TNotifyEvent read mFOnPageChanged write mFOnPageChanged;
        /// Gruppo magnetico dell'MFD (lui e gli MFD visibili agganciati, anche indirettamente).
        function aMagnetGroup: TArray<TMfdFrame>;
        /// Stato del tasto "tutto schermo" (primo tasto laterale destro; stile pannello: icona nel titolo).
        property eMaxButton: TMaxButton read eFMaxButton write SetMaxButton;
        /// Visibilita' come con il layout sbloccato (sempre visibile, tutte le pagine) senza essere
        /// modificabile: per gli MFD nella finestra a tutto schermo con il layout sbloccato.
        property bShowAll: Boolean read bFShowAll write bFShowAll;
        /// Chiamato quando l'utente preme il tasto "tutto schermo" (attivo o "riduci").
        property mOnMaximize: TNotifyEvent read mFOnMaximize write mFOnMaximize;
    end;

    /// Contenitore degli MFD creati a runtime dall'elenco della configurazione.
    TMfdHost = class
    private
        oFParent: TFmxObject;
        oFFrames: TObjectList<TMfdFrame>;
        bFEditMode: Boolean;
        mFOnMoved: TNotifyEvent;
        mFOnResized: TNotifyEvent;
        mFOnPageChanged: TNotifyEvent;
        mFOnMaximize: TNotifyEvent;
    public
        /// oAParent = controllo dentro cui gli MFD vengono disegnati.
        constructor Create(oAParent: TFmxObject);
        destructor Destroy; override;
        /// Libera tutti gli MFD.
        procedure Clear;
        /// Ricrea gli MFD dall'elenco di oAConfig (le pagine di classi sconosciute vengono saltate).
        procedure Rebuild(oAConfig: TAppConfig; const rAColors: TSkinColors);
        procedure SetColors(const rAColors: TSkinColors);
        /// Modalita' di modifica del layout (sbloccato) per tutti gli MFD.
        procedure SetEditMode(bAValue: Boolean);
        procedure UpdateAll(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
        procedure TickAll(dADeltaT: Single; bAAnimate: Boolean);
        function iCount: Integer;
        function oFrame(iAIndex: Integer): TMfdFrame;
        /// Eventi assegnati a ogni MFD creato (vedi TMfdFrame).
        property mOnMoved: TNotifyEvent read mFOnMoved write mFOnMoved;
        property mOnResized: TNotifyEvent read mFOnResized write mFOnResized;
        property mOnPageChanged: TNotifyEvent read mFOnPageChanged write mFOnPageChanged;
        property mOnMaximize: TNotifyEvent read mFOnMaximize write mFOnMaximize;
    end;

procedure RegisterWidget(oAClass: TTelemetryWidgetClass);
function iWidgetClassCount: Integer;
function oWidgetClassByIndex(iAIndex: Integer): TTelemetryWidgetClass;
function oFindWidgetClass(const sAId: string): TTelemetryWidgetClass;
/// Opzione del Setup: mostrare il saldo aUEC nei widget (False per chi registra video).
procedure SetWidgetShowBalance(bAValue: Boolean);
function bWidgetShowBalance: Boolean;
/// Comandi dagli MFD: deposito in cui accodarli (nil = nessuno) e opzione del Setup.
procedure SetWidgetCommands(oAStore: TTelemetryStore; bAEnabled: Boolean);
function bWidgetCommands: Boolean;
/// Schermi in coordinate del contenitore degli MFD: i loro bordi attirano gli MFD.
procedure SetWidgetScreens(const aAScreens: TArray<TRectF>);

type
    /// Procedura che scrive una riga del registro di diagnostica.
    TWidgetLogProc = procedure(const sAText: string);

/// Registro di diagnostica dei comandi dagli MFD (nil = nessuno).
procedure SetWidgetCommandLog(mAProc: TWidgetLogProc);
/// Aspetto del contenuto dei widget: False = piatto (com'era), True = 3D (rilievi, ombre).
procedure SetWidgetContent3D(bAOn: Boolean);
function bWidgetContent3D: Boolean;
/// Modalita' operativa del personaggio a parole (VOLO, COMBATTIMENTO, ...), '' se non specificata.
function sOperatorModeText(eAMode: TOperatorMode): string;

implementation

uses
    System.Math.Vectors,    // TPolygon (riflesso del vetro dell'MFD), TMatrix (scala del contenuto)
    Holo.UI, Holo.Lang;

const
    /// allarme dei parametri vitali: soglie (percentuale, dal valore in giu') e periodo del lampeggio
    /// dello schermo (secondi)
    ALARM_1_LEVEL = 50;
    ALARM_1_PERIOD = 10;
    ALARM_2_LEVEL = 20;
    ALARM_2_PERIOD = 2;
    ALARM_3_LEVEL = 10;
    ALARM_3_PERIOD = 0.5;
    /// forma di un lampeggio (secondi): salita verso il colore, tenuta al massimo, ritorno;
    /// con un periodo di FLASH_SHORT_PERIOD o meno e' dimezzata, per non riempire tutto il periodo
    FLASH_RISE = 0.15;
    FLASH_HOLD = 0.15;
    FLASH_FALL = 0.25;
    FLASH_SHORT_PERIOD = 0.5;
    /// aspetto 3D: rettangoli che FillBox disegna come blocchi estrusi (vedi FillBox)
    BOX3D_MAX_W = 230;
    BOX3D_THIN_H = 14;
    BOX3D_MAX_H = 70;
    /// aspetto 3D: i riquadri fino a questo lato, arrotondati quasi a cerchio, diventano sfere
    BOX3D_DOT = 16;
    /// colori della cornice dello stile MFD
    METAL_LIGHT = $FF6D7784;
    METAL_DARK = $FF1C2127;
    LIP_DARK = $FF0D1014;
    LIP_LIGHT = $FF7D8794;
    BTN_LIGHT = $FF5A636D;
    BTN_DARK = $FF22282E;
    BTN_EDGE = $FF11161B;
    /// colori dello stile MFD - Piatto: le stesse parti di MFD, a tinta unita (niente sfumature, luci e ombre)
    FLAT_BODY = $FF444C56;          // cornice
    FLAT_EDGE = $FF2A3038;          // filo del bordo esterno
    FLAT_WELL = $FF181C21;          // bordo attorno allo schermo e divisorio dell'MFD doppio
    FLAT_BTN = $FF2A3038;           // tasti
    FLAT_BTN_DOWN = $FF1E2329;      // tasto premuto
    FLAT_BTN_EDGE = $FF14181C;      // filo dei tasti
    FLAT_SCREW = $FF2A3038;         // viti del divisorio
    /// stili con la cornice da MFD (stesse misure: lati, tasti, LED)
    MFD_LOOK = [wsMfd, wsMfdFlat, wsMfdMilled, wsMfdArmored];
    /// colori dello stile MFD - Metallo fresato (anteprima "Cornice 3D 1"): cornice in diagonale dalla
    /// luce in alto a sinistra, gradino attorno allo schermo, tasti e viti
    MILL_FRAME_1 = $FF9AA4B0;
    MILL_FRAME_2 = $FF5D6672;
    MILL_FRAME_3 = $FF353C45;
    MILL_FRAME_4 = $FF1B1F25;
    MILL_STEP_SHADOW = $FF1A1F25;
    MILL_STEP_LIGHT = $FF77818D;
    MILL_STEP_FACE = $FF2B323A;
    MILL_SCREEN_RIM = $FF0B0F13;
    MILL_BTN_1 = $FF8A94A0;
    MILL_BTN_2 = $FF3A424B;
    MILL_BTN_3 = $FF1E2329;
    MILL_BTN_SHADOW = $FF0E1216;
    MILL_SCREW_LIGHT = $FFC3CCD6;
    MILL_SCREW_DARK = $FF3B434C;
    /// misure dello stile fresato: gradino e bordo scuro attorno allo schermo, spostamento della luce
    /// del gradino, viti (diametro e distanza dal bordo), ombra in cima allo schermo
    MILL_STEP = 5;
    MILL_RIM = 2.5;
    MILL_STEP_SHIFT = 1.5;
    MILL_SCREW = 10;
    MILL_SCREW_INSET = 7;
    MILL_SHADE_H = 14;
    /// colori dello stile MFD - Corazzato militare (anteprima "Cornice 3D 3"): bordo e faccia del corpo,
    /// maniglie, bordo dello schermo, tasti in gomma, rivetti e strisce di pericolo
    ARMOR_EDGE_1 = $FF7F8573;
    ARMOR_EDGE_2 = $FF3D4237;
    ARMOR_EDGE_3 = $FF141610;
    ARMOR_FACE_1 = $FF4F5546;
    ARMOR_FACE_2 = $FF363A30;
    ARMOR_FACE_3 = $FF262920;
    ARMOR_GRIP_DARK = $FF2A2D26;
    ARMOR_GRIP_LIGHT = $FF5A6050;
    ARMOR_SCREEN_RIM = $FF111410;
    ARMOR_BTN_TOP = $FF3A3D38;
    ARMOR_BTN_BOTTOM = $FF151713;
    ARMOR_BTN_EDGE = $FF0C0D0B;
    ARMOR_RIVET_LIGHT = $FFA7AD98;
    ARMOR_RIVET_DARK = $FF3A3E33;
    ARMOR_HAZARD = $FFD8A520;
    ARMOR_HAZARD_DARK = $FF141510;
    /// misure dello stile corazzato: spazio delle maniglie a ogni lato (si aggiunge a MFD_SIDE), altezza
    /// massima delle maniglie, angoli tagliati del corpo e dello schermo, bordo scuro dello schermo,
    /// rivetti
    ARMOR_GRIP = 14;
    ARMOR_GRIP_H = 120;
    ARMOR_GRIP_BAR = 6;         // maniglia: larghezza della barra e altezza delle staffe
    ARMOR_GRIP_BRACKET = 12;
    ARMOR_BTN_SHIFT = 1.5;      // tasti un po' piu' verso lo schermo, per non toccare le strisce
    ARMOR_HAZARD_W = 5;         // strisce di pericolo: larghezza della fascia, lunghezza per lato, passo
    ARMOR_HAZARD_LEN = 90;
    ARMOR_HAZARD_STEP = 10;
    ARMOR_CHAMFER = 20;
    ARMOR_SCREEN_CHAMFER = 10;
    ARMOR_RIM = 4;
    ARMOR_RIVET = 6;

    /// comandi: attesa massima della risposta del gioco, attesa del cambio dei dati dopo la conferma,
    /// durata del rosso dopo un rifiuto (secondi)
    CMD_REPLY_TIME = 3.0;
    CMD_CONFIRM_TIME = 2.5;
    CMD_ERROR_TIME = 4.0;
    /// comandi senza risposta o senza effetto: numero di lampeggi e durata di ciascuno (secondi)
    CMD_FLASH_COUNT = 3;
    CMD_FLASH_PERIOD = 0.36;
    /// tocco: spostamento massimo del dito (pixel) per eseguire anche se si alza fuori dall'elemento
    TOUCH_SLOP = 12;
    /// comandi: colore del testo della targhetta e lunghezza degli angoli (normali / evidenziati)
    CMD_HINT_TEXT = $FF03262D;
    /// comando in attesa (disabilitato): colore e passo delle strisce diagonali
    CMD_STRIPE_COLOR = $90A4ACB4;
    CMD_STRIPE_STEP = 9;
    CMD_CORNER = 5;
    CMD_CORNER_HOT = 9;

var
    oGWidgetClasses: TList<TTelemetryWidgetClass> = nil;
    bGShowBalance: Boolean = True;
    oGCommandStore: TTelemetryStore = nil;
    bGCommandsOn: Boolean = False;
    aGScreens: TArray<TRectF> = nil;
    mGCommandLog: TWidgetLogProc = nil;
    bGContent3D: Boolean = False;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oOctagonPath
//** Parametri di ingresso: rARect: TRectF; dAChamfer: Single
//** Parametri di uscita: Result: TPathData
//** Scopo: Contorno con i quattro angoli tagliati a 45 gradi (stile corazzato). Il chiamante libera il path.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function oOctagonPath(const rARect: TRectF; dAChamfer: Single): TPathData;
begin
    dAChamfer := Min(dAChamfer, Min(rARect.Width, rARect.Height) / 2);
    Result := TPathData.Create;
    Result.MoveTo(PointF(rARect.Left + dAChamfer, rARect.Top));
    Result.LineTo(PointF(rARect.Right - dAChamfer, rARect.Top));
    Result.LineTo(PointF(rARect.Right, rARect.Top + dAChamfer));
    Result.LineTo(PointF(rARect.Right, rARect.Bottom - dAChamfer));
    Result.LineTo(PointF(rARect.Right - dAChamfer, rARect.Bottom));
    Result.LineTo(PointF(rARect.Left + dAChamfer, rARect.Bottom));
    Result.LineTo(PointF(rARect.Left, rARect.Bottom - dAChamfer));
    Result.LineTo(PointF(rARect.Left, rARect.Top + dAChamfer));
    Result.ClosePath;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oGradientBrush
//** Parametri di ingresso: aAColors: array of TAlphaColor; aAOffsets: array of Single;
//**                         rAStop: TPointF
//** Parametri di uscita: Result: TBrush
//** Scopo: Pennello con una sfumatura lineare a piu' colori, da (0,0) a rAStop. Il chiamante lo libera.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: rAStop (1,1) da' la diagonale dall'alto a sinistra al
//** basso a destra, (1,0) una sfumatura da sinistra a destra. Un pennello
//** proprio non cambia i punti della sfumatura del canvas.
//***********************************************************************************************************
//***********************************************************************************************************
function oGradientBrush(const aAColors: array of TAlphaColor; const aAOffsets: array of Single;
    const rAStop: TPointF): TBrush;
var
    oPoint: TGradientPoint;
    iColor: Integer;
begin
    Result := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
    Result.Gradient.Style := TGradientStyle.Linear;
    Result.Gradient.Points.Clear;
    for iColor := 0 to Min(High(aAColors), High(aAOffsets)) do
    begin
        oPoint := TGradientPoint(Result.Gradient.Points.Add);
        oPoint.Color := aAColors[iColor];
        oPoint.Offset := aAOffsets[iColor];
    end;
    Result.Gradient.StartPosition.Point := PointF(0, 0);
    Result.Gradient.StopPosition.Point := rAStop;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: dEdgeSide
//** Parametri di ingresso: rAA, rAB, rAP: TPointF
//** Parametri di uscita: Result: Single
//** Scopo: Da che parte della retta AB sta il punto P (prodotto vettoriale: positivo da un lato,
//**        negativo dall'altro).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function dEdgeSide(const rAA, rAB, rAP: TPointF): Single;
begin
    Result := (rAB.X - rAA.X) * (rAP.Y - rAA.Y) - (rAB.Y - rAA.Y) * (rAP.X - rAA.X);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: aClipPolygon
//** Parametri di ingresso: aASubject, aAClip: TPolygon
//** Parametri di uscita: Result: TPolygon
//** Scopo: Parte del poligono aASubject che sta dentro il poligono convesso aAClip (vuoto se nessuna).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: algoritmo di Sutherland-Hodgman: per ogni lato di aAClip
//** tiene i punti di aASubject dalla parte interna e aggiunge i punti in cui
//** i suoi lati attraversano la retta. La parte interna e' quella del verso
//** di aAClip (orario o antiorario, ricavato dall'area con segno), quindi i
//** vertici possono essere dati in un verso qualsiasi.
//***********************************************************************************************************
//***********************************************************************************************************
function aClipPolygon(const aASubject, aAClip: TPolygon): TPolygon;
var
    aInput: TPolygon;
    rA, rB, rP, rQ: TPointF;
    dArea, dP, dQ, dT: Single;
    iEdge, iPoint: Integer;
    bPIn, bQIn: Boolean;
begin
    Result := Copy(aASubject);
    if Length(aAClip) < 3 then
        Exit(nil);
    dArea := 0;
    for iEdge := 0 to High(aAClip) do
        dArea := dArea + dEdgeSide(PointF(0, 0), aAClip[iEdge], aAClip[(iEdge + 1) mod Length(aAClip)]);
    for iEdge := 0 to High(aAClip) do
    begin
        if Length(Result) = 0 then
            Exit;
        rA := aAClip[iEdge];
        rB := aAClip[(iEdge + 1) mod Length(aAClip)];
        aInput := Result;
        Result := nil;
        for iPoint := 0 to High(aInput) do
        begin
            rP := aInput[iPoint];
            rQ := aInput[(iPoint + 1) mod Length(aInput)];
            dP := dEdgeSide(rA, rB, rP) * Sign(dArea);
            dQ := dEdgeSide(rA, rB, rQ) * Sign(dArea);
            bPIn := dP >= 0;
            bQIn := dQ >= 0;
            if bPIn then
                Result := Result + [rP];
            if bPIn <> bQIn then
            begin
                dT := dP / (dP - dQ);
                Result := Result + [PointF(rP.X + (rQ.X - rP.X) * dT, rP.Y + (rQ.Y - rP.Y) * dT)];
            end;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: SetWidgetShowBalance
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Impostare l'opzione "mostra il saldo aUEC" (dalla configurazione).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure SetWidgetShowBalance(bAValue: Boolean);
begin
    bGShowBalance := bAValue;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bWidgetShowBalance
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se i widget possono mostrare il saldo aUEC.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function bWidgetShowBalance: Boolean;
begin
    Result := bGShowBalance;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: SetWidgetCommands
//** Parametri di ingresso: oAStore: TTelemetryStore; bAEnabled: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Impostare il deposito dei comandi e l'opzione "Comandi dagli MFD" (dalla configurazione).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure SetWidgetCommands(oAStore: TTelemetryStore; bAEnabled: Boolean);
begin
    oGCommandStore := oAStore;
    bGCommandsOn := bAEnabled and (oAStore <> nil);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bWidgetCommands
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se i comandi dagli MFD sono attivi.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function bWidgetCommands: Boolean;
begin
    Result := bGCommandsOn and (oGCommandStore <> nil);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: SetWidgetScreens
//** Parametri di ingresso: aAScreens: TArray<TRectF>
//** Parametri di uscita: nessuno
//** Scopo: Impostare i rettangoli degli schermi i cui bordi attirano gli MFD.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: i rettangoli sono nelle coordinate del contenitore degli
//** MFD (quelle di Position); il form li ricalcola a ogni LayoutWidgets,
//** perche' l'origine della finestra cambia tra bloccato e sbloccato.
//** Possono esserci sia i limiti dello schermo sia la sua area di lavoro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure SetWidgetScreens(const aAScreens: TArray<TRectF>);
begin
    aGScreens := Copy(aAScreens);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: SetWidgetCommandLog
//** Parametri di ingresso: mAProc: TWidgetLogProc
//** Parametri di uscita: nessuno
//** Scopo: Impostare la procedura che annota i comandi dagli MFD (diagnostica, nil = nessuna).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure SetWidgetCommandLog(mAProc: TWidgetLogProc);
begin
    mGCommandLog := mAProc;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: SetWidgetContent3D
//** Parametri di ingresso: bAOn: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Scegliere l'aspetto del contenuto dei widget: piatto o 3D.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: lo imposta il form con la voce "Contenuto" della
//** configurazione; i widget lo leggono con bWidgetContent3D mentre
//** disegnano (per ora: la sagoma della nave in rilievo nello Stato della
//** nave). Con False tutto resta com'era.
//***********************************************************************************************************
//***********************************************************************************************************
procedure SetWidgetContent3D(bAOn: Boolean);
begin
    bGContent3D := bAOn;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bWidgetContent3D
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Dire se il contenuto dei widget va disegnato in 3D.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function bWidgetContent3D: Boolean;
begin
    Result := bGContent3D;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: CommandLog
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: nessuno
//** Scopo: Annotare una riga sui comandi dagli MFD, se il registro di diagnostica e' attivo.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure CommandLog(const sAText: string);
begin
    if Assigned(mGCommandLog) then
        mGCommandLog('comandi: ' + sAText);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sCommandErrorText
//** Parametri di ingresso: eAStatus: TActionStatus
//** Parametri di uscita: Result: string
//** Scopo: Motivo di un comando non eseguito, da mostrare nel titolo dell'MFD.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sCommandErrorText(eAStatus: TActionStatus): string;
begin
    case eAStatus of
        asUnknownAction:
            Result := sTr('cmd.err.unknown', 'AZIONE NON AMMESSA');
        asMapInactive:
            Result := sTr('cmd.err.map', 'NON SEI AI COMANDI');
        asRateLimited:
            Result := sTr('cmd.err.rate', 'TROPPO VELOCE');
        asHoldNotAllowed:
            Result := sTr('cmd.err.hold', 'COMANDO NON VALIDO');
        asFiltered:
            Result := sTr('cmd.err.filtered', 'COMANDI DISATTIVATI');
        asUnsupported:
            Result := sTr('cmd.err.unsupported', 'NON SUPPORTATO');
        asRejected:
            Result := sTr('cmd.err.rejected', 'RIFIUTATO DAL GIOCO');
        asNoResponse:
            Result := sTr('cmd.err.noresponse', 'NESSUNA RISPOSTA');
    else
        Result := sTr('cmd.err.failed', 'COMANDO FALLITO');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sOperatorModeText
//** Parametri di ingresso: eAMode: TOperatorMode
//** Parametri di uscita: Result: string
//** Scopo: Modalita' operativa del personaggio (dalla 5.0.204) a parole, nella lingua corrente.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sOperatorModeText(eAMode: TOperatorMode): string;
begin
    case eAMode of
        omInactive:
            Result := sTr('operatore.inattivo', 'INATTIVO');
        omFlight:
            Result := sTr('operatore.volo', 'VOLO');
        omCombat:
            Result := sTr('operatore.combattimento', 'COMBATTIMENTO');
        omTurret:
            Result := sTr('operatore.torretta', 'TORRETTA');
        omMissile:
            Result := sTr('operatore.missili', 'MISSILI');
        omScanning:
            Result := sTr('operatore.scansione', 'SCANSIONE');
        omMining:
            Result := sTr('operatore.estrazione', 'ESTRAZIONE');
        omQuantumNav:
            Result := sTr('operatore.quantico', 'NAV. QUANTICA');
        omRefuel:
            Result := sTr('operatore.rifornimento', 'RIFORNIMENTO');
        omSalvage:
            Result := sTr('operatore.recupero', 'RECUPERO');
    else
        Result := '';
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oWidgetClasses
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TList<TTelemetryWidgetClass>
//** Scopo: Restituire la lista globale delle classi di widget registrate.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: la crea alla prima chiamata, cosi' l'ordine di
//** inizializzazione delle unit non ha importanza.
//***********************************************************************************************************
//***********************************************************************************************************
function oWidgetClasses: TList<TTelemetryWidgetClass>;
begin
    if oGWidgetClasses = nil then
        oGWidgetClasses := TList<TTelemetryWidgetClass>.Create;
    Result := oGWidgetClasses;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: RegisterWidget
//** Parametri di ingresso: oAClass: TTelemetryWidgetClass
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere una classe di widget al registro (chiamata dalle unit dei widget).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure RegisterWidget(oAClass: TTelemetryWidgetClass);
begin
    if (oAClass <> nil) and (oWidgetClasses.IndexOf(oAClass) < 0) then
        oWidgetClasses.Add(oAClass);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iWidgetClassCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero di classi di widget registrate.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iWidgetClassCount: Integer;
begin
    Result := oWidgetClasses.Count;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oWidgetClassByIndex
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: TTelemetryWidgetClass
//** Scopo: Classe di widget per indice (ordine di registrazione), nil se fuori range.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function oWidgetClassByIndex(iAIndex: Integer): TTelemetryWidgetClass;
begin
    if (iAIndex >= 0) and (iAIndex < oWidgetClasses.Count) then
        Result := oWidgetClasses[iAIndex]
    else
        Result := nil;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oFindWidgetClass
//** Parametri di ingresso: sAId: string
//** Parametri di uscita: Result: TTelemetryWidgetClass
//** Scopo: Cercare una classe di widget per Id (senza distinguere maiuscole e minuscole), nil se
//**        assente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function oFindWidgetClass(const sAId: string): TTelemetryWidgetClass;
var
    iClass: Integer;
begin
    for iClass := 0 to oWidgetClasses.Count - 1 do
        if SameText(oWidgetClasses[iClass].sId, sAId) then
            Exit(oWidgetClasses[iClass]);
    Result := nil;
end;

//** TTelemetryWidget ***************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.Create
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare il contenuto del widget con i colori predefiniti e nessun comando in corso.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: costruttore virtuale, cosi' TMfdFrame puo' creare la
//** pagina dalla classe registrata (TTelemetryWidgetClass).
//***********************************************************************************************************
//***********************************************************************************************************
constructor TTelemetryWidget.Create;
begin
    inherited Create;
    rFColors := rDefaultSkinColors;
    dFClock := 0;
    iFHotCommand := -1;
    iFErrorCommand := -1;
    iFFlashCommand := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget (pixel).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TTelemetryWidget.iDefaultWidth: Integer;
begin
    Result := 280;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget (pixel).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TTelemetryWidget.iDefaultHeight: Integer;
begin
    Result := 230;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.rDesignSize
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni dell'area di progetto del contenuto.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: e' l'area che il contenuto avrebbe nel widget predefinito
//** in stile pannello (iDefaultWidth x iDefaultHeight) tolti titolo e
//** margini; PaintContent disegna sempre in quest'area, l'MFD la scala.
//***********************************************************************************************************
//***********************************************************************************************************
class function TTelemetryWidget.rDesignSize: TSizeF;
begin
    Result := TSizeF.Create(Max(40, iDefaultWidth - 2 * CONTENT_SIDE),
        Max(40, iDefaultHeight - HEADER_H - CONTENT_TOP - CONTENT_BOTTOM));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.SetColors
//** Parametri di ingresso: rAColors: TSkinColors
//** Parametri di uscita: nessuno
//** Scopo: Applicare i colori della skin (il ridisegno lo chiede l'MFD).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.SetColors(const rAColors: TSkinColors);
begin
    rFColors := rAColors;
end;

var
    /// allarme dei parametri vitali comune a tutti gli MFD (UpdateVitalsAlarm, dScreenFlash): periodo del
    /// lampeggio (0 = nessun allarme), colore dell'indicatore e inizio (orologio del sistema, ms)
    GAlarmPeriod: Single;
    GAlarmColor: TAlphaColor;
    GAlarmStart: UInt64;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: UpdateVitalsAlarm
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Scegliere l'indicatore in allarme e il periodo del lampeggio dello schermo di tutti gli MFD.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: senza collegamento o senza i parametri vitali del
//** personaggio nessun allarme. Altrimenti scorre gli indicatori dal piu'
//** importante (salute, ossigeno, fame, sete) e prende il primo con la
//** percentuale ricevuta, arrotondata come quella mostrata, al 50% o meno:
//** il periodo e' ALARM_3_PERIOD al 10% o meno, ALARM_2_PERIOD al 20% o
//** meno, altrimenti ALARM_1_PERIOD. Se l'allarme cambia (indicatore o
//** periodo) l'inizio riparte da adesso, cosi' il primo lampeggio e' subito.
//** Ogni widget la chiama con lo stesso pacchetto: dalla seconda chiamata
//** non cambia nulla.
//***********************************************************************************************************
//***********************************************************************************************************
procedure UpdateVitalsAlarm(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
const
    COLORS: array[0..3] of TAlphaColor = (VITAL_COLOR_HEALTH, VITAL_COLOR_OXYGEN, VITAL_COLOR_HUNGER,
        VITAL_COLOR_THIRST);
var
    aRatio: array[0..3] of Single;
    iItem, iPercent: Integer;
    dPeriod: Single;
    iColor: TAlphaColor;
begin
    dPeriod := 0;
    iColor := COLORS[0];
    if bAConnected and rAFrame.bHasActor and rAFrame.rActor.bHasVitals and
        not (rAFrame.bHasGame and (rAFrame.rGame.eState in [gsFrontEnd, gsLoading])) then
    begin
        aRatio[0] := rAFrame.rActor.rHealth.dRatio;
        aRatio[1] := rAFrame.rActor.rOxygen.dRatio;
        aRatio[2] := rAFrame.rActor.rHunger.dRatio;
        aRatio[3] := rAFrame.rActor.rThirst.dRatio;
        for iItem := 0 to 3 do
        begin
            iPercent := Round(EnsureRange(aRatio[iItem], 0, 1) * 100);
            if iPercent > ALARM_1_LEVEL then
                Continue;
            if iPercent <= ALARM_3_LEVEL then
                dPeriod := ALARM_3_PERIOD
            else if iPercent <= ALARM_2_LEVEL then
                dPeriod := ALARM_2_PERIOD
            else
                dPeriod := ALARM_1_PERIOD;
            iColor := COLORS[iItem];
            Break;
        end;
    end;
    if (dPeriod <> GAlarmPeriod) or (iColor <> GAlarmColor) then
        GAlarmStart := TThread.GetTickCount64;
    GAlarmPeriod := dPeriod;
    GAlarmColor := iColor;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricevere un nuovo pacchetto della telemetria.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: memorizza il pacchetto, calcola se contiene i dati del
//** widget e aggiorna l'allarme dei parametri vitali comune a tutti gli
//** MFD (UpdateVitalsAlarm); le sottoclassi lo ridefiniscono per ricavare i
//** valori da mostrare (chiamando inherited).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    rFFrame := rAFrame;
    bFConnected := bAConnected;
    bFHasData := bAConnected and bHasDataIn(rAFrame);
    UpdateVitalsAlarm(rAFrame, bAConnected);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.Advance
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avanzare di un fotogramma: orologio dei lampeggi, comandi in corso e valori animati.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.Advance(dADeltaT: Single; bAAnimate: Boolean);
begin
    dFClock := dFClock + dADeltaT;
    if dFClock > 3600 then
        dFClock := dFClock - 3600;
    AdvanceCommand(dADeltaT);
    Animate(dADeltaT, bAAnimate);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.PaintTo
//** Parametri di ingresso: oACanvas: TCanvas; rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il contenuto del widget su un canvas.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: rende disponibile oACanvas (proprieta' Canvas) solo per la
//** durata del disegno; la scala e la posizione sono gia' impostate
//** dall'MFD nella matrice del canvas. Sopra il contenuto disegna gli
//** elementi comandabili (PaintCommands).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.PaintTo(oACanvas: TCanvas; const rARect: TRectF; dAOpacity: Single);
begin
    oFCanvas := oACanvas;
    try
        // l'aspetto 3D vale solo per il contenuto: targhette e veli dei comandi restano piatti
        bF3D := bGContent3D;
        try
            PaintContent(rARect, dAOpacity);
        finally
            bF3D := False;
        end;
        PaintCommands(rARect, dAOpacity);
    finally
        oFCanvas := nil;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sHeaderStatus
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string; iAColor: TAlphaColor
//** Scopo: Stato del widget da mostrare nel titolo dell'MFD e suo colore.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: OFFLINE (colore accento) senza connessione con il gioco,
//** NESSUN DATO (colore attenuato) se il gioco non invia i dati del widget;
//** con i dati, il motivo di un comando rifiutato (rosso) o COMANDO INVIATO
//** (ambra) mentre almeno un comando e' in attesa, altrimenti il testo di
//** sStatusText nel colore primario.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sHeaderStatus(out iAColor: TAlphaColor): string;
begin
    if not bFConnected then
    begin
        Result := sTr('widget.offline', 'OFFLINE');
        iAColor := rFColors.iAccent;
    end
    else if not bFHasData then
    begin
        Result := sTr('widget.nodata', 'NESSUN DATO');
        iAColor := rFColors.iDim;
    end
    else if iFErrorCommand >= 0 then
    begin
        Result := sFErrorText;
        iAColor := COLOR_RED;
    end
    else if bAnyCommandWaiting then
    begin
        Result := sTr('cmd.sent', 'COMANDO INVIATO');
        iAColor := COLOR_AMBER;
    end
    else
    begin
        Result := sStatusText;
        iAColor := rFColors.iPrimary;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.iCommandCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero dei comandi della pagina (default: nessuno).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.iCommandCount: Integer;
begin
    Result := 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.rCommandRect
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro del comando in coordinate di progetto (default: vuoto).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.rCommandRect(iACommand: Integer): TRectF;
begin
    Result := TRectF.Empty;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sCommandAction
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Azione del gioco da inviare per il comando (default: nessuna).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sCommandAction(iACommand: Integer): string;
begin
    Result := '';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sCommandHint
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Testo della targhetta del comando sotto il mouse (default: nessuno).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sCommandHint(iACommand: Integer): string;
begin
    Result := '';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.iCommandState
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Stato dei dati che il comando cambia (default: 0); il comando e' concluso quando cambia.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.iCommandState(iACommand: Integer): Integer;
begin
    Result := 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.CommandConfirmed
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: nessuno
//** Scopo: Avviso che il gioco ha eseguito il comando iACommand: di base niente.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.CommandConfirmed(iACommand: Integer);
begin
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bCommandsActive
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se la pagina accetta comandi in questo momento.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.bCommandsActive: Boolean;
begin
    Result := bWidgetCommands and bFHasData and not bGameMenuOpen and not bGameOutOfWorld and
        (iCommandCount > 0);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.rToDesign
//** Parametri di ingresso: rAPoint: TPointF
//** Parametri di uscita: Result: TPointF
//** Scopo: Portare un punto dell'area di PaintContent nel riquadro di riferimento (DESIGN_W x DESIGN_H).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: e' l'inverso della trasformazione di oBeginDesign con
//** l'area (0, 0) - rDesignSize, quella che l'MFD passa a PaintContent.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.rToDesign(const rAPoint: TPointF): TPointF;
var
    rSize: TSizeF;
    dScale: Single;
begin
    rSize := rDesignSize;
    dScale := Min(rSize.Width / DESIGN_W, rSize.Height / DESIGN_H);
    if dScale <= 0 then
        Exit(PointF(-1, -1));
    Result := PointF((rAPoint.X - (rSize.Width - DESIGN_W * dScale) / 2) / dScale,
        (rAPoint.Y - (rSize.Height - DESIGN_H * dScale) / 2) / dScale);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.iCommandAt
//** Parametri di ingresso: rAPoint: TPointF
//** Parametri di uscita: Result: Integer
//** Scopo: Comando nel punto rAPoint (coordinate dell'area di PaintContent), -1 se nessuno.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: un comando in attesa del gioco e' disabilitato (strisce
//** grigie, vedi PaintCommands): non risponde a mouse e tocco, cosi' un
//** secondo tocco non invia un altro "alterna" che annullerebbe il primo.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.iCommandAt(const rAPoint: TPointF): Integer;
var
    rPoint: TPointF;
    rBox: TRectF;
    iCommand: Integer;
begin
    Result := -1;
    if not bCommandsActive then
        Exit;
    rPoint := rToDesign(rAPoint);
    for iCommand := 0 to iCommandCount - 1 do
    begin
        rBox := rCommandRect(iCommand);
        if not rBox.IsEmpty and rBox.Contains(rPoint) and (sCommandAction(iCommand) <> '') and
            not bCommandWaiting(iCommand) then
            Exit(iCommand);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.SetCommandHover
//** Parametri di ingresso: bAShow: Boolean; iACommand: Integer
//** Parametri di uscita: nessuno
//** Scopo: Memorizzare se il mouse e' sopra l'MFD e quale comando e' sotto il mouse.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.SetCommandHover(bAShow: Boolean; iACommand: Integer);
begin
    bFShowCommands := bAShow;
    if bAShow then
        iFHotCommand := iACommand
    else
        iFHotCommand := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.ExecuteCommand
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: nessuno
//** Scopo: Inviare al gioco il comando iACommand.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni elemento ha la sua attesa (aFWaits): mentre il suo
//** comando aspetta il gioco l'elemento e' disabilitato e i clic su di lui
//** sono ignorati, gli altri elementi restano comandabili. Ricorda lo stato
//** dei dati al momento del clic (iCommandState), per capire quando il
//** comando ha avuto effetto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.ExecuteCommand(iACommand: Integer);
var
    sAction: string;
begin
    if not bCommandsActive or (iACommand < 0) or (iACommand >= iCommandCount) or bCommandWaiting(iACommand) then
    begin
        CommandLog(Format('%s comando %d non inviato (comandi attivi %s, in attesa %s)',
            [sId, iACommand, BoolToStr(bCommandsActive, True), BoolToStr(bCommandWaiting(iACommand), True)]));
        Exit;
    end;
    sAction := sCommandAction(iACommand);
    if sAction = '' then
    begin
        CommandLog(Format('%s comando %d: nessuna azione da inviare in questo stato', [sId, iACommand]));
        Exit;
    end;
    if Length(aFWaits) < iCommandCount then
        SetLength(aFWaits, iCommandCount);
    aFWaits[iACommand].iId := oGCommandStore.iRequestAction(sAction);
    CommandLog(Format('%s comando %d: inviato %s (richiesta %d, stato prima %d)',
        [sId, iACommand, sAction, aFWaits[iACommand].iId, iCommandState(iACommand)]));
    aFWaits[iACommand].bOn := True;
    aFWaits[iACommand].iState := iCommandState(iACommand);
    aFWaits[iACommand].bOk := False;
    aFWaits[iACommand].dTime := 0;
    if iFErrorCommand = iACommand then
        iFErrorCommand := -1;
    if iFFlashCommand = iACommand then
        iFFlashCommand := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bCommandWaiting
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il comando iACommand e' stato inviato e aspetta ancora il gioco.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.bCommandWaiting(iACommand: Integer): Boolean;
begin
    Result := (iACommand >= 0) and (iACommand <= High(aFWaits)) and aFWaits[iACommand].bOn;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bAnyCommandWaiting
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se almeno un comando della pagina aspetta il gioco.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.bAnyCommandWaiting: Boolean;
var
    iCommand: Integer;
begin
    Result := False;
    for iCommand := 0 to High(aFWaits) do
        if aFWaits[iCommand].bOn then
            Exit(True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.ShowCommandError
//** Parametri di ingresso: iACommand: Integer; sAText: string
//** Parametri di uscita: nessuno
//** Scopo: Mostrare in rosso il comando rifiutato e il motivo nel titolo dell'MFD.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.ShowCommandError(iACommand: Integer; const sAText: string);
begin
    iFErrorCommand := iACommand;
    sFErrorText := sAText;
    dFErrorTime := 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.AdvanceCommand
//** Parametri di ingresso: dADeltaT: Single
//** Parametri di uscita: nessuno
//** Scopo: Seguire i comandi in attesa, i lampeggi e la durata del rosso dopo un rifiuto.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni comando in attesa (aFWaits) avanza per conto suo
//** (AdvanceWait).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.AdvanceCommand(dADeltaT: Single);
var
    iCommand: Integer;
begin
    if iFErrorCommand >= 0 then
    begin
        dFErrorTime := dFErrorTime + dADeltaT;
        if dFErrorTime > CMD_ERROR_TIME then
            iFErrorCommand := -1;
    end;
    if iFFlashCommand >= 0 then
    begin
        dFFlashTime := dFFlashTime + dADeltaT;
        if dFFlashTime > CMD_FLASH_COUNT * CMD_FLASH_PERIOD then
            iFFlashCommand := -1;
    end;
    for iCommand := 0 to High(aFWaits) do
        if aFWaits[iCommand].bOn then
            AdvanceWait(iCommand, dADeltaT);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.AdvanceWait
//** Parametri di ingresso: iACommand: Integer; dADeltaT: Single
//** Parametri di uscita: nessuno
//** Scopo: Seguire l'attesa del comando iACommand fino alla sua conclusione.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge l'esito dal deposito: eseguito = avvisa il widget
//** (CommandConfirmed) e si aspetta che i dati cambino (iCommandState
//** diverso dallo stato al clic) o che passi CMD_CONFIRM_TIME; rifiutato =
//** rosso con il motivo. Se i dati non
//** cambiano entro CMD_CONFIRM_TIME, o senza esito entro CMD_REPLY_TIME,
//** l'elemento lampeggia CMD_FLASH_COUNT volte (iFFlashCommand). In ogni
//** caso l'attesa finisce e l'elemento torna comandabile.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.AdvanceWait(iACommand: Integer; dADeltaT: Single);
var
    eStatus: TActionStatus;
    sMessage: string;
    rWait: TCommandWait;
begin
    rWait := aFWaits[iACommand];
    rWait.dTime := rWait.dTime + dADeltaT;
    if not rWait.bOk and (oGCommandStore <> nil) and
        oGCommandStore.bTakeActionResult(rWait.iId, eStatus, sMessage) then
    begin
        CommandLog(Format('%s richiesta %d: esito %d "%s" dopo %.2f s',
            [sId, rWait.iId, Ord(eStatus), sMessage, rWait.dTime]));
        if eStatus <> asOk then
        begin
            ShowCommandError(iACommand, sCommandErrorText(eStatus));
            rWait.bOn := False;
            aFWaits[iACommand] := rWait;
            Exit;
        end;
        rWait.bOk := True;
        CommandConfirmed(iACommand);
    end;
    if rWait.bOk then
    begin
        if iCommandState(iACommand) <> rWait.iState then
        begin
            CommandLog(Format('%s richiesta %d: stato cambiato (%d -> %d) dopo %.2f s',
                [sId, rWait.iId, rWait.iState, iCommandState(iACommand), rWait.dTime]));
            rWait.bOn := False;
        end
        else if rWait.dTime > CMD_CONFIRM_TIME then
        begin
            CommandLog(Format('%s richiesta %d: stato invariato (%d) dopo %.2f s',
                [sId, rWait.iId, rWait.iState, rWait.dTime]));
            iFFlashCommand := iACommand;
            dFFlashTime := 0;
            rWait.bOn := False;
        end;
    end
    else if rWait.dTime > CMD_REPLY_TIME then
    begin
        CommandLog(Format('%s richiesta %d: nessuna risposta dal gioco', [sId, rWait.iId]));
        iFFlashCommand := iACommand;
        dFFlashTime := 0;
        rWait.bOn := False;
    end;
    aFWaits[iACommand] := rWait;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.PaintCorners
//** Parametri di ingresso: rARect: TRectF; dALength: Single; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare i quattro angoli (staffe a L lunghe dALength) del riquadro rARect.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.PaintCorners(const rARect: TRectF; dALength: Single; iAColor: TAlphaColor;
    dAOpacity: Single);
begin
    DrawSegment(rARect.Left, rARect.Top, rARect.Left + dALength, rARect.Top, iAColor, 1.5, dAOpacity);
    DrawSegment(rARect.Left, rARect.Top, rARect.Left, rARect.Top + dALength, iAColor, 1.5, dAOpacity);
    DrawSegment(rARect.Right, rARect.Top, rARect.Right - dALength, rARect.Top, iAColor, 1.5, dAOpacity);
    DrawSegment(rARect.Right, rARect.Top, rARect.Right, rARect.Top + dALength, iAColor, 1.5, dAOpacity);
    DrawSegment(rARect.Left, rARect.Bottom, rARect.Left + dALength, rARect.Bottom, iAColor, 1.5, dAOpacity);
    DrawSegment(rARect.Left, rARect.Bottom, rARect.Left, rARect.Bottom - dALength, iAColor, 1.5, dAOpacity);
    DrawSegment(rARect.Right, rARect.Bottom, rARect.Right - dALength, rARect.Bottom, iAColor, 1.5,
        dAOpacity);
    DrawSegment(rARect.Right, rARect.Bottom, rARect.Right, rARect.Bottom - dALength, iAColor, 1.5,
        dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.PaintCommandHint
//** Parametri di ingresso: rABox: TRectF; sAText: string; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la targhetta con l'azione sopra (o, se non c'e' spazio, sotto) il riquadro rABox.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: targhetta piena nel colore primario, allineata al lato
//** destro del riquadro, testo scuro; resta dentro il riquadro di riferimento.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.PaintCommandHint(const rABox: TRectF; const sAText: string; dAOpacity: Single);
const
    HINT_H = 14;
    HINT_SIZE = 9;
var
    rHint: TRectF;
    dWidth: Single;
begin
    if sAText = '' then
        Exit;
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Size := HINT_SIZE;
    Canvas.Font.Style := [TFontStyle.fsBold];
    dWidth := Canvas.TextWidth(sAText) + 12;
    rHint.Right := Min(rABox.Right, DESIGN_W);
    rHint.Left := Max(0, rHint.Right - dWidth);
    rHint.Top := rABox.Top - HINT_H;
    if rHint.Top < 0 then
        rHint.Top := rABox.Bottom;
    rHint.Bottom := rHint.Top + HINT_H;
    FillBox(rHint, rColors.iPrimary, 2, dAOpacity);
    DrawTextAt(rHint.CenterPoint.X, rHint.Top + 10.5, sAText, HINT_SIZE, CMD_HINT_TEXT, TTextAlign.Center,
        dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.PaintStripes
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Coprire il riquadro rARect con l'aspetto "disabilitato": velo scuro e strisce diagonali grigie.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: velo nel colore dello sfondo dello schermo, che attenua
//** l'elemento sotto senza nasconderlo, poi strisce a 45 gradi ogni
//** CMD_STRIPE_STEP, tagliate sul riquadro (clip del canvas).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.PaintStripes(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    dX: Single;
begin
    FillBox(rARect, iWithAlpha(rColors.iScreenBack, $A0), 0, dAOpacity);
    oState := Canvas.SaveState;
    try
        Canvas.IntersectClipRect(rARect);
        dX := rARect.Left - rARect.Height;
        while dX < rARect.Right do
        begin
            DrawSegment(dX, rARect.Bottom, dX + rARect.Height, rARect.Top, CMD_STRIPE_COLOR, 2.5, dAOpacity);
            dX := dX + CMD_STRIPE_STEP;
        end;
    finally
        Canvas.RestoreState(oState);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.PaintCommands
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare sopra il contenuto gli elementi comandabili e lo stato dei comandi.
//** Data Ultima Modifica: 24/12/2026
//***********************************************************************************************************
//** Funzionamento: per ogni comando con un riquadro:
//**   rifiutato   angoli rossi 3 pixel fuori dal riquadro e velo rosso;
//**   in attesa   disabilitato: velo scuro e strisce diagonali grigie
//**               (PaintStripes), angoli ambra che pulsano (bBlinkOn);
//**   senza risposta o senza effetto  CMD_FLASH_COUNT lampeggi: nella prima
//**               meta' di ogni periodo sfondo pieno nel colore dei testi
//**               (a contrasto con lo sfondo dell'MFD) e angoli dello stesso
//**               colore, nella seconda niente;
//**   sotto il mouse  angoli bianchi, velo del colore primario e targhetta;
//**   altri       con il mouse sopra l'MFD, angoli sottili sul riquadro.
//** I comandi senza azione in questo momento non vengono segnati.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.PaintCommands(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rBox, rOuter, rHot: TRectF;
    iCommand: Integer;
    bActive, bHot: Boolean;
    iPulse: TAlphaColor;
begin
    if (iCommandCount = 0) or not bFHasData then
        Exit;
    bActive := bCommandsActive;
    if not bActive and not bAnyCommandWaiting and (iFErrorCommand < 0) and (iFFlashCommand < 0) then
        Exit;
    bHot := False;
    oState := oBeginDesign(rARect);
    try
        for iCommand := 0 to iCommandCount - 1 do
        begin
            rBox := rCommandRect(iCommand);
            if rBox.IsEmpty then
                Continue;
            rOuter := rBox;
            rOuter.Inflate(3, 3);
            if iCommand = iFErrorCommand then
            begin
                FillBox(rOuter, iWithAlpha(COLOR_RED, $1A), 0, dAOpacity);
                PaintCorners(rOuter, CMD_CORNER_HOT, COLOR_RED, dAOpacity);
            end
            else if bCommandWaiting(iCommand) then
            begin
                if bBlinkOn then
                    iPulse := COLOR_AMBER
                else
                    iPulse := iWithAlpha(COLOR_AMBER, $70);
                PaintStripes(rOuter, dAOpacity);
                PaintCorners(rOuter, CMD_CORNER_HOT, iPulse, dAOpacity);
            end
            else if iCommand = iFFlashCommand then
            begin
                if Frac(dFFlashTime / CMD_FLASH_PERIOD) < 0.5 then
                begin
                    FillBox(rOuter, iWithAlpha(rColors.iText, $B3), 0, dAOpacity);
                    PaintCorners(rOuter, CMD_CORNER_HOT, rColors.iText, dAOpacity);
                end;
            end
            else if not bActive or (sCommandAction(iCommand) = '') then
                Continue
            else if iCommand = iFHotCommand then
            begin
                FillBox(rOuter, iWithAlpha(rColors.iPrimary, $17), 0, dAOpacity);
                PaintCorners(rOuter, CMD_CORNER_HOT, COLOR_WHITE, dAOpacity);
                rHot := rOuter;
                bHot := True;
            end
            else if bFShowCommands then
                PaintCorners(rBox, CMD_CORNER, iWithAlpha(rColors.iPrimary, $6B), dAOpacity);
        end;
        if bHot and not bCommandWaiting(iFHotCommand) then
            PaintCommandHint(rHot, sCommandHint(iFHotCommand), dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se i dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: i widget della nave e del volo lo ridefiniscono (True),
//** cosi' l'MFD senza dati spiega che manca la nave (sNoDataTitle).
//***********************************************************************************************************
//***********************************************************************************************************
class function TTelemetryWidget.bNeedsVehicle: Boolean;
begin
    Result := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bGameMenuOpen
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il gioco segnala il menu aperto (GameFrame, dalla 5.0.204).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: vale solo da collegati e con il blocco della partita nel
//** pacchetto; con il menu aperto i dati non cambiano, quindi l'MFD si
//** attenua con la scritta MENU DI GIOCO (TMfdFrame.Tick e PaintNoData).
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.bGameMenuOpen: Boolean;
begin
    Result := bFConnected and rFFrame.bHasGame and rFFrame.rGame.bMenuOpen;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bGameOutOfWorld
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il gioco e' nel menu principale o sta caricando (stato della partita, GameFrame).
//** Data Ultima Modifica: 29/12/2026
//***********************************************************************************************************
//** Funzionamento: vale solo da collegati e con il blocco della partita nel
//** pacchetto. Fuori dall'universo i dati del personaggio e della nave non
//** arrivano: l'MFD si attenua in grigio con la scritta MENU PRINCIPALE o
//** CARICAMENTO (TMfdFrame.Tick e PaintNoData), i comandi sono spenti e
//** il lampeggio d'allarme non parte (UpdateVitalsAlarm).
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.bGameOutOfWorld: Boolean;
begin
    Result := bFConnected and rFFrame.bHasGame and (rFFrame.rGame.eState in [gsFrontEnd, gsLoading]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sNoDataTitle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Scritta mostrata sopra l'MFD attenuato quando la pagina non ha dati.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: OFFLINE senza collegamento con il gioco; NESSUNA NAVE
//** per un widget della nave (bNeedsVehicle) quando non si e' seduti in un
//** veicolo; altrimenti NESSUN DATO.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sNoDataTitle: string;
begin
    if not bFConnected then
        Result := sTr('widget.offline', 'OFFLINE')
    else if bNeedsVehicle and not rFFrame.bHasVehicle then
        Result := sTr('widget.noship', 'NESSUNA NAVE')
    else
        Result := sTr('widget.nodata', 'NESSUN DATO');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sNoDataHint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Spiegazione sotto la scritta dell'MFD attenuato (vedi sNoDataTitle).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sNoDataHint: string;
begin
    if not bFConnected then
        Result := sTr('widget.offline.hint', 'IN ATTESA DELLA TELEMETRIA DEL GIOCO')
    else if bNeedsVehicle and not rFFrame.bHasVehicle then
        Result := sTr('widget.noship.hint', 'SIEDITI AI COMANDI PER ATTIVARE')
    else if bNeedsVehicle then
        Result := sTr('widget.nodata.vehicle.hint', 'QUESTO VEICOLO NON INVIA QUESTI DATI')
    else
        Result := sTr('widget.nodata.hint', 'IL GIOCO NON INVIA QUESTI DATI');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.dScreenFlash
//** Parametri di ingresso: nessuno
//** Parametri di uscita: iAColor: TAlphaColor; Result: Single
//** Scopo: Lampeggio d'allarme dello schermo dell'MFD: intensita' 0..1 e colore.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: comportamento comune a tutti gli MFD: segue l'allarme
//** dei parametri vitali (UpdateVitalsAlarm). All'inizio di ogni periodo
//** l'intensita' sale da 0 a 1 in FLASH_RISE secondi, resta a 1 per
//** FLASH_HOLD e torna a 0 in FLASH_FALL (0,55 secondi in tutto); per il
//** resto del periodo e' 0. Con un periodo di FLASH_SHORT_PERIOD o meno i
//** tre tempi sono dimezzati, cosi' lo schermo non resta sempre colorato.
//** Il tempo si conta dall'inizio dell'allarme con l'orologio del sistema,
//** uguale per tutti: gli MFD lampeggiano insieme, anche le pagine appena
//** mostrate. Il colore e' quello dell'indicatore in allarme. Nessun
//** allarme: 0. L'MFD tinge lo schermo con il colore restituito
//** (PaintFlash); un widget puo' ridefinirlo per un allarme diverso.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.dScreenFlash(out iAColor: TAlphaColor): Single;
var
    dTime, dFactor, dRise, dHold, dFall: Double;
begin
    iAColor := GAlarmColor;
    Result := 0;
    if GAlarmPeriod <= 0 then
        Exit;
    dFactor := 1;
    if GAlarmPeriod <= FLASH_SHORT_PERIOD then
        dFactor := 0.5;
    dRise := FLASH_RISE * dFactor;
    dHold := FLASH_HOLD * dFactor;
    dFall := FLASH_FALL * dFactor;
    dTime := (TThread.GetTickCount64 - GAlarmStart) / 1000;
    dTime := dTime - Floor(dTime / GAlarmPeriod) * GAlarmPeriod;
    if dTime < dRise then
        Result := dTime / dRise
    else if dTime < dRise + dHold then
        Result := 1
    else if dTime < dRise + dHold + dFall then
        Result := 1 - (dTime - dRise - dHold) / dFall;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare i valori mostrati a quelli ricevuti (la classe base non ne ha).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
begin
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Testo dello stato quando il widget ha i suoi dati.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sStatusText: string;
begin
    Result := sTr('widget.live', 'LIVE');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.bBlinkOn
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Fase accesa / spenta dei lampeggi (circa due al secondo).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.bBlinkOn: Boolean;
begin
    Result := Frac(dFClock * 2) < 0.5;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.dApproach
//** Parametri di ingresso: dACurrent, dATarget, dADeltaT: Single
//** Parametri di uscita: Result: Single
//** Scopo: Far avvicinare in modo morbido un valore mostrato a quello ricevuto.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: avvicinamento esponenziale con costante di tempo
//** VALUE_SMOOTH_TIME: indipendente dai fotogrammi al secondo, senza
//** oscillazioni; molto vicino all'obiettivo lo raggiunge.
//***********************************************************************************************************
//***********************************************************************************************************
class function TTelemetryWidget.dApproach(dACurrent, dATarget, dADeltaT: Single): Single;
begin
    Result := dACurrent + (dATarget - dACurrent) * (1 - Exp(-dADeltaT / VALUE_SMOOTH_TIME));
    if Abs(dATarget - Result) < 0.0005 then
        Result := dATarget;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.dApproachAngle
//** Parametri di ingresso: dACurrent, dATarget, dADeltaT: Single
//** Parametri di uscita: Result: Single
//** Scopo: Come dApproach per un angolo in gradi (es. la rotta), passando per la via piu' breve.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: porta la differenza nell'intervallo -180..180 (da 350 a 10
//** si passa per 0, non per 180) e riporta il risultato tra 0 e 360.
//***********************************************************************************************************
//***********************************************************************************************************
class function TTelemetryWidget.dApproachAngle(dACurrent, dATarget, dADeltaT: Single): Single;
var
    dDelta: Single;
begin
    dDelta := dATarget - dACurrent;
    while dDelta > 180 do
        dDelta := dDelta - 360;
    while dDelta < -180 do
        dDelta := dDelta + 360;
    Result := dApproach(dACurrent, dACurrent + dDelta, dADeltaT);
    while Result < 0 do
        Result := Result + 360;
    while Result >= 360 do
        Result := Result - 360;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawText
//** Parametri di ingresso: rARect: TRectF; sAText: string; dASize: Single; iAColor: TAlphaColor;
//**                        eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Scrivere un testo su una riga con il font dell'applicazione, centrato in verticale.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawText(const rARect: TRectF; const sAText: string; dASize: Single;
    iAColor: TAlphaColor; eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean);
begin
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Size := dASize;
    if bABold then
        Canvas.Font.Style := [TFontStyle.fsBold]
    else
        Canvas.Font.Style := [];
    Canvas.Fill.Kind := TBrushKind.Solid;
    if bF3D then
    begin
        // aspetto 3D: il testo proietta un'ombra sullo schermo
        Canvas.Fill.Color := iWithAlpha(TAlphaColors.Black, Round(TAlphaColorRec(iAColor).A * 0.75));
        Canvas.FillText(RectF(rARect.Left + 0.8, rARect.Top + 1.3, rARect.Right + 0.8, rARect.Bottom + 1.3),
            sAText,
            False, dAOpacity, [], eAAlign, TTextAlign.Center);
    end;
    Canvas.Fill.Color := iAColor;
    Canvas.FillText(rARect, sAText, False, dAOpacity, [], eAAlign, TTextAlign.Center);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawBar
//** Parametri di ingresso: rARect: TRectF; dARatio: Single; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una barra orizzontale riempita per la frazione dARatio (0..1).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: fondo trasparente del colore primario, riempimento del
//** colore indicato, sottile contorno e tacche ogni 25%.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawBar(const rARect: TRectF; dARatio: Single; iAColor: TAlphaColor;
    dAOpacity: Single);
var
    rFill: TRectF;
    iTick: Integer;
    dPosX: Single;
begin
    dARatio := EnsureRange(dARatio, 0, 1);
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $26);
    Canvas.FillRect(rARect, 1, 1, AllCorners, dAOpacity);
    if dARatio > 0 then
    begin
        rFill := rARect;
        rFill.Right := rARect.Left + rARect.Width * dARatio;
        Canvas.Fill.Color := iWithAlpha(iAColor, $D0);
        Canvas.FillRect(rFill, 1, 1, AllCorners, dAOpacity);
    end;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $70);
    Canvas.DrawRect(rARect, 1, 1, AllCorners, dAOpacity);
    Canvas.Stroke.Color := iWithAlpha(rFColors.iPanelBack, $C0);
    for iTick := 1 to 3 do
    begin
        dPosX := rARect.Left + rARect.Width * iTick / 4;
        Canvas.DrawLine(PointF(dPosX, rARect.Top + 1), PointF(dPosX, rARect.Bottom - 1), dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawGaugeRow
//** Parametri di ingresso: rARect: TRectF; sALabel, sAValue: string; dARatio: Single;
//**                        bAWarning: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una riga "etichetta - barra - valore".
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: etichetta nel primo 34% della riga, valore nell'ultimo
//** 22%, barra in mezzo; con bAWarning barra e valore usano il colore accento.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawGaugeRow(const rARect: TRectF; const sALabel, sAValue: string;
    dARatio: Single; bAWarning: Boolean; dAOpacity: Single);
var
    dLabelW, dValueW, dBarH: Single;
    iColor: TAlphaColor;
begin
    dLabelW := rARect.Width * 0.34;
    dValueW := rARect.Width * 0.22;
    dBarH := Min(10, rARect.Height * 0.5);
    if bAWarning then
        iColor := rFColors.iAccent
    else
        iColor := rFColors.iPrimary;
    DrawText(RectF(rARect.Left, rARect.Top, rARect.Left + dLabelW - 4, rARect.Bottom), sALabel, 9,
        rFColors.iText, TTextAlign.Leading, dAOpacity);
    DrawBar(RectF(rARect.Left + dLabelW, rARect.CenterPoint.Y - dBarH / 2, rARect.Right - dValueW - 6,
        rARect.CenterPoint.Y + dBarH / 2), dARatio, iColor, dAOpacity);
    DrawText(RectF(rARect.Right - dValueW, rARect.Top, rARect.Right, rARect.Bottom), sAValue, 10, iColor,
        TTextAlign.Trailing, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawValueBox
//** Parametri di ingresso: rARect: TRectF; sALabel, sAValue: string; dAOpacity: Single;
//**                        bAWarning: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un riquadro con un'etichetta piccola in alto e il valore grande sotto.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: cornice a angoli smussati (oChamferPath di Holo.UI);
//** l'altezza del testo del valore segue quella del riquadro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawValueBox(const rARect: TRectF; const sALabel, sAValue: string;
    dAOpacity: Single; bAWarning: Boolean);
var
    oPath: TPathData;
    dLabelH: Single;
    iColor: TAlphaColor;
begin
    oPath := oChamferPath(rARect, Min(8, rARect.Height / 4));
    try
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $14);
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $60);
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    if bAWarning then
        iColor := rFColors.iAccent
    else
        iColor := rFColors.iPrimary;
    dLabelH := Min(16, rARect.Height * 0.35);
    DrawText(RectF(rARect.Left + 6, rARect.Top + 1, rARect.Right - 6, rARect.Top + dLabelH), sALabel, 8,
        rFColors.iText, TTextAlign.Leading, dAOpacity);
    DrawText(RectF(rARect.Left + 6, rARect.Top + dLabelH, rARect.Right - 6, rARect.Bottom - 2), sAValue,
        EnsureRange((rARect.Height - dLabelH) * 0.62, 9, 30), iColor, TTextAlign.Trailing, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawLamp
//** Parametri di ingresso: rARect: TRectF; sAText: string; eALook: TLampLook; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una spia con il suo nome (es. PWR, NAV).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: spenta = solo contorno attenuato; accesa = riempimento del
//** colore primario; avviso / allarme = colore accento (allarme piu' pieno).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawLamp(const rARect: TRectF; const sAText: string; eALook: TLampLook;
    dAOpacity: Single);
var
    oPath: TPathData;
    iColor, iTextColor: TAlphaColor;
    iFillAlpha: Byte;
begin
    case eALook of
        llOn:
            begin
                iColor := rFColors.iPrimary;
                iFillAlpha := $60;
                iTextColor := rFColors.iText;
            end;
        llWarning:
            begin
                iColor := rFColors.iAccent;
                iFillAlpha := $50;
                iTextColor := rFColors.iText;
            end;
        llAlert:
            begin
                iColor := rFColors.iAccent;
                iFillAlpha := $B0;
                iTextColor := TAlphaColors.White;
            end;
    else
        iColor := rFColors.iDim;
        iFillAlpha := $10;
        iTextColor := rFColors.iDim;
    end;
    oPath := oChamferPath(rARect, Min(5, rARect.Height / 3));
    try
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := iWithAlpha(iColor, iFillAlpha);
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := iWithAlpha(iColor, $C0);
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    DrawText(rARect, sAText, EnsureRange(rARect.Height * 0.45, 7, 11), iTextColor, TTextAlign.Center,
        dAOpacity, True);
end;

//** TTelemetryWidget: disegno 2D ***************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.oBeginDesign
//** Parametri di ingresso: rARect: TRectF
//** Parametri di uscita: Result: TCanvasSaveState
//** Scopo: Iniziare un disegno nel riquadro di riferimento DESIGN_W x DESIGN_H.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: calcola la scala uniforme (il minore dei due fattori) e
//** lo spostamento che centra il riquadro in rARect e li applica alla matrice
//** del canvas: da qui a EndDesign si disegna con le coordinate del
//** riquadro di riferimento, le stesse delle anteprime approvate. Lo stato
//** salvato va passato a EndDesign.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.oBeginDesign(const rARect: TRectF): TCanvasSaveState;
var
    dScale, dOffsetX, dOffsetY: Single;
begin
    dScale := Min(rARect.Width / DESIGN_W, rARect.Height / DESIGN_H);
    dOffsetX := rARect.Left + (rARect.Width - DESIGN_W * dScale) / 2;
    dOffsetY := rARect.Top + (rARect.Height - DESIGN_H * dScale) / 2;
    Result := Canvas.SaveState;
    Canvas.SetMatrix(TMatrix.CreateScaling(dScale, dScale) * TMatrix.CreateTranslation(dOffsetX, dOffsetY) *
        Canvas.Matrix);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Fill.Kind := TBrushKind.Solid;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.EndDesign
//** Parametri di ingresso: oAState: TCanvasSaveState
//** Parametri di uscita: nessuno
//** Scopo: Chiudere un disegno iniziato con oBeginDesign (matrice e limiti come prima).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.EndDesign(oAState: TCanvasSaveState);
begin
    Canvas.RestoreState(oAState);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.iMidColor
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore delle scritte secondarie, fra il colore attenuato e quello del testo della skin.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.iMidColor: TAlphaColor;
begin
    Result := iMixColors(rFColors.iDim, rFColors.iText, 0.4);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawTextAt
//** Parametri di ingresso: dAX, dABaseline: Single; sAText: string; dASize: Single; iAColor: TAlphaColor;
//**                        eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Scrivere un testo indicando la linea di base, come nelle anteprime SVG.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: costruisce attorno a dAX un rettangolo largo abbastanza
//** (a destra per Leading, a sinistra per Trailing, da entrambe le parti per
//** Center) con il centro verticale poco sopra la linea di base, e scrive
//** con DrawText.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawTextAt(dAX, dABaseline: Single; const sAText: string; dASize: Single;
    iAColor: TAlphaColor; eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean);
var
    dTop, dBottom: Single;
begin
    dTop := dABaseline - dASize * 1.05;
    dBottom := dABaseline + dASize * 0.35;
    case eAAlign of
        TTextAlign.Leading:
            DrawText(RectF(dAX, dTop, dAX + 400, dBottom), sAText, dASize, iAColor, eAAlign, dAOpacity, bABold);
        TTextAlign.Trailing:
            DrawText(RectF(dAX - 400, dTop, dAX, dBottom), sAText, dASize, iAColor, eAAlign, dAOpacity, bABold);
    else
        DrawText(RectF(dAX - 200, dTop, dAX + 200, dBottom), sAText, dASize, iAColor, eAAlign, dAOpacity,
            bABold);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.sFitText
//** Parametri di ingresso: sAText: string; dASize: Single; bABold: Boolean; dAMaxWidth: Single
//** Parametri di uscita: Result: string
//** Scopo: Accorciare un testo (con i puntini) perche' stia nella larghezza indicata.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: imposta il carattere come DrawText e toglie un carattere
//** alla volta dalla fine finche' testo + "..." non sta in dAMaxWidth (unita'
//** del riquadro di riferimento). Serve per nomi di luoghi, contratti e
//** obiettivi, che arrivano dal gioco e possono essere lunghi.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.sFitText(const sAText: string; dASize: Single; bABold: Boolean;
    dAMaxWidth: Single): string;
const
    ELLIPSIS = '...';
var
    iLen: Integer;
begin
    Result := sAText;
    if (sAText = '') or (Canvas = nil) then
        Exit;
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Size := dASize;
    if bABold then
        Canvas.Font.Style := [TFontStyle.fsBold]
    else
        Canvas.Font.Style := [];
    if Canvas.TextWidth(sAText) <= dAMaxWidth then
        Exit;
    iLen := Length(sAText);
    while (iLen > 0) and (Canvas.TextWidth(TrimRight(Copy(sAText, 1, iLen)) + ELLIPSIS) > dAMaxWidth) do
        Dec(iLen);
    Result := TrimRight(Copy(sAText, 1, iLen)) + ELLIPSIS;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.FillBox
//** Parametri di ingresso: rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire un rettangolo (angoli arrotondati di dARadius) con un colore.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: con l'aspetto piatto, o fuori da PaintContent, un
//** rettangolo pieno (FillBoxFlat). Con l'aspetto 3D (b3D):
//**   - un rettangolo piccolo (largo fino a BOX3D_MAX_W o alto fino a
//**     BOX3D_THIN_H, mai oltre BOX3D_MAX_H) diventa un blocco estruso verso
//**     l'alto a destra, profondo un terzo del lato corto (1,5..5): faccia
//**     superiore schiarita, fianco scurito, faccia davanti sfumata dall'alto
//**     al basso con un riflesso sul 42% superiore; l'opacita' del colore vale
//**     per tutte le facce (le tracce attenuate restano attenuate);
//**   - un puntino (fino a BOX3D_DOT, arrotondato quasi a cerchio) diventa
//**     una sfera (DrawSphere3D);
//**   - un riquadro grande e abbastanza opaco ha un'ombra sotto e la luce
//**     dall'alto; uno grande e quasi trasparente resta piatto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.FillBox(const rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single);
var
    dW, dH, dDepth, dRise: Single;
    iAlpha: Byte;
begin
    dW := rARect.Width;
    dH := rARect.Height;
    if not bF3D or (dW < 2) or (dH < 2) then
    begin
        FillBoxFlat(rARect, iAColor, dARadius, dAOpacity);
        Exit;
    end;
    iAlpha := TAlphaColorRec(iAColor).A;
    if (dW <= BOX3D_DOT) and (dH <= BOX3D_DOT) and (dARadius >= Min(dW, dH) * 0.45) and (iAlpha >= $80) then
    begin
        // puntino (LED, indicatore): sfera
        DrawSphere3D(rARect.CenterPoint.X, rARect.CenterPoint.Y, Min(dW, dH) / 2, iAColor, dAOpacity);
        Exit;
    end;
    if ((dW <= BOX3D_MAX_W) or (dH <= BOX3D_THIN_H)) and (dW <= DESIGN_W) and (dH <= BOX3D_MAX_H) then
    begin
        // blocco estruso: faccia superiore chiara, fianco destro scuro, faccia davanti sfumata e lucida
        dDepth := EnsureRange(Min(dW, dH) * 0.32, 1.5, 5);
        dRise := dDepth * 0.75;
        FillPolygon3D([PointF(rARect.Left, rARect.Top), PointF(rARect.Right, rARect.Top),
            PointF(rARect.Right + dDepth, rARect.Top - dRise),
            PointF(rARect.Left + dDepth, rARect.Top - dRise)],
            iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.38), iAlpha), dAOpacity);
        FillPolygon3D([PointF(rARect.Right, rARect.Top), PointF(rARect.Right + dDepth, rARect.Top - dRise),
            PointF(rARect.Right + dDepth, rARect.Bottom - dRise), PointF(rARect.Right, rARect.Bottom)],
            iWithAlpha(iMixColors(iAColor, TAlphaColors.Black, 0.45), iAlpha), dAOpacity);
        FillBoxGradient(rARect, iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.12), iAlpha),
            iWithAlpha(iMixColors(iAColor, TAlphaColors.Black, 0.25), iAlpha), Min(dARadius, 1.5), dAOpacity);
        if dH >= 4 then
            FillBoxFlat(RectF(rARect.Left, rARect.Top, rARect.Right, rARect.Top + dH * 0.42),
                iWithAlpha(COLOR_WHITE, Round(iAlpha * 0.16)), Min(dARadius, 1.5), dAOpacity);
    end
    else if iAlpha >= $30 then
    begin
        // riquadro grande: ombra sotto e luce dall'alto
        FillBoxFlat(RectF(rARect.Left + 2, rARect.Top + 3, rARect.Right + 2, rARect.Bottom + 3),
            iWithAlpha(TAlphaColors.Black, $50), dARadius, dAOpacity);
        FillBoxGradient(rARect, iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.1), iAlpha),
            iWithAlpha(iMixColors(iAColor, TAlphaColors.Black, 0.2), iAlpha), dARadius, dAOpacity);
    end
    else
        FillBoxFlat(rARect, iAColor, dARadius, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.b3D
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Dire se il contenuto si sta disegnando con l'aspetto 3D.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: bF3D vale True solo durante PaintContent e solo con
//** "Contenuto: 3D"; targhette dei comandi e veli, disegnati dopo, restano
//** piatti.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.b3D: Boolean;
begin
    Result := bF3D;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.FillBoxFlat
//** Parametri di ingresso: rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire un rettangolo con un colore, sempre piatto (anche con l'aspetto 3D).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.FillBoxFlat(const rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single);
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iAColor;
    Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.FillBoxGradient
//** Parametri di ingresso: rARect: TRectF; iATop, iABottom: TAlphaColor; dARadius, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire un rettangolo con una sfumatura verticale da iATop a iABottom.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.FillBoxGradient(const rARect: TRectF; iATop, iABottom: TAlphaColor; dARadius,
    dAOpacity: Single);
var
    oBrush: TBrush;
begin
    oBrush := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
    try
        oBrush.Gradient.Style := TGradientStyle.Linear;
        oBrush.Gradient.Color := iATop;
        oBrush.Gradient.Color1 := iABottom;
        oBrush.Gradient.StartPosition.Point := PointF(0, 0);
        oBrush.Gradient.StopPosition.Point := PointF(0, 1);
        Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity, oBrush);
    finally
        oBrush.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.FillPolygon3D
//** Parametri di ingresso: aAPoints: array of TPointF; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire un poligono con un colore (facce dei blocchi estrusi).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.FillPolygon3D(const aAPoints: array of TPointF; iAColor: TAlphaColor;
    dAOpacity: Single);
var
    aPoly: TPolygon;
    iPoint: Integer;
begin
    SetLength(aPoly, Length(aAPoints));
    for iPoint := 0 to High(aAPoints) do
        aPoly[iPoint] := aAPoints[iPoint];
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iAColor;
    Canvas.FillPolygon(aPoly, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawSphere3D
//** Parametri di ingresso: dACX, dACY, dARadius: Single; iAColor: TAlphaColor; dAOpacity, dAGlow: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una sfera illuminata (lampade, LED, pianeti, reattore).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: alone facoltativo (dAGlow = raggio dell'alone, 0 =
//** nessuno), cerchio con sfumatura radiale da chiaro a scuro e un riflesso
//** bianco in alto a sinistra. Nel gradiente radiale di FMX il primo
//** colore (offset 0) e' quello del bordo e il secondo quello del centro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawSphere3D(dACX, dACY, dARadius: Single; iAColor: TAlphaColor; dAOpacity: Single;
    dAGlow: Single);
var
    oBrush: TBrush;
begin
    oBrush := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
    try
        oBrush.Gradient.Style := TGradientStyle.Radial;
        if dAGlow > dARadius then
        begin
            oBrush.Gradient.Color := iWithAlpha(iAColor, 0);
            oBrush.Gradient.Color1 := iWithAlpha(iAColor, $70);
            Canvas.FillEllipse(RectF(dACX - dAGlow, dACY - dAGlow, dACX + dAGlow, dACY + dAGlow), dAOpacity,
                oBrush);
        end;
        oBrush.Gradient.Color := iMixColors(iAColor, TAlphaColors.Black, 0.6);
        oBrush.Gradient.Color1 := iMixColors(iAColor, COLOR_WHITE, 0.45);
        Canvas.FillEllipse(RectF(dACX - dARadius, dACY - dARadius, dACX + dARadius, dACY + dARadius), dAOpacity,
            oBrush);
    finally
        oBrush.Free;
    end;
    FillEllipseFlat(RectF(dACX - dARadius * 0.62, dACY - dARadius * 0.66, dACX - dARadius * 0.02,
        dACY - dARadius * 0.24), iWithAlpha(COLOR_WHITE, $70), dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.FillEllipseFlat
//** Parametri di ingresso: rARect: TRectF; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire un'ellisse con un colore.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.FillEllipseFlat(const rARect: TRectF; iAColor: TAlphaColor; dAOpacity: Single);
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iAColor;
    Canvas.FillEllipse(rARect, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawTube3D
//** Parametri di ingresso: rARect: TRectF; dALevel: Single; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un tubo di vetro verticale riempito di liquido fino a dALevel (0..1).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: fondo del vetro scuro; liquido con l'ombreggiatura del
//** cilindro (scuro ai lati, chiaro a sinistra del centro) e la superficie
//** ellittica chiara; dieci tacche; riflessi verticali del vetro; tappi di
//** metallo sopra e sotto. Le ellissi sono alte un terzo della larghezza.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawTube3D(const rARect: TRectF; dALevel: Single; iAColor: TAlphaColor;
    dAOpacity: Single);
var
    oBrush: TBrush;
    oPoint: TGradientPoint;
    dR, dRy, dLevelY, dTickY: Single;
    iTick: Integer;
    rBody: TRectF;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: AddStop
    //** Parametri di ingresso: dAOffset: Single; iAStop: TAlphaColor
    //** Parametri di uscita: nessuno
    //** Scopo: Aggiungere un punto alla sfumatura orizzontale del cilindro.
    //** Data Ultima Modifica: 19/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure AddStop(dAOffset: Single; iAStop: TAlphaColor);
    begin
        oPoint := TGradientPoint(oBrush.Gradient.Points.Add);
        oPoint.Offset := dAOffset;
        oPoint.Color := iAStop;
    end;

begin
    dALevel := EnsureRange(dALevel, 0, 1);
    dR := rARect.Width / 2;
    dRy := dR * 0.32;
    rBody := rARect;
    FillBoxGradient(rBody, iWithAlpha($FF0B2530, $E6), iWithAlpha($FF0B2530, $80), 0, dAOpacity);
    dLevelY := rBody.Bottom - rBody.Height * dALevel;
    oBrush := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
    try
        oBrush.Gradient.Style := TGradientStyle.Linear;
        oBrush.Gradient.Points.Clear;
        AddStop(0, iMixColors(iAColor, TAlphaColors.Black, 0.55));
        AddStop(0.28, iMixColors(iAColor, COLOR_WHITE, 0.35));
        AddStop(0.42, iMixColors(iAColor, COLOR_WHITE, 0.15));
        AddStop(0.8, iMixColors(iAColor, TAlphaColors.Black, 0.25));
        AddStop(1, iMixColors(iAColor, TAlphaColors.Black, 0.65));
        oBrush.Gradient.StartPosition.Point := PointF(0, 0);
        oBrush.Gradient.StopPosition.Point := PointF(1, 0);
        if dALevel > 0 then
        begin
            Canvas.FillRect(RectF(rBody.Left, dLevelY, rBody.Right, rBody.Bottom), 0, 0, AllCorners, dAOpacity,
                oBrush);
            Canvas.FillEllipse(RectF(rBody.Left, rBody.Bottom - dRy, rBody.Right, rBody.Bottom + dRy),
                dAOpacity,
                oBrush);
        end;
    finally
        oBrush.Free;
    end;
    if dALevel > 0 then
    begin
        FillEllipseFlat(RectF(rBody.Left, dLevelY - dRy, rBody.Right, dLevelY + dRy),
            iMixColors(iAColor, COLOR_WHITE, 0.45), dAOpacity);
        FillEllipseFlat(RectF(rBody.CenterPoint.X - dR * 0.6, dLevelY - dRy * 0.5,
            rBody.CenterPoint.X + dR * 0.6,
            dLevelY + dRy * 0.5), iWithAlpha(COLOR_WHITE, $59), dAOpacity);
    end;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Thickness := 1;
    for iTick := 1 to 9 do
    begin
        dTickY := rBody.Bottom - rBody.Height * iTick / 10;
        DrawSegment(rBody.Left + 1, dTickY, rBody.Left + dR * 0.5, dTickY, iWithAlpha(COLOR_WHITE, $28), 1,
            dAOpacity);
    end;
    // vetro: riflessi e bordo
    FillBoxFlat(RectF(rBody.Left + dR * 0.38, rBody.Top + 3, rBody.Left + dR * 0.6, rBody.Bottom - 3),
        iWithAlpha(COLOR_WHITE, $38), 2, dAOpacity);
    FillBoxFlat(RectF(rBody.Right - dR * 0.45, rBody.Top + 3, rBody.Right - dR * 0.33, rBody.Bottom - 3),
        iWithAlpha(COLOR_WHITE, $14), 0, dAOpacity);
    StrokeBox(rBody, iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.3), $8C), 1.2, 0, dAOpacity);
    Canvas.Stroke.Color := iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.3), $B3);
    Canvas.Stroke.Thickness := 1.2;
    FillEllipseFlat(RectF(rBody.Left, rBody.Top - dRy, rBody.Right, rBody.Top + dRy), $FF0D2A34, dAOpacity);
    Canvas.DrawEllipse(RectF(rBody.Left, rBody.Top - dRy, rBody.Right, rBody.Top + dRy), dAOpacity);
    // tappi di metallo
    FillBoxGradient(RectF(rBody.Left - 3, rBody.Top - dRy - 5, rBody.Right + 3, rBody.Top - dRy), $FF8A94A0,
        $FF2A3038, 1.5, dAOpacity);
    FillBoxGradient(RectF(rBody.Left - 3, rBody.Bottom + dRy - 1, rBody.Right + 3, rBody.Bottom + dRy + 5),
        $FF6D7784, $FF1C2127, 1.5, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawToggle3D
//** Parametri di ingresso: dACX, dACY: Single; bAOn: Boolean; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un interruttore a levetta: leva in alto (acceso) o in basso (spento).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: piastrina di metallo 18 x 24 centrata in (dACX, dACY),
//** collare a sfera, leva trapezoidale chiara e pomello a sfera nel colore
//** indicato (acceso) o grigio (spento).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawToggle3D(dACX, dACY: Single; bAOn: Boolean; iAColor: TAlphaColor;
    dAOpacity: Single);
begin
    FillBoxFlat(RectF(dACX - 8, dACY - 10, dACX + 10, dACY + 14), iWithAlpha(TAlphaColors.Black, $80), 3,
        dAOpacity);
    FillBoxGradient(RectF(dACX - 9, dACY - 12, dACX + 9, dACY + 12), $FF46505A, $FF14191E, 3, dAOpacity);
    DrawSphere3D(dACX, dACY, 5.5, $FF7D8794, dAOpacity);
    if bAOn then
    begin
        FillPolygon3D([PointF(dACX - 2.6, dACY), PointF(dACX + 2.6, dACY), PointF(dACX + 1.8, dACY - 13),
            PointF(dACX - 1.8, dACY - 13)], $FFAEB8C2, dAOpacity);
        DrawSphere3D(dACX, dACY - 14, 3.6, iAColor, dAOpacity);
    end
    else
    begin
        FillPolygon3D([PointF(dACX - 2.6, dACY), PointF(dACX + 2.6, dACY), PointF(dACX + 1.6, dACY + 11),
            PointF(dACX - 1.6, dACY + 11)], $FF5A636D, dAOpacity);
        DrawSphere3D(dACX, dACY + 12, 3.2, $FF6D7784, dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawArc3D
//** Parametri di ingresso: rACenter, rARadius: TPointF; dAStart, dASweep, dAThickness: Single;
//**                         iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un arco spesso come un tubo: ombra sotto, arco e riflesso chiaro sopra.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: con l'aspetto piatto (fuori da b3D) un arco normale con
//** lo spessore e il colore indicati, cosi' i widget lo usano al posto di
//** Canvas.DrawArc senza distinguere i due aspetti.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawArc3D(const rACenter, rARadius: TPointF; dAStart, dASweep, dAThickness: Single;
    iAColor: TAlphaColor; dAOpacity: Single);
begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Flat;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := dAThickness;
    if not bF3D then
    begin
        Canvas.Stroke.Color := iAColor;
        Canvas.DrawArc(rACenter, rARadius, dAStart, dASweep, dAOpacity);
        Exit;
    end;
    Canvas.Stroke.Color := iWithAlpha(iMixColors(iAColor, TAlphaColors.Black, 0.6), TAlphaColorRec(iAColor).A);
    Canvas.DrawArc(PointF(rACenter.X + 0.6, rACenter.Y + 1.4), rARadius, dAStart, dASweep, dAOpacity);
    Canvas.Stroke.Color := iAColor;
    Canvas.DrawArc(rACenter, rARadius, dAStart, dASweep, dAOpacity);
    if dAThickness >= 3 then
    begin
        Canvas.Stroke.Thickness := dAThickness * 0.3;
        Canvas.Stroke.Color := iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.7), $B0);
        Canvas.DrawArc(PointF(rACenter.X - 0.4, rACenter.Y - 0.8), rARadius, dAStart, dASweep, dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.StrokeBox
//** Parametri di ingresso: rARect: TRectF; iAColor: TAlphaColor; dAThickness, dARadius, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il contorno di un rettangolo (angoli arrotondati di dARadius).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.StrokeBox(const rARect: TRectF; iAColor: TAlphaColor; dAThickness, dARadius,
    dAOpacity: Single);
begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := dAThickness;
    Canvas.Stroke.Color := iAColor;
    Canvas.DrawRect(rARect, dARadius, dARadius, AllCorners, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawSegment
//** Parametri di ingresso: dAX1, dAY1, dAX2, dAY2: Single; iAColor: TAlphaColor; dAThickness,
//**                        dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una linea continua fra due punti.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawSegment(dAX1, dAY1, dAX2, dAY2: Single; iAColor: TAlphaColor; dAThickness,
    dAOpacity: Single);
begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := dAThickness;
    Canvas.Stroke.Color := iAColor;
    Canvas.DrawLine(PointF(dAX1, dAY1), PointF(dAX2, dAY2), dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawStateLamp
//** Parametri di ingresso: rARect: TRectF; sAText: string; iAColor: TAlphaColor; bAOn: Boolean;
//**                        dASize, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una spia rettangolare con il suo nome.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: accesa = fondo semitrasparente e bordo nel colore
//** indicato, testo chiaro; spenta = fondo appena visibile e bordo nel
//** colore attenuato della skin, testo secondario.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawStateLamp(const rARect: TRectF; const sAText: string; iAColor: TAlphaColor;
    bAOn: Boolean; dASize, dAOpacity: Single);
var
    rFace: TRectF;
begin
    if bF3D then
    begin
        // aspetto 3D: tasto in rilievo, retroilluminato se acceso
        FillBoxFlat(RectF(rARect.Left + 1, rARect.Top + 2.5, rARect.Right + 1, rARect.Bottom + 2.5),
            iWithAlpha(TAlphaColors.Black, $99), 4, dAOpacity);
        FillBoxGradient(rARect, $FF3C4650, $FF12171C, 4, dAOpacity);
        rFace := rARect;
        rFace.Inflate(-2.5, -2.5);
        if bAOn then
        begin
            FillBoxGradient(rFace, iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.15), $D9),
                iMixColors(iAColor, TAlphaColors.Black, 0.45), 3, dAOpacity);
            FillBoxFlat(RectF(rFace.Left + 1, rFace.Top + 1, rFace.Right - 1, rFace.Top + rFace.Height * 0.38),
                iWithAlpha(COLOR_WHITE, $38), 2, dAOpacity);
            StrokeBox(rFace, iWithAlpha(iMixColors(iAColor, COLOR_WHITE, 0.5), $B3), 1, 3, dAOpacity);
            DrawText(rARect, sAText, dASize, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
        end
        else
        begin
            FillBoxGradient(rFace, $FF22323A, $FF0F181D, 3, dAOpacity);
            FillBoxFlat(RectF(rFace.Left + 1, rFace.Top + 1, rFace.Right - 1, rFace.Top + rFace.Height * 0.38),
                iWithAlpha(COLOR_WHITE, $12), 2, dAOpacity);
            DrawText(rARect, sAText, dASize, iMidColor, TTextAlign.Center, dAOpacity, True);
        end;
        Exit;
    end;
    if bAOn then
    begin
        FillBox(rARect, iWithAlpha(iAColor, $40), 3, dAOpacity);
        StrokeBox(rARect, iAColor, 1, 3, dAOpacity);
        DrawText(rARect, sAText, dASize, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
    end
    else
    begin
        FillBox(rARect, iWithAlpha(rFColors.iDim, $18), 3, dAOpacity);
        StrokeBox(rARect, rFColors.iDim, 1, 3, dAOpacity);
        DrawText(rARect, sAText, dASize, iMidColor, TTextAlign.Center, dAOpacity, True);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawCells
//** Parametri di ingresso: rARect: TRectF; iACount, iALit: Integer; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una fila di celle (cartucce, segmenti) con le prime iALit accese.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: le celle dividono la larghezza con 3 unita' di spazio fra
//** l'una e l'altra; quelle spente sono nel colore attenuato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawCells(const rARect: TRectF; iACount, iALit: Integer; iAColor: TAlphaColor;
    dAOpacity: Single);
const
    CELL_GAP = 3;
var
    iCell: Integer;
    dCellW, dPosX: Single;
begin
    if iACount <= 0 then
        Exit;
    dCellW := (rARect.Width - (iACount - 1) * CELL_GAP) / iACount;
    for iCell := 0 to iACount - 1 do
    begin
        dPosX := rARect.Left + iCell * (dCellW + CELL_GAP);
        if iCell < iALit then
            FillBox(RectF(dPosX, rARect.Top, dPosX + dCellW, rARect.Bottom), iAColor, 2, dAOpacity)
        else
            FillBox(RectF(dPosX, rARect.Top, dPosX + dCellW, rARect.Bottom), iWithAlpha(rFColors.iDim, $90), 2,
                dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawLevelBar
//** Parametri di ingresso: rARect: TRectF; dARatio: Single; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una barra di livello semplice riempita per la frazione dARatio (0..1).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawLevelBar(const rARect: TRectF; dARatio: Single; iAColor: TAlphaColor;
    dAOpacity: Single);
var
    dRadius, dRight: Single;
begin
    if bF3D then
    begin
        // aspetto 3D: tubo orizzontale riempito di colore, con il riflesso in alto
        dRadius := rARect.Height / 2;
        FillBoxGradient(rARect, $FF0B2530, $FF04121A, dRadius, dAOpacity);
        StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $59), 1, dRadius, dAOpacity);
        dARatio := EnsureRange(dARatio, 0, 1);
        if dARatio > 0 then
        begin
            dRight := rARect.Left + Max(rARect.Width * dARatio, rARect.Height);
            FillBoxGradient(RectF(rARect.Left, rARect.Top, dRight, rARect.Bottom),
                iMixColors(iAColor, COLOR_WHITE, 0.4), iMixColors(iAColor, TAlphaColors.Black, 0.5), dRadius,
                dAOpacity);
            FillBoxFlat(RectF(rARect.Left + 2, rARect.Top + 1, dRight - 2, rARect.Top + rARect.Height * 0.34),
                iWithAlpha(COLOR_WHITE, $38), rARect.Height * 0.15, dAOpacity);
        end;
        Exit;
    end;
    FillBox(rARect, iWithAlpha(rFColors.iPrimary, $24), 0, dAOpacity);
    StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $70), 1, 0, dAOpacity);
    dARatio := EnsureRange(dARatio, 0, 1);
    if dARatio > 0 then
        FillBox(RectF(rARect.Left, rARect.Top, rARect.Left + rARect.Width * dARatio, rARect.Bottom), iAColor, 0,
            dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawLabel
//** Parametri di ingresso: dAX, dABaseline: Single; sAText: string; eAAlign: TTextAlign; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: etichetta di un dato (piccola, maiuscola, colore del testo della skin).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: kit grafico comune degli MFD. I quattro livelli di testo
//** (DrawLabel, DrawValue, DrawHero, DrawNote) hanno dimensioni fisse
//** (KIT_LABEL_SIZE, KIT_VALUE_SIZE, KIT_HERO_SIZE, KIT_NOTE_SIZE), cosi'
//** lo stesso tipo di informazione ha lo stesso aspetto in tutti gli MFD.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawLabel(dAX, dABaseline: Single; const sAText: string; eAAlign: TTextAlign;
    dAOpacity: Single);
begin
    DrawTextAt(dAX, dABaseline, sAText, KIT_LABEL_SIZE, rFColors.iText, eAAlign, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawValue
//** Parametri di ingresso: dAX, dABaseline: Single; sAText: string; iAColor: TAlphaColor;
//**                        eAAlign: TTextAlign; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: valore di un dato (KIT_VALUE_SIZE, grassetto, di solito bianco).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawValue(dAX, dABaseline: Single; const sAText: string; iAColor: TAlphaColor;
    eAAlign: TTextAlign; dAOpacity: Single);
begin
    DrawTextAt(dAX, dABaseline, sAText, KIT_VALUE_SIZE, iAColor, eAAlign, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawHero
//** Parametri di ingresso: dAX, dABaseline: Single; sAText: string; iAColor: TAlphaColor;
//**                        eAAlign: TTextAlign; dAOpacity, dASize: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: valore grande, il dato principale dell'MFD (uno per MFD).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawHero(dAX, dABaseline: Single; const sAText: string; iAColor: TAlphaColor;
    eAAlign: TTextAlign; dAOpacity, dASize: Single);
begin
    DrawTextAt(dAX, dABaseline, sAText, dASize, iAColor, eAAlign, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawNote
//** Parametri di ingresso: dAX, dABaseline: Single; sAText: string; eAAlign: TTextAlign; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: nota, dettaglio secondario (KIT_NOTE_SIZE, colore attenuato).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawNote(dAX, dABaseline: Single; const sAText: string; eAAlign: TTextAlign;
    dAOpacity: Single);
begin
    DrawTextAt(dAX, dABaseline, sAText, KIT_NOTE_SIZE, iMidColor, eAAlign, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawTextBar
//** Parametri di ingresso: rARect: TRectF; sALabel, sAValue: string; dARatio: Single;
//**                        iAColor: TAlphaColor; dAOpacity, dALabelSize, dAValueSize: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: barra di una percentuale con nome e valore scritti dentro.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: tutta la barra e' una traccia scura nel colore indicato,
//** la parte piena (dARatio) e' nel colore pieno (con l'aspetto 3D una
//** sfumatura verticale). Il nome (a sinistra) e il valore (a destra) sono
//** chiari / nel colore della barra dove la barra e' vuota e nel colore
//** dello sfondo dello schermo dove e' piena (secondo disegno ritagliato
//** sulla parte piena), cosi' restano leggibili.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawTextBar(const rARect: TRectF; const sALabel, sAValue: string; dARatio: Single;
    iAColor: TAlphaColor; dAOpacity, dALabelSize, dAValueSize: Single);
var
    rFill: TRectF;
    dLabelBase, dValueBase: Single;
    oClip: TCanvasSaveState;

    //** Parte piena della barra ********************************************************************************
    procedure PaintFill;
    begin
        if bF3D then
            FillBoxGradient(rFill, iMixColors(iAColor, COLOR_WHITE, 0.3),
                iMixColors(iAColor, TAlphaColors.Black, 0.35), KIT_RADIUS, dAOpacity)
        else
            FillBoxFlat(rFill, iAColor, KIT_RADIUS, dAOpacity);
    end;

begin
    dARatio := EnsureRange(dARatio, 0, 1);
    rFill := RectF(rARect.Left, rARect.Top, rARect.Left + rARect.Width * dARatio, rARect.Bottom);
    FillBoxFlat(rARect, iMixColors(rFColors.iScreenBack, iAColor, 0.22), KIT_RADIUS, dAOpacity);
    if dARatio > 0.005 then
        PaintFill;
    dLabelBase := rARect.Top + rARect.Height / 2 + dALabelSize * 0.36;
    dValueBase := rARect.Top + rARect.Height / 2 + dAValueSize * 0.36;
    DrawTextAt(rARect.Left + 5, dLabelBase, sALabel, dALabelSize, rFColors.iText, TTextAlign.Leading,
        dAOpacity, True);
    DrawTextAt(rARect.Right - 5, dValueBase, sAValue, dAValueSize, iAColor, TTextAlign.Trailing, dAOpacity,
        True);
    if dARatio <= 0.005 then
        Exit;
    oClip := Canvas.SaveState;
    try
        Canvas.IntersectClipRect(rFill);
        PaintFill;
        DrawTextAt(rARect.Left + 5, dLabelBase, sALabel, dALabelSize, rFColors.iScreenBack, TTextAlign.Leading,
            dAOpacity, True);
        DrawTextAt(rARect.Right - 5, dValueBase, sAValue, dAValueSize, rFColors.iScreenBack,
            TTextAlign.Trailing, dAOpacity, True);
    finally
        Canvas.RestoreState(oClip);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawSwitch
//** Parametri di ingresso: rARect: TRectF; sAText: string; bAOn, bAAvailable, bAData: Boolean;
//**                        dAOpacity: Single; bAStateText: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Kit: interruttore (azione "alterna"), nello stile di Assistenze di volo.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: non disponibile (bAAvailable falso, con i dati) =
//** riquadro tratteggiato con il nome e NON DISPONIBILE; acceso = riquadro
//** illuminato, nome bianco, levetta a destra e ON nel colore primario;
//** spento = riquadro attenuato, levetta a sinistra e OFF (OFF solo con i
//** dati). Con l'aspetto 3D la levetta e' un interruttore a leva
//** (DrawToggle3D) a destra e ON / OFF va in basso a sinistra. Il riquadro
//** di riferimento e' KIT_SWITCH_W x KIT_SWITCH_H; quello passato puo' essere
//** piu' largo (la levetta resta in basso a sinistra, ON / OFF a destra).
//** In attesa della risposta del gioco le strisce grigie le disegna
//** PaintCommands sopra il riquadro del comando. Con bAStateText falso la
//** scritta ON / OFF non c'e': lo stato lo dice il nome (che il widget
//** cambia con lo stato) e la posizione della levetta.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawSwitch(const rARect: TRectF; const sAText: string; bAOn, bAAvailable,
    bAData: Boolean; dAOpacity: Single; bAStateText: Boolean);
var
    dX, dY, dKnobX: Single;
begin
    dX := rARect.Left;
    dY := rARect.Top;
    if bAData and not bAAvailable then
    begin
        Canvas.Stroke.Dash := TStrokeDash.Dash;
        StrokeBox(rARect, rFColors.iDim, 1, 4, dAOpacity);
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        DrawTextAt(rARect.CenterPoint.X, dY + 17, sFitText(sAText, 10, True, rARect.Width - 8), 10, iMidColor,
            TTextAlign.Center, dAOpacity, True);
        DrawTextAt(rARect.CenterPoint.X, dY + 33, sTr('kit.nondisponibile', 'NON DISPONIBILE'), 8, iMidColor,
            TTextAlign.Center, dAOpacity, True);
        Exit;
    end;
    bAOn := bAData and bAOn;
    if bAOn then
    begin
        FillBox(rARect, iWithAlpha(rFColors.iPrimary, $1A), 4, dAOpacity);
        StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $99), 1, 4, dAOpacity);
        DrawTextAt(dX + 8, dY + 17, sFitText(sAText, 10, True, rARect.Width - 12), 10, COLOR_WHITE,
            TTextAlign.Leading, dAOpacity, True);
        if bF3D then
        begin
            DrawToggle3D(rARect.Right - 16, dY + 23, True, rFColors.iPrimary, dAOpacity);
            if bAStateText then
                DrawTextAt(dX + 8, dY + 35, 'ON', 10, rFColors.iPrimary, TTextAlign.Leading, dAOpacity, True);
            Exit;
        end;
        FillBox(RectF(dX + 8, dY + 24, dX + 42, dY + 36), iWithAlpha(rFColors.iPrimary, $80), 6, dAOpacity);
        dKnobX := dX + 36;
        FillBox(RectF(dKnobX - 5, dY + 25, dKnobX + 5, dY + 35), COLOR_WHITE, 5, dAOpacity);
        if bAStateText then
            DrawTextAt(rARect.Right - 8, dY + 35, 'ON', 10, rFColors.iPrimary, TTextAlign.Trailing, dAOpacity,
                True);
    end
    else
    begin
        FillBox(rARect, iWithAlpha(rFColors.iPrimary, $08), 4, dAOpacity);
        StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $4C), 1, 4, dAOpacity);
        DrawTextAt(dX + 8, dY + 17, sFitText(sAText, 10, True, rARect.Width - 12), 10, rFColors.iText,
            TTextAlign.Leading, dAOpacity, True);
        if bF3D then
        begin
            DrawToggle3D(rARect.Right - 16, dY + 19, False, rFColors.iPrimary, dAOpacity);
            if bAData and bAStateText then
                DrawTextAt(dX + 8, dY + 35, 'OFF', 10, iMidColor, TTextAlign.Leading, dAOpacity, True);
            Exit;
        end;
        FillBox(RectF(dX + 8, dY + 24, dX + 42, dY + 36), iWithAlpha(rFColors.iDim, $C0), 6, dAOpacity);
        dKnobX := dX + 14;
        FillBox(RectF(dKnobX - 5, dY + 25, dKnobX + 5, dY + 35), iMidColor, 5, dAOpacity);
        if bAData and bAStateText then
            DrawTextAt(rARect.Right - 8, dY + 35, 'OFF', 10, iMidColor, TTextAlign.Trailing, dAOpacity, True);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawSelector
//** Parametri di ingresso: rARect: TRectF; aAItems: array of string; iASelected: Integer;
//**                        dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: scelta fra piu' valori (uno solo acceso), segmenti uniti in un'unica barra.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: fondo scuro con il bordo nel colore primario, segmenti
//** uguali; quello scelto e' pieno nel colore primario con il testo nel
//** colore dello sfondo, gli altri hanno il testo chiaro e un separatore
//** sottile (non accanto a quello scelto). Con l'aspetto 3D il segmento
//** scelto e' sfumato. Ogni segmento puo' essere un comando (il riquadro lo
//** restituisce il widget in rCommandRect).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawSelector(const rARect: TRectF; const aAItems: array of string;
    iASelected: Integer; dAOpacity: Single);
var
    iItem, iCount: Integer;
    dWidth, dLeft: Single;
    rSeg: TRectF;
begin
    iCount := Length(aAItems);
    if iCount = 0 then
        Exit;
    dWidth := rARect.Width / iCount;
    FillBoxFlat(rARect, iMixColors(rFColors.iScreenBack, rFColors.iPrimary, 0.06), KIT_RADIUS, dAOpacity);
    StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $73), 1, KIT_RADIUS, dAOpacity);
    for iItem := 0 to iCount - 1 do
    begin
        dLeft := rARect.Left + iItem * dWidth;
        rSeg := RectF(dLeft + 2, rARect.Top + 2, dLeft + dWidth - 2, rARect.Bottom - 2);
        if iItem = iASelected then
        begin
            if bF3D then
                FillBoxGradient(rSeg, iMixColors(rFColors.iPrimary, COLOR_WHITE, 0.25),
                    iMixColors(rFColors.iPrimary, TAlphaColors.Black, 0.3), KIT_RADIUS - 1, dAOpacity)
            else
                FillBoxFlat(rSeg, rFColors.iPrimary, KIT_RADIUS - 1, dAOpacity);
            DrawText(rSeg, aAItems[iItem], KIT_BUTTON_SIZE, rFColors.iScreenBack, TTextAlign.Center, dAOpacity,
                True);
        end
        else
        begin
            if (iItem > 0) and (iItem <> iASelected + 1) then
                DrawSegment(dLeft, rARect.Top + 5, dLeft, rARect.Bottom - 5, iWithAlpha(rFColors.iPrimary, $40),
                    1, dAOpacity);
            DrawText(rSeg, aAItems[iItem], KIT_BUTTON_SIZE, rFColors.iText, TTextAlign.Center, dAOpacity, True);
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawAction
//** Parametri di ingresso: rARect: TRectF; sAText: string; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: comando singolo (esegue un'azione), riconoscibile dall'angolo tagliato e dalla freccia.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: poligono con gli angoli in alto a destra e in basso a
//** sinistra tagliati (KIT_CUT), fondo tenue e bordo spesso nel colore
//** indicato (colore accento per le azioni "forti"); a sinistra una
//** freccia ">" e il testo al centro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawAction(const rARect: TRectF; const sAText: string; iAColor: TAlphaColor;
    dAOpacity: Single);
var
    oPath: TPathData;
    dMid: Single;
begin
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(rARect.Left, rARect.Top));
        oPath.LineTo(PointF(rARect.Right - KIT_CUT, rARect.Top));
        oPath.LineTo(PointF(rARect.Right, rARect.Top + KIT_CUT));
        oPath.LineTo(PointF(rARect.Right, rARect.Bottom));
        oPath.LineTo(PointF(rARect.Left + KIT_CUT, rARect.Bottom));
        oPath.LineTo(PointF(rARect.Left, rARect.Bottom - KIT_CUT));
        oPath.ClosePath;
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := iWithAlpha(iAColor, $1F);
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1.6;
        Canvas.Stroke.Color := iAColor;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    dMid := rARect.CenterPoint.Y;
    DrawSegment(rARect.Left + 9, dMid - 4, rARect.Left + 14, dMid, iAColor, 1.6, dAOpacity);
    DrawSegment(rARect.Left + 14, dMid, rARect.Left + 9, dMid + 4, iAColor, 1.6, dAOpacity);
    DrawText(RectF(rARect.Left + 18, rARect.Top, rARect.Right - 4, rARect.Bottom), sAText, KIT_BUTTON_SIZE,
        iAColor, TTextAlign.Center, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryWidget.dDrawStatus
//** Parametri di ingresso: dAX, dATop: Single; sAText: string; iAColor: TAlphaColor; dAOpacity: Single;
//**                        eAAlign: TTextAlign
//** Parametri di uscita: Result: Single
//** Scopo: Kit: stato da leggere (non si tocca), pillola senza bordo con pallino e testo.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: pillola alta KIT_STATUS_H con il fondo tenue nel colore
//** indicato, il pallino a sinistra e il testo; senza bordo, cosi' non
//** sembra un pulsante. dAX e' il bordo sinistro (Leading) o destro
//** (Trailing). Restituisce la larghezza della pillola.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.dDrawStatus(dAX, dATop: Single; const sAText: string; iAColor: TAlphaColor;
    dAOpacity: Single; eAAlign: TTextAlign): Single;
var
    dLeft: Single;
begin
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Style := [TFontStyle.fsBold];
    Canvas.Font.Size := KIT_NOTE_SIZE;
    Result := Canvas.TextWidth(sAText) + 22;
    if eAAlign = TTextAlign.Trailing then
        dLeft := dAX - Result
    else
        dLeft := dAX;
    FillBoxFlat(RectF(dLeft, dATop, dLeft + Result, dATop + KIT_STATUS_H), iWithAlpha(iAColor, $1F),
        KIT_STATUS_H / 2, dAOpacity);
    FillEllipseFlat(RectF(dLeft + 6, dATop + KIT_STATUS_H / 2 - 3, dLeft + 12, dATop + KIT_STATUS_H / 2 + 3),
        iAColor, dAOpacity);
    DrawTextAt(dLeft + 16, dATop + KIT_STATUS_H / 2 + KIT_NOTE_SIZE * 0.36, sAText, KIT_NOTE_SIZE, iAColor,
        TTextAlign.Leading, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawSteps
//** Parametri di ingresso: dAX, dAY, dAWidth: Single; aAItems: array of string; iACurrent: Integer;
//**                        iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: fasi in sequenza (da leggere), con quella attuale evidenziata.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: una linea da dAX a dAX + dAWidth all'altezza dAY con un
//** punto per fase; la linea e i punti fino alla fase attuale sono nel
//** colore indicato, il punto della fase attuale e' piu' grande; sotto
//** ogni punto il nome (il primo allineato a sinistra, l'ultimo a destra),
//** quello attuale nel colore indicato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawSteps(dAX, dAY, dAWidth: Single; const aAItems: array of string;
    iACurrent: Integer; iAColor: TAlphaColor; dAOpacity: Single);
var
    iItem, iCount: Integer;
    dStep, dCX, dRadius: Single;
    eAlign: TTextAlign;
    iTextColor: TAlphaColor;
begin
    iCount := Length(aAItems);
    if iCount < 2 then
        Exit;
    dStep := dAWidth / (iCount - 1);
    DrawSegment(dAX, dAY, dAX + dAWidth, dAY, iWithAlpha(rFColors.iPrimary, $40), 2, dAOpacity);
    if iACurrent > 0 then
        DrawSegment(dAX, dAY, dAX + dStep * iACurrent, dAY, iAColor, 2, dAOpacity);
    for iItem := 0 to iCount - 1 do
    begin
        dCX := dAX + iItem * dStep;
        if iItem = iACurrent then
            dRadius := 5
        else
            dRadius := 3.5;
        if iItem <= iACurrent then
            FillEllipseFlat(RectF(dCX - dRadius, dAY - dRadius, dCX + dRadius, dAY + dRadius), iAColor,
                dAOpacity)
        else
        begin
            FillEllipseFlat(RectF(dCX - dRadius, dAY - dRadius, dCX + dRadius, dAY + dRadius),
                rFColors.iScreenBack, dAOpacity);
            Canvas.Stroke.Kind := TBrushKind.Solid;
            Canvas.Stroke.Dash := TStrokeDash.Solid;
            Canvas.Stroke.Thickness := 1.4;
            Canvas.Stroke.Color := rFColors.iDim;
            Canvas.DrawEllipse(RectF(dCX - dRadius, dAY - dRadius, dCX + dRadius, dAY + dRadius), dAOpacity);
        end;
        if iItem = 0 then
            eAlign := TTextAlign.Leading
        else if iItem = iCount - 1 then
            eAlign := TTextAlign.Trailing
        else
            eAlign := TTextAlign.Center;
        if iItem = iACurrent then
            iTextColor := iAColor
        else
            iTextColor := rFColors.iText;
        if eAlign = TTextAlign.Leading then
            dCX := dCX - dRadius
        else if eAlign = TTextAlign.Trailing then
            dCX := dCX + dRadius;
        DrawTextAt(dCX, dAY + 16, aAItems[iItem], KIT_NOTE_SIZE, iTextColor, eAlign, dAOpacity, True);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawCard
//** Parametri di ingresso: rARect: TRectF; sATitle: string; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: riquadro che raggruppa dati, con il titolo piccolo in alto a sinistra.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawCard(const rARect: TRectF; const sATitle: string; dAOpacity: Single);
begin
    if bF3D then
        FillBoxGradient(rARect, iMixColors(rFColors.iScreenBack, rFColors.iPrimary, 0.1),
            iMixColors(rFColors.iScreenBack, TAlphaColors.Black, 0.2), KIT_RADIUS + 1, dAOpacity)
    else
        FillBoxFlat(rARect, iWithAlpha(rFColors.iPrimary, $0A), KIT_RADIUS + 1, dAOpacity);
    StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $38), 1, KIT_RADIUS + 1, dAOpacity);
    if sATitle <> '' then
        DrawTextAt(rARect.Left + 7, rARect.Top + 13, sATitle, KIT_NOTE_SIZE, rFColors.iText, TTextAlign.Leading,
            dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.DrawFooter
//** Parametri di ingresso: sALeft, sARight: string; iARightColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Kit: riga in basso comune a tutti gli MFD.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: linea sottile a KIT_FOOTER_Y fra i margini KIT_MARGIN; sotto,
//** a sinistra il contesto (nave, shard, posizione) e a destra lo stato o
//** l'avviso nel colore indicato. I testi sono accorciati con i puntini
//** perche' stiano nella meta' loro (quello di destra ha la precedenza).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.DrawFooter(const sALeft, sARight: string; iARightColor: TAlphaColor;
    dAOpacity: Single);
var
    dRightW: Single;
    sRight: string;
begin
    DrawSegment(KIT_MARGIN, KIT_FOOTER_Y, DESIGN_W - KIT_MARGIN, KIT_FOOTER_Y,
        iWithAlpha(rFColors.iPrimary, $38), 1, dAOpacity);
    sRight := sFitText(sARight, KIT_FOOTER_SIZE, True, (DESIGN_W - 2 * KIT_MARGIN) * 0.6);
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Style := [TFontStyle.fsBold];
    Canvas.Font.Size := KIT_FOOTER_SIZE;
    dRightW := Canvas.TextWidth(sRight);
    if sRight <> '' then
        DrawTextAt(DESIGN_W - KIT_MARGIN, KIT_FOOTER_Y + 15, sRight, KIT_FOOTER_SIZE, iARightColor,
            TTextAlign.Trailing, dAOpacity, True);
    if sALeft <> '' then
        DrawTextAt(KIT_MARGIN, KIT_FOOTER_Y + 15, sFitText(sALeft, KIT_FOOTER_SIZE, True,
            DESIGN_W - 2 * KIT_MARGIN - dRightW - 12), KIT_FOOTER_SIZE, rFColors.iText, TTextAlign.Leading,
            dAOpacity, True);
end;

//** TWidgetGuides ******************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TWidgetGuides.Create
//** Parametri di ingresso: AOwner: TComponent
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare le linee guida, nascoste e trasparenti ai click.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
constructor TWidgetGuides.Create(AOwner: TComponent);
begin
    inherited;
    HitTest := False;
    Visible := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TWidgetGuides.ShowAt
//** Parametri di ingresso: rACorner: TPointF; bASnapX, bASnapY, bAShowX, bAShowY: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Mostrare le linee guida passanti per rACorner (coordinate del contenitore).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput occupa tutto il contenitore degli MFD
//** (il genitore), si rende visibile e, a ogni chiamata, torna in primo piano
//** sopra gli MFD se qualcosa le e' finito davanti; si ridisegna con la nuova
//** posizione. bASnapX / bASnapY indicano le linee agganciate a un altro
//** MFD; bAShowX / bAShowY quali linee disegnare (nel ridimensionamento solo
//** quelle dei lati afferrati).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TWidgetGuides.ShowAt(const rACorner: TPointF; bASnapX, bASnapY: Boolean; bAShowX: Boolean;
    bAShowY: Boolean);
begin
    if ParentControl <> nil then
        SetBounds(0, 0, ParentControl.Width, ParentControl.Height);
    rFCorner := rACorner;
    bFSnapX := bASnapX;
    bFSnapY := bASnapY;
    bFShowX := bAShowX;
    bFShowY := bAShowY;
    Visible := True;
    // sempre l'ultimo figlio del contenitore, cioe' sopra tutti gli MFD: un MFD portato in
    // primo piano dopo (BringToFront al click) non deve coprire le linee
    if (Parent <> nil) and (Parent.ChildrenCount > 0) and
        (Parent.Children[Parent.ChildrenCount - 1] <> Self) then
        BringToFront;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TWidgetGuides.Paint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Disegnare le due linee guida verdi e il punto dell'angolo inferiore sinistro.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: linea verticale per X dell'angolo, orizzontale per Y, da
//** bordo a bordo; tratteggiata e sottile se libera, piena e piu' spessa se
//** agganciata a un MFD. Un pallino verde segna l'angolo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TWidgetGuides.Paint;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: SetPen
    //** Parametri di ingresso: bASnapped: Boolean
    //** Parametri di uscita: nessuno
    //** Scopo: Impostare il tratto della linea: pieno se agganciata, tratteggiato se libera.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure SetPen(bASnapped: Boolean);
    begin
        Canvas.Stroke.Kind := TBrushKind.Solid;
        if bASnapped then
        begin
            Canvas.Stroke.Thickness := 2;
            Canvas.Stroke.Dash := TStrokeDash.Solid;
            Canvas.Stroke.Color := GUIDE_COLOR;
        end
        else
        begin
            Canvas.Stroke.Thickness := 1;
            Canvas.Stroke.Dash := TStrokeDash.Dash;
            Canvas.Stroke.Color := (GUIDE_COLOR and $00FFFFFF) or $B0000000;
        end;
    end;

var
    dPosX, dPosY: Single;
begin
    dPosX := Round(rFCorner.X) + 0.5;
    dPosY := Round(rFCorner.Y) - 0.5;
    if bFShowX then
    begin
        SetPen(bFSnapX);
        Canvas.DrawLine(PointF(dPosX, 0), PointF(dPosX, Height), 1);
    end;
    if bFShowY then
    begin
        SetPen(bFSnapY);
        Canvas.DrawLine(PointF(0, dPosY), PointF(Width, dPosY), 1);
    end;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    if bFShowX and bFShowY then
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := GUIDE_COLOR;
        Canvas.FillEllipse(RectF(dPosX - 4, dPosY - 4, dPosX + 4, dPosY + 4), 1);
    end;
end;

//** TMfdFrame: funzioni di appoggio ************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: rBoundsOf
//** Parametri di ingresso: oAControl: TControl
//** Parametri di uscita: Result: TRectF
//** Scopo: Rettangolo occupato da un controllo nel contenitore (posizione + dimensioni).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function rBoundsOf(oAControl: TControl): TRectF;
begin
    Result := RectF(oAControl.Position.X, oAControl.Position.Y, oAControl.Position.X + oAControl.Width,
        oAControl.Position.Y + oAControl.Height);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bTouching
//** Parametri di ingresso: rARect, rBRect: TRectF
//** Parametri di uscita: Result: Boolean
//** Scopo: Verificare se due MFD sono a contatto bordo a bordo (agganciati).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: due lati verticali coincidono (entro TOUCH_EPS) e i
//** rettangoli si sovrappongono in verticale, oppure due lati orizzontali
//** coincidono e si sovrappongono in orizzontale. Il solo contatto d'angolo non
//** conta.
//***********************************************************************************************************
//***********************************************************************************************************
function bTouching(const rARect, rBRect: TRectF): Boolean;
var
    bOverlapY, bOverlapX: Boolean;
begin
    bOverlapY := (rARect.Top < rBRect.Bottom - TOUCH_EPS) and (rBRect.Top < rARect.Bottom - TOUCH_EPS);
    bOverlapX := (rARect.Left < rBRect.Right - TOUCH_EPS) and (rBRect.Left < rARect.Right - TOUCH_EPS);
    Result := (bOverlapY and ((Abs(rARect.Right - rBRect.Left) <= TOUCH_EPS) or
        (Abs(rBRect.Right - rARect.Left) <= TOUCH_EPS))) or
        (bOverlapX and ((Abs(rARect.Bottom - rBRect.Top) <= TOUCH_EPS) or
        (Abs(rBRect.Bottom - rARect.Top) <= TOUCH_EPS)));
end;

//** TMfdFrame **********************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.Create
//** Parametri di ingresso: AOwner: TComponent
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare l'MFD vuoto (senza pagine), nello stile pannello.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: l'MFD riceve il mouse (HitTest) per i tasti di pagina e,
//** con il layout sbloccato, per spostamento e ridimensionamento; con il
//** layout bloccato la finestra e' trasparente ai click tranne sopra i tasti
//** di pagina. AutoCapture: mentre si trascina la sagoma, senza la cattura
//** del mouse i movimenti fuori dall'MFD andrebbero ad altri controlli e
//** l'operazione si bloccherebbe. La lista delle pagine ne e' proprietaria.
//***********************************************************************************************************
//***********************************************************************************************************
constructor TMfdFrame.Create(AOwner: TComponent);
begin
    inherited;
    HitTest := True;
    AutoCapture := True;
    oFPages := TObjectList<TTelemetryWidget>.Create(True);
    rFColors := rDefaultSkinColors;
    eFVisibility := wvAlways;
    eFStyle := wsPanel;
    iFPage := 0;
    iFIndex := -1;
    dFShow := 1;
    aFLit[0] := 1;
    aFLit[1] := 1;
    iFHalf := -1;
    iFDownPage := -1;
    iFDownCommand := -1;
    iFTouchPage := -1;
    iFTouchCommand := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.Destroy
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare le pagine dell'MFD e dimenticare gli altri MFD del gruppo magnetico.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: la lista delle pagine ne e' proprietaria: liberandola si
//** liberano tutti i widget dell'MFD (uno per un MFD singolo, tutti per un
//** multiplo). I riferimenti agli MFD del gruppo (usati solo durante uno
//** spostamento) vengono azzerati: l'MFD non e' proprietario degli altri.
//** Prima l'MFD viene staccato dal contenitore, cosi' non viene piu'
//** disegnato; Paint, Tick e rNaturalSize non fanno nulla senza pagine.
//***********************************************************************************************************
//***********************************************************************************************************
destructor TMfdFrame.Destroy;
begin
    // staccato dal contenitore non viene piu' disegnato mentre le pagine vengono liberate
    Parent := nil;
    bFDouble := False;
    aFGroup := nil;
    aFGroupStart := nil;
    aFFollowX := nil;
    aFFollowY := nil;
    FreeAndNil(oFPages);
    inherited;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rFrameSize
//** Parametri di ingresso: dADesignW, dADesignH: Single; iAPages: Integer; eAStyle: TWidgetStyle;
//**                        bADouble, bAVertical: Boolean
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni di un MFD il cui contenuto misura dADesignW x dADesignH, con iAPages pagine.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: aggiunge al contenuto margini e titolo e, nello stile
//** MFD, la cornice (piu' alta in basso se le pagine sono piu' di una);
//** nello stile pannello con piu' pagine aggiunge la fascia dei tasti.
//** Formato rettangolare (bADouble): due schermi affiancati, ognuno largo
//** come quello di un MFD singolo, con lo spazio del divisorio fra loro;
//** l'altezza e' quella di un MFD singolo (non ci sono tasti di pagina).
//** Rettangolare verticale (bAVertical): i due schermi uno sopra l'altro,
//** ognuno alto come quello di un MFD singolo (titolo compreso), con lo
//** spazio del divisorio fra loro; la larghezza e' quella di un MFD singolo.
//***********************************************************************************************************
//***********************************************************************************************************
class function TMfdFrame.rFrameSize(dADesignW, dADesignH: Single; iAPages: Integer;
    eAStyle: TWidgetStyle; bADouble, bAVertical: Boolean): TSizeF;
var
    dWidth, dHeight, dGap: Single;
begin
    dWidth := dADesignW + 2 * CONTENT_SIDE;
    dHeight := dADesignH + HEADER_H + CONTENT_TOP + CONTENT_BOTTOM;
    if bADouble then
    begin
        if eAStyle in MFD_LOOK then
            dGap := MFD_DOUBLE_GAP
        else
            dGap := PANEL_DOUBLE_GAP;
        if bAVertical then
            dHeight := 2 * dHeight + dGap
        else
            dWidth := 2 * dWidth + dGap;
        iAPages := 1;
    end;
    if eAStyle in MFD_LOOK then
    begin
        dWidth := dWidth + 2 * MFD_SIDE + dGripSpace(eAStyle);
        if iAPages > 1 then
            dHeight := dHeight + MFD_TOP + MFD_NAV_H
        else
            dHeight := dHeight + MFD_TOP + MFD_BOTTOM;
    end
    else if iAPages > 1 then
        dHeight := dHeight + PANEL_NAV_H;
    Result := TSizeF.Create(dWidth, dHeight);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rNaturalSizeOf
//** Parametri di ingresso: aAPages: TArray<string>; eAStyle: TWidgetStyle; bADouble, bAVertical: Boolean
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni automatiche di un MFD con le pagine indicate.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: prende la larghezza e l'altezza maggiori fra le aree di
//** progetto delle pagine (classi sconosciute escluse; nessuna pagina valida
//** = quelle della classe base) e vi aggiunge cornice e titolo (rFrameSize).
//** Il formato rettangolare (bADouble) vale solo con due pagine valide,
//** come in SetDouble.
//***********************************************************************************************************
//***********************************************************************************************************
class function TMfdFrame.rNaturalSizeOf(const aAPages: TArray<string>; eAStyle: TWidgetStyle;
    bADouble, bAVertical: Boolean): TSizeF;
var
    oClass: TTelemetryWidgetClass;
    rDesign: TSizeF;
    sPage: string;
    iPages: Integer;
    dWidth, dHeight: Single;
begin
    dWidth := 0;
    dHeight := 0;
    iPages := 0;
    for sPage in aAPages do
    begin
        oClass := oFindWidgetClass(sPage);
        if oClass = nil then
            Continue;
        rDesign := oClass.rDesignSize;
        dWidth := Max(dWidth, rDesign.Width);
        dHeight := Max(dHeight, rDesign.Height);
        Inc(iPages);
    end;
    if iPages = 0 then
    begin
        rDesign := TTelemetryWidget.rDesignSize;
        dWidth := rDesign.Width;
        dHeight := rDesign.Height;
    end;
    Result := rFrameSize(dWidth, dHeight, iPages, eAStyle, bADouble and (iPages = 2), bAVertical);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rNaturalSize
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni automatiche di questo MFD (le sue pagine nel suo stile).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: come rNaturalSizeOf, ma con le pagine gia' create; e'
//** la misura a cui cornice, titolo e contenuto hanno la scala 1.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rNaturalSize: TSizeF;
var
    oPage: TTelemetryWidget;
    rDesign: TSizeF;
    dWidth, dHeight: Single;
begin
    dWidth := 0;
    dHeight := 0;
    if oFPages = nil then
        Exit(TTelemetryWidget.rDesignSize);
    for oPage in oFPages do
    begin
        rDesign := oPage.rDesignSize;
        dWidth := Max(dWidth, rDesign.Width);
        dHeight := Max(dHeight, rDesign.Height);
    end;
    if oFPages.Count = 0 then
    begin
        rDesign := TTelemetryWidget.rDesignSize;
        dWidth := rDesign.Width;
        dHeight := rDesign.Height;
    end;
    Result := rFrameSize(dWidth, dHeight, oFPages.Count, eFStyle, bFDouble, bFVertical);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.dFrameScale
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Scala dell'MFD rispetto alle sue dimensioni automatiche.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: il minore dei due fattori fra le dimensioni attuali e
//** quelle automatiche (rNaturalSize), limitato fra MFD_SCALE_MIN e
//** MFD_SCALE_MAX: ingrandendo o rimpicciolendo l'MFD crescono o calano
//** insieme cornice, tasti, titolo e contenuto, senza deformarsi. Con
//** dimensioni non valide la scala e' 1.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.dFrameScale: Single;
var
    rNatural: TSizeF;
begin
    rNatural := rNaturalSize;
    if (Width <= 0) or (Height <= 0) or (rNatural.Width <= 0) or (rNatural.Height <= 0) then
        Exit(1);
    Result := EnsureRange(Min(Width / rNatural.Width, Height / rNatural.Height), MFD_SCALE_MIN,
        MFD_SCALE_MAX);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rLayoutRect
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TRectF
//** Scopo: Rettangolo dell'MFD nelle coordinate del disegno, cioe' diviso per la scala.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: cornice, titolo, tasti e contenuto si disegnano in
//** questo rettangolo con le misure fisse (HEADER_H, MFD_SIDE, ...); Paint
//** applica poi la scala dFrameScale, cosi' il disegno riempie l'MFD reale.
//** Nel lato in cui l'MFD e' piu' lungo del necessario il rettangolo si
//** allunga e il contenuto resta centrato.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rLayoutRect: TRectF;
var
    dScale: Single;
begin
    dScale := dFrameScale;
    Result := RectF(0, 0, Width / dScale, Height / dScale);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bAddPage
//** Parametri di ingresso: sAClassId: string
//** Parametri di uscita: Result: Boolean
//** Scopo: Aggiungere in fondo una pagina del tipo indicato.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: cerca la classe nel registro e la istanzia (costruttore
//** virtuale) con i colori dell'MFD; False se la classe non e' registrata
//** (es. scritta a mano nel .ini) o se le pagine sono gia' MAX_PAGES.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bAddPage(const sAClassId: string): Boolean;
var
    oClass: TTelemetryWidgetClass;
    oPage: TTelemetryWidget;
begin
    Result := False;
    oClass := oFindWidgetClass(sAClassId);
    if (oClass = nil) or (oFPages.Count >= MAX_PAGES) then
        Exit;
    oPage := oClass.Create;
    oPage.SetColors(rFColors);
    oFPages.Add(oPage);
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.iPageCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero di pagine dell'MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.iPageCount: Integer;
begin
    Result := oFPages.Count;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.oActivePage
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TTelemetryWidget
//** Scopo: Pagina mostrata, nil se l'MFD non ha pagine.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: nell'MFD doppio, mentre Paint disegna una meta'
//** (iFHalf), la pagina di quella meta'.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.oActivePage: TTelemetryWidget;
begin
    if bFDouble and (iFHalf >= 0) and (iFHalf < oFPages.Count) then
        Result := oFPages[iFHalf]
    else if (iFPage >= 0) and (iFPage < oFPages.Count) then
        Result := oFPages[iFPage]
    else
        Result := nil;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bMulti
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se l'MFD ha piu' pagine da sfogliare (tasti di cambio pagina visibili).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: l'MFD doppio ha due pagine ma le mostra insieme: non e'
//** multiplo.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bMulti: Boolean;
begin
    Result := (oFPages.Count > 1) and not bFDouble;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetDouble
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Impostare il formato rettangolare (MFD doppio, due pagine affiancate) o quadrato.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: il formato rettangolare vale solo con esattamente due
//** pagine (altrimenti resta quadrato); la pagina mostrata torna la prima.
//** Le dimensioni non cambiano qui: le decide TMfdHost (rNaturalSizeOf).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetDouble(bAValue: Boolean);
begin
    bFDouble := bAValue and (oFPages.Count = 2);
    if bFDouble then
        iFPage := 0;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetVertical
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Impostare l'orientamento dell'MFD doppio: True = pagine una sopra l'altra, False = affiancate.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: conta solo con il formato rettangolare (bDouble); come
//** per SetDouble le dimensioni le decide TMfdHost (rNaturalSizeOf).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetVertical(bAValue: Boolean);
begin
    bFVertical := bAValue;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetColors
//** Parametri di ingresso: rAColors: TSkinColors
//** Parametri di uscita: nessuno
//** Scopo: Applicare i colori della skin all'MFD e alle sue pagine e ridisegnare.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetColors(const rAColors: TSkinColors);
var
    oPage: TTelemetryWidget;
begin
    rFColors := rAColors;
    for oPage in oFPages do
        oPage.SetColors(rAColors);
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetStyle
//** Parametri di ingresso: eAStyle: TWidgetStyle
//** Parametri di uscita: nessuno
//** Scopo: Applicare lo stile dell'MFD (pannello / MFD).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: le dimensioni non cambiano qui: le decide TMfdHost
//** (automatiche per lo stile, oppure quelle salvate).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetStyle(eAStyle: TWidgetStyle);
begin
    eFStyle := eAStyle;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetPage
//** Parametri di ingresso: iAPage: Integer; bANotify: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Mostrare una pagina dell'MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: la pagina viene riportata nei limiti; se cambia l'MFD si
//** ridisegna e, con bANotify, avvisa mOnPageChanged (la finestra principale
//** ricorda la pagina nella configurazione).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetPage(iAPage: Integer; bANotify: Boolean);
begin
    iAPage := EnsureRange(iAPage, 0, Max(0, oFPages.Count - 1));
    if iAPage = iFPage then
        Exit;
    iFPage := iAPage;
    Repaint;
    if bANotify and Assigned(mFOnPageChanged) then
        mFOnPageChanged(Self);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bPageUsable
//** Parametri di ingresso: iAPage: Integer
//** Parametri di uscita: Result: Boolean
//** Scopo: True se la pagina puo' essere mostrata dai tasti in questo momento.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con l'opzione "visibile se ci sono dati" le pagine senza
//** dati vengono saltate; con il layout sbloccato si possono vedere tutte
//** (anche nella finestra a tutto schermo: bShowAll).
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bPageUsable(iAPage: Integer): Boolean;
begin
    Result := (iAPage >= 0) and (iAPage < oFPages.Count) and
        (bFEditMode or bFShowAll or (eFVisibility = wvAlways) or oFPages[iAPage].bHasData);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.StepPage
//** Parametri di ingresso: iADirection: Integer
//** Parametri di uscita: nessuno
//** Scopo: Passare alla pagina successiva (iADirection = 1) o precedente (-1).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: le pagine sono in cerchio (dopo l'ultima torna la prima)
//** e quelle non utilizzabili (bPageUsable) vengono saltate; se nessun'altra
//** pagina e' utilizzabile resta dov'e'.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.StepPage(iADirection: Integer);
var
    iCount, iTry, iStep: Integer;
begin
    iCount := oFPages.Count;
    if iCount < 2 then
        Exit;
    iTry := iFPage;
    for iStep := 1 to iCount - 1 do
    begin
        iTry := (iTry + iADirection + iCount) mod iCount;
        if bPageUsable(iTry) then
        begin
            SetPage(iTry);
            Exit;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Passare un pacchetto della telemetria a tutte le pagine.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: anche le pagine non mostrate ricevono i dati, cosi' i
//** valori sono gia' pronti quando si cambia pagina e si sa quali hanno dati.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    oPage: TTelemetryWidget;
begin
    for oPage in oFPages do
        oPage.UpdateFromTelemetry(rAFrame, bAConnected);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bWantsVisible
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Visibilita' richiesta dall'opzione dell'MFD in questo momento.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: sempre con il layout sbloccato (anche nella finestra a
//** tutto schermo, dove l'MFD non e' modificabile: bShowAll) o con
//** "sempre visibile";
//** con "visibile se ci sono dati" solo se almeno una pagina ha i dati.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bWantsVisible: Boolean;
var
    oPage: TTelemetryWidget;
begin
    Result := bFEditMode or bFShowAll or (eFVisibility = wvAlways);
    if Result then
        Exit;
    for oPage in oFPages do
        if oPage.bHasData then
            Exit(True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.Tick
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avanzare di un fotogramma: pagina con i dati, dissolvenza, valori animati e ridisegno.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con "visibile se ci sono dati", se la pagina mostrata
//** non ha dati si passa alla prima che li ha (senza ricordarla nella
//** configurazione). La visibilita' (dFShow) va verso 1 o 0 in
//** WIDGET_FADE_IN / WIDGET_FADE_OUT secondi (subito senza animazioni) e
//** diventa l'opacita' dell'MFD; a 0 l'MFD e' nascosto e non viene
//** ridisegnato. La luminosita' (aFLit) va verso MFD_DIM_ALPHA se la pagina
//** mostrata non ha dati (anche con il layout sbloccato), se il gioco ha il
//** menu aperto o se e' nel menu principale o sta caricando, e verso 1
//** altrimenti, in WIDGET_DIM_TIME secondi (subito
//** senza animazioni). Tutte le pagine avanzano, anche quelle non mostrate.
//** MFD doppio: nessun cambio di pagina (sono mostrate entrambe) e ognuno
//** dei due schermi ha la sua luminosita' (aFLit), secondo la sua pagina.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.Tick(dADeltaT: Single; bAAnimate: Boolean);
var
    dTarget, dLitTarget, dLitStep: Single;
    oPage: TTelemetryWidget;
    iItem, iHalf: Integer;
begin
    if oFPages = nil then
        Exit;
    oPage := oActivePage;
    if not bFDouble and not bFEditMode and not bFShowAll and (eFVisibility = wvWithData) and
        (oPage <> nil) and not oPage.bHasData then
        for iItem := 0 to oFPages.Count - 1 do
            if oFPages[iItem].bHasData then
            begin
                SetPage(iItem, False);
                Break;
            end;
    if bWantsVisible then
        dTarget := 1
    else
        dTarget := 0;
    if not bAAnimate then
        dFShow := dTarget
    else if dTarget > dFShow then
        dFShow := Min(dTarget, dFShow + dADeltaT / WIDGET_FADE_IN)
    else if dTarget < dFShow then
        dFShow := Max(dTarget, dFShow - dADeltaT / WIDGET_FADE_OUT);
    Opacity := dFShow;
    Visible := dFShow > 0.001;

    dLitStep := dADeltaT * (1 - MFD_DIM_ALPHA) / WIDGET_DIM_TIME;
    for iHalf := 0 to Ord(bFDouble) do
    begin
        if bFDouble then
            oPage := oFPages[iHalf]
        else
            oPage := oActivePage;
        if (oPage <> nil) and (not oPage.bHasData or oPage.bGameMenuOpen or oPage.bGameOutOfWorld) then
            dLitTarget := MFD_DIM_ALPHA
        else
            dLitTarget := 1;
        if not bAAnimate then
            aFLit[iHalf] := dLitTarget
        else if dLitTarget > aFLit[iHalf] then
            aFLit[iHalf] := Min(dLitTarget, aFLit[iHalf] + dLitStep)
        else if dLitTarget < aFLit[iHalf] then
            aFLit[iHalf] := Max(dLitTarget, aFLit[iHalf] - dLitStep);
    end;

    for oPage in oFPages do
        oPage.Advance(dADeltaT, bAAnimate);
    if Visible then
        Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rFullScreenRect
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TRectF
//** Scopo: Rettangolo di tutto lo schermo (coordinate locali): dentro la cornice nello stile MFD, tutto
//**        l'MFD nello stile pannello.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: nell'MFD doppio comprende i due schermi e lo spazio del
//** divisorio fra loro (le due meta' le da' rHalfRect).
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rFullScreenRect: TRectF;
var
    rLayout: TRectF;
    dBottom, dLeft, dRight: Single;
begin
    rLayout := rLayoutRect;
    if eFStyle in MFD_LOOK then
    begin
        if bMulti then
            dBottom := MFD_NAV_H
        else
            dBottom := MFD_BOTTOM;
        dLeft := MFD_SIDE;
        dRight := MFD_SIDE;
        if bFGripRight then
            dRight := dRight + dGripSpace(eFStyle)
        else
            dLeft := dLeft + dGripSpace(eFStyle);
        Result := RectF(dLeft, MFD_TOP, Max(dLeft + 1, rLayout.Width - dRight),
            Max(MFD_TOP + 1, rLayout.Height - dBottom));
    end
    else
        Result := rLayout;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.dDoubleGap
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Spazio fra i due schermi dell'MFD doppio (divisorio), nello stile attuale.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.dDoubleGap: Single;
begin
    if eFStyle in MFD_LOOK then
        Result := MFD_DOUBLE_GAP
    else
        Result := PANEL_DOUBLE_GAP;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rHalfRect
//** Parametri di ingresso: iAHalf: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Schermo di una meta' dell'MFD doppio: 0 = sinistra (sopra), 1 = destra (sotto); coordinate locali.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: le due meta' sono larghe uguali e divise dallo spazio
//** del divisorio (dDoubleGap); anche quando l'MFD e' piu' largo del
//** necessario restano uguali e il divisorio resta al centro. Rettangolare
//** verticale (bFVertical): le due meta' sono alte uguali, una sopra
//** l'altra.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rHalfRect(iAHalf: Integer): TRectF;
var
    rFull: TRectF;
    dHalfW: Single;
begin
    rFull := rFullScreenRect;
    Result := rFull;
    if bFVertical then
    begin
        dHalfW := Max(1, (rFull.Height - dDoubleGap) / 2);
        if iAHalf = 0 then
            Result.Bottom := rFull.Top + dHalfW
        else
            Result.Top := rFull.Bottom - dHalfW;
        Exit;
    end;
    dHalfW := Max(1, (rFull.Width - dDoubleGap) / 2);
    if iAHalf = 0 then
        Result.Right := rFull.Left + dHalfW
    else
        Result.Left := rFull.Right - dHalfW;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rScreenRect
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TRectF
//** Scopo: Rettangolo dello schermo in uso (coordinate locali).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: tutto lo schermo (rFullScreenRect); nell'MFD doppio,
//** mentre Paint disegna una meta' (iFHalf), lo schermo di quella meta'.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rScreenRect: TRectF;
begin
    if bFDouble and (iFHalf >= 0) then
        Result := rHalfRect(iFHalf)
    else
        Result := rFullScreenRect;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rContentRect
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TRectF
//** Scopo: Area in cui viene disegnato (scalato) il contenuto della pagina.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: lo schermo meno il titolo e i margini; nello stile
//** pannello con piu' pagine anche meno la fascia dei tasti.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rContentRect: TRectF;
var
    rScreen: TRectF;
begin
    rScreen := rScreenRect;
    Result := RectF(rScreen.Left + CONTENT_SIDE, rScreen.Top + HEADER_H + CONTENT_TOP,
        rScreen.Right - CONTENT_SIDE, rScreen.Bottom - CONTENT_BOTTOM);
    if (eFStyle = wsPanel) and bMulti then
        Result.Bottom := Result.Bottom - PANEL_NAV_H;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.dPageBarY
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Altezza (coordinata Y del centro) della fila di tasti e LED.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: stile MFD: a meta' della cornice sotto lo schermo
//** (incavo escluso); stile pannello: a meta' della fascia in fondo.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.dPageBarY: Single;
var
    rScreen: TRectF;
begin
    rScreen := rScreenRect;
    if eFStyle in MFD_LOOK then
        Result := (rScreen.Bottom + MFD_LIP + rLayoutRect.Height) / 2
    else
        Result := rScreen.Bottom - PANEL_NAV_H / 2 - 2;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rButtonRect
//** Parametri di ingresso: eAButton: TPageButton
//** Parametri di uscita: Result: TRectF
//** Scopo: Rettangolo di un tasto di cambio pagina (coordinate locali), vuoto se non c'e'.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: i tasti esistono solo con piu' pagine: "precedente"
//** allineato al bordo sinistro dello schermo, "successiva" a quello destro.
//** Il tasto "tutto schermo" (pbMax): rMaxButtonRect.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rButtonRect(eAButton: TPageButton): TRectF;
var
    rScreen: TRectF;
    dWidth, dHeight, dLeft, dCenterY: Single;
begin
    if eAButton = pbMax then
        Exit(rMaxButtonRect);
    if (eAButton = pbNone) or not bMulti then
        Exit(TRectF.Empty);
    rScreen := rScreenRect;
    dCenterY := dPageBarY;
    if eFStyle in MFD_LOOK then
    begin
        dWidth := MFD_NAV_BTN_W;
        dHeight := MFD_NAV_BTN_H;
        if eAButton = pbPrev then
            dLeft := rScreen.Left
        else
            dLeft := rScreen.Right - dWidth;
    end
    else
    begin
        dWidth := PANEL_NAV_BTN_W;
        dHeight := PANEL_NAV_BTN_H;
        if eAButton = pbPrev then
            dLeft := rScreen.Left + 10
        else
            dLeft := rScreen.Right - 10 - dWidth;
    end;
    Result := RectF(dLeft, dCenterY - dHeight / 2, dLeft + dWidth, dCenterY + dHeight / 2);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.eButtonAt
//** Parametri di ingresso: dAPosX, dAPosY: Single
//** Parametri di uscita: Result: TPageButton
//** Scopo: Tasto di cambio pagina nel punto (X, Y) in coordinate locali.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni tasto e' allargato di 3 pixel per lato, cosi' e'
//** facile da centrare con il mouse. Prima il tasto "tutto schermo" (solo se
//** attivo o "riduci", con il layout bloccato o sbloccato), poi quelli di
//** pagina.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.eButtonAt(dAPosX, dAPosY: Single): TPageButton;
var
    eButton: TPageButton;
    rRect: TRectF;
    dScale: Single;
begin
    Result := pbNone;
    dScale := dFrameScale;
    if eFMaxButton in [mxOn, mxMaximized] then
    begin
        rRect := rMaxButtonRect;
        rRect.Inflate(3, 3);
        if rRect.Contains(PointF(dAPosX / dScale, dAPosY / dScale)) then
            Exit(pbMax);
    end;
    if not bMulti then
        Exit;
    for eButton := pbPrev to pbNext do
    begin
        rRect := rButtonRect(eButton);
        rRect.Inflate(3, 3);
        if rRect.Contains(PointF(dAPosX / dScale, dAPosY / dScale)) then
            Exit(eButton);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.eButtonAtForm
//** Parametri di ingresso: rAPoint: TPointF
//** Parametri di uscita: Result: TPageButton
//** Scopo: Tasto di cambio pagina nel punto rAPoint (coordinate della finestra).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: usata dalla finestra principale per rendere cliccabile la
//** zona dei tasti con il layout bloccato; un MFD nascosto non ha tasti.
//** Comprende il tasto "tutto schermo" (pbMax).
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.eButtonAtForm(const rAPoint: TPointF): TPageButton;
var
    rLocal: TPointF;
begin
    Result := pbNone;
    if not Visible then
        Exit;
    rLocal := AbsoluteToLocal(rAPoint);
    Result := eButtonAt(rLocal.X, rLocal.Y);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetHotButton
//** Parametri di ingresso: eAButton: TPageButton
//** Parametri di uscita: nessuno
//** Scopo: Evidenziare il tasto di pagina sotto il mouse.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetHotButton(eAButton: TPageButton);
begin
    if eAButton = eFHotButton then
        Exit;
    eFHotButton := eAButton;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.iPageAt
//** Parametri di ingresso: dAPosX, dAPosY: Single
//** Parametri di uscita: rAPoint: TPointF; Result: Integer
//** Scopo: Pagina mostrata nel punto (X, Y) (coordinate locali) e punto nell'area di PaintContent.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: ripete le trasformazioni del disegno: scala della cornice
//** (dFrameScale) e, per lo schermo (ogni meta' dell'MFD doppio), quella di
//** PaintPage dall'area del contenuto all'area di progetto della pagina.
//** -1 se il punto non e' nel contenuto di uno schermo.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.iPageAt(dAPosX, dAPosY: Single; out rAPoint: TPointF): Integer;
var
    oPage: TTelemetryWidget;
    rContent: TRectF;
    rDesign: TSizeF;
    rLocal: TPointF;
    dScale: Single;
    iHalf: Integer;
begin
    Result := -1;
    rAPoint := PointF(-1, -1);
    if oFPages = nil then
        Exit;
    dScale := dFrameScale;
    if dScale <= 0 then
        Exit;
    rLocal := PointF(dAPosX / dScale, dAPosY / dScale);
    for iHalf := 0 to Ord(bFDouble) do
    begin
        if bFDouble then
            iFHalf := iHalf;
        try
            oPage := oActivePage;
            rContent := rContentRect;
        finally
            iFHalf := -1;
        end;
        if (oPage = nil) or (rContent.Width < 10) or (rContent.Height < 10) or
            not rContent.Contains(rLocal) then
            Continue;
        rDesign := oPage.rDesignSize;
        dScale := Min(rContent.Width / rDesign.Width, rContent.Height / rDesign.Height);
        rAPoint := PointF((rLocal.X - rContent.Left - (rContent.Width - rDesign.Width * dScale) / 2) / dScale,
            (rLocal.Y - rContent.Top - (rContent.Height - rDesign.Height * dScale) / 2) / dScale);
        Exit(oFPages.IndexOf(oPage));
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bCommandAt
//** Parametri di ingresso: dAPosX, dAPosY: Single
//** Parametri di uscita: iAPage, iACommand: Integer; Result: Boolean
//** Scopo: True se nel punto (X, Y) (coordinate locali) c'e' un comando di una pagina mostrata.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bCommandAt(dAPosX, dAPosY: Single; out iAPage, iACommand: Integer): Boolean;
var
    rPoint: TPointF;
begin
    iACommand := -1;
    iAPage := iPageAt(dAPosX, dAPosY, rPoint);
    if iAPage >= 0 then
        iACommand := oFPages[iAPage].iCommandAt(rPoint);
    Result := iACommand >= 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bTrackCommands
//** Parametri di ingresso: rAPoint: TPointF; bAEnabled, bATouchScreen: Boolean
//** Parametri di uscita: Result: Boolean
//** Scopo: Seguire il mouse per i comandi delle pagine; True se e' sopra un comando.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: la chiama la finestra principale a ogni tick con la
//** posizione del mouse (coordinate della finestra). Con bAEnabled, MFD
//** visibile e layout bloccato, le pagine mostrate sanno se il mouse e' sopra
//** l'MFD (angoli sugli elementi comandabili) e quale comando e' sotto il
//** mouse. Sullo schermo touch (bATouchScreen) gli angoli restano sempre
//** visibili, perche' col dito non c'e' il passaggio del mouse, e mentre il
//** dito e' appoggiato su un comando e' quello a essere evidenziato.
//** Altrimenti tutto si spegne. Il cursore lo sceglie UpdateCursor.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bTrackCommands(const rAPoint: TPointF; bAEnabled, bATouchScreen: Boolean): Boolean;
var
    rLocal: TPointF;
    bInside: Boolean;
    iPage, iCommand, iItem: Integer;
begin
    Result := False;
    if oFPages = nil then
        Exit;
    iPage := -1;
    iCommand := -1;
    bInside := False;
    if bAEnabled and Visible and not bFEditMode then
    begin
        rLocal := AbsoluteToLocal(rAPoint);
        bInside := LocalRect.Contains(rLocal);
        if bInside then
            Result := bCommandAt(rLocal.X, rLocal.Y, iPage, iCommand);
        if bATouchScreen then
        begin
            bInside := True;
            if bFTouching and (iFTouchCommand >= 0) then
            begin
                iPage := iFTouchPage;
                iCommand := iFTouchCommand;
            end;
        end;
    end;
    for iItem := 0 to oFPages.Count - 1 do
        if iItem = iPage then
            oFPages[iItem].SetCommandHover(bInside, iCommand)
        else
            oFPages[iItem].SetCommandHover(bInside, -1);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bTouchDown
//** Parametri di ingresso: rAPoint: TPointF
//** Parametri di uscita: Result: Boolean
//** Scopo: Iniziare un tocco nel punto rAPoint (coordinate della finestra); True se e' sopra l'MFD.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: solo con il layout bloccato e l'MFD visibile. Ricorda il
//** comando (o, se non c'e', il tasto di pagina) sotto il dito; l'esecuzione
//** avviene in TouchUp.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bTouchDown(const rAPoint: TPointF): Boolean;
var
    rLocal, rPagePoint: TPointF;
    iPage, iCommand: Integer;
begin
    Result := False;
    if (oFPages = nil) or not Visible or bFEditMode then
        Exit;
    rLocal := AbsoluteToLocal(rAPoint);
    if not LocalRect.Contains(rLocal) then
        Exit;
    Result := True;
    bFTouching := True;
    rFTouchStart := rLocal;
    iFTouchPage := -1;
    iFTouchCommand := -1;
    eFTouchButton := pbNone;
    if bCommandAt(rLocal.X, rLocal.Y, iPage, iCommand) then
    begin
        iFTouchPage := iPage;
        iFTouchCommand := iCommand;
        CommandLog(Format('dito su %s, comando %d', [oFPages[iPage].sId, iCommand]));
    end
    else
    begin
        eFTouchButton := eButtonAt(rLocal.X, rLocal.Y);
        iPage := iPageAt(rLocal.X, rLocal.Y, rPagePoint);
        if iPage >= 0 then
            CommandLog(Format('dito su %s in %.0f, %.0f, fuori dai comandi (comandi attivi %s)',
                [oFPages[iPage].sId, rPagePoint.X, rPagePoint.Y,
                BoolToStr(oFPages[iPage].bCommandsActive, True)]))
        else
            CommandLog('dito sull''MFD fuori dalle pagine');
    end;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.TouchUp
//** Parametri di ingresso: rAPoint: TPointF
//** Parametri di uscita: nessuno
//** Scopo: Concludere il tocco: eseguire il comando o cambiare pagina se il dito si alza sull'elemento.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: il dito puo' scivolare un poco: vale se si alza sopra lo
//** stesso elemento oppure entro TOUCH_SLOP pixel dal punto in cui si e'
//** appoggiato. Il tasto "tutto schermo" chiama mOnMaximize (DoMaximize).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.TouchUp(const rAPoint: TPointF);
var
    rLocal: TPointF;
    iPage, iCommand: Integer;
    bNear: Boolean;
begin
    if not bFTouching then
        Exit;
    bFTouching := False;
    rLocal := AbsoluteToLocal(rAPoint);
    bNear := rLocal.Distance(rFTouchStart) <= TOUCH_SLOP;
    if (iFTouchCommand >= 0) and (iFTouchPage < oFPages.Count) then
    begin
        if bNear or (bCommandAt(rLocal.X, rLocal.Y, iPage, iCommand) and (iPage = iFTouchPage) and
            (iCommand = iFTouchCommand)) then
            oFPages[iFTouchPage].ExecuteCommand(iFTouchCommand)
        else
            CommandLog('dito sollevato lontano dal comando: nessun invio');
    end
    else if (eFTouchButton <> pbNone) and (bNear or (eButtonAt(rLocal.X, rLocal.Y) = eFTouchButton)) then
    begin
        if eFTouchButton = pbMax then
        begin
            // prima il tocco si chiude: l'MFD puo' cambiare finestra
            TouchCancel;
            DoMaximize;
            Exit;
        end;
        if eFTouchButton = pbPrev then
            StepPage(-1)
        else
            StepPage(1);
    end;
    TouchCancel;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.TouchCancel
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Dimenticare il tocco in corso senza eseguire nulla.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.TouchCancel;
begin
    bFTouching := False;
    iFTouchPage := -1;
    iFTouchCommand := -1;
    eFTouchButton := pbNone;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.aMagnetGroup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TArray<TMfdFrame>
//** Scopo: Gruppo magnetico dell'MFD (per il tasto "tutto schermo" della finestra principale).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: lo stesso gruppo che si sposta insieme (aGroupOf): l'MFD
//** e tutti gli MFD visibili agganciati a lui, anche indirettamente.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.aMagnetGroup: TArray<TMfdFrame>;
begin
    Result := aGroupOf;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetMaxButton
//** Parametri di ingresso: eAValue: TMaxButton
//** Parametri di uscita: nessuno
//** Scopo: Impostare lo stato del tasto "tutto schermo" e ridisegnare se cambia.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetMaxButton(eAValue: TMaxButton);
begin
    if eAValue = eFMaxButton then
        Exit;
    eFMaxButton := eAValue;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.DoMaximize
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Avvisare la finestra principale che e' stato premuto il tasto "tutto schermo".
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: solo se il tasto e' attivo o "riduci"; il resto (gruppo,
//** schermo, finestra a tutto schermo) lo fa chi gestisce mOnMaximize.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.DoMaximize;
begin
    if (eFMaxButton in [mxOn, mxMaximized]) and Assigned(mFOnMaximize) then
        mFOnMaximize(Self);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.iMaxHalf
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Schermo dell'MFD doppio vicino al tasto "tutto schermo": 1 = destra, 0 = sopra; -1 = MFD singolo.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.iMaxHalf: Integer;
begin
    if not bFDouble then
        Result := -1
    else if bFVertical then
        Result := 0
    else
        Result := 1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bMaxInHeader
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il tasto "tutto schermo" si disegna come icona nel titolo (stile pannello).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bMaxInHeader: Boolean;
begin
    Result := (eFMaxButton <> mxHidden) and not (eFStyle in MFD_LOOK);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rMaxButtonRect
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TRectF
//** Scopo: Rettangolo del tasto "tutto schermo" (coordinate locali non scalate), vuoto se nascosto.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: stile MFD: il primo tasto laterale destro, con le stesse
//** misure e posizioni del disegno della cornice (PaintMfd: tasti
//** distribuiti sull'altezza di tutto lo schermo, quindi nell'MFD doppio
//** verticale e' accanto allo schermo di sopra e nel doppio orizzontale a
//** destra dello schermo di destra). Stile pannello: un riquadro a destra
//** nel titolo dello schermo vicino (iMaxHalf).
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rMaxButtonRect: TRectF;
var
    rScreen: TRectF;
    iButtons: Integer;
    dStep, dPosX, dPosY: Single;
begin
    if eFMaxButton = mxHidden then
        Exit(TRectF.Empty);
    if eFStyle in MFD_LOOK then
    begin
        rScreen := rFullScreenRect;
        iButtons := EnsureRange(Trunc((rScreen.Height + MFD_BTN_GAP) / (MFD_BTN_H + MFD_BTN_GAP)), 1,
            MFD_BTN_MAX);
        dStep := rScreen.Height / iButtons;
        dPosX := (MFD_SIDE - MFD_LIP - MFD_BTN_W) / 2;
        if eFStyle = wsMfdArmored then
            dPosX := dPosX + ARMOR_BTN_SHIFT;
        dPosX := rScreen.Right + MFD_SIDE - dPosX - MFD_BTN_W;
        dPosY := rScreen.Top + dStep / 2 - MFD_BTN_H / 2;
        Result := RectF(dPosX, dPosY, dPosX + MFD_BTN_W, dPosY + MFD_BTN_H);
    end
    else
    begin
        if iMaxHalf >= 0 then
            rScreen := rHalfRect(iMaxHalf)
        else
            rScreen := rFullScreenRect;
        Result := RectF(rScreen.Right - 30, rScreen.Top + 3, rScreen.Right - 8, rScreen.Top + HEADER_H - 4);
    end;
end;


//** TMfdFrame: disegno *************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.Paint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Disegnare cornice, titolo, contenuto della pagina e tasti dell'MFD.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: durante spostamento e ridimensionamento solo il contorno
//** (PaintOutline). Altrimenti, dal fondo verso l'alto: cornice dello stile
//** (PaintPanel o PaintMfd), titolo e stato (PaintHeader), contenuto della
//** pagina scalato (PaintPage), riflesso del vetro nello stile MFD, tasti
//** e LED (PaintPageBar) e, con il layout sbloccato, la cornice
//** tratteggiata con le maniglie (PaintEditFrame).
//** Tutto tranne la cornice tratteggiata e' disegnato nel rettangolo
//** rLayoutRect con la scala dFrameScale applicata alla matrice del canvas:
//** cosi' cornice, tasti, scritte e contenuto seguono le dimensioni
//** dell'MFD. La cornice tratteggiata e il contorno restano in pixel reali,
//** perche' segnano i bordi da afferrare.
//** Il lampeggio d'allarme della pagina tinge lo schermo sopra il fondo e
//** sotto titolo e contenuto (PaintFlash).
//** MFD doppio: la cornice una volta sola, poi per ogni meta' (iFHalf =
//** 0 / 1) lampeggio, titolo, contenuto, riflesso e scritta "senza dati"
//** della sua pagina, con la luminosita' del suo schermo (aFLit).
//** Senza dati l'interno (schermo o fondo del pannello, titolo, contenuto,
//** riflesso del vetro) e' disegnato con la luminosita' aFLit (MFD_DIM_ALPHA
//** = attenuato); la cornice, i tasti e il LED restano a piena luminosita'.
//** Sopra, a piena luminosita', la scritta che spiega perche' (PaintNoData),
//** che compare mentre l'interno si attenua. Dopo i tasti di pagina il tasto
//** "tutto schermo" (PaintMaxButton).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.Paint;
var
    dOpacity, dScale, dLit, dLabel: Single;
    iHalf: Integer;
    oState: TCanvasSaveState;
begin
    // in distruzione (pagine gia' liberate) non c'e' nulla da disegnare
    if oFPages = nil then
        Exit;
    if bFOutline then
    begin
        PaintOutline;
        Exit;
    end;
    dOpacity := AbsoluteOpacity;
    dScale := dFrameScale;
    oState := Canvas.SaveState;
    try
        Canvas.SetMatrix(TMatrix.CreateScaling(dScale, dScale) * Canvas.Matrix);
        iFHalf := -1;
        try
            if eFStyle in MFD_LOOK then
                PaintMfd(dOpacity, dOpacity * aFLit[0])
            else
                PaintPanel(dOpacity, dOpacity * aFLit[0]);
            // interno di ogni schermo (MFD doppio: una meta' alla volta)
            for iHalf := 0 to Ord(bFDouble) do
            begin
                if bFDouble then
                    iFHalf := iHalf;
                dLit := dOpacity * aFLit[iHalf];
                PaintFlash(dLit);
                PaintHeader(dLit);
                PaintPage(dLit);
                if eFStyle in MFD_LOOK then
                    PaintMfdGlass(dLit);
            end;
            iFHalf := -1;
            PaintPageBar(dOpacity);
            PaintMaxButton(dOpacity);
            for iHalf := 0 to Ord(bFDouble) do
            begin
                if bFDouble then
                    iFHalf := iHalf;
                dLabel := EnsureRange((1 - aFLit[iHalf]) / (1 - MFD_DIM_ALPHA), 0, 1);
                if dLabel > 0.01 then
                    PaintNoData(dOpacity * dLabel);
            end;
        finally
            iFHalf := -1;
        end;
    finally
        Canvas.RestoreState(oState);
    end;
    if bFEditMode then
        PaintEditFrame(dOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.DrawLabel
//** Parametri di ingresso: rARect: TRectF; sAText: string; dASize: Single; iAColor: TAlphaColor;
//**                        eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Scrivere un testo della cornice (titolo, stato) su una riga, centrato in verticale.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: lascia impostato il font, cosi' chi chiama puo' misurare
//** il testo appena scritto con Canvas.TextWidth.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.DrawLabel(const rARect: TRectF; const sAText: string; dASize: Single;
    iAColor: TAlphaColor; eAAlign: TTextAlign; dAOpacity: Single; bABold: Boolean);
begin
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Size := dASize;
    if bABold then
        Canvas.Font.Style := [TFontStyle.fsBold]
    else
        Canvas.Font.Style := [];
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iAColor;
    Canvas.FillText(rARect, sAText, False, dAOpacity, [], eAAlign, TTextAlign.Center);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.FillGradient
//** Parametri di ingresso: rARect: TRectF; iATop, iABottom: TAlphaColor; dARadius, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire rARect con un gradiente verticale (iATop in alto, iABottom in basso).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.FillGradient(const rARect: TRectF; iATop, iABottom: TAlphaColor;
    dARadius, dAOpacity: Single);
begin
    Canvas.Fill.Kind := TBrushKind.Gradient;
    Canvas.Fill.Gradient.Style := TGradientStyle.Linear;
    Canvas.Fill.Gradient.Color := iATop;
    Canvas.Fill.Gradient.Color1 := iABottom;
    Canvas.Fill.Gradient.StartPosition.Point := PointF(0, 0);
    Canvas.Fill.Gradient.StopPosition.Point := PointF(0, 1);
    Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity);
    Canvas.Fill.Kind := TBrushKind.Solid;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintPanel
//** Parametri di ingresso: dAOpacity, dAInnerOpacity: Single (cornice e staffe / sfondo)
//** Parametri di uscita: nessuno
//** Scopo: Disegnare lo stile pannello: sfondo, cornice e staffe agli angoli.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: come lo stile "pannello" di HoloInput; titolo e stato li
//** scrive PaintHeader, i tasti di pagina PaintPageBar. MFD doppio: il
//** fondo di ogni meta' con la luminosita' del suo schermo (aFLit) e una
//** linea verticale fra le due meta'.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintPanel(dAOpacity, dAInnerOpacity: Single);
const
    L = 16;
var
    rRect, rInner: TRectF;
    dMiddle: Single;
begin
    rRect := rLayoutRect;
    dMiddle := 0;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iWithAlpha(rFColors.iScreenBack, $A8);
    if bFDouble and bFVertical then
    begin
        dMiddle := (rHalfRect(0).Bottom + rHalfRect(1).Top) / 2;
        Canvas.FillRect(RectF(rRect.Left, rRect.Top, rRect.Right, dMiddle), 6, 6,
            [TCorner.TopLeft, TCorner.TopRight], dAOpacity * aFLit[0]);
        Canvas.FillRect(RectF(rRect.Left, dMiddle, rRect.Right, rRect.Bottom), 6, 6,
            [TCorner.BottomLeft, TCorner.BottomRight], dAOpacity * aFLit[1]);
    end
    else if bFDouble then
    begin
        dMiddle := (rHalfRect(0).Right + rHalfRect(1).Left) / 2;
        Canvas.FillRect(RectF(rRect.Left, rRect.Top, dMiddle, rRect.Bottom), 6, 6,
            [TCorner.TopLeft, TCorner.BottomLeft], dAOpacity * aFLit[0]);
        Canvas.FillRect(RectF(dMiddle, rRect.Top, rRect.Right, rRect.Bottom), 6, 6,
            [TCorner.TopRight, TCorner.BottomRight], dAOpacity * aFLit[1]);
    end
    else
        Canvas.FillRect(rRect, 6, 6, AllCorners, dAInnerOpacity);

    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $40);
    Canvas.Stroke.Thickness := 1;
    rInner := rRect;
    rInner.Inflate(-0.5, -0.5);
    Canvas.DrawRect(rInner, 6, 6, AllCorners, dAOpacity);

    // staffe agli angoli
    Canvas.Stroke.Color := rFColors.iPanelBorder;
    Canvas.Stroke.Thickness := 2;
    Canvas.DrawLine(PointF(rRect.Left + 1, rRect.Top + 1), PointF(rRect.Left + 1 + L, rRect.Top + 1),
        dAOpacity);
    Canvas.DrawLine(PointF(rRect.Left + 1, rRect.Top + 1), PointF(rRect.Left + 1, rRect.Top + 1 + L),
        dAOpacity);
    Canvas.DrawLine(PointF(rRect.Right - 1, rRect.Top + 1), PointF(rRect.Right - 1 - L, rRect.Top + 1),
        dAOpacity);
    Canvas.DrawLine(PointF(rRect.Right - 1, rRect.Top + 1), PointF(rRect.Right - 1, rRect.Top + 1 + L),
        dAOpacity);
    Canvas.DrawLine(PointF(rRect.Left + 1, rRect.Bottom - 1), PointF(rRect.Left + 1 + L,
        rRect.Bottom - 1), dAOpacity);
    Canvas.DrawLine(PointF(rRect.Left + 1, rRect.Bottom - 1), PointF(rRect.Left + 1,
        rRect.Bottom - 1 - L), dAOpacity);
    Canvas.DrawLine(PointF(rRect.Right - 1, rRect.Bottom - 1), PointF(rRect.Right - 1 - L,
        rRect.Bottom - 1), dAOpacity);
    Canvas.DrawLine(PointF(rRect.Right - 1, rRect.Bottom - 1), PointF(rRect.Right - 1,
        rRect.Bottom - 1 - L), dAOpacity);
    Canvas.Stroke.Thickness := 1;

    // MFD doppio: linea fra le due meta'
    if bFDouble then
    begin
        Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $40);
        if bFVertical then
            Canvas.DrawLine(PointF(rRect.Left + 10, dMiddle), PointF(rRect.Right - 10, dMiddle), dAOpacity)
        else
            Canvas.DrawLine(PointF(dMiddle, rRect.Top + 10), PointF(dMiddle, rRect.Bottom - 10), dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintMfd
//** Parametri di ingresso: dAOpacity, dAScreenOpacity: Single (cornice e tasti / schermo)
//** Parametri di uscita: nessuno
//** Scopo: Disegnare lo stile MFD (schermo multifunzione da cockpit) senza il contenuto.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput disegna, dal fondo verso l'alto:
//**   - la cornice di metallo, chiara in alto e scura in basso (luce
//**     dall'alto), con un filo di luce sul bordo;
//**   - l'incavo attorno allo schermo (MFD_LIP), con il gradiente al
//**     contrario, cosi' lo schermo sembra infossato nella cornice;
//**   - lo schermo scuro (tinta dello sfondo della skin), le righe CRT e un
//**     filo luminoso nel colore primario;
//**   - i tasti: fino a MFD_BTN_MAX per lato (quanti ne stanno nell'altezza
//**     dello schermo, distribuiti in modo uniforme) e 3 sopra (1 se lo
//**     schermo e' stretto).
//** Nello stile MFD - Metallo fresato cornice, incavo e tasti sono quelli di
//** PaintMilledFrame e PaintMilledButton, e sulla parte alta dello schermo
//** c'e' l'ombra della cornice (MILL_SHADE_H); nello stile MFD - Corazzato
//** militare quelli di PaintArmoredFrame, PaintArmoredScreen (schermo ad
//** angoli tagliati) e PaintArmoredButton, con la stessa ombra; i tasti
//** laterali stanno nelle colonne ai lati dello schermo, quindi dal lato
//** della maniglia dopo il suo spazio (dGripSpace). Nello stile MFD - Piatto
//** la cornice e' a tinta unita (FLAT_BODY) con un filo sul bordo, l'incavo
//** a tinta unita e i tasti di PaintFlatButton.
//** Titolo e stato (PaintHeader), LED e tasti di pagina (PaintPageBar) e il
//** riflesso del vetro (PaintMfdGlass) sono disegnati a parte.
//** MFD doppio: l'incavo (PaintScreenWell), lo schermo e i 3 tasti superiori
//** per ognuno dei due schermi (rHalfRect), ogni schermo con la luminosita'
//** della sua pagina (aFLit), il divisorio fra loro (PaintDoubleDivider) e
//** i tasti laterali solo sui due lati esterni.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintMfd(dAOpacity, dAScreenOpacity: Single);
const
    SCAN_STEP = 3;   // pixel fra due righe CRT
var
    rRect, rScreen, rLip, rTopButton, rFirst, rTop: TRectF;
    dStep, dPosX, dPosY, dLeftX, dRightX, dScreenOpacity: Single;
    iButtons, iButton, iHalf: Integer;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: PaintButton
    //** Parametri di ingresso: rARect: TRectF
    //** Parametri di uscita: nessuno
    //** Scopo: Disegnare un tasto in rilievo della cornice.
    //** Data Ultima Modifica: 14/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure PaintButton(const rARect: TRectF);
    var
        rEdge: TRectF;
    begin
        if eFStyle = wsMfdMilled then
        begin
            PaintMilledButton(rARect, False, dAOpacity);
            Exit;
        end;
        if eFStyle = wsMfdArmored then
        begin
            PaintArmoredButton(rARect, False, dAOpacity);
            Exit;
        end;
        if eFStyle = wsMfdFlat then
        begin
            PaintFlatButton(rARect, False, dAOpacity);
            Exit;
        end;
        FillGradient(rARect, BTN_LIGHT, BTN_DARK, 3, dAOpacity);
        Canvas.Stroke.Color := BTN_EDGE;
        rEdge := rARect;
        rEdge.Inflate(-0.5, -0.5);
        Canvas.DrawRect(rEdge, 3, 3, AllCorners, dAOpacity);
        // filo di luce sul bordo superiore del tasto
        Canvas.Stroke.Color := $40FFFFFF;
        Canvas.DrawLine(PointF(rARect.Left + 3, rARect.Top + 1.5),
            PointF(rARect.Right - 3, rARect.Top + 1.5), dAOpacity);
    end;

begin
    rRect := rLayoutRect;
    rScreen := rFullScreenRect;
    // schermo attorno a cui le cornici disegnano l'incavo (MFD doppio: quello di sinistra)
    if bFDouble then
        rFirst := rHalfRect(0)
    else
        rFirst := rScreen;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;

    if eFStyle = wsMfdMilled then
        // metallo fresato: cornice smussata, viti e gradino attorno allo schermo
        PaintMilledFrame(rRect, rFirst, dAOpacity)
    else if eFStyle = wsMfdArmored then
        // corazzato militare: corpo ad angoli tagliati, maniglie, rivetti, strisce e bordo dello schermo
        PaintArmoredFrame(rRect, rFirst, dAOpacity)
    else if eFStyle = wsMfdFlat then
    begin
        // piatto: cornice a tinta unita con un filo sul bordo, bordo dello schermo a tinta unita
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := FLAT_BODY;
        Canvas.FillRect(rRect, 10, 10, AllCorners, dAOpacity);
        Canvas.Stroke.Color := FLAT_EDGE;
        rLip := rRect;
        rLip.Inflate(-0.5, -0.5);
        Canvas.DrawRect(rLip, 10, 10, AllCorners, dAOpacity);
        PaintScreenWell(rFirst, dAOpacity);
    end
    else
    begin
        // cornice di metallo
        FillGradient(rRect, METAL_LIGHT, METAL_DARK, 10, dAOpacity);
        Canvas.Stroke.Color := $60A0AAB6;
        rLip := rRect;
        rLip.Inflate(-0.5, -0.5);
        Canvas.DrawRect(rLip, 10, 10, AllCorners, dAOpacity);
        // incavo attorno allo schermo
        PaintScreenWell(rFirst, dAOpacity);
    end;
    // MFD doppio: incavo del secondo schermo e divisorio fra i due
    if bFDouble then
    begin
        PaintScreenWell(rHalfRect(1), dAOpacity);
        PaintDoubleDivider(dAOpacity);
    end;

    // schermo con righe CRT e filo luminoso (attenuati senza dati); MFD doppio: uno per meta'
    for iHalf := 0 to Ord(bFDouble) do
    begin
        if bFDouble then
        begin
            rScreen := rHalfRect(iHalf);
            dScreenOpacity := dAOpacity * aFLit[iHalf];
        end
        else
            dScreenOpacity := dAScreenOpacity;
        if eFStyle = wsMfdArmored then
            PaintArmoredScreen(rScreen, dScreenOpacity)
        else
        begin
            Canvas.Fill.Color := iWithAlpha(rFColors.iScreenBack, $F4);
            Canvas.FillRect(rScreen, 4, 4, AllCorners, dScreenOpacity);
            Canvas.Stroke.Color := $30000000;
            dPosY := rScreen.Top + 1.5;
            while dPosY < rScreen.Bottom - 1 do
            begin
                Canvas.DrawLine(PointF(rScreen.Left + 1, dPosY), PointF(rScreen.Right - 1, dPosY),
                    dScreenOpacity);
                dPosY := dPosY + SCAN_STEP;
            end;
            Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $50);
            rLip := rScreen;
            rLip.Inflate(-0.5, -0.5);
            Canvas.DrawRect(rLip, 4, 4, AllCorners, dScreenOpacity);
        end;
        // metallo fresato e corazzato: ombra della cornice sulla parte alta dello schermo (piu' profondo)
        if eFStyle in [wsMfdMilled, wsMfdArmored] then
            FillGradient(RectF(rScreen.Left, rScreen.Top, rScreen.Right, rScreen.Top + MILL_SHADE_H),
                $A6000000, $00000000, 4, dScreenOpacity);
    end;
    // i tasti laterali stanno ai lati esterni di tutto lo schermo
    rScreen := rFullScreenRect;

    // tasti laterali: quanti ne stanno nell'altezza dello schermo, distribuiti in modo uniforme
    iButtons := EnsureRange(Trunc((rScreen.Height + MFD_BTN_GAP) / (MFD_BTN_H + MFD_BTN_GAP)), 1,
        MFD_BTN_MAX);
    dStep := rScreen.Height / iButtons;
    // distanza dei tasti dal bordo esterno della loro colonna (dopo l'eventuale spazio della maniglia)
    dPosX := (MFD_SIDE - MFD_LIP - MFD_BTN_W) / 2;
    if eFStyle = wsMfdArmored then
        dPosX := dPosX + ARMOR_BTN_SHIFT;
    dLeftX := rScreen.Left - MFD_SIDE + dPosX;
    dRightX := rScreen.Right + MFD_SIDE - dPosX - MFD_BTN_W;
    for iButton := 0 to iButtons - 1 do
    begin
        dPosY := rScreen.Top + dStep * (iButton + 0.5) - MFD_BTN_H / 2;
        PaintButton(RectF(dLeftX, dPosY, dLeftX + MFD_BTN_W, dPosY + MFD_BTN_H));
        PaintButton(RectF(dRightX, dPosY, dRightX + MFD_BTN_W, dPosY + MFD_BTN_H));
    end;

    // tasti superiori: 3 se lo schermo e' abbastanza largo, altrimenti 1 al centro (MFD doppio: per schermo,
    // verticale: solo sopra il primo)
    dPosY := (MFD_TOP - MFD_LIP - MFD_TOP_BTN_H) / 2;
    rTopButton := RectF(-MFD_TOP_BTN_W / 2, dPosY, MFD_TOP_BTN_W / 2, dPosY + MFD_TOP_BTN_H);
    for iHalf := 0 to Ord(bFDouble and not bFVertical) do
    begin
        if bFDouble then
            rTop := rHalfRect(iHalf)
        else
            rTop := rScreen;
        if rTop.Width >= 4 * MFD_TOP_BTN_W then
        begin
            for iButton := 1 to 3 do
            begin
                dPosX := rTop.Left + rTop.Width * iButton / 4;
                PaintButton(RectF(rTopButton.Left + dPosX, rTopButton.Top, rTopButton.Right + dPosX,
                    rTopButton.Bottom));
            end;
        end
        else
        begin
            dPosX := rTop.CenterPoint.X;
            PaintButton(RectF(rTopButton.Left + dPosX, rTopButton.Top, rTopButton.Right + dPosX,
                rTopButton.Bottom));
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.FillDiagonal
//** Parametri di ingresso: rARect: TRectF; aAColors: array of TAlphaColor; aAOffsets: array of Single;
//**                         dARadius, dAOpacity: Single; bAEllipse: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Riempire un rettangolo arrotondato (o un'ellisse) con una sfumatura in diagonale a piu' colori.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: la sfumatura va dall'angolo in alto a sinistra a quello
//** in basso a destra (luce dall'alto a sinistra) con un colore per ogni
//** posizione di aAOffsets (0..1). Usa un pennello proprio, cosi' non
//** cambia i punti della sfumatura del canvas usata da FillGradient.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.FillDiagonal(const rARect: TRectF; const aAColors: array of TAlphaColor;
    const aAOffsets: array of Single; dARadius, dAOpacity: Single; bAEllipse: Boolean);
var
    oBrush: TBrush;
    oPoint: TGradientPoint;
    iColor: Integer;
begin
    oBrush := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
    try
        oBrush.Gradient.Style := TGradientStyle.Linear;
        oBrush.Gradient.Points.Clear;
        for iColor := 0 to Min(High(aAColors), High(aAOffsets)) do
        begin
            oPoint := TGradientPoint(oBrush.Gradient.Points.Add);
            oPoint.Color := aAColors[iColor];
            oPoint.Offset := aAOffsets[iColor];
        end;
        oBrush.Gradient.StartPosition.Point := PointF(0, 0);
        oBrush.Gradient.StopPosition.Point := PointF(1, 1);
        if bAEllipse then
            Canvas.FillEllipse(rARect, dAOpacity, oBrush)
        else
            Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity, oBrush);
    finally
        oBrush.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintMilledFrame
//** Parametri di ingresso: rARect, rAScreen: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la cornice dello stile MFD - Metallo fresato (metallo smussato, viti, gradino
//**        attorno allo schermo).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento (anteprima "Cornice 3D 1 - Metallo fresato"):
//**   - il metallo, in diagonale da chiaro (in alto a sinistra) a scuro, con
//**     lo smusso: un filo chiaro sui bordi in alto e a sinistra e uno scuro
//**     su quelli in basso e a destra;
//**   - quattro viti agli angoli, con la stessa luce e il taglio inclinato;
//**   - attorno allo schermo il gradino (PaintScreenWell).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintMilledFrame(const rARect, rAScreen: TRectF; dAOpacity: Single);
var
    rEdge, rScrew: TRectF;
    aCorners: array[0..3] of TPointF;
    iScrew: Integer;
    dRadius: Single;
begin
    // metallo e smusso
    FillDiagonal(rARect, [MILL_FRAME_1, MILL_FRAME_2, MILL_FRAME_3, MILL_FRAME_4], [0, 0.28, 0.62, 1], 12,
        dAOpacity);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1.5;
    rEdge := rARect;
    rEdge.Inflate(-1.5, -1.5);
    Canvas.Stroke.Color := $59FFFFFF;
    Canvas.DrawLine(PointF(rEdge.Left + 11, rEdge.Top), PointF(rEdge.Right - 11, rEdge.Top), dAOpacity);
    Canvas.DrawLine(PointF(rEdge.Left, rEdge.Top + 11), PointF(rEdge.Left, rEdge.Bottom - 11), dAOpacity);
    Canvas.DrawArc(PointF(rEdge.Left + 11, rEdge.Top + 11), PointF(11, 11), 180, 90, dAOpacity);
    Canvas.Stroke.Color := $8C000000;
    Canvas.DrawLine(PointF(rEdge.Left + 11, rEdge.Bottom), PointF(rEdge.Right - 11, rEdge.Bottom), dAOpacity);
    Canvas.DrawLine(PointF(rEdge.Right, rEdge.Top + 11), PointF(rEdge.Right, rEdge.Bottom - 11), dAOpacity);
    Canvas.DrawArc(PointF(rEdge.Right - 11, rEdge.Bottom - 11), PointF(11, 11), 0, 90, dAOpacity);
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := $80000000;
    rEdge := rARect;
    rEdge.Inflate(-0.5, -0.5);
    Canvas.DrawRect(rEdge, 12, 12, AllCorners, dAOpacity);

    // viti agli angoli
    dRadius := MILL_SCREW / 2;
    aCorners[0] := PointF(rARect.Left + MILL_SCREW_INSET + dRadius, rARect.Top + MILL_SCREW_INSET + dRadius);
    aCorners[1] := PointF(rARect.Right - MILL_SCREW_INSET - dRadius, rARect.Top + MILL_SCREW_INSET + dRadius);
    aCorners[2] := PointF(rARect.Left + MILL_SCREW_INSET + dRadius, rARect.Bottom - MILL_SCREW_INSET - dRadius);
    aCorners[3] := PointF(rARect.Right - MILL_SCREW_INSET - dRadius,
        rARect.Bottom - MILL_SCREW_INSET - dRadius);
    for iScrew := 0 to High(aCorners) do
    begin
        rScrew := RectF(aCorners[iScrew].X - dRadius, aCorners[iScrew].Y - dRadius,
            aCorners[iScrew].X + dRadius, aCorners[iScrew].Y + dRadius);
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $99000000;
        Canvas.FillEllipse(RectF(rScrew.Left, rScrew.Top + 1, rScrew.Right, rScrew.Bottom + 1), dAOpacity);
        FillDiagonal(rScrew, [MILL_SCREW_LIGHT, MILL_SCREW_DARK], [0.15, 0.9], 0, dAOpacity, True);
        Canvas.Stroke.Color := $59000000;
        rEdge := rScrew;
        rEdge.Inflate(-0.5, -0.5);
        Canvas.DrawEllipse(rEdge, dAOpacity);
        Canvas.Stroke.Thickness := 1.5;
        Canvas.Stroke.Color := $8C000000;
        Canvas.DrawLine(PointF(aCorners[iScrew].X - 2.5, aCorners[iScrew].Y - 1.75),
            PointF(aCorners[iScrew].X + 2.5, aCorners[iScrew].Y + 1.75), dAOpacity);
        Canvas.Stroke.Thickness := 1;
    end;

    // gradino attorno allo schermo
    PaintScreenWell(rAScreen, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintMilledButton
//** Parametri di ingresso: rARect: TRectF; bADown: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un tasto in rilievo dello stile MFD - Metallo fresato.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: sotto il tasto il suo spessore (MILL_BTN_SHADOW, 2 pixel
//** piu' in basso), sopra il metallo in diagonale con un filo chiaro in alto
//** e a sinistra e uno scuro in basso e a destra. Premuto (bADown) il tasto
//** scende sullo spessore e la sfumatura si inverte.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintMilledButton(const rARect: TRectF; bADown: Boolean; dAOpacity: Single);
var
    rFace: TRectF;
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := $80000000;
    Canvas.FillRect(RectF(rARect.Left, rARect.Top + 1, rARect.Right, rARect.Bottom + 4), 4, 4, AllCorners,
        dAOpacity);
    Canvas.Fill.Color := MILL_BTN_SHADOW;
    Canvas.FillRect(RectF(rARect.Left, rARect.Top + 2, rARect.Right, rARect.Bottom + 2), 4, 4, AllCorners,
        dAOpacity);
    rFace := rARect;
    if bADown then
    begin
        rFace.Offset(0, 1.5);
        FillDiagonal(rFace, [MILL_BTN_3, MILL_BTN_2, MILL_BTN_1], [0, 0.45, 1], 4, dAOpacity);
    end
    else
        FillDiagonal(rFace, [MILL_BTN_1, MILL_BTN_2, MILL_BTN_3], [0, 0.55, 1], 4, dAOpacity);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := $66FFFFFF;
    Canvas.DrawLine(PointF(rFace.Left + 3, rFace.Top + 1), PointF(rFace.Right - 3, rFace.Top + 1), dAOpacity);
    Canvas.DrawLine(PointF(rFace.Left + 1, rFace.Top + 3), PointF(rFace.Left + 1, rFace.Bottom - 3), dAOpacity);
    Canvas.Stroke.Color := $99000000;
    Canvas.DrawLine(PointF(rFace.Left + 3, rFace.Bottom - 1), PointF(rFace.Right - 3, rFace.Bottom - 1),
        dAOpacity);
    Canvas.DrawLine(PointF(rFace.Right - 1, rFace.Top + 3), PointF(rFace.Right - 1, rFace.Bottom - 3),
        dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.dGripSpace
//** Parametri di ingresso: eAStyle: TWidgetStyle
//** Parametri di uscita: Result: Single
//** Scopo: Spazio in piu' per la maniglia, da un solo lato della cornice (solo stile corazzato).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: ARMOR_GRIP nello stile corazzato, 0 negli altri. Il lato
//** e' quello di bGripRight; l'MFD e' largo comunque lo stesso.
//***********************************************************************************************************
//***********************************************************************************************************
class function TMfdFrame.dGripSpace(eAStyle: TWidgetStyle): Single;
begin
    if eAStyle = wsMfdArmored then
        Result := ARMOR_GRIP
    else
        Result := 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetGripRight
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Scegliere il lato della maniglia dello stile corazzato (True: destra) e ridisegnare.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetGripRight(bAValue: Boolean);
begin
    if bFGripRight = bAValue then
        Exit;
    bFGripRight := bAValue;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintArmoredFrame
//** Parametri di ingresso: rARect, rAScreen: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il corpo dello stile MFD - Corazzato militare senza schermo e tasti.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento (anteprima "Cornice 3D 3 - Corazzato militare"), dal
//** fondo:
//**   - il corpo ad angoli tagliati (ARMOR_CHAMFER), lasciando libero lo
//**     spazio della maniglia (ARMOR_GRIP) dal lato di bGripRight: il bordo
//**     in diagonale da chiaro a scuro e, 3 pixel dentro, la faccia;
//**   - otto rivetti vicino agli angoli, lontani dai tasti;
//**   - le strisce di pericolo gialle e nere a 45 gradi lungo il lato destro
//**     e quello inferiore, attorno all'angolo in basso a destra (PaintHazard);
//**   - la maniglia, a meta' altezza nello spazio libero: due staffe fissate
//**     al corpo e la barra sul bordo esterno, con il vuoto in mezzo;
//**   - il bordo scuro dello schermo, ad angoli tagliati anche lui.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintArmoredFrame(const rARect, rAScreen: TRectF; dAOpacity: Single);
var
    oPath: TPathData;
    oBrush: TBrush;
    rBody, rRim, rBar, rBracket: TRectF;
    aRivets: array[0..7] of TPointF;
    dGripH, dRadius, dTop, dBottom: Single;
    iRivet, iBracket: Integer;
begin
    rBody := rARect;
    if bFGripRight then
        rBody.Right := rBody.Right - ARMOR_GRIP
    else
        rBody.Left := rBody.Left + ARMOR_GRIP;

    // corpo: bordo e faccia
    oPath := oOctagonPath(rBody, ARMOR_CHAMFER);
    oBrush := oGradientBrush([ARMOR_EDGE_1, ARMOR_EDGE_2, ARMOR_EDGE_3], [0, 0.45, 1], PointF(1, 1));
    try
        Canvas.FillPath(oPath, dAOpacity, oBrush);
    finally
        oBrush.Free;
        oPath.Free;
    end;
    rRim := rBody;
    rRim.Inflate(-3, -3);
    oPath := oOctagonPath(rRim, ARMOR_CHAMFER - 1.2);
    oBrush := oGradientBrush([ARMOR_FACE_1, ARMOR_FACE_2, ARMOR_FACE_3], [0, 0.5, 1], PointF(1, 1));
    try
        Canvas.FillPath(oPath, dAOpacity, oBrush);
    finally
        oBrush.Free;
        oPath.Free;
    end;

    // rivetti: due vicino a ogni angolo, sul lato e sul bordo in alto / in basso
    aRivets[0] := PointF(rBody.Left + 9, rBody.Top + 27);
    aRivets[1] := PointF(rBody.Left + 27, rBody.Top + 9);
    aRivets[2] := PointF(rBody.Right - 9, rBody.Top + 27);
    aRivets[3] := PointF(rBody.Right - 27, rBody.Top + 9);
    aRivets[4] := PointF(rBody.Left + 9, rBody.Bottom - 27);
    aRivets[5] := PointF(rBody.Left + 27, rBody.Bottom - 9);
    aRivets[6] := PointF(rBody.Right - 9, rBody.Bottom - 27 - ARMOR_HAZARD_W);
    aRivets[7] := PointF(rBody.Right - 27 - ARMOR_HAZARD_W, rBody.Bottom - 9);
    dRadius := ARMOR_RIVET / 2;
    for iRivet := 0 to High(aRivets) do
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $99000000;
        Canvas.FillEllipse(RectF(aRivets[iRivet].X - dRadius, aRivets[iRivet].Y - dRadius + 1,
            aRivets[iRivet].X + dRadius, aRivets[iRivet].Y + dRadius + 1), dAOpacity);
        FillDiagonal(RectF(aRivets[iRivet].X - dRadius, aRivets[iRivet].Y - dRadius,
            aRivets[iRivet].X + dRadius, aRivets[iRivet].Y + dRadius), [ARMOR_RIVET_LIGHT, ARMOR_RIVET_DARK],
            [0.15, 0.9], 0, dAOpacity, True);
    end;

    // strisce di pericolo attorno all'angolo in basso a destra
    PaintHazard(rBody, dAOpacity);

    // maniglia: staffe fissate al corpo e barra sul bordo esterno
    dGripH := Min(ARMOR_GRIP_H, rBody.Height * 0.4);
    dTop := rBody.CenterPoint.Y - dGripH / 2;
    dBottom := rBody.CenterPoint.Y + dGripH / 2;
    if bFGripRight then
        rBar := RectF(rARect.Right - ARMOR_GRIP_BAR - 1, dTop, rARect.Right - 1, dBottom)
    else
        rBar := RectF(rARect.Left + 1, dTop, rARect.Left + 1 + ARMOR_GRIP_BAR, dBottom);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    for iBracket := 0 to 1 do
    begin
        if iBracket = 0 then
            rBracket := RectF(0, dTop, 0, dTop + ARMOR_GRIP_BRACKET)
        else
            rBracket := RectF(0, dBottom - ARMOR_GRIP_BRACKET, 0, dBottom);
        if bFGripRight then
        begin
            rBracket.Left := rBody.Right - 4;
            rBracket.Right := rBar.Left + 2;
        end
        else
        begin
            rBracket.Left := rBar.Right - 2;
            rBracket.Right := rBody.Left + 4;
        end;
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $80000000;
        Canvas.FillRect(RectF(rBracket.Left, rBracket.Top + 2, rBracket.Right, rBracket.Bottom + 2), 2, 2,
            AllCorners, dAOpacity);
        FillDiagonal(rBracket, [ARMOR_GRIP_LIGHT, ARMOR_GRIP_DARK], [0, 1], 2, dAOpacity);
        Canvas.Stroke.Color := $A0000000;
        rRim := rBracket;
        rRim.Inflate(-0.5, -0.5);
        Canvas.DrawRect(rRim, 2, 2, AllCorners, dAOpacity);
    end;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := $99000000;
    Canvas.FillRect(RectF(rBar.Left, rBar.Top + 3, rBar.Right, rBar.Bottom + 3), 3, 3, AllCorners, dAOpacity);
    oBrush := oGradientBrush([ARMOR_GRIP_DARK, ARMOR_GRIP_LIGHT, ARMOR_GRIP_DARK], [0, 0.45, 1], PointF(1, 0));
    try
        Canvas.FillRect(rBar, 3, 3, AllCorners, dAOpacity, oBrush);
    finally
        oBrush.Free;
    end;
    Canvas.Stroke.Color := $A0000000;
    rRim := rBar;
    rRim.Inflate(-0.5, -0.5);
    Canvas.DrawRect(rRim, 3, 3, AllCorners, dAOpacity);

    // bordo scuro dello schermo
    PaintScreenWell(rAScreen, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintHazard
//** Parametri di ingresso: rABody: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare le strisce di pericolo lungo il lato destro e inferiore del corpo corazzato.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: una fascia larga ARMOR_HAZARD_W sul bordo del corpo, che
//** parte ARMOR_HAZARD_LEN prima dell'angolo in basso a destra sul bordo
//** inferiore, segue il taglio dell'angolo e risale per ARMOR_HAZARD_LEN sul
//** lato destro. La fascia e' fatta di tre pezzi convessi (bordo inferiore,
//** taglio, lato destro), riempiti di giallo; le righe nere sono strisce a
//** 45 gradi (x - y costante, passo 2 * ARMOR_HAZARD_STEP) ritagliate su ogni
//** pezzo con aClipPolygon, cosi' non escono dal corpo. La fascia interna
//** del taglio e' parallela a quella esterna: il suo taglio vale
//** ARMOR_CHAMFER - w * (2 - radice di 2).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintHazard(const rABody: TRectF; dAOpacity: Single);
var
    aPieces: array[0..2] of TPolygon;
    aStripe, aPart: TPolygon;
    dRight, dBottom, dChamfer, dInner, dWidth, dStart, dEnd, dTopY, dK: Single;
    iPiece: Integer;
begin
    dRight := rABody.Right;
    dBottom := rABody.Bottom;
    dWidth := ARMOR_HAZARD_W;
    dChamfer := Min(ARMOR_CHAMFER, Min(rABody.Width, rABody.Height) / 2);
    dInner := dChamfer - dWidth * (2 - Sqrt(2));
    dStart := Max(rABody.Left + dChamfer, dRight - dChamfer - ARMOR_HAZARD_LEN);
    dTopY := Max(rABody.Top + dChamfer, dBottom - dChamfer - ARMOR_HAZARD_LEN);
    aPieces[0] := [PointF(dStart, dBottom), PointF(dRight - dChamfer, dBottom),
        PointF(dRight - dWidth - dInner, dBottom - dWidth), PointF(dStart, dBottom - dWidth)];
    aPieces[1] := [PointF(dRight - dChamfer, dBottom), PointF(dRight, dBottom - dChamfer),
        PointF(dRight - dWidth, dBottom - dWidth - dInner), PointF(dRight - dWidth - dInner, dBottom - dWidth)];
    aPieces[2] := [PointF(dRight, dBottom - dChamfer), PointF(dRight, dTopY), PointF(dRight - dWidth, dTopY),
        PointF(dRight - dWidth, dBottom - dWidth - dInner)];
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := ARMOR_HAZARD;
    for iPiece := 0 to High(aPieces) do
        Canvas.FillPolygon(aPieces[iPiece], dAOpacity);
    Canvas.Fill.Color := ARMOR_HAZARD_DARK;
    dK := dStart - dBottom - 2 * ARMOR_HAZARD_STEP;
    dEnd := dRight - dTopY + ARMOR_HAZARD_STEP;
    while dK < dEnd do
    begin
        aStripe := [PointF(dK + dTopY - 1, dTopY - 1), PointF(dK + dBottom + 1, dBottom + 1),
            PointF(dK + ARMOR_HAZARD_STEP + dBottom + 1, dBottom + 1),
            PointF(dK + ARMOR_HAZARD_STEP + dTopY - 1, dTopY - 1)];
        for iPiece := 0 to High(aPieces) do
        begin
            aPart := aClipPolygon(aStripe, aPieces[iPiece]);
            if Length(aPart) >= 3 then
                Canvas.FillPolygon(aPart, dAOpacity);
        end;
        dK := dK + 2 * ARMOR_HAZARD_STEP;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintArmoredScreen
//** Parametri di ingresso: rAScreen: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare lo schermo ad angoli tagliati dello stile corazzato: fondo, righe CRT e filo luminoso.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: come lo schermo degli altri stili MFD, ma con il
//** contorno ad angoli tagliati (ARMOR_SCREEN_CHAMFER); le righe CRT vicino
//** agli angoli si accorciano per restare dentro il contorno.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintArmoredScreen(const rAScreen: TRectF; dAOpacity: Single);
const
    SCAN_STEP = 3;   // pixel fra due righe CRT
var
    oPath: TPathData;
    dPosY, dInset: Single;
begin
    oPath := oOctagonPath(rAScreen, ARMOR_SCREEN_CHAMFER);
    try
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := iWithAlpha(rFColors.iScreenBack, $F4);
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := $30000000;
        dPosY := rAScreen.Top + 1.5;
        while dPosY < rAScreen.Bottom - 1 do
        begin
            dInset := Max(0, ARMOR_SCREEN_CHAMFER - Min(dPosY - rAScreen.Top, rAScreen.Bottom - dPosY));
            Canvas.DrawLine(PointF(rAScreen.Left + 1 + dInset, dPosY),
                PointF(rAScreen.Right - 1 - dInset, dPosY), dAOpacity);
            dPosY := dPosY + SCAN_STEP;
        end;
        Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $50);
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintArmoredButton
//** Parametri di ingresso: rARect: TRectF; bADown: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un tasto in gomma dello stile corazzato.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: bordo scuro spesso, gomma piu' chiara in alto e un filo
//** di luce tenue; premuto (bADown) la sfumatura si inverte.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintArmoredButton(const rARect: TRectF; bADown: Boolean; dAOpacity: Single);
var
    rEdge: TRectF;
begin
    rEdge := rARect;
    rEdge.Inflate(1.5, 1.5);
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := ARMOR_BTN_EDGE;
    Canvas.FillRect(rEdge, 7, 7, AllCorners, dAOpacity);
    if bADown then
        FillGradient(rARect, ARMOR_BTN_BOTTOM, ARMOR_BTN_TOP, 6, dAOpacity)
    else
        FillGradient(rARect, ARMOR_BTN_TOP, ARMOR_BTN_BOTTOM, 6, dAOpacity);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := $1FFFFFFF;
    Canvas.DrawLine(PointF(rARect.Left + 4, rARect.Top + 1), PointF(rARect.Right - 4, rARect.Top + 1),
        dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintFlatButton
//** Parametri di ingresso: rARect: TRectF; bADown: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un tasto della cornice nello stile MFD - Piatto.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: tinta unita (piu' scura da premuto) con un filo scuro sul
//** bordo, senza sfumatura ne' filo di luce.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintFlatButton(const rARect: TRectF; bADown: Boolean; dAOpacity: Single);
var
    rEdge: TRectF;
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    if bADown then
        Canvas.Fill.Color := FLAT_BTN_DOWN
    else
        Canvas.Fill.Color := FLAT_BTN;
    Canvas.FillRect(rARect, 3, 3, AllCorners, dAOpacity);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := FLAT_BTN_EDGE;
    rEdge := rARect;
    rEdge.Inflate(-0.5, -0.5);
    Canvas.DrawRect(rEdge, 3, 3, AllCorners, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintScreenWell
//** Parametri di ingresso: rAScreen: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare attorno a uno schermo l'incavo della cornice nello stile attuale.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   - MFD: il bordo incassato largo MFD_LIP, con il gradiente al contrario
//**     della cornice, cosi' lo schermo sembra infossato;
//**   - Metallo fresato: il gradino largo MILL_STEP: la sua faccia, un filo
//**     scuro in alto a sinistra e uno chiaro in basso a destra (la luce lo
//**     prende dal basso, quindi sembra scavato) e il bordo scuro dello
//**     schermo (MILL_RIM);
//**   - Corazzato militare: il bordo scuro ad angoli tagliati (ARMOR_RIM);
//**   - Piatto: lo stesso bordo largo MFD_LIP, a tinta unita (FLAT_WELL).
//** L'MFD doppio lo chiama per ognuno dei due schermi.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintScreenWell(const rAScreen: TRectF; dAOpacity: Single);
var
    rStep: TRectF;
    oPath: TPathData;
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    if eFStyle = wsMfdMilled then
    begin
        rStep := rAScreen;
        rStep.Inflate(MILL_STEP, MILL_STEP);
        Canvas.Fill.Color := MILL_STEP_LIGHT;
        Canvas.FillRect(RectF(rStep.Left + MILL_STEP_SHIFT, rStep.Top + MILL_STEP_SHIFT,
            rStep.Right + MILL_STEP_SHIFT, rStep.Bottom + MILL_STEP_SHIFT), 8, 8, AllCorners, dAOpacity);
        Canvas.Fill.Color := MILL_STEP_SHADOW;
        Canvas.FillRect(RectF(rStep.Left - MILL_STEP_SHIFT, rStep.Top - MILL_STEP_SHIFT,
            rStep.Right - MILL_STEP_SHIFT, rStep.Bottom - MILL_STEP_SHIFT), 8, 8, AllCorners, dAOpacity);
        Canvas.Fill.Color := MILL_STEP_FACE;
        Canvas.FillRect(rStep, 8, 8, AllCorners, dAOpacity);
        rStep := rAScreen;
        rStep.Inflate(MILL_RIM, MILL_RIM);
        Canvas.Fill.Color := MILL_SCREEN_RIM;
        Canvas.FillRect(rStep, 6, 6, AllCorners, dAOpacity);
    end
    else if eFStyle = wsMfdArmored then
    begin
        rStep := rAScreen;
        rStep.Inflate(ARMOR_RIM, ARMOR_RIM);
        oPath := oOctagonPath(rStep, ARMOR_SCREEN_CHAMFER + ARMOR_RIM * 0.6);
        try
            Canvas.Fill.Color := ARMOR_SCREEN_RIM;
            Canvas.FillPath(oPath, dAOpacity);
        finally
            oPath.Free;
        end;
    end
    else if eFStyle = wsMfdFlat then
    begin
        rStep := rAScreen;
        rStep.Inflate(MFD_LIP, MFD_LIP);
        Canvas.Fill.Color := FLAT_WELL;
        Canvas.FillRect(rStep, 6, 6, AllCorners, dAOpacity);
    end
    else
    begin
        rStep := rAScreen;
        rStep.Inflate(MFD_LIP, MFD_LIP);
        FillGradient(rStep, LIP_DARK, LIP_LIGHT, 6, dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintDoubleDivider
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il divisorio fra i due schermi dell'MFD doppio: nervatura verticale e due viti.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: al centro dello spazio fra i due schermi (dDoubleGap)
//** una vite vicino al bordo in alto e una vicino a quello in basso, con la
//** luce dall'alto a sinistra (nello stile corazzato come i rivetti), e fra
//** le due una nervatura scura con un filo di luce al centro. Con uno
//** schermo troppo basso c'e' solo la nervatura. Nello stile MFD - Piatto
//** una barra a tinta unita e le viti come cerchi pieni. Rettangolare
//** verticale: PaintVerticalDivider (stesse regole, in orizzontale).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintDoubleDivider(dAOpacity: Single);
const
    SCREW_R = 4.5;      // raggio delle viti
    SCREW_INSET = 12;   // distanza del centro delle viti dai bordi dello schermo
var
    rLeft, rRight, rScrew: TRectF;
    dCenterX, dTop, dBottom, dPosY: Single;
    iScrew: Integer;
    bScrews: Boolean;
begin
    if bFVertical then
    begin
        PaintVerticalDivider(dAOpacity);
        Exit;
    end;
    rLeft := rHalfRect(0);
    rRight := rHalfRect(1);
    dCenterX := (rLeft.Right + rRight.Left) / 2;
    bScrews := rLeft.Height >= 4 * SCREW_INSET + 20;
    if bScrews then
    begin
        dTop := rLeft.Top + SCREW_INSET + SCREW_R + 5;
        dBottom := rLeft.Bottom - SCREW_INSET - SCREW_R - 5;
    end
    else
    begin
        dTop := rLeft.Top + 4;
        dBottom := rLeft.Bottom - 4;
    end;

    // piatto: solo una barra a tinta unita, con le viti come cerchi pieni
    if eFStyle = wsMfdFlat then
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := FLAT_WELL;
        if dBottom - dTop > 4 then
            Canvas.FillRect(RectF(dCenterX - 2, dTop, dCenterX + 2, dBottom), 2, 2, AllCorners, dAOpacity);
        if bScrews then
        begin
            Canvas.Fill.Color := FLAT_SCREW;
            for iScrew := 0 to 1 do
            begin
                if iScrew = 0 then
                    dPosY := rLeft.Top + SCREW_INSET
                else
                    dPosY := rLeft.Bottom - SCREW_INSET;
                Canvas.FillEllipse(RectF(dCenterX - SCREW_R, dPosY - SCREW_R, dCenterX + SCREW_R,
                    dPosY + SCREW_R), dAOpacity);
            end;
        end;
        Exit;
    end;
    // nervatura: barra scura con un filo di luce al centro
    if dBottom - dTop > 4 then
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $8C000000;
        Canvas.FillRect(RectF(dCenterX - 2, dTop, dCenterX + 2, dBottom), 2, 2, AllCorners, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := $4DFFFFFF;
        Canvas.DrawLine(PointF(dCenterX, dTop + 1), PointF(dCenterX, dBottom - 1), dAOpacity);
    end;
    if not bScrews then
        Exit;

    // viti
    for iScrew := 0 to 1 do
    begin
        if iScrew = 0 then
            dPosY := rLeft.Top + SCREW_INSET
        else
            dPosY := rLeft.Bottom - SCREW_INSET;
        rScrew := RectF(dCenterX - SCREW_R, dPosY - SCREW_R, dCenterX + SCREW_R, dPosY + SCREW_R);
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $99000000;
        Canvas.FillEllipse(RectF(rScrew.Left, rScrew.Top + 1, rScrew.Right, rScrew.Bottom + 1), dAOpacity);
        if eFStyle = wsMfdArmored then
            FillDiagonal(rScrew, [ARMOR_RIVET_LIGHT, ARMOR_RIVET_DARK], [0.15, 0.9], 0, dAOpacity, True)
        else
        begin
            FillDiagonal(rScrew, [MILL_SCREW_LIGHT, MILL_SCREW_DARK], [0.15, 0.9], 0, dAOpacity, True);
            Canvas.Stroke.Kind := TBrushKind.Solid;
            Canvas.Stroke.Thickness := 1.2;
            Canvas.Stroke.Color := $8C000000;
            Canvas.DrawLine(PointF(dCenterX - 2, dPosY - 1.4), PointF(dCenterX + 2, dPosY + 1.4), dAOpacity);
            Canvas.Stroke.Thickness := 1;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintVerticalDivider
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Divisorio dell'MFD doppio verticale: nervatura orizzontale e due viti fra i due schermi.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: come PaintDoubleDivider ruotato: al centro dello spazio
//** fra lo schermo di sopra e quello di sotto una vite vicino al bordo
//** sinistro e una vicino a quello destro e fra le due la nervatura scura
//** con il filo di luce. Con uno schermo troppo stretto c'e' solo la
//** nervatura.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintVerticalDivider(dAOpacity: Single);
const
    SCREW_R = 4.5;      // raggio delle viti
    SCREW_INSET = 12;   // distanza del centro delle viti dai bordi dello schermo
var
    rTop, rBottom, rScrew: TRectF;
    dCenterY, dLeft, dRight, dPosX: Single;
    iScrew: Integer;
    bScrews: Boolean;
begin
    rTop := rHalfRect(0);
    rBottom := rHalfRect(1);
    dCenterY := (rTop.Bottom + rBottom.Top) / 2;
    bScrews := rTop.Width >= 4 * SCREW_INSET + 20;
    if bScrews then
    begin
        dLeft := rTop.Left + SCREW_INSET + SCREW_R + 5;
        dRight := rTop.Right - SCREW_INSET - SCREW_R - 5;
    end
    else
    begin
        dLeft := rTop.Left + 4;
        dRight := rTop.Right - 4;
    end;

    // piatto: solo una barra a tinta unita, con le viti come cerchi pieni
    if eFStyle = wsMfdFlat then
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := FLAT_WELL;
        if dRight - dLeft > 4 then
            Canvas.FillRect(RectF(dLeft, dCenterY - 2, dRight, dCenterY + 2), 2, 2, AllCorners, dAOpacity);
        if bScrews then
        begin
            Canvas.Fill.Color := FLAT_SCREW;
            for iScrew := 0 to 1 do
            begin
                if iScrew = 0 then
                    dPosX := rTop.Left + SCREW_INSET
                else
                    dPosX := rTop.Right - SCREW_INSET;
                Canvas.FillEllipse(RectF(dPosX - SCREW_R, dCenterY - SCREW_R, dPosX + SCREW_R,
                    dCenterY + SCREW_R), dAOpacity);
            end;
        end;
        Exit;
    end;
    // nervatura: barra scura con un filo di luce al centro
    if dRight - dLeft > 4 then
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $8C000000;
        Canvas.FillRect(RectF(dLeft, dCenterY - 2, dRight, dCenterY + 2), 2, 2, AllCorners, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := $4DFFFFFF;
        Canvas.DrawLine(PointF(dLeft + 1, dCenterY), PointF(dRight - 1, dCenterY), dAOpacity);
    end;
    if not bScrews then
        Exit;

    // viti
    for iScrew := 0 to 1 do
    begin
        if iScrew = 0 then
            dPosX := rTop.Left + SCREW_INSET
        else
            dPosX := rTop.Right - SCREW_INSET;
        rScrew := RectF(dPosX - SCREW_R, dCenterY - SCREW_R, dPosX + SCREW_R, dCenterY + SCREW_R);
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $99000000;
        Canvas.FillEllipse(RectF(rScrew.Left, rScrew.Top + 1, rScrew.Right, rScrew.Bottom + 1), dAOpacity);
        if eFStyle = wsMfdArmored then
            FillDiagonal(rScrew, [ARMOR_RIVET_LIGHT, ARMOR_RIVET_DARK], [0.15, 0.9], 0, dAOpacity, True)
        else
        begin
            FillDiagonal(rScrew, [MILL_SCREW_LIGHT, MILL_SCREW_DARK], [0.15, 0.9], 0, dAOpacity, True);
            Canvas.Stroke.Kind := TBrushKind.Solid;
            Canvas.Stroke.Thickness := 1.2;
            Canvas.Stroke.Color := $8C000000;
            Canvas.DrawLine(PointF(dPosX - 2, dCenterY - 1.4), PointF(dPosX + 2, dCenterY + 1.4), dAOpacity);
            Canvas.Stroke.Thickness := 1;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintMfdGlass
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il riflesso del vetro sullo schermo dello stile MFD, sopra il contenuto.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: un triangolo bianco quasi trasparente nell'angolo
//** superiore sinistro dello schermo, come la luce che si riflette su un vetro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintMfdGlass(dAOpacity: Single);
var
    rScreen: TRectF;
    aGlass: TPolygon;
begin
    rScreen := rScreenRect;
    if eFStyle = wsMfdArmored then
    begin
        // schermo ad angoli tagliati: il riflesso non esce dall'angolo
        SetLength(aGlass, 4);
        aGlass[0] := PointF(rScreen.Left + ARMOR_SCREEN_CHAMFER + 1, rScreen.Top + 2);
        aGlass[1] := PointF(rScreen.Left + rScreen.Width * 0.55, rScreen.Top + 2);
        aGlass[2] := PointF(rScreen.Left + 2, rScreen.Top + rScreen.Height * 0.7);
        aGlass[3] := PointF(rScreen.Left + 2, rScreen.Top + ARMOR_SCREEN_CHAMFER + 1);
    end
    else
    begin
        SetLength(aGlass, 3);
        aGlass[0] := PointF(rScreen.Left + 2, rScreen.Top + 2);
        aGlass[1] := PointF(rScreen.Left + rScreen.Width * 0.55, rScreen.Top + 2);
        aGlass[2] := PointF(rScreen.Left + 2, rScreen.Top + rScreen.Height * 0.7);
    end;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := $0CFFFFFF;
    Canvas.FillPolygon(aGlass, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintHeader
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare titolo, numero della pagina, stato e linea sotto il titolo.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: in cima allo schermo (stile MFD) o al pannello: a sinistra
//** il titolo della pagina mostrata e, se le pagine sono piu' di una, il
//** numero della pagina (es. 2/3) in un colore piu' tenue; a destra lo stato
//** della pagina (sHeaderStatus) con il suo pallino. Stile pannello con il
//** tasto "tutto schermo" in questo schermo: lo stato si sposta a sinistra
//** di MAX_ICON_SHIFT per lasciare il posto all'icona.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintHeader(dAOpacity: Single);
var
    oPage: TTelemetryWidget;
    rScreen: TRectF;
    sTitle, sStatus: string;
    iStatusColor: TAlphaColor;
    dTitleW, dShift: Single;
begin
    rScreen := rScreenRect;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $60);
    Canvas.DrawLine(PointF(rScreen.Left + 8, rScreen.Top + HEADER_H - 2),
        PointF(rScreen.Right - 8, rScreen.Top + HEADER_H - 2), dAOpacity);
    oPage := oActivePage;
    if oPage = nil then
        Exit;

    sTitle := UpperCase(oPage.sDisplayName);
    DrawLabel(RectF(rScreen.Left + 8, rScreen.Top + 2, rScreen.Right - 110, rScreen.Top + HEADER_H - 2),
        sTitle, 11, rFColors.iText, TTextAlign.Leading, dAOpacity, True);
    if bMulti then
    begin
        dTitleW := Canvas.TextWidth(sTitle);
        DrawLabel(RectF(rScreen.Left + 16 + dTitleW, rScreen.Top + 2, rScreen.Right - 110,
            rScreen.Top + HEADER_H - 2), Format('%d/%d', [iFPage + 1, oFPages.Count]), 10,
            iMixColors(rFColors.iDim, rFColors.iText, 0.4), TTextAlign.Leading, dAOpacity, True);
    end;

    // stile pannello: a destra l'icona "tutto schermo" (PaintMaxButton), lo stato si sposta a sinistra
    dShift := 0;
    if bMaxInHeader and ((not bFDouble and (iFHalf < 0)) or (bFDouble and (iFHalf = iMaxHalf))) then
        dShift := MAX_ICON_SHIFT;
    sStatus := oPage.sHeaderStatus(iStatusColor);
    DrawLabel(RectF(rScreen.Right - 160 - dShift, rScreen.Top + 2, rScreen.Right - 22 - dShift,
        rScreen.Top + HEADER_H - 2), sStatus, 9, iStatusColor, TTextAlign.Trailing, dAOpacity);
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iStatusColor;
    Canvas.FillEllipse(RectF(rScreen.Right - 17 - dShift, rScreen.Top + 8, rScreen.Right - 10 - dShift,
        rScreen.Top + 15), dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintPage
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il contenuto della pagina mostrata, scalato nell'area del contenuto.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: la pagina disegna sempre nella sua area di progetto
//** (rDesignSize); qui si calcola la scala uniforme che la fa stare
//** nell'area del contenuto (il minore dei due fattori) e lo spostamento che
//** la centra, e si applicano alla matrice del canvas (prima la scala, poi lo
//** spostamento, poi la matrice del controllo). Il disegno e' limitato
//** all'area del contenuto; SaveState / RestoreState rimettono matrice e
//** limitazione com'erano.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintPage(dAOpacity: Single);
var
    oPage: TTelemetryWidget;
    rContent: TRectF;
    rDesign: TSizeF;
    dScale, dOffsetX, dOffsetY: Single;
    oState: TCanvasSaveState;
begin
    oPage := oActivePage;
    rContent := rContentRect;
    if (oPage = nil) or (rContent.Width < 10) or (rContent.Height < 10) then
        Exit;
    rDesign := oPage.rDesignSize;
    dScale := Min(rContent.Width / rDesign.Width, rContent.Height / rDesign.Height);
    dOffsetX := rContent.Left + (rContent.Width - rDesign.Width * dScale) / 2;
    dOffsetY := rContent.Top + (rContent.Height - rDesign.Height * dScale) / 2;
    oState := Canvas.SaveState;
    try
        Canvas.IntersectClipRect(rContent);
        Canvas.SetMatrix(TMatrix.CreateScaling(dScale, dScale) * TMatrix.CreateTranslation(dOffsetX, dOffsetY) *
            Canvas.Matrix);
        oPage.PaintTo(Canvas, RectF(0, 0, rDesign.Width, rDesign.Height), dAOpacity);
    finally
        Canvas.RestoreState(oState);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintLed
//** Parametri di ingresso: dACenterX, dACenterY, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il LED di stato dello stile MFD, con un alone.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: verde se la pagina mostrata ha i suoi dati (MFD doppio:
//** se almeno una delle due li ha), nel colore accento se non li ha (gioco
//** non collegato o dati assenti).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintLed(dACenterX, dACenterY, dAOpacity: Single);
var
    iLedColor: TAlphaColor;
    bOn: Boolean;
begin
    if bFDouble then
        bOn := oFPages[0].bHasData or oFPages[1].bHasData
    else
        bOn := (oActivePage <> nil) and oActivePage.bHasData;
    if bOn then
        iLedColor := MFD_LED_ON
    else
        iLedColor := rFColors.iAccent;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iWithAlpha(iLedColor, $40);
    Canvas.FillEllipse(RectF(dACenterX - 6, dACenterY - 6, dACenterX + 6, dACenterY + 6), dAOpacity);
    Canvas.Fill.Color := iLedColor;
    Canvas.FillEllipse(RectF(dACenterX - 3.5, dACenterY - 3.5, dACenterX + 3.5, dACenterY + 3.5), dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintPageButton
//** Parametri di ingresso: eAButton: TPageButton; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un tasto di cambio pagina con la sua freccia.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: stile MFD: tasto di metallo come quelli della cornice, ma
//** con un bordo luminoso nel colore primario che lo distingue dai tasti
//** decorativi; stile pannello: riquadro a angoli smussati. Sotto il mouse il
//** tasto si illumina, premuto si scurisce. La freccia punta a sinistra per
//** la pagina precedente e a destra per la successiva.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintPageButton(eAButton: TPageButton; dAOpacity: Single);
var
    rRect, rEdge: TRectF;
    oPath: TPathData;
    bHot, bDown: Boolean;
    dCenterX, dCenterY, dDir: Single;
begin
    rRect := rButtonRect(eAButton);
    if rRect.IsEmpty then
        Exit;
    bHot := eFHotButton = eAButton;
    bDown := eFDownButton = eAButton;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    if eFStyle in MFD_LOOK then
    begin
        if eFStyle = wsMfdMilled then
            PaintMilledButton(rRect, bDown, dAOpacity)
        else if eFStyle = wsMfdArmored then
            PaintArmoredButton(rRect, bDown, dAOpacity)
        else if eFStyle = wsMfdFlat then
            PaintFlatButton(rRect, bDown, dAOpacity)
        else
        begin
            if bDown then
                FillGradient(rRect, BTN_DARK, BTN_LIGHT, 3, dAOpacity)
            else
                FillGradient(rRect, BTN_LIGHT, BTN_DARK, 3, dAOpacity);
            rEdge := rRect;
            rEdge.Inflate(-0.5, -0.5);
            Canvas.Stroke.Color := BTN_EDGE;
            Canvas.DrawRect(rEdge, 3, 3, AllCorners, dAOpacity);
            Canvas.Stroke.Color := $38FFFFFF;
            Canvas.DrawLine(PointF(rRect.Left + 3, rRect.Top + 1.5), PointF(rRect.Right - 3, rRect.Top + 1.5),
                dAOpacity);
        end;
        // bordo luminoso: piu' forte sotto il mouse
        rEdge := rRect;
        rEdge.Inflate(1, 1);
        if bHot then
            Canvas.Stroke.Color := rFColors.iPrimary
        else
            Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $90);
        Canvas.DrawRect(rEdge, 4, 4, AllCorners, dAOpacity);
    end
    else
    begin
        oPath := oChamferPath(rRect, 4);
        try
            Canvas.Fill.Kind := TBrushKind.Solid;
            if bDown then
                Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $70)
            else if bHot then
                Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $40)
            else
                Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $18);
            Canvas.FillPath(oPath, dAOpacity);
            Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $B0);
            Canvas.DrawPath(oPath, dAOpacity);
        finally
            oPath.Free;
        end;
    end;

    // freccia
    dCenterX := rRect.CenterPoint.X;
    dCenterY := rRect.CenterPoint.Y;
    if eAButton = pbPrev then
        dDir := -1
    else
        dDir := 1;
    Canvas.Stroke.Thickness := 2;
    if bHot then
        Canvas.Stroke.Color := rFColors.iText
    else
        Canvas.Stroke.Color := rFColors.iPrimary;
    Canvas.DrawLine(PointF(dCenterX - 2 * dDir, dCenterY - 4), PointF(dCenterX + 2 * dDir, dCenterY),
        dAOpacity);
    Canvas.DrawLine(PointF(dCenterX + 2 * dDir, dCenterY), PointF(dCenterX - 2 * dDir, dCenterY + 4),
        dAOpacity);
    Canvas.Stroke.Thickness := 1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintPageBar
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare sotto lo schermo i tasti di cambio pagina e il LED di stato.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: nello stile MFD il LED (PaintLed) sta sempre al centro
//** della cornice in basso, con una o piu' pagine; con piu' pagine ci sono
//** anche il tasto "precedente" a sinistra e "successiva" a destra. Non ci
//** sono indicatori delle pagine: la pagina mostrata e' nel titolo (es.
//** 2/3). Nello stile pannello, con piu' pagine, una linea separa la fascia
//** dei tasti dal contenuto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintPageBar(dAOpacity: Single);
var
    rScreen: TRectF;
begin
    rScreen := rScreenRect;
    if eFStyle in MFD_LOOK then
        PaintLed(rScreen.CenterPoint.X, dPageBarY, dAOpacity);
    if not bMulti then
        Exit;
    if eFStyle = wsPanel then
    begin
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $40);
        Canvas.DrawLine(PointF(rScreen.Left + 10, rScreen.Bottom - PANEL_NAV_H - 3),
            PointF(rScreen.Right - 10, rScreen.Bottom - PANEL_NAV_H - 3), dAOpacity);
    end;
    PaintPageButton(pbPrev, dAOpacity);
    PaintPageButton(pbNext, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintMaxButton
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il tasto "tutto schermo": doppia freccia a 45 gradi, ingrandito freccetta a -135 gradi.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: stile MFD: sopra il primo tasto laterale destro (gia'
//** disegnato dalla cornice) solo il simbolo; sotto il mouse o con il gruppo
//** a tutto schermo il tasto si illumina nel colore primario. Stile
//** pannello: un riquadro con il bordo nel colore primario nel titolo.
//** Simbolo: attivo = una doppia freccia a 45 gradi da un angolo all'altro
//** (alto a destra / basso a sinistra), grigio chiaro o primario sotto il
//** mouse; "riduci" = una freccetta dal centro verso il basso a sinistra
//** (-135 gradi), primaria; spento (monitor principale) = la doppia freccia
//** sbiadita.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintMaxButton(dAOpacity: Single);
var
    rRect: TRectF;
    oPath: TPathData;
    dCX, dCY, dArrow, dHead: Single;
    iColor: TAlphaColor;
    bLit: Boolean;
begin
    rRect := rMaxButtonRect;
    if rRect.IsEmpty then
        Exit;
    bLit := (eFMaxButton = mxMaximized) or ((eFMaxButton = mxOn) and (eFHotButton = pbMax));
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Fill.Kind := TBrushKind.Solid;
    if eFStyle in MFD_LOOK then
    begin
        if bLit then
        begin
            Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $26);
            Canvas.FillRect(RectF(rRect.Left - 3, rRect.Top - 3, rRect.Right + 3, rRect.Bottom + 3), 6, 6,
                AllCorners, dAOpacity);
            Canvas.Fill.Color := iMixColors($FF1A3A41, rFColors.iPrimary, 0.25);
            Canvas.FillRect(rRect, 4, 4, AllCorners, dAOpacity);
            Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $B0);
            Canvas.DrawRect(rRect, 4, 4, AllCorners, dAOpacity);
        end;
        dArrow := MAX_ARROW;
    end
    else
    begin
        if bLit then
            Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $4C)
        else
            Canvas.Fill.Color := iWithAlpha(rFColors.iPrimary, $1A);
        Canvas.FillRect(rRect, 3, 3, AllCorners, dAOpacity);
        Canvas.Stroke.Color := iWithAlpha(rFColors.iPrimary, $8C);
        Canvas.DrawRect(rRect, 3, 3, AllCorners, dAOpacity);
        dArrow := MAX_ARROW - 1;
    end;
    if bLit or not (eFStyle in MFD_LOOK) then
        iColor := rFColors.iPrimary
    else
        iColor := $FFA9BCC2;
    if eFMaxButton = mxOff then
        iColor := iWithAlpha($FF8D99A3, $70);
    dCX := rRect.CenterPoint.X;
    dCY := rRect.CenterPoint.Y;
    dHead := dArrow * 0.5;
    oPath := TPathData.Create;
    try
        if eFMaxButton = mxMaximized then
        begin
            // freccetta dal centro verso il basso a sinistra (-135 gradi)
            oPath.MoveTo(PointF(dCX, dCY));
            oPath.LineTo(PointF(dCX - dArrow, dCY + dArrow));
            oPath.MoveTo(PointF(dCX - dArrow + dHead + 0.6, dCY + dArrow));
            oPath.LineTo(PointF(dCX - dArrow, dCY + dArrow));
            oPath.LineTo(PointF(dCX - dArrow, dCY + dArrow - dHead - 0.6));
        end
        else
        begin
            // doppia freccia a 45 gradi: alto a destra e basso a sinistra
            oPath.MoveTo(PointF(dCX - dArrow, dCY + dArrow));
            oPath.LineTo(PointF(dCX + dArrow, dCY - dArrow));
            oPath.MoveTo(PointF(dCX + dArrow - dHead, dCY - dArrow));
            oPath.LineTo(PointF(dCX + dArrow, dCY - dArrow));
            oPath.LineTo(PointF(dCX + dArrow, dCY - dArrow + dHead));
            oPath.MoveTo(PointF(dCX - dArrow + dHead, dCY + dArrow));
            oPath.LineTo(PointF(dCX - dArrow, dCY + dArrow));
            oPath.LineTo(PointF(dCX - dArrow, dCY + dArrow - dHead));
        end;
        Canvas.Stroke.Color := iColor;
        Canvas.Stroke.Thickness := 1.5;
        Canvas.Stroke.Cap := TStrokeCap.Round;
        Canvas.Stroke.Join := TStrokeJoin.Round;
        Canvas.DrawPath(oPath, dAOpacity);
        Canvas.Stroke.Cap := TStrokeCap.Flat;
        Canvas.Stroke.Join := TStrokeJoin.Miter;
        Canvas.Stroke.Thickness := 1;
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintFlash
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Tingere lo schermo con il lampeggio d'allarme della pagina mostrata.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: chiede alla pagina intensita' e colore (dScreenFlash) e,
//** se l'intensita' non e' 0, riempie lo schermo (stile MFD) o il fondo del
//** pannello con quel colore, al massimo a MFD_FLASH_ALPHA, cosi' il
//** contenuto disegnato sopra resta leggibile.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintFlash(dAOpacity: Single);
var
    oPath: TPathData;
    oPage: TTelemetryWidget;
    iColor: TAlphaColor;
    dLevel: Single;
begin
    oPage := oActivePage;
    if oPage = nil then
        Exit;
    dLevel := oPage.dScreenFlash(iColor);
    if dLevel <= 0.001 then
        Exit;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iColor;
    if eFStyle = wsMfdArmored then
    begin
        oPath := oOctagonPath(rScreenRect, ARMOR_SCREEN_CHAMFER);
        try
            Canvas.FillPath(oPath, dAOpacity * MFD_FLASH_ALPHA * Min(dLevel, 1));
        finally
            oPath.Free;
        end;
    end
    else if eFStyle in MFD_LOOK then
        Canvas.FillRect(rScreenRect, 4, 4, AllCorners, dAOpacity * MFD_FLASH_ALPHA * Min(dLevel, 1))
    else
        // pannello: tutto il fondo (rScreenRect = rLayoutRect), nell'MFD doppio la sua meta'
        Canvas.FillRect(rScreenRect, 6, 6, AllCorners, dAOpacity * MFD_FLASH_ALPHA * Min(dLevel, 1));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintNoData
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare sopra l'MFD attenuato la scritta che spiega perche' non ci sono dati.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: un riquadro scuro con il bordo chiaro al centro
//** dell'area del contenuto, con la scritta della pagina (sNoDataTitle, es.
//** NESSUNA NAVE) e sotto, piu' piccola, la spiegazione (sNoDataHint, es.
//** SIEDITI AI COMANDI PER ATTIVARE); con il gioco nel menu principale
//** MENU PRINCIPALE e IN ATTESA DI ENTRARE IN GIOCO, mentre carica
//** CARICAMENTO e I DATI ARRIVANO A CARICAMENTO FINITO; con il menu del
//** gioco aperto (e i dati presenti) MENU DI GIOCO e I DATI RIPRENDONO ALLA
//** CHIUSURA. Il
//** riquadro e' largo quanto il testo piu' lungo, senza uscire dall'area del
//** contenuto; la scritta non segue l'attenuazione dell'MFD.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintNoData(dAOpacity: Single);
const
    TITLE_SIZE = 18;
    HINT_SIZE = 10;
    PAD_X = 20;
    BOX_H = 52;
var
    oPage: TTelemetryWidget;
    rContent, rBox, rEdge: TRectF;
    sTitle, sHint: string;
    dTitleW, dHintW, dBoxW, dCenterX, dCenterY: Single;
begin
    oPage := oActivePage;
    rContent := rContentRect;
    if (oPage = nil) or (rContent.Width < 40) or (rContent.Height < BOX_H) then
        Exit;
    if oPage.bGameOutOfWorld and (oPage.rFFrame.rGame.eState = gsLoading) then
    begin
        sTitle := sTr('widget.caricamento', 'CARICAMENTO');
        sHint := sTr('widget.caricamento.hint', 'I DATI ARRIVANO A CARICAMENTO FINITO');
    end
    else if oPage.bGameOutOfWorld then
    begin
        sTitle := sTr('widget.menuprincipale', 'MENU PRINCIPALE');
        sHint := sTr('widget.menuprincipale.hint', 'IN ATTESA DI ENTRARE IN GIOCO');
    end
    else if oPage.bGameMenuOpen and oPage.bHasData then
    begin
        sTitle := sTr('widget.menu', 'MENU DI GIOCO');
        sHint := sTr('widget.menu.hint', 'I DATI RIPRENDONO ALLA CHIUSURA');
    end
    else
    begin
        sTitle := oPage.sNoDataTitle;
        sHint := oPage.sNoDataHint;
    end;
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Style := [TFontStyle.fsBold];
    Canvas.Font.Size := TITLE_SIZE;
    dTitleW := Canvas.TextWidth(sTitle);
    Canvas.Font.Size := HINT_SIZE;
    dHintW := Canvas.TextWidth(sHint);
    dBoxW := Min(rContent.Width - 8, Max(dTitleW, dHintW) + 2 * PAD_X);
    dCenterX := rContent.CenterPoint.X;
    dCenterY := rContent.CenterPoint.Y;
    rBox := RectF(dCenterX - dBoxW / 2, dCenterY - BOX_H / 2, dCenterX + dBoxW / 2, dCenterY + BOX_H / 2);

    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iWithAlpha(iMixColors(rFColors.iPanelBack, TAlphaColors.Black, 0.6), $D8);
    Canvas.FillRect(rBox, 0, 0, [], dAOpacity);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := iWithAlpha(rFColors.iText, $73);
    rEdge := rBox;
    rEdge.Inflate(-0.5, -0.5);
    Canvas.DrawRect(rEdge, 0, 0, [], dAOpacity);

    Canvas.Fill.Color := rFColors.iText;
    Canvas.Font.Size := TITLE_SIZE;
    Canvas.FillText(RectF(rBox.Left + 4, rBox.Top + 4, rBox.Right - 4, rBox.Top + 30), sTitle, False,
        dAOpacity, [], TTextAlign.Center, TTextAlign.Center);
    Canvas.Fill.Color := iMixColors(rFColors.iDim, rFColors.iText, 0.55);
    Canvas.Font.Size := HINT_SIZE;
    Canvas.FillText(RectF(rBox.Left + 4, rBox.Top + 30, rBox.Right - 4, rBox.Bottom - 6), sHint, False,
        dAOpacity, [], TTextAlign.Center, TTextAlign.Center);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintEditFrame
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare, con il layout sbloccato, la cornice tratteggiata e le maniglie di
//**        ridimensionamento.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput: cornice tratteggiata nel colore
//** accento poco dentro il bordo, maniglie piene agli angoli e a meta' dei
//** lati (dove si afferra per ridimensionare).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintEditFrame(dAOpacity: Single);
var
    rRect, rDash: TRectF;
begin
    rRect := LocalRect;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := rFColors.iAccent;
    Canvas.Stroke.Dash := TStrokeDash.Dash;
    Canvas.Stroke.Thickness := 1;
    rDash := rRect;
    rDash.Inflate(-3, -3);
    Canvas.DrawRect(rDash, 4, 4, AllCorners, dAOpacity);
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := rFColors.iAccent;
    Canvas.FillRect(RectF(rRect.Left, rRect.Top, rRect.Left + 7, rRect.Top + 7), 0, 0, [], dAOpacity);
    Canvas.FillRect(RectF(rRect.Right - 7, rRect.Top, rRect.Right, rRect.Top + 7), 0, 0, [], dAOpacity);
    Canvas.FillRect(RectF(rRect.Left, rRect.Bottom - 7, rRect.Left + 7, rRect.Bottom), 0, 0, [], dAOpacity);
    Canvas.FillRect(RectF(rRect.Right - 7, rRect.Bottom - 7, rRect.Right, rRect.Bottom), 0, 0, [],
        dAOpacity);
    Canvas.FillRect(RectF(rRect.CenterPoint.X - 8, rRect.Top, rRect.CenterPoint.X + 8, rRect.Top + 4), 0, 0,
        [], dAOpacity);
    Canvas.FillRect(RectF(rRect.CenterPoint.X - 8, rRect.Bottom - 4, rRect.CenterPoint.X + 8, rRect.Bottom),
        0, 0, [], dAOpacity);
    Canvas.FillRect(RectF(rRect.Left, rRect.CenterPoint.Y - 8, rRect.Left + 4, rRect.CenterPoint.Y + 8), 0,
        0, [], dAOpacity);
    Canvas.FillRect(RectF(rRect.Right - 4, rRect.CenterPoint.Y - 8, rRect.Right, rRect.CenterPoint.Y + 8),
        0, 0, [], dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintOutline
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Disegnare l'MFD come solo contorno (durante spostamento o ridimensionamento): cornice
//**        tratteggiata nel colore accento, staffe agli angoli, nome e misure correnti al centro.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput; il nome e' il titolo della pagina
//** mostrata, con il numero di pagine se sono piu' di una. Nell'MFD che si
//** ridimensiona i lati afferrati sono pieni e piu' spessi (PaintGrabbedEdges).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintOutline;
const
    L = 18;
var
    rRect: TRectF;
    sName: string;
begin
    rRect := LocalRect;
    rRect.Inflate(-1, -1);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := rFColors.iAccent;
    Canvas.Stroke.Thickness := OUTLINE_W;
    Canvas.Stroke.Dash := TStrokeDash.Dash;
    Canvas.DrawRect(rRect, 6, 6, AllCorners, 1);
    if bFResizing then
        PaintGrabbedEdges;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.DrawLine(PointF(rRect.Left, rRect.Top), PointF(rRect.Left + L, rRect.Top), 1);
    Canvas.DrawLine(PointF(rRect.Left, rRect.Top), PointF(rRect.Left, rRect.Top + L), 1);
    Canvas.DrawLine(PointF(rRect.Right, rRect.Top), PointF(rRect.Right - L, rRect.Top), 1);
    Canvas.DrawLine(PointF(rRect.Right, rRect.Top), PointF(rRect.Right, rRect.Top + L), 1);
    Canvas.DrawLine(PointF(rRect.Left, rRect.Bottom), PointF(rRect.Left + L, rRect.Bottom), 1);
    Canvas.DrawLine(PointF(rRect.Left, rRect.Bottom), PointF(rRect.Left, rRect.Bottom - L), 1);
    Canvas.DrawLine(PointF(rRect.Right, rRect.Bottom), PointF(rRect.Right - L, rRect.Bottom), 1);
    Canvas.DrawLine(PointF(rRect.Right, rRect.Bottom), PointF(rRect.Right, rRect.Bottom - L), 1);

    sName := '';
    if bFDouble and bFVertical then
        sName := UpperCase(oFPages[0].sDisplayName) + '  ' + #$2195 + '  ' + UpperCase(oFPages[1].sDisplayName)
    else if bFDouble then
        sName := UpperCase(oFPages[0].sDisplayName) + '  ' + #$00B7 + '  ' + UpperCase(oFPages[1].sDisplayName)
    else if oActivePage <> nil then
        sName := UpperCase(oActivePage.sDisplayName);
    if bMulti then
        sName := sName + '  ' + #$00B7 + '  ' + sTrFmt('widget.pages', '%d PAGINE', [oFPages.Count]);
    Canvas.Font.Family := HOLO_FONT;
    Canvas.Font.Style := [TFontStyle.fsBold];
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := rFColors.iAccent;
    Canvas.Font.Size := 11;
    Canvas.FillText(RectF(rRect.Left, rRect.CenterPoint.Y - 26, rRect.Right, rRect.CenterPoint.Y - 4),
        sName, False, 1, [], TTextAlign.Center, TTextAlign.Center);
    Canvas.Font.Size := 13;
    Canvas.FillText(RectF(rRect.Left, rRect.CenterPoint.Y, rRect.Right, rRect.CenterPoint.Y + 24),
        Format('%d ' + #$00D7 + ' %d', [Round(Width), Round(Height)]),
        False, 1, [], TTextAlign.Center, TTextAlign.Center);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.PaintGrabbedEdges
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Evidenziare i lati afferrati durante il ridimensionamento.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: ogni lato in eFEdges e' una linea piena nel colore accento,
//** spessa OUTLINE_W + EDGE_GRAB_EXTRA pixel, disegnata tutta dentro l'MFD
//** (lungo il bordo) cosi' non viene tagliata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintGrabbedEdges;
var
    dThick, dHalf: Single;
begin
    dThick := OUTLINE_W + EDGE_GRAB_EXTRA;
    dHalf := dThick / 2;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Color := rFColors.iAccent;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := dThick;
    if reLeft in eFEdges then
        Canvas.DrawLine(PointF(dHalf, 0), PointF(dHalf, Height), 1);
    if reRight in eFEdges then
        Canvas.DrawLine(PointF(Width - dHalf, 0), PointF(Width - dHalf, Height), 1);
    if reTop in eFEdges then
        Canvas.DrawLine(PointF(0, dHalf), PointF(Width, dHalf), 1);
    if reBottom in eFEdges then
        Canvas.DrawLine(PointF(0, Height - dHalf), PointF(Width, Height - dHalf), 1);
    Canvas.Stroke.Thickness := OUTLINE_W;
end;

//** TMfdFrame: modifica del layout *************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetEditMode
//** Parametri di ingresso: bValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Entrare o uscire dalla modalita' di modifica del layout (layout sbloccato).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: interrompe un'eventuale operazione in corso (spostamento,
//** ridimensionamento o pressione di un tasto di pagina), nasconde le linee
//** guida, rimette il disegno normale e imposta il cursore.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetEditMode(const bValue: Boolean);
begin
    if bFEditMode = bValue then
        Exit;
    bFEditMode := bValue;
    if bFResizing or bFDragging then
    begin
        SetGroupOutline(False);
        HideGuides;
    end;
    bFResizing := False;
    bFDragging := False;
    eFDownButton := pbNone;
    aFGroup := nil;
    aFGroupStart := nil;
    aFFollowX := nil;
    aFFollowY := nil;
    if bValue then
        Cursor := crSizeAll
    else
        Cursor := crDefault;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.eEdgesAt
//** Parametri di ingresso: dAPosX, dAPosY: Single
//** Parametri di uscita: Result: TResizeEdges
//** Scopo: Lati della cornice sotto il punto (X, Y) in coordinate locali.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: un lato e' "afferrato" se il punto e' entro RESIZE_BORDER
//** pixel da esso; vicino a un angolo si afferrano due lati insieme.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.eEdgesAt(dAPosX, dAPosY: Single): TResizeEdges;
begin
    Result := [];
    if dAPosX < RESIZE_BORDER then
        Include(Result, reLeft)
    else if dAPosX > Width - RESIZE_BORDER then
        Include(Result, reRight);
    if dAPosY < RESIZE_BORDER then
        Include(Result, reTop)
    else if dAPosY > Height - RESIZE_BORDER then
        Include(Result, reBottom);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.UpdateCursor
//** Parametri di ingresso: dAPosX, dAPosY: Single
//** Parametri di uscita: nessuno
//** Scopo: Mostrare il cursore adatto al punto sotto il mouse.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: mano sui tasti di pagina e, con il layout bloccato, sui
//** comandi delle pagine; con il layout sbloccato frecce
//** di ridimensionamento sui bordi e croce di spostamento all'interno; con
//** il layout bloccato il cursore normale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.UpdateCursor(dAPosX, dAPosY: Single);
var
    eEdges: TResizeEdges;
    eCursor: TCursor;
    iPage, iCommand: Integer;
begin
    eEdges := [];
    if bFEditMode and (eButtonAt(dAPosX, dAPosY) <> pbMax) then
        eEdges := eEdgesAt(dAPosX, dAPosY);
    if (eEdges = []) and (eButtonAt(dAPosX, dAPosY) <> pbNone) then
        eCursor := crHandPoint
    else if not bFEditMode and bCommandAt(dAPosX, dAPosY, iPage, iCommand) then
        eCursor := crHandPoint
    else if not bFEditMode then
        eCursor := crDefault
    else if (eEdges = [reLeft, reTop]) or (eEdges = [reRight, reBottom]) then
        eCursor := crSizeNWSE
    else if (eEdges = [reRight, reTop]) or (eEdges = [reLeft, reBottom]) then
        eCursor := crSizeNESW
    else if (eEdges = [reLeft]) or (eEdges = [reRight]) then
        eCursor := crSizeWE
    else if (eEdges = [reTop]) or (eEdges = [reBottom]) then
        eCursor := crSizeNS
    else
        eCursor := crSizeAll;
    if Cursor <> eCursor then
        Cursor := eCursor;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetOutline
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Entrare o uscire dal disegno "solo contorno" usato durante spostamento e
//**        ridimensionamento.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetOutline(bAValue: Boolean);
begin
    bFOutline := bAValue;
    Repaint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SetGroupOutline
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Mostrare come solo contorno (o ripristinare) tutti gli MFD del gruppo che si sposta.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SetGroupOutline(bAValue: Boolean);
var
    oMember: TMfdFrame;
begin
    SetOutline(bAValue);
    for oMember in aFGroup do
        if oMember <> Self then
            oMember.SetOutline(bAValue);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.oGuides
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TWidgetGuides
//** Scopo: Linee guida condivise dagli MFD dello stesso contenitore (create alla prima richiesta).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.oGuides: TWidgetGuides;
var
    iChild: Integer;
begin
    Result := nil;
    if Parent = nil then
        Exit;
    for iChild := 0 to Parent.ChildrenCount - 1 do
        if Parent.Children[iChild] is TWidgetGuides then
            Exit(TWidgetGuides(Parent.Children[iChild]));
    Result := TWidgetGuides.Create(Parent);
    Result.Parent := Parent;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.HideGuides
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Nascondere le linee guida alla fine dell'operazione.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.HideGuides;
var
    oGuideLayer: TWidgetGuides;
begin
    oGuideLayer := oGuides;
    if oGuideLayer <> nil then
        oGuideLayer.Visible := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.aGroupOf
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TArray<TMfdFrame>
//** Scopo: Gruppo magnetico dell'MFD: lui e tutti gli MFD visibili collegati a lui per contatto.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: visita in ampiezza: parte da Self e aggiunge ogni MFD
//** visibile che tocca (bTouching) un MFD gia' nel gruppo, cosi' anche gli
//** MFD agganciati indirettamente (A tocca B, B tocca C) si muovono insieme.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.aGroupOf: TArray<TMfdFrame>;
var
    aOthers: TArray<TMfdFrame>;
    aTaken: TArray<Boolean>;
    iChild, iHead, iOther: Integer;
begin
    Result := [Self];
    if Parent = nil then
        Exit;
    aOthers := nil;
    for iChild := 0 to Parent.ChildrenCount - 1 do
        if (Parent.Children[iChild] is TMfdFrame) and (Parent.Children[iChild] <> Self) and
            TMfdFrame(Parent.Children[iChild]).Visible then
            aOthers := aOthers + [TMfdFrame(Parent.Children[iChild])];
    SetLength(aTaken, Length(aOthers));
    for iOther := 0 to High(aTaken) do
        aTaken[iOther] := False;
    iHead := 0;
    while iHead < Length(Result) do
    begin
        for iOther := 0 to High(aOthers) do
            if not aTaken[iOther] and bTouching(rBoundsOf(Result[iHead]), rBoundsOf(aOthers[iOther])) then
            begin
                aTaken[iOther] := True;
                Result := Result + [aOthers[iOther]];
            end;
        Inc(iHead);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.bInGroup
//** Parametri di ingresso: oAFrame: TMfdFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: Verificare se oAFrame fa parte del gruppo che si sta spostando (Self compreso).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bInGroup(oAFrame: TMfdFrame): Boolean;
var
    oMember: TMfdFrame;
begin
    if oAFrame = Self then
        Exit(True);
    for oMember in aFGroup do
        if oMember = oAFrame then
            Exit(True);
    Result := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.MagnetSnap
//** Parametri di ingresso: dADeltaX, dADeltaY: Single (var)
//** Parametri di uscita: dADeltaX, dADeltaY: Single (var); bASnapX, bASnapY: Boolean
//** Scopo: Correggere lo spostamento del gruppo perche' un suo lato si attacchi al lato opposto di un
//**        altro MFD vicino (aggancio magnetico).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: per ogni MFD del gruppo (nella posizione di arrivo) e
//** ogni altro MFD visibile fuori dal gruppo: se i due si sovrappongono in
//** verticale si prova ad attaccare destro-sinistro o sinistro-destro, se si
//** sovrappongono in orizzontale inferiore-superiore o superiore-inferiore.
//** Poi i bordi degli schermi (aGScreens): con lo schermo sovrapposto in
//** verticale il lato sinistro va sul suo bordo sinistro e il destro sul
//** destro, con lo schermo sovrapposto in orizzontale il lato superiore va
//** sul bordo superiore e l'inferiore sull'inferiore, cosi' l'MFD resta
//** dentro lo schermo. Vince, per ciascun asse, la correzione piu' piccola
//** entro MAGNET_DIST.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MagnetSnap(var dADeltaX, dADeltaY: Single; out bASnapX, bASnapY: Boolean);
var
    iMember, iChild: Integer;
    oOther: TMfdFrame;
    rMine, rTheirs, rScreen: TRectF;
    dBestX, dBestY: Single;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Try1
    //** Parametri di ingresso: dAValue, dATarget: Single; dABest: Single (var)
    //** Parametri di uscita: dABest: Single (var)
    //** Scopo: Tenere in dABest la correzione (con segno) piu' piccola entro MAGNET_DIST.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Try1(dAValue, dATarget: Single; var dABest: Single);
    begin
        if (Abs(dATarget - dAValue) <= MAGNET_DIST) and (Abs(dATarget - dAValue) < Abs(dABest)) then
            dABest := dATarget - dAValue;
    end;

begin
    bASnapX := False;
    bASnapY := False;
    if Parent = nil then
        Exit;
    dBestX := MAGNET_DIST + 1;
    dBestY := MAGNET_DIST + 1;
    for iMember := 0 to High(aFGroup) do
    begin
        rMine := RectF(aFGroupStart[iMember].X, aFGroupStart[iMember].Y,
            aFGroupStart[iMember].X + aFGroup[iMember].Width,
            aFGroupStart[iMember].Y + aFGroup[iMember].Height);
        rMine.Offset(dADeltaX, dADeltaY);
        for iChild := 0 to Parent.ChildrenCount - 1 do
        begin
            if not (Parent.Children[iChild] is TMfdFrame) then
                Continue;
            oOther := TMfdFrame(Parent.Children[iChild]);
            if not oOther.Visible or bInGroup(oOther) then
                Continue;
            rTheirs := rBoundsOf(oOther);
            if (rMine.Top < rTheirs.Bottom) and (rTheirs.Top < rMine.Bottom) then
            begin
                Try1(rMine.Right, rTheirs.Left, dBestX);
                Try1(rMine.Left, rTheirs.Right, dBestX);
            end;
            if (rMine.Left < rTheirs.Right) and (rTheirs.Left < rMine.Right) then
            begin
                Try1(rMine.Bottom, rTheirs.Top, dBestY);
                Try1(rMine.Top, rTheirs.Bottom, dBestY);
            end;
        end;
        // bordi degli schermi: l'MFD si appoggia al bordo restando dentro lo schermo
        for rScreen in aGScreens do
        begin
            if (rMine.Top < rScreen.Bottom) and (rScreen.Top < rMine.Bottom) then
            begin
                Try1(rMine.Left, rScreen.Left, dBestX);
                Try1(rMine.Right, rScreen.Right, dBestX);
            end;
            if (rMine.Left < rScreen.Right) and (rScreen.Left < rMine.Right) then
            begin
                Try1(rMine.Top, rScreen.Top, dBestY);
                Try1(rMine.Bottom, rScreen.Bottom, dBestY);
            end;
        end;
    end;
    if Abs(dBestX) <= MAGNET_DIST then
    begin
        dADeltaX := dADeltaX + dBestX;
        bASnapX := True;
    end;
    if Abs(dBestY) <= MAGNET_DIST then
    begin
        dADeltaY := dADeltaY + dBestY;
        bASnapY := True;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.aSideGroup
//** Parametri di ingresso: eAEdge: TResizeEdge
//** Parametri di uscita: Result: TArray<TMfdFrame>
//** Scopo: MFD agganciati al lato eAEdge dell'MFD, piu' quelli collegati a loro.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: parte dagli MFD visibili che toccano proprio quel lato
//** (lati coincidenti entro TOUCH_EPS e sovrapposti nell'altra direzione) e
//** aggiunge, per contatto, quelli collegati a loro senza passare da Self.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.aSideGroup(eAEdge: TResizeEdge): TArray<TMfdFrame>;
var
    aOthers: TArray<TMfdFrame>;
    aTaken: TArray<Boolean>;
    rMine, rTheirs: TRectF;
    iChild, iHead, iOther: Integer;
    bSeed: Boolean;
begin
    Result := nil;
    if Parent = nil then
        Exit;
    aOthers := nil;
    for iChild := 0 to Parent.ChildrenCount - 1 do
        if (Parent.Children[iChild] is TMfdFrame) and (Parent.Children[iChild] <> Self) and
            TMfdFrame(Parent.Children[iChild]).Visible then
            aOthers := aOthers + [TMfdFrame(Parent.Children[iChild])];
    SetLength(aTaken, Length(aOthers));
    rMine := rBoundsOf(Self);
    for iOther := 0 to High(aOthers) do
    begin
        rTheirs := rBoundsOf(aOthers[iOther]);
        case eAEdge of
            reLeft:
                bSeed := (Abs(rTheirs.Right - rMine.Left) <= TOUCH_EPS) and
                    (rMine.Top < rTheirs.Bottom - TOUCH_EPS) and (rTheirs.Top < rMine.Bottom - TOUCH_EPS);
            reRight:
                bSeed := (Abs(rTheirs.Left - rMine.Right) <= TOUCH_EPS) and
                    (rMine.Top < rTheirs.Bottom - TOUCH_EPS) and (rTheirs.Top < rMine.Bottom - TOUCH_EPS);
            reTop:
                bSeed := (Abs(rTheirs.Bottom - rMine.Top) <= TOUCH_EPS) and
                    (rMine.Left < rTheirs.Right - TOUCH_EPS) and (rTheirs.Left < rMine.Right - TOUCH_EPS);
        else
            bSeed := (Abs(rTheirs.Top - rMine.Bottom) <= TOUCH_EPS) and
                (rMine.Left < rTheirs.Right - TOUCH_EPS) and (rTheirs.Left < rMine.Right - TOUCH_EPS);
        end;
        aTaken[iOther] := bSeed;
        if bSeed then
            Result := Result + [aOthers[iOther]];
    end;
    iHead := 0;
    while iHead < Length(Result) do
    begin
        for iOther := 0 to High(aOthers) do
            if not aTaken[iOther] and bTouching(rBoundsOf(Result[iHead]), rBoundsOf(aOthers[iOther])) then
            begin
                aTaken[iOther] := True;
                Result := Result + [aOthers[iOther]];
            end;
        Inc(iHead);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.StartResizeGroup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Preparare gli MFD che seguono il ridimensionamento (lati afferrati in eFEdges).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: aFGroup[0] e' Self; per ogni lato afferrato aggiunge gli
//** MFD di aSideGroup e segna in aFFollowX / aFFollowY quale lato seguono.
//** Un MFD collegato a due lati opposti (gruppo ad anello) non si sposta su
//** quell'asse (valore 3).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.StartResizeGroup;
var
    eEdge: TResizeEdge;
    oMember: TMfdFrame;
    iMember, iFound, iSide: Integer;
begin
    aFGroup := [Self];
    aFGroupStart := [Position.Point];
    aFFollowX := [0];
    aFFollowY := [0];
    for eEdge in eFEdges do
        for oMember in aSideGroup(eEdge) do
        begin
            iFound := -1;
            for iMember := 0 to High(aFGroup) do
                if aFGroup[iMember] = oMember then
                    iFound := iMember;
            if iFound < 0 then
            begin
                aFGroup := aFGroup + [oMember];
                aFGroupStart := aFGroupStart + [oMember.Position.Point];
                aFFollowX := aFFollowX + [0];
                aFFollowY := aFFollowY + [0];
                iFound := High(aFGroup);
            end;
            if eEdge in [reLeft, reTop] then
                iSide := 1
            else
                iSide := 2;
            if eEdge in [reLeft, reRight] then
            begin
                if (aFFollowX[iFound] <> 0) and (aFFollowX[iFound] <> iSide) then
                    aFFollowX[iFound] := 3
                else
                    aFFollowX[iFound] := iSide;
            end
            else if (aFFollowY[iFound] <> 0) and (aFFollowY[iFound] <> iSide) then
                aFFollowY[iFound] := 3
            else
                aFFollowY[iFound] := iSide;
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.MoveResizeGroup
//** Parametri di ingresso: rARect: TRectF
//** Parametri di uscita: nessuno
//** Scopo: Spostare gli MFD agganciati in base alla nuova cornice rARect dell'MFD ridimensionato.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: ogni MFD segue di quanto si e' spostato il suo lato
//** (sinistro/destro in X, superiore/inferiore in Y) rispetto a rFStartRect.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MoveResizeGroup(const rARect: TRectF);
var
    iMember: Integer;
    dDeltaX, dDeltaY: Single;
begin
    for iMember := 1 to High(aFGroup) do
    begin
        case aFFollowX[iMember] of
            1: dDeltaX := rARect.Left - rFStartRect.Left;
            2: dDeltaX := rARect.Right - rFStartRect.Right;
        else
            dDeltaX := 0;
        end;
        case aFFollowY[iMember] of
            1: dDeltaY := rARect.Top - rFStartRect.Top;
            2: dDeltaY := rARect.Bottom - rFStartRect.Bottom;
        else
            dDeltaY := 0;
        end;
        aFGroup[iMember].Position.Point := aFGroupStart[iMember] + PointF(dDeltaX, dDeltaY);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SnapResize
//** Parametri di ingresso: rARect: TRectF (var)
//** Parametri di uscita: rARect: TRectF (var)
//** Scopo: Agganciare i lati che si stanno ridimensionando ai lati degli altri MFD visibili.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: il lato verticale afferrato (sinistro o destro) si
//** aggancia al lato sinistro o destro piu' vicino di un altro MFD, quello
//** orizzontale al lato superiore o inferiore, entro SNAP_DIST pixel; non
//** contano gli MFD del gruppo (Self e quelli che lo seguono). Si agganciano
//** anche ai bordi degli schermi (aGScreens) sovrapposti all'MFD nell'altra
//** direzione. L'aggancio non riduce l'MFD sotto la misura minima. Aggiorna
//** bFSnapX / bFSnapY.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SnapResize(var rARect: TRectF);
var
    iChild: Integer;
    oOther: TMfdFrame;
    rTheirs, rScreen: TRectF;
    dEdgeX, dEdgeY, dBestX, dBestY: Single;
    bMoveX, bMoveY: Boolean;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Try1
    //** Parametri di ingresso: dAValue, dATarget: Single; dABest: Single (var)
    //** Parametri di uscita: dABest: Single (var)
    //** Scopo: Tenere in dABest la distanza (con segno) dal bersaglio piu' vicino entro SNAP_DIST.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Try1(dAValue, dATarget: Single; var dABest: Single);
    begin
        if (Abs(dATarget - dAValue) <= SNAP_DIST) and (Abs(dATarget - dAValue) < Abs(dABest)) then
            dABest := dATarget - dAValue;
    end;

begin
    bFSnapX := False;
    bFSnapY := False;
    if Parent = nil then
        Exit;
    bMoveX := eFEdges * [reLeft, reRight] <> [];
    bMoveY := eFEdges * [reTop, reBottom] <> [];
    if reLeft in eFEdges then
        dEdgeX := rARect.Left
    else
        dEdgeX := rARect.Right;
    if reTop in eFEdges then
        dEdgeY := rARect.Top
    else
        dEdgeY := rARect.Bottom;
    dBestX := SNAP_DIST + 1;
    dBestY := SNAP_DIST + 1;
    for iChild := 0 to Parent.ChildrenCount - 1 do
    begin
        if not (Parent.Children[iChild] is TMfdFrame) then
            Continue;
        oOther := TMfdFrame(Parent.Children[iChild]);
        if bInGroup(oOther) or not oOther.Visible then
            Continue;
        rTheirs := rBoundsOf(oOther);
        if bMoveX then
        begin
            Try1(dEdgeX, rTheirs.Left, dBestX);
            Try1(dEdgeX, rTheirs.Right, dBestX);
        end;
        if bMoveY then
        begin
            Try1(dEdgeY, rTheirs.Top, dBestY);
            Try1(dEdgeY, rTheirs.Bottom, dBestY);
        end;
    end;
    for rScreen in aGScreens do
    begin
        if bMoveX and (rARect.Top < rScreen.Bottom) and (rScreen.Top < rARect.Bottom) then
        begin
            Try1(dEdgeX, rScreen.Left, dBestX);
            Try1(dEdgeX, rScreen.Right, dBestX);
        end;
        if bMoveY and (rARect.Left < rScreen.Right) and (rScreen.Left < rARect.Right) then
        begin
            Try1(dEdgeY, rScreen.Top, dBestY);
            Try1(dEdgeY, rScreen.Bottom, dBestY);
        end;
    end;
    if Abs(dBestX) <= SNAP_DIST then
        if reLeft in eFEdges then
        begin
            if rARect.Right - (rARect.Left + dBestX) >= MFD_SIZE_MIN then
            begin
                rARect.Left := rARect.Left + dBestX;
                bFSnapX := True;
            end;
        end
        else if rARect.Right + dBestX - rARect.Left >= MFD_SIZE_MIN then
        begin
            rARect.Right := rARect.Right + dBestX;
            bFSnapX := True;
        end;
    if Abs(dBestY) <= SNAP_DIST then
        if reTop in eFEdges then
        begin
            if rARect.Bottom - (rARect.Top + dBestY) >= MFD_SIZE_MIN then
            begin
                rARect.Top := rARect.Top + dBestY;
                bFSnapY := True;
            end;
        end
        else if rARect.Bottom + dBestY - rARect.Top >= MFD_SIZE_MIN then
        begin
            rARect.Bottom := rARect.Bottom + dBestY;
            bFSnapY := True;
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.ShowResizeGuides
//** Parametri di ingresso: rARect: TRectF
//** Parametri di uscita: nessuno
//** Scopo: Mostrare le linee guida sui lati che si stanno ridimensionando.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: linea verticale sul lato sinistro o destro afferrato,
//** orizzontale sul lato superiore o inferiore; piene se agganciate
//** (bFSnapX / bFSnapY). Vale anche per un MFD che fa parte di un gruppo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.ShowResizeGuides(const rARect: TRectF);
var
    rCorner: TPointF;
    oGuideLayer: TWidgetGuides;
begin
    if reLeft in eFEdges then
        rCorner.X := rARect.Left
    else
        rCorner.X := rARect.Right;
    if reTop in eFEdges then
        rCorner.Y := rARect.Top
    else
        rCorner.Y := rARect.Bottom;
    oGuideLayer := oGuides;
    if oGuideLayer <> nil then
        oGuideLayer.ShowAt(rCorner, bFSnapX, bFSnapY, eFEdges * [reLeft, reRight] <> [],
            eFEdges * [reTop, reBottom] <> []);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.SnapPosition
//** Parametri di ingresso: dALeft, dATop: Single (var)
//** Parametri di uscita: dALeft, dATop: Single (var)
//** Scopo: Agganciare le linee guida dell'MFD trascinato ai lati degli altri MFD visibili.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: la linea verticale (lato sinistro, dALeft) si aggancia al
//** lato sinistro o destro piu' vicino di un altro MFD, quella orizzontale
//** (lato inferiore, dATop + Height) al lato superiore o inferiore piu' vicino,
//** se distano al massimo SNAP_DIST pixel; le due linee sono indipendenti.
//** Gli MFD del gruppo che si sposta (bInGroup) non contano. Aggiorna
//** bFSnapX / bFSnapY.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SnapPosition(var dALeft, dATop: Single);
var
    iChild: Integer;
    oOther: TMfdFrame;
    dBestX, dBestY, dBottom: Single;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Try1
    //** Parametri di ingresso: dAValue, dATarget: Single; dABest: Single (var)
    //** Parametri di uscita: dABest: Single (var)
    //** Scopo: Tenere in dABest la distanza (con segno) dal bersaglio piu' vicino entro SNAP_DIST.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Try1(dAValue, dATarget: Single; var dABest: Single);
    begin
        if (Abs(dATarget - dAValue) <= SNAP_DIST) and (Abs(dATarget - dAValue) < Abs(dABest)) then
            dABest := dATarget - dAValue;
    end;

begin
    bFSnapX := False;
    bFSnapY := False;
    if Parent = nil then
        Exit;
    dBestX := SNAP_DIST + 1;
    dBestY := SNAP_DIST + 1;
    dBottom := dATop + Height;
    for iChild := 0 to Parent.ChildrenCount - 1 do
    begin
        if not (Parent.Children[iChild] is TMfdFrame) then
            Continue;
        oOther := TMfdFrame(Parent.Children[iChild]);
        if bInGroup(oOther) or not oOther.Visible then
            Continue;
        Try1(dALeft, oOther.Position.X, dBestX);
        Try1(dALeft, oOther.Position.X + oOther.Width, dBestX);
        Try1(dBottom, oOther.Position.Y, dBestY);
        Try1(dBottom, oOther.Position.Y + oOther.Height, dBestY);
    end;
    if Abs(dBestX) <= SNAP_DIST then
    begin
        dALeft := dALeft + dBestX;
        bFSnapX := True;
    end;
    if Abs(dBestY) <= SNAP_DIST then
    begin
        dATop := dATop + dBestY;
        bFSnapY := True;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.StartDrag
//** Parametri di ingresso: rAMouse: TPointF; bAAlone: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Iniziare lo spostamento dell'MFD (e del suo gruppo magnetico).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: rAMouse e' il punto di presa in coordinate assolute.
//** Con bAAlone (Ctrl premuto) si sposta solo questo MFD, che si stacca dal
//** gruppo; altrimenti tutto il gruppo (aGroupOf). Gli MFD coinvolti
//** diventano un contorno e compaiono le linee guida verdi dall'angolo
//** inferiore sinistro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.StartDrag(const rAMouse: TPointF; bAAlone: Boolean);
var
    iMember: Integer;
    oGuideLayer: TWidgetGuides;
begin
    BringToFront;
    rFStartRect := rBoundsOf(Self);
    bFDragging := True;
    rFDragMouse := rAMouse;
    bFSnapX := False;
    bFSnapY := False;
    if bAAlone then
        aFGroup := [Self]
    else
        aFGroup := aGroupOf;
    SetLength(aFGroupStart, Length(aFGroup));
    for iMember := 0 to High(aFGroup) do
        aFGroupStart[iMember] := aFGroup[iMember].Position.Point;
    oGuideLayer := oGuides;
    if oGuideLayer <> nil then
        oGuideLayer.ShowAt(PointF(Position.X, Position.Y + Height), False, False);
    SetGroupOutline(True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.StartResize
//** Parametri di ingresso: rAMouse: TPointF; bAAlone: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Iniziare il ridimensionamento dai lati afferrati (eFEdges).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: memorizza il rettangolo iniziale e il punto del mouse in
//** coordinate assolute (l'MFD si sposta mentre lo si allarga a sinistra o
//** in alto); gli MFD agganciati ai lati afferrati lo seguono
//** (StartResizeGroup), con bAAlone (Ctrl premuto) no.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.StartResize(const rAMouse: TPointF; bAAlone: Boolean);
begin
    BringToFront;
    rFStartRect := rBoundsOf(Self);
    bFResizing := True;
    rFResizeMouse := rAMouse;
    if bAAlone then
    begin
        aFGroup := [Self];
        aFGroupStart := [Position.Point];
        aFFollowX := [0];
        aFFollowY := [0];
    end
    else
        StartResizeGroup;
    bFSnapX := False;
    bFSnapY := False;
    ShowResizeGuides(rFStartRect);
    SetGroupOutline(True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.MouseDown
//** Parametri di ingresso: Button: TMouseButton; Shift: TShiftState; X, Y: Single
//** Parametri di uscita: nessuno
//** Scopo: Premere un tasto di pagina oppure, con il layout sbloccato, iniziare spostamento o
//**        ridimensionamento (tasto sinistro).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con il layout bloccato, sopra un comando di una pagina il
//** comando si preme: parte al rilascio sopra lo stesso comando (MouseUp).
//** Sopra un tasto di pagina (e non sul bordo che ridimensiona; il tasto
//** "tutto schermo", vicino al bordo destro, vince sul bordo) il tasto si
//** preme: il cambio pagina (o il tutto schermo, anche da sbloccato)
//** avviene al rilascio, mentre con il layout sbloccato un trascinamento
//** oltre NAV_DRAG_START pixel diventa uno spostamento (MouseMove). Con il layout sbloccato, altrove: sul bordo
//** inizia il ridimensionamento, all'interno lo spostamento. Ctrl = solo
//** questo MFD, senza il suo gruppo magnetico.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
    eButton: TPageButton;
    iPage, iCommand: Integer;
begin
    inherited;
    if Button <> TMouseButton.mbLeft then
        Exit;
    iFDownPage := -1;
    iFDownCommand := -1;
    if not bFEditMode and bCommandAt(X, Y, iPage, iCommand) then
    begin
        iFDownPage := iPage;
        iFDownCommand := iCommand;
        Exit;
    end;
    eButton := eButtonAt(X, Y);
    // il tasto "tutto schermo" e' vicino al bordo destro: da sbloccato vince sul ridimensionamento
    if bFEditMode and (eButton <> pbMax) then
        eFEdges := eEdgesAt(X, Y)
    else
        eFEdges := [];
    if (eButton <> pbNone) and (eFEdges = []) then
    begin
        eFDownButton := eButton;
        rFDownMouse := LocalToAbsolute(PointF(X, Y));
        bFDownCtrl := ssCtrl in Shift;
        Repaint;
        Exit;
    end;
    if not bFEditMode then
        Exit;
    if eFEdges <> [] then
        StartResize(LocalToAbsolute(PointF(X, Y)), ssCtrl in Shift)
    else
        StartDrag(LocalToAbsolute(PointF(X, Y)), ssCtrl in Shift);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.MouseMove
//** Parametri di ingresso: Shift: TShiftState; X, Y: Single
//** Parametri di uscita: nessuno
//** Scopo: Spostare o ridimensionare il contorno seguendo il mouse.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento:
//**  - tasto di pagina premuto: con il layout sbloccato, oltre
//**    NAV_DRAG_START pixel dal punto di pressione la pressione diventa uno
//**    spostamento che parte da quel punto;
//**  - ridimensionamento: lo spostamento del mouse (coordinate assolute)
//**    viene applicato ai soli lati afferrati, rispettando la misura minima;
//**    i lati si agganciano a quelli degli altri MFD (SnapResize) con le
//**    linee guida verdi e gli MFD agganciati seguono il lato;
//**  - spostamento: prima l'aggancio magnetico del gruppo (MagnetSnap), poi
//**    le linee guida (SnapPosition) sugli assi rimasti liberi; tutti gli MFD
//**    del gruppo si spostano della stessa quantita';
//**  - senza operazioni in corso aggiorna il cursore.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MouseMove(Shift: TShiftState; X, Y: Single);
var
    rDelta: TPointF;
    rRect: TRectF;
    dNewX, dNewY, dDeltaX, dDeltaY: Single;
    bMagnetX, bMagnetY: Boolean;
    iMember: Integer;
    oGuideLayer: TWidgetGuides;
begin
    inherited;
    if eFDownButton <> pbNone then
    begin
        if not bFEditMode or (LocalToAbsolute(PointF(X, Y)).Distance(rFDownMouse) <= NAV_DRAG_START) then
            Exit;
        eFDownButton := pbNone;
        StartDrag(rFDownMouse, bFDownCtrl);
    end;
    if bFResizing then
    begin
        rDelta := LocalToAbsolute(PointF(X, Y)) - rFResizeMouse;
        rRect := rFStartRect;
        if reLeft in eFEdges then
            rRect.Left := Min(rRect.Left + rDelta.X, rRect.Right - MFD_SIZE_MIN);
        if reRight in eFEdges then
            rRect.Right := Max(rRect.Right + rDelta.X, rRect.Left + MFD_SIZE_MIN);
        if reTop in eFEdges then
            rRect.Top := Min(rRect.Top + rDelta.Y, rRect.Bottom - MFD_SIZE_MIN);
        if reBottom in eFEdges then
            rRect.Bottom := Max(rRect.Bottom + rDelta.Y, rRect.Top + MFD_SIZE_MIN);
        SnapResize(rRect);
        SetBounds(rRect.Left, rRect.Top, rRect.Width, rRect.Height);
        MoveResizeGroup(rRect);
        ShowResizeGuides(rRect);
        Repaint;
    end
    else if bFDragging then
    begin
        rDelta := LocalToAbsolute(PointF(X, Y)) - rFDragMouse;
        // prima l'aggancio magnetico del gruppo, poi le linee guida sugli assi rimasti liberi
        dDeltaX := rDelta.X;
        dDeltaY := rDelta.Y;
        MagnetSnap(dDeltaX, dDeltaY, bMagnetX, bMagnetY);
        dNewX := rFStartRect.Left + dDeltaX;
        dNewY := rFStartRect.Top + dDeltaY;
        SnapPosition(dNewX, dNewY);
        if bMagnetX then
        begin
            dNewX := rFStartRect.Left + dDeltaX;
            bFSnapX := True;
        end;
        if bMagnetY then
        begin
            dNewY := rFStartRect.Top + dDeltaY;
            bFSnapY := True;
        end;
        for iMember := 0 to High(aFGroup) do
            aFGroup[iMember].Position.Point := aFGroupStart[iMember] +
                PointF(dNewX - rFStartRect.Left, dNewY - rFStartRect.Top);
        oGuideLayer := oGuides;
        if oGuideLayer <> nil then
            oGuideLayer.ShowAt(PointF(dNewX, dNewY + Height), bFSnapX, bFSnapY);
    end
    else
        UpdateCursor(X, Y);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.MouseUp
//** Parametri di ingresso: Button: TMouseButton; Shift: TShiftState; X, Y: Single
//** Parametri di uscita: nessuno
//** Scopo: Cambiare pagina (rilascio su un tasto di pagina) oppure terminare spostamento o
//**        ridimensionamento.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: un comando rilasciato sopra se stesso parte (la pagina lo
//** invia al gioco, ExecuteCommand). Un tasto di pagina rilasciato sopra se stesso cambia
//** pagina (StepPage). Per spostamento e ridimensionamento: nasconde le linee
//** guida e allinea posizione (e dimensioni) a una griglia di 4 pixel, tranne
//** le coordinate agganciate a un altro MFD che restano esatte; lo stesso
//** arrotondamento vale per tutto il gruppo, che resta attaccato. Poi rimette
//** il disegno normale e, se qualcosa e' cambiato, avvisa la finestra
//** principale una volta (mOnMoved o mOnResized). Un semplice click senza
//** movimento non cambia nulla.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
    eButton: TPageButton;
    bWasResize, bChanged: Boolean;
    dNewX, dNewY, dNewW, dNewH: Single;
    rShift: TPointF;
    oMember: TMfdFrame;
    iPage, iCommand: Integer;
begin
    inherited;
    if iFDownCommand >= 0 then
    begin
        if bCommandAt(X, Y, iPage, iCommand) and (iPage = iFDownPage) and (iCommand = iFDownCommand) then
            oFPages[iPage].ExecuteCommand(iCommand);
        iFDownPage := -1;
        iFDownCommand := -1;
        Repaint;
        Exit;
    end;
    if eFDownButton <> pbNone then
    begin
        eButton := eFDownButton;
        eFDownButton := pbNone;
        if (eButton = pbMax) and (eButtonAt(X, Y) = eButton) then
        begin
            Repaint;
            DoMaximize;
            Exit;
        end;
        if eButtonAt(X, Y) = eButton then
        begin
            if eButton = pbPrev then
                StepPage(-1)
            else
                StepPage(1);
        end;
        Repaint;
        Exit;
    end;
    if not (bFResizing or bFDragging) then
        Exit;
    bWasResize := bFResizing;
    bFResizing := False;
    bFDragging := False;
    HideGuides;
    if bWasResize then
    begin
        // la griglia di 4 px non vale sull'asse agganciato a un altro MFD
        if bFSnapX then
        begin
            dNewX := Round(Position.X);
            dNewW := Round(Position.X + Width) - dNewX;
        end
        else
        begin
            dNewX := Round(Position.X / 4) * 4;
            dNewW := Max(MFD_SIZE_MIN, Round(Width / 4) * 4);
        end;
        if bFSnapY then
        begin
            dNewY := Round(Position.Y);
            dNewH := Round(Position.Y + Height) - dNewY;
        end
        else
        begin
            dNewY := Round(Position.Y / 4) * 4;
            dNewH := Max(MFD_SIZE_MIN, Round(Height / 4) * 4);
        end;
        SetBounds(dNewX, dNewY, dNewW, dNewH);
        // gli MFD agganciati restano attaccati anche dopo l'arrotondamento alla griglia
        if Length(aFGroup) > 0 then
            MoveResizeGroup(rBoundsOf(Self));
    end
    else
    begin
        // la griglia di 4 px vale solo per le coordinate non agganciate a un altro MFD
        if bFSnapX then
            dNewX := Round(Position.X)
        else
            dNewX := Round(Position.X / 4) * 4;
        if bFSnapY then
            dNewY := Round(Position.Y)
        else
            dNewY := Round(Position.Y / 4) * 4;
        rShift := PointF(dNewX - Position.X, dNewY - Position.Y);
        for oMember in aFGroup do
            oMember.Position.Point := oMember.Position.Point + rShift;
        if Length(aFGroup) = 0 then
            Position.Point := PointF(dNewX, dNewY);
    end;
    bChanged := rBoundsOf(Self) <> rFStartRect;
    SetGroupOutline(False);
    aFGroup := nil;
    aFGroupStart := nil;
    aFFollowX := nil;
    aFFollowY := nil;
    if not bChanged then
        Exit;
    if bWasResize then
    begin
        if Assigned(mFOnResized) then
            mFOnResized(Self);
    end
    else if Assigned(mFOnMoved) then
        mFOnMoved(Self);
end;

//** TMfdHost ***********************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.Create
//** Parametri di ingresso: oAParent: TFmxObject
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare il contenitore (vuoto) degli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: la lista e' proprietaria degli MFD (OwnsObjects): li
//** libera quando vengono tolti o quando il contenitore viene distrutto. Gli
//** MFD sono creati senza Owner, quindi nessun altro li libera; il
//** contenitore va distrutto prima del controllo oAParent.
//***********************************************************************************************************
//***********************************************************************************************************
constructor TMfdHost.Create(oAParent: TFmxObject);
begin
    inherited Create;
    oFParent := oAParent;
    oFFrames := TObjectList<TMfdFrame>.Create(True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.Destroy
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare tutti gli MFD, le loro pagine, le linee guida e la lista.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
destructor TMfdHost.Destroy;
begin
    Clear;
    FreeAndNil(oFFrames);
    inherited;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.Clear
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare tutti gli MFD creati a runtime e tutto cio' che e' stato creato per loro.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: la lista e' proprietaria degli MFD (OwnsObjects), quindi
//** Clear libera ogni MFD; ogni MFD libera a sua volta le sue pagine (la sua
//** lista delle pagine ne e' proprietaria) e si toglie dal contenitore.
//** Vengono liberate anche le linee guida dello spostamento (TWidgetGuides),
//** che il primo MFD trascinato crea dentro il contenitore: quando l'elenco
//** viene ricreato, o resta vuoto, nel contenitore non rimane nessun oggetto
//** creato per gli MFD. La lista resta, vuota, pronta per Rebuild.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdHost.Clear;
var
    iChild: Integer;
begin
    if oFFrames <> nil then
        oFFrames.Clear;
    if oFParent = nil then
        Exit;
    for iChild := oFParent.ChildrenCount - 1 downto 0 do
        if oFParent.Children[iChild] is TWidgetGuides then
            oFParent.Children[iChild].Free;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.Rebuild
//** Parametri di ingresso: oAConfig: TAppConfig; rAColors: TSkinColors
//** Parametri di uscita: nessuno
//** Scopo: Ricreare tutti gli MFD, con le loro pagine, dall'elenco della configurazione.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: libera gli MFD attuali e crea quelli dell'elenco nello
//** stesso ordine: per ognuno le pagine (una pagina di una classe non
//** registrata viene saltata ma resta nella configurazione; un MFD senza
//** pagine valide non viene creato), formato (rettangolare = MFD doppio,
//** solo con due pagine valide), visibilita', stile della
//** configurazione, dimensioni (quelle salvate oppure automatiche), colori,
//** pagina mostrata, modalita' di modifica ed eventi. iIndex ricorda la
//** posizione nell'elenco. Gli MFD nascono nascosti: li mostra il primo
//** Tick; la posizione la decide la disposizione della finestra principale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdHost.Rebuild(oAConfig: TAppConfig; const rAColors: TSkinColors);
var
    iMfd: Integer;
    rEntry: TMfdEntry;
    oFrame: TMfdFrame;
    sPage: string;
    rSize: TSizeF;
begin
    Clear;
    for iMfd := 0 to High(oAConfig.aMfds) do
    begin
        rEntry := oAConfig.aMfds[iMfd];
        oFrame := TMfdFrame.Create(nil);
        for sPage in rEntry.aPages do
            oFrame.bAddPage(sPage);
        if oFrame.iPageCount = 0 then
        begin
            oFrame.Free;
            Continue;
        end;
        oFrame.Visible := False;
        oFrame.iIndex := iMfd;
        oFrame.eVisibility := rEntry.eVisibility;
        oFrame.SetStyle(oAConfig.eWidgetStyle);
        oFrame.bVertical := rEntry.bVertical;
        oFrame.bDouble := rEntry.bDouble;
        rSize := TMfdFrame.rNaturalSizeOf(rEntry.aPages, oAConfig.eWidgetStyle, rEntry.bDouble,
            rEntry.bVertical);
        if rEntry.iW > 0 then
            rSize.Width := rEntry.iW;
        if rEntry.iH > 0 then
            rSize.Height := rEntry.iH;
        oFrame.Width := rSize.Width;
        oFrame.Height := rSize.Height;
        oFrame.SetColors(rAColors);
        oFrame.SetPage(rEntry.iPage, False);
        oFrame.bEditMode := bFEditMode;
        oFrame.mOnMoved := mFOnMoved;
        oFrame.mOnResized := mFOnResized;
        oFrame.mOnPageChanged := mFOnPageChanged;
        oFrame.mOnMaximize := mFOnMaximize;
        oFrame.Parent := oFParent;
        oFFrames.Add(oFrame);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.SetColors
//** Parametri di ingresso: rAColors: TSkinColors
//** Parametri di uscita: nessuno
//** Scopo: Applicare i colori della skin a tutti gli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdHost.SetColors(const rAColors: TSkinColors);
var
    oItem: TMfdFrame;
begin
    for oItem in oFFrames do
        oItem.SetColors(rAColors);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.SetEditMode
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Attivare o disattivare la modifica del layout su tutti gli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: il valore vale anche per gli MFD creati dopo (Rebuild).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdHost.SetEditMode(bAValue: Boolean);
var
    oItem: TMfdFrame;
begin
    bFEditMode := bAValue;
    for oItem in oFFrames do
        oItem.bEditMode := bAValue;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.UpdateAll
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Passare un pacchetto della telemetria a tutti gli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdHost.UpdateAll(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    oItem: TMfdFrame;
begin
    for oItem in oFFrames do
        oItem.UpdateFromTelemetry(rAFrame, bAConnected);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdHost.TickAll
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Far avanzare di un fotogramma tutti gli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdHost.TickAll(dADeltaT: Single; bAAnimate: Boolean);
var
    oItem: TMfdFrame;
begin
    for oItem in oFFrames do
        oItem.Tick(dADeltaT, bAAnimate);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdHost.iCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero di MFD creati.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdHost.iCount: Integer;
begin
    Result := oFFrames.Count;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdHost.oFrame
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: TMfdFrame
//** Scopo: MFD per posizione fra quelli creati, nil se fuori range.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdHost.oFrame(iAIndex: Integer): TMfdFrame;
begin
    if (iAIndex >= 0) and (iAIndex < oFFrames.Count) then
        Result := oFFrames[iAIndex]
    else
        Result := nil;
end;

initialization

finalization
    FreeAndNil(oGWidgetClasses);

end.
