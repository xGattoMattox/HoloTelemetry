//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Widget
//** Scopo: Widget della telemetria (pagine), MFD che li contengono, registro delle classi e
//**        contenitore degli MFD creati a runtime.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   TTelemetryWidget  contenuto di un widget, cioe' una PAGINA di un MFD.
//**                     Non e' un controllo: disegna (PaintContent, scritto
//**                     dalla sottoclasse) nella sua area di progetto, che
//**                     misura quanto il widget predefinito senza titolo e
//**                     margini (rDesignSize). Il contenuto e' statico: non
//**                     reagisce al mouse e non si sposta ne' ruota; si muove
//**                     solo cio' che segue i dati (barre, indicatori, spie
//**                     che lampeggiano). A ogni pacchetto riceve i dati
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
//**                     stato sotto lo schermo) e "MFD - Metallo fresato"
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
//**                     toccano formano un gruppo che si sposta insieme. Con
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
    MFD_DIM_ALPHA = 0.2;
    /// intensita' massima del lampeggio d'allarme dello schermo (vedi TTelemetryWidget.dScreenFlash)
    MFD_FLASH_ALPHA = 0.55;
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
    /// colori fissi dei disegni 2D: sono un codice (allarme, freddo, pronto...), non seguono la skin
    COLOR_WHITE = $FFE9FBFF;     // valori in evidenza
    COLOR_RED = $FFFF4F5E;       // allarme
    COLOR_BLUE = $FF3D8EFF;      // freddo
    COLOR_GREEN = $FF3EE07F;     // zona sicura
    COLOR_YELLOW = $FFFFD23A;    // luci, intossicazione
    COLOR_LED = MFD_LED_ON;      // pronto, a posto

type
    /// Aspetto di una spia: spenta, accesa (colore primario), avviso o allarme (colore accento).
    TLampLook = (llOff, llOn, llWarning, llAlert);

    /// Contenuto di un widget: una pagina di un MFD (vedi l'intestazione della unit).
    TTelemetryWidget = class
    private
        rFColors: TSkinColors;
        bFConnected: Boolean;
        bFHasData: Boolean;
        dFClock: Single;            // secondi dalla creazione (lampeggi)
        oFCanvas: TCanvas;          // canvas su cui disegnare (valido solo dentro PaintTo)
    protected
        rFFrame: TTelemetryFrame;   // ultimo pacchetto ricevuto
        /// Disegna il contenuto del widget nell'area rARect (quella di progetto, vedi rDesignSize).
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); virtual; abstract;
        /// Avvicina i valori mostrati a quelli ricevuti (bAAnimate = False: li copia subito).
        procedure Animate(dADeltaT: Single; bAAnimate: Boolean); virtual;
        /// Testo dello stato in alto a destra quando ci sono dati (default: LIVE).
        function sStatusText: string; virtual;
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
        property bConnected: Boolean read bFConnected;
        property bHasData: Boolean read bFHasData;
    end;
    TTelemetryWidgetClass = class of TTelemetryWidget;

    TResizeEdge = (reLeft, reTop, reRight, reBottom);
    TResizeEdges = set of TResizeEdge;

    /// Tasti di cambio pagina di un MFD multiplo.
    TPageButton = (pbNone, pbPrev, pbNext);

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
        iFHalf: Integer;                    // meta' in disegno dell'MFD doppio (0 / 1), -1 = tutto l'MFD
        bFEditMode, bFDragging, bFResizing: Boolean;
        bFOutline: Boolean;                 // disegnato come solo contorno (gruppo che si sposta)
        eFHotButton: TPageButton;           // tasto di pagina sotto il mouse
        eFDownButton: TPageButton;          // tasto di pagina premuto
        rFDownMouse: TPointF;               // punto (assoluto) della pressione su un tasto di pagina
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
        bFGripRight: Boolean;               // stile corazzato: maniglia a destra (False: a sinistra)
        procedure SetGripRight(bAValue: Boolean);
        procedure SetDouble(bAValue: Boolean);
        function bMulti: Boolean;
        class function rFrameSize(dADesignW, dADesignH: Single; iAPages: Integer;
            eAStyle: TWidgetStyle; bADouble: Boolean = False): TSizeF;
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
        procedure PaintScreenWell(const rAScreen: TRectF; dAOpacity: Single);
        procedure PaintDoubleDivider(dAOpacity: Single);
        procedure PaintMfdGlass(dAOpacity: Single);
        procedure PaintHeader(dAOpacity: Single);
        procedure PaintPage(dAOpacity: Single);
        procedure PaintLed(dACenterX, dACenterY, dAOpacity: Single);
        procedure PaintPageButton(eAButton: TPageButton; dAOpacity: Single);
        procedure PaintPageBar(dAOpacity: Single);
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
        /// rettangolare, con le due pagine affiancate).
        class function rNaturalSizeOf(const aAPages: TArray<string>; eAStyle: TWidgetStyle;
            bADouble: Boolean = False): TSizeF;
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
        property dShowAlpha: Single read dFShow;
        /// Chiamato al termine di uno spostamento fatto con il mouse.
        property mOnMoved: TNotifyEvent read mFOnMoved write mFOnMoved;
        /// Chiamato al termine di un ridimensionamento fatto con il mouse.
        property mOnResized: TNotifyEvent read mFOnResized write mFOnResized;
        /// Chiamato quando l'utente cambia pagina con i tasti.
        property mOnPageChanged: TNotifyEvent read mFOnPageChanged write mFOnPageChanged;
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
    end;

procedure RegisterWidget(oAClass: TTelemetryWidgetClass);
function iWidgetClassCount: Integer;
function oWidgetClassByIndex(iAIndex: Integer): TTelemetryWidgetClass;
function oFindWidgetClass(const sAId: string): TTelemetryWidgetClass;
/// Opzione del Setup: mostrare il saldo aUEC nei widget (False per chi registra video).
procedure SetWidgetShowBalance(bAValue: Boolean);
function bWidgetShowBalance: Boolean;
/// Modalita' operativa del personaggio a parole (VOLO, COMBATTIMENTO, ...), '' se non specificata.
function sOperatorModeText(eAMode: TOperatorMode): string;

implementation

uses
    System.Math.Vectors,    // TPolygon (riflesso del vetro dell'MFD), TMatrix (scala del contenuto)
    Holo.UI, Holo.Lang;

const
    /// colori della cornice dello stile MFD
    METAL_LIGHT = $FF6D7784;
    METAL_DARK = $FF1C2127;
    LIP_DARK = $FF0D1014;
    LIP_LIGHT = $FF7D8794;
    BTN_LIGHT = $FF5A636D;
    BTN_DARK = $FF22282E;
    BTN_EDGE = $FF11161B;
    /// stili con la cornice da MFD (stesse misure: lati, tasti, LED)
    MFD_LOOK = [wsMfd, wsMfdMilled, wsMfdArmored];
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

var
    oGWidgetClasses: TList<TTelemetryWidgetClass> = nil;
    bGShowBalance: Boolean = True;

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
//** Scopo: Creare il contenuto del widget con i colori predefiniti.
//** Data Ultima Modifica: 28/11/2026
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

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricevere un nuovo pacchetto della telemetria.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: memorizza il pacchetto e calcola se contiene i dati del
//** widget; le sottoclassi lo ridefiniscono per ricavare i valori da
//** mostrare (chiamando inherited).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    rFFrame := rAFrame;
    bFConnected := bAConnected;
    bFHasData := bAConnected and bHasDataIn(rAFrame);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.Advance
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avanzare di un fotogramma: orologio dei lampeggi e valori animati.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.Advance(dADeltaT: Single; bAAnimate: Boolean);
begin
    dFClock := dFClock + dADeltaT;
    if dFClock > 3600 then
        dFClock := dFClock - 3600;
    Animate(dADeltaT, bAAnimate);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryWidget.PaintTo
//** Parametri di ingresso: oACanvas: TCanvas; rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il contenuto del widget su un canvas.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: rende disponibile oACanvas (proprieta' Canvas) solo per la
//** durata di PaintContent; la scala e la posizione sono gia' impostate
//** dall'MFD nella matrice del canvas.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.PaintTo(oACanvas: TCanvas; const rARect: TRectF; dAOpacity: Single);
begin
    oFCanvas := oACanvas;
    try
        PaintContent(rARect, dAOpacity);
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: OFFLINE (colore accento) senza connessione con il gioco,
//** NESSUN DATO (colore attenuato) se il gioco non invia i dati del widget,
//** altrimenti il testo di sStatusText nel colore primario.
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
    else
    begin
        Result := sStatusText;
        iAColor := rFColors.iPrimary;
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
//** Data Ultima Modifica: 06/12/2026
//***********************************************************************************************************
//** Funzionamento: nessun lampeggio (0); i widget con un allarme lo
//** ridefiniscono (es. Parametri vitali) e l'MFD tinge lo schermo con il
//** colore restituito (PaintFlash).
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryWidget.dScreenFlash(out iAColor: TAlphaColor): Single;
begin
    iAColor := TAlphaColors.Null;
    Result := 0;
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryWidget.FillBox(const rARect: TRectF; iAColor: TAlphaColor; dARadius, dAOpacity: Single);
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iAColor;
    Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity);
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
begin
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
begin
    FillBox(rARect, iWithAlpha(rFColors.iPrimary, $24), 0, dAOpacity);
    StrokeBox(rARect, iWithAlpha(rFColors.iPrimary, $70), 1, 0, dAOpacity);
    dARatio := EnsureRange(dARatio, 0, 1);
    if dARatio > 0 then
        FillBox(RectF(rARect.Left, rARect.Top, rARect.Left + rARect.Width * dARatio, rARect.Bottom), iAColor, 0,
            dAOpacity);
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
//** Data Ultima Modifica: 18/12/2026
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
//**                        bADouble: Boolean
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni di un MFD il cui contenuto misura dADesignW x dADesignH, con iAPages pagine.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: aggiunge al contenuto margini e titolo e, nello stile
//** MFD, la cornice (piu' alta in basso se le pagine sono piu' di una);
//** nello stile pannello con piu' pagine aggiunge la fascia dei tasti.
//** Formato rettangolare (bADouble): due schermi affiancati, ognuno largo
//** come quello di un MFD singolo, con lo spazio del divisorio fra loro;
//** l'altezza e' quella di un MFD singolo (non ci sono tasti di pagina).
//***********************************************************************************************************
//***********************************************************************************************************
class function TMfdFrame.rFrameSize(dADesignW, dADesignH: Single; iAPages: Integer;
    eAStyle: TWidgetStyle; bADouble: Boolean): TSizeF;
var
    dWidth, dHeight: Single;
begin
    dWidth := dADesignW + 2 * CONTENT_SIDE;
    if bADouble then
    begin
        if eAStyle in MFD_LOOK then
            dWidth := 2 * dWidth + MFD_DOUBLE_GAP
        else
            dWidth := 2 * dWidth + PANEL_DOUBLE_GAP;
        iAPages := 1;
    end;
    dHeight := dADesignH + HEADER_H + CONTENT_TOP + CONTENT_BOTTOM;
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
//** Parametri di ingresso: aAPages: TArray<string>; eAStyle: TWidgetStyle; bADouble: Boolean
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni automatiche di un MFD con le pagine indicate.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: prende la larghezza e l'altezza maggiori fra le aree di
//** progetto delle pagine (classi sconosciute escluse; nessuna pagina valida
//** = quelle della classe base) e vi aggiunge cornice e titolo (rFrameSize).
//** Il formato rettangolare (bADouble) vale solo con due pagine valide,
//** come in SetDouble.
//***********************************************************************************************************
//***********************************************************************************************************
class function TMfdFrame.rNaturalSizeOf(const aAPages: TArray<string>; eAStyle: TWidgetStyle;
    bADouble: Boolean): TSizeF;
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
    Result := rFrameSize(dWidth, dHeight, iPages, eAStyle, bADouble and (iPages = 2));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMfdFrame.rNaturalSize
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni automatiche di questo MFD (le sue pagine nel suo stile).
//** Data Ultima Modifica: 18/12/2026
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
    Result := rFrameSize(dWidth, dHeight, oFPages.Count, eFStyle, bFDouble);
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: con l'opzione "visibile se ci sono dati" le pagine senza
//** dati vengono saltate; con il layout sbloccato si possono vedere tutte.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bPageUsable(iAPage: Integer): Boolean;
begin
    Result := (iAPage >= 0) and (iAPage < oFPages.Count) and
        (bFEditMode or (eFVisibility = wvAlways) or oFPages[iAPage].bHasData);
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: sempre con il layout sbloccato o con "sempre visibile";
//** con "visibile se ci sono dati" solo se almeno una pagina ha i dati.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.bWantsVisible: Boolean;
var
    oPage: TTelemetryWidget;
begin
    Result := bFEditMode or (eFVisibility = wvAlways);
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
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: con "visibile se ci sono dati", se la pagina mostrata
//** non ha dati si passa alla prima che li ha (senza ricordarla nella
//** configurazione). La visibilita' (dFShow) va verso 1 o 0 in
//** WIDGET_FADE_IN / WIDGET_FADE_OUT secondi (subito senza animazioni) e
//** diventa l'opacita' dell'MFD; a 0 l'MFD e' nascosto e non viene
//** ridisegnato. La luminosita' (aFLit) va verso MFD_DIM_ALPHA se la pagina
//** mostrata non ha dati (anche con il layout sbloccato) o se il gioco ha il
//** menu aperto, e verso 1 altrimenti, in WIDGET_DIM_TIME secondi (subito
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
    if not bFDouble and not bFEditMode and (eFVisibility = wvWithData) and (oPage <> nil) and
        not oPage.bHasData then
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
        if (oPage <> nil) and (not oPage.bHasData or oPage.bGameMenuOpen) then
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
//** Scopo: Schermo di una meta' dell'MFD doppio: 0 = sinistra, 1 = destra (coordinate locali).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: le due meta' sono larghe uguali e divise dallo spazio
//** del divisorio (dDoubleGap); anche quando l'MFD e' piu' largo del
//** necessario restano uguali e il divisorio resta al centro.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rHalfRect(iAHalf: Integer): TRectF;
var
    rFull: TRectF;
    dHalfW: Single;
begin
    rFull := rFullScreenRect;
    dHalfW := Max(1, (rFull.Width - dDoubleGap) / 2);
    Result := rFull;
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: i tasti esistono solo con piu' pagine: "precedente"
//** allineato al bordo sinistro dello schermo, "successiva" a quello destro.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.rButtonRect(eAButton: TPageButton): TRectF;
var
    rScreen: TRectF;
    dWidth, dHeight, dLeft, dCenterY: Single;
begin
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
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni tasto e' allargato di 3 pixel per lato, cosi' e'
//** facile da centrare con il mouse.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.eButtonAt(dAPosX, dAPosY: Single): TPageButton;
var
    eButton: TPageButton;
    rRect: TRectF;
    dScale: Single;
begin
    Result := pbNone;
    if not bMulti then
        Exit;
    dScale := dFrameScale;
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: usata dalla finestra principale per rendere cliccabile la
//** zona dei tasti con il layout bloccato; un MFD nascosto non ha tasti.
//***********************************************************************************************************
//***********************************************************************************************************
function TMfdFrame.eButtonAtForm(const rAPoint: TPointF): TPageButton;
var
    rLocal: TPointF;
begin
    Result := pbNone;
    if not Visible or not bMulti then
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

//** TMfdFrame: disegno *************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMfdFrame.Paint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Disegnare cornice, titolo, contenuto della pagina e tasti dell'MFD.
//** Data Ultima Modifica: 18/12/2026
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
//** che compare mentre l'interno si attenua.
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
//** Data Ultima Modifica: 18/12/2026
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
    Canvas.Fill.Color := rFColors.iPanelBack;
    if bFDouble then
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
//** Data Ultima Modifica: 18/12/2026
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
//** della maniglia dopo il suo spazio (dGripSpace).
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
            Canvas.Fill.Color := iWithAlpha(iMixColors(rFColors.iPanelBack, TAlphaColors.Black, 0.55), $F4);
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

    // tasti superiori: 3 se lo schermo e' abbastanza largo, altrimenti 1 al centro (MFD doppio: per schermo)
    dPosY := (MFD_TOP - MFD_LIP - MFD_TOP_BTN_H) / 2;
    rTopButton := RectF(-MFD_TOP_BTN_W / 2, dPosY, MFD_TOP_BTN_W / 2, dPosY + MFD_TOP_BTN_H);
    for iHalf := 0 to Ord(bFDouble) do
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
//** Data Ultima Modifica: 14/12/2026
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
        Canvas.Fill.Color := iWithAlpha(iMixColors(rFColors.iPanelBack, TAlphaColors.Black, 0.55), $F4);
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
//** Nome procedura: TMfdFrame.PaintScreenWell
//** Parametri di ingresso: rAScreen: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare attorno a uno schermo l'incavo della cornice nello stile attuale.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   - MFD: il bordo incassato largo MFD_LIP, con il gradiente al contrario
//**     della cornice, cosi' lo schermo sembra infossato;
//**   - Metallo fresato: il gradino largo MILL_STEP: la sua faccia, un filo
//**     scuro in alto a sinistra e uno chiaro in basso a destra (la luce lo
//**     prende dal basso, quindi sembra scavato) e il bordo scuro dello
//**     schermo (MILL_RIM);
//**   - Corazzato militare: il bordo scuro ad angoli tagliati (ARMOR_RIM).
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
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: al centro dello spazio fra i due schermi (dDoubleGap)
//** una vite vicino al bordo in alto e una vicino a quello in basso, con la
//** luce dall'alto a sinistra (nello stile corazzato come i rivetti), e fra
//** le due una nervatura scura con un filo di luce al centro. Con uno
//** schermo troppo basso c'e' solo la nervatura.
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: in cima allo schermo (stile MFD) o al pannello: a sinistra
//** il titolo della pagina mostrata e, se le pagine sono piu' di una, il
//** numero della pagina (es. 2/3) in un colore piu' tenue; a destra lo stato
//** della pagina (sHeaderStatus) con il suo pallino.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.PaintHeader(dAOpacity: Single);
var
    oPage: TTelemetryWidget;
    rScreen: TRectF;
    sTitle, sStatus: string;
    iStatusColor: TAlphaColor;
    dTitleW: Single;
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

    sStatus := oPage.sHeaderStatus(iStatusColor);
    DrawLabel(RectF(rScreen.Right - 160, rScreen.Top + 2, rScreen.Right - 22, rScreen.Top + HEADER_H - 2),
        sStatus, 9, iStatusColor, TTextAlign.Trailing, dAOpacity);
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iStatusColor;
    Canvas.FillEllipse(RectF(rScreen.Right - 17, rScreen.Top + 8, rScreen.Right - 10, rScreen.Top + 15),
        dAOpacity);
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
//** Data Ultima Modifica: 14/12/2026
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
//** SIEDITI AI COMANDI PER ATTIVARE); con il menu del gioco aperto (e i
//** dati presenti) MENU DI GIOCO e I DATI RIPRENDONO ALLA CHIUSURA. Il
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
    if oPage.bGameMenuOpen and oPage.bHasData then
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
//** Data Ultima Modifica: 18/12/2026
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
    if bFDouble then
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: mano sui tasti di pagina; con il layout sbloccato frecce
//** di ridimensionamento sui bordi e croce di spostamento all'interno; con
//** il layout bloccato il cursore normale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.UpdateCursor(dAPosX, dAPosY: Single);
var
    eEdges: TResizeEdges;
    eCursor: TCursor;
begin
    eEdges := [];
    if bFEditMode then
        eEdges := eEdgesAt(dAPosX, dAPosY);
    if (eEdges = []) and (eButtonAt(dAPosX, dAPosY) <> pbNone) then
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: per ogni MFD del gruppo (nella posizione di arrivo) e
//** ogni altro MFD visibile fuori dal gruppo: se i due si sovrappongono in
//** verticale si prova ad attaccare destro-sinistro o sinistro-destro, se si
//** sovrappongono in orizzontale inferiore-superiore o superiore-inferiore.
//** Vince, per ciascun asse, la correzione piu' piccola entro MAGNET_DIST.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MagnetSnap(var dADeltaX, dADeltaY: Single; out bASnapX, bASnapY: Boolean);
var
    iMember, iChild: Integer;
    oOther: TMfdFrame;
    rMine, rTheirs: TRectF;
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: il lato verticale afferrato (sinistro o destro) si
//** aggancia al lato sinistro o destro piu' vicino di un altro MFD, quello
//** orizzontale al lato superiore o inferiore, entro SNAP_DIST pixel; non
//** contano gli MFD del gruppo (Self e quelli che lo seguono). L'aggancio non
//** riduce l'MFD sotto la misura minima. Aggiorna bFSnapX / bFSnapY.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.SnapResize(var rARect: TRectF);
var
    iChild: Integer;
    oOther: TMfdFrame;
    rTheirs: TRectF;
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: sopra un tasto di pagina (e non sul bordo che ridimensiona)
//** il tasto si preme: il cambio pagina avviene al rilascio, mentre con il
//** layout sbloccato un trascinamento oltre NAV_DRAG_START pixel diventa uno
//** spostamento (MouseMove). Con il layout sbloccato, altrove: sul bordo
//** inizia il ridimensionamento, all'interno lo spostamento. Ctrl = solo
//** questo MFD, senza il suo gruppo magnetico.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMfdFrame.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
    eButton: TPageButton;
begin
    inherited;
    if Button <> TMouseButton.mbLeft then
        Exit;
    eButton := eButtonAt(X, Y);
    if bFEditMode then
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: un tasto di pagina rilasciato sopra se stesso cambia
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
begin
    inherited;
    if eFDownButton <> pbNone then
    begin
        eButton := eFDownButton;
        eFDownButton := pbNone;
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
//** Data Ultima Modifica: 18/12/2026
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
        oFrame.bDouble := rEntry.bDouble;
        rSize := TMfdFrame.rNaturalSizeOf(rEntry.aPages, oAConfig.eWidgetStyle, rEntry.bDouble);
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
