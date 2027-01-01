//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Main
//** Scopo: Form principale = overlay trasparente, senza bordi, sempre in primo piano, con gli MFD
//**        della telemetria.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: modalita' (come in HoloInput):
//**   BLOCCATO  : la finestra copre solo l'area degli MFD ed e'
//**               "click-through" (WS_EX_TRANSPARENT): i click passano al
//**               gioco. La barra comandi sparisce e l'applicazione si riduce
//**               a un'icona nella barra delle notifiche (tray, accanto
//**               all'orologio), con lo stato della telemetria nel suo
//**               suggerimento: per sbloccare si fa doppio click sull'icona.
//**               Il pulsante sparisce dalla barra delle applicazioni (e da
//**               Alt+Tab): resta solo l'icona.
//**               Restano cliccabili i tasti di cambio pagina degli MFD
//**               multipli e, con l'opzione "Comandi dagli MFD", gli
//**               elementi comandabili delle pagine (es. gli interruttori
//**               delle assistenze di volo): quando il mouse ci passa sopra
//**               la finestra smette di essere trasparente ai click
//**               (UpdateHotZone). Sopra il gioco questo non basta: Star
//**               Citizen in primo piano si tiene i clic del mouse, che
//**               quindi non arriverebbero mai alla finestra. Per questo,
//**               con il layout bloccato, un hook del mouse di basso
//**               livello in un thread suo (TClickHookThread /
//**               ClickHookProc) prende il clic sinistro quando il cursore
//**               di Windows e' visibile ed e' sopra un tasto di pagina o un
//**               comando (lo dice UpdateHotZone a ogni tick): il clic non
//**               arriva al gioco e viene usato come un tocco sull'MFD
//**               (HandleHookClick). Ogni altro evento del mouse prosegue
//**               subito, senza attese: il thread dell'hook non fa altro, e
//**               il gioco non ha ritardi sul mouse. Con il cursore nascosto
//**               (volo, mira) i clic vanno sempre al gioco.
//**               Schermo touch (riconosciuto da solo, UpdateTouchScreen):
//**               se gli MFD sono su uno schermo touch (es. Corsair Xeneon
//**               Edge) la finestra riceve sempre i tocchi e li gestisce
//**               lei (messaggi WM_POINTER, TouchWndProc / bHandleTouch):
//**               Windows allora non li trasforma in movimenti del mouse,
//**               che il gioco leggerebbe come una sterzata (il cursore
//**               "salterebbe" sullo schermo touch). I tocchi vanno agli MFD
//**               (comandi e tasti di pagina, TMfdFrame.bTouchDown).
//**               Windows non sempre consegna il tocco alla finestra degli
//**               MFD: per questo, con lo schermo touch, un hook del mouse
//**               di basso livello (MouseHookProc / bHandlePromotedTouch)
//**               blocca anche i movimenti e i clic del mouse che Windows
//**               ricava dai tocchi (riconoscibili dalla firma
//**               MI_WP_SIGNATURE) quando cadono sopra un MFD, prima che
//**               spostino il cursore o arrivino al gioco, e li usa come
//**               tocchi. Windows deve associare il pannello touch allo
//**               schermo giusto (Impostazioni Tablet PC, Configura): se lo
//**               associa a un altro monitor, i tocchi arrivano "stirati"
//**               su quel monitor e non sugli MFD.
//**   SBLOCCATO : la finestra copre l'intero desktop (le zone vuote restano
//**               trasparenti ai click); gli MFD si spostano e si
//**               ridimensionano con il mouse, con le linee guida verdi e
//**               l'aggancio magnetico (vedi Holo.Widget). Spostare un MFD porta
//**               il layout a "Personalizzato"; le posizioni e le dimensioni
//**               vengono salvate nel .ini quando si blocca il layout.
//** Si blocca con il pulsante "Blocca layout" della barra, si sblocca con il
//** doppio click sull'icona nella tray; in entrambi i sensi funziona anche
//** il tasto rapido globale Ctrl+Alt+F8
//** (diverso da quelli di HoloInput, cosi' i due programmi possono girare
//** insieme). Si parte sempre bloccati.
//**
//** Setup: il pulsante "Setup" apre la schermata di configurazione
//** (Holo.Setup) su una copia della configurazione; con Salva la copia
//** diventa la configurazione attuale, viene scritta nel .ini e applicata
//** (MFD ricreati, layout, skin, porta della telemetria).
//**
//** Dati: all'avvio parte il thread della telemetria (Holo.Grpc), che scrive
//** in un TTelemetryStore; il timer (~60 fps) preleva l'ultimo pacchetto
//** (PollTelemetry), lo passa agli MFD e fa avanzare le loro animazioni.
//** Gli MFD usano sempre i colori della skin scelta.
//**
//** MFD: sono creati a runtime da TMfdHost secondo l'elenco della
//** configurazione (ApplyConfig -> Rebuild). La disposizione
//** (LayoutWidgets) riserva il posto a tutti gli MFD dell'elenco, anche a
//** quelli "visibili se ci sono dati" in quel momento nascosti, cosi' gli MFD
//** non cambiano posto quando uno compare o scompare. La pagina mostrata da
//** ogni MFD multiplo viene ricordata e salvata alla chiusura.
//**
//** Primo avvio: se la configurazione del gioco non e' ancora stata fatta,
//** RunGameSetup cerca Star Citizen sul disco e propone di aggiungere a
//** user.cfg le righe che attivano la telemetria (vedi Holo.GameSetup); il
//** pulsante "Gioco" della barra la ripete in qualsiasi momento. Viene
//** riproposta una volta anche a chi l'aveva gia' fatta quando servono righe
//** nuove (GAME_SETUP_VERSION, es. i dati delle prestazioni).
//**
//** Primo avvio (file .ini assente, oppure opzione "FirstBoot" da riga di
//** comando): RunFirstBoot esegue la configurazione del gioco e poi crea un
//** MFD singolo per ogni tipologia di widget disponibile, tutti "sempre
//** visibili".
//**
//** Opzione TestApp (es. "HoloTelemetry.exe -o TestApp"): al posto del
//** thread di rete parte TTestTelemetrySource (Holo.TestData), che pubblica
//** dati simulati nello stesso deposito: gli MFD vengono creati e si
//** animano anche senza il gioco o il server della telemetria. In questa
//** modalita' la configurazione del gioco non viene proposta all'avvio e lo
//** stato nella barra comandi inizia con "TEST"; a ogni cambio di nave della
//** simulazione cambia anche la skin, alternando colori opposti (blu, poi
//** rosso, poi di nuovo blu...: UpdateTestSkin), senza salvarla.
//** Opzione TouchLog (es. "HoloTelemetry.exe -o TouchLog"): scrive accanto
//** all'exe il registro di diagnostica del tocco (TOUCH_LOG_FILE): procedura
//** della finestra installata, registrazione al tocco di Windows 7, schermi
//** touch trovati, stili della finestra e messaggi di tocco e del mouse che
//** arrivano alla finestra, piu' i comandi dagli MFD: dove cade il dito,
//** azione inviata, esito del gioco e se i dati sono cambiati (al massimo
//** TOUCH_LOG_MAX righe).
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Main;

interface

uses
    Winapi.Windows, Winapi.Messages, Winapi.ShellAPI,
    System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math,
    System.Diagnostics,
    FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.Layouts, FMX.Dialogs,
    FMX.Platform.Win,
    Holo.Config, Holo.Skins, Holo.Telemetry, Holo.Grpc, Holo.Widget, Holo.UI, Holo.Updater, Holo.GameSetup;

type
    /// Finestra a tutto schermo di un gruppo di MFD su un monitor diverso dal principale (tasto "tutto
    /// schermo"): una finestra per monitor, con la scala (DPI) di quel monitor. Gli MFD del gruppo vengono
    /// spostati qui dentro (Parent) e scalati insieme; alla chiusura tornano nel contenitore principale.
    TMaxView = class(TForm)
    private
        bFPlacing: Boolean;                 // SetWindowPos in corso (PlaceOnMonitor)
        procedure ViewResize(oSender: TObject);
    public
        hScreen: HMONITOR;                  // monitor della finestra
        rScreen: TRect;                     // suo rettangolo in pixel dello schermo
        aFrames: TArray<TMfdFrame>;         // MFD del gruppo
        aRects: TArray<TRectF>;             // loro rettangoli nel gruppo (unita' del contenitore principale)
        aRestore: TArray<TRectF>;           // loro posti nel contenitore principale (da rimettere)
        rBox: TRectF;                       // rettangolo che contiene tutto il gruppo (stesse unita')
        bSwapped: Boolean;                  // MFD doppio mostrato con l'orientamento opposto
        /// Porta la finestra sul suo monitor (pixel fisici), sempre in primo piano, senza fuoco.
        procedure PlaceOnMonitor;
        /// Dispone gli MFD: il gruppo scalato in modo uniforme per stare nella finestra, al centro.
        procedure Arrange;
        function hWindow: HWND;
    end;

    TfrmMain = class(TForm)
    private
        oFConfig: TAppConfig;
        rFColors: TSkinColors;
        sFAppliedSkinId: string;    // skin applicata in questo momento
        sFTestVehicle: string;      // TestApp: classe dell'ultima nave simulata (per cambiare skin)
        aFTestSkins: TArray<string>;    // TestApp: skin gia' usate nel giro (sContrastSkinId)
        oFContainer: TLayout;
        oFHost: TMfdHost;
        oFToolbar: TLayout;
        oFBtnSetup, oFBtnGame, oFBtnLock, oFBtnExit, oFStatus, oFCredits: THoloButton;
        oFTimer: TTimer;
        rFClock: TStopwatch;
        dFLastTime: Double;
        oFStore: TTelemetryStore;
        oFClient: TThread;          // thread della telemetria (TTelemetryClient) o dei dati simulati
        oFUpdateThread: TThread;    // controllo degli aggiornamenti in corso (nil = nessuno)
        bFTestApp: Boolean;         // opzione TestApp: dati simulati (Holo.TestData)
        bFFirstBoot: Boolean;       // primo avvio (.ini assente) o opzione FirstBoot
        iFSequence: Int64;          // numero dell'ultimo pacchetto letto dal deposito
        rFFrame: TTelemetryFrame;   // ultimo pacchetto letto
        bFConnected: Boolean;       // collegati al gioco (csConnected o csStreaming)
        bFStale: Boolean;           // collegati ma senza pacchetti da STALE_MS
        iFRateFrames: Integer;      // pacchetti letti dall'inizio della misura
        dFRateT0: Double;           // inizio della misura dei pacchetti al secondo
        iFRateValue: Integer;       // pacchetti al secondo (ultima misura)
        bFToolbarHot: Boolean;      // mouse sulla barra comandi
        bFPageButtonHot: Boolean;   // mouse su un tasto di cambio pagina di un MFD
        oFClickHook: TThread;       // thread dell'hook dei clic sopra gli MFD (TClickHookThread)
        iFClickFrame: Integer;      // MFD su cui e' stato premuto il clic preso dall'hook (-1 = nessuno)
        bFDialogOpen: Boolean;      // finestra della configurazione del gioco o Setup aperti
        bFLocked: Boolean;          // layout bloccato (overlay trasparente ai click)
        bFDirty: Boolean;           // posizioni, dimensioni o pagine da salvare nel .ini
        hFHotkeyWnd: HWND;          // finestra nascosta che riceve il tasto rapido globale e l'icona della tray
        rFTray: TNotifyIconData;    // icona nella barra delle notifiche (layout bloccato)
        bFTrayShown: Boolean;       // icona della tray presente
        bFFormAppWnd: Boolean;      // il form aveva WS_EX_APPWINDOW prima del blocco
        bFAppAppWnd: Boolean;       // la finestra dell'applicazione FMX aveva WS_EX_APPWINDOW
        bFTouchScreen: Boolean;     // gli MFD sono su uno schermo touch (tocchi gestiti dalla finestra)
        bFHookTouch: Boolean;       // tocco seguito dall'hook del mouse (iniziato sopra un MFD)
        hFTouchMonitor: HMONITOR;   // schermo touch degli MFD (0 = nessuno)
        aFTouchMonitors: TArray<HMONITOR>;  // tutti gli schermi a cui Windows associa un pannello touch
        dFTouchCheckT: Double;      // ultimo controllo dello schermo touch (secondi del timer)
        iFTouchPointer: Integer;    // dito che sta toccando un MFD (-1 = nessuno)
        iFTouchFrame: Integer;      // MFD toccato (-1 = nessuno)
        iFTaskbarCreatedMsg: UINT;  // messaggio "TaskbarCreated" (Esplora risorse riavviato: rimettere l'icona)
        bFHotkeyOk: Boolean;        // tasto rapido Ctrl+Alt+F8 registrato
        rFFormOrigin: TPointF;
        bFShownOnce: Boolean;
        aFMaxViews: TArray<TMaxView>;   // finestre a tutto schermo aperte (una per monitor)
        aFSpareViews: TArray<TMaxView>; // finestre svuotate durante il layout, da riusare (LayoutWidgets)
        bFMaxBusy: Boolean;         // apertura o chiusura delle finestre a tutto schermo in corso
        procedure BuildUI;
        procedure ApplyConfig;
        procedure ApplySkin(const sASkinId: string);
        procedure UpdateTestSkin;
        function rMfdBaseSize(iAEntry: Integer): TSizeF;
        procedure LayoutWidgets;
        procedure ApplyWindowStyles;
        procedure UpdateHotZone;
        procedure InstallTouchHook(hAWindow: HWND);
        procedure DisableLegacyTouch(hAWindow: HWND);
        procedure RemoveTouchHook;
        procedure UpdateTouchScreen;
        procedure SetMouseHook(bAActive: Boolean);
        procedure UpdateClickHook;
        procedure StopClickHook;
        procedure HandleHookClick(bADown: Boolean; const rAScreenPoint: TPoint);
        function bHandlePromotedTouch(iAMsg: WPARAM; const rAScreenPoint: TPoint): Boolean;
        function bHandleTouch(iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM; hAWnd: HWND;
            out iAResult: LRESULT): Boolean;
        procedure UpdateToolbar;
        function sStatusText: string;
        procedure SaveConfig;
        procedure StartTelemetry;
        procedure StopTelemetry;
        procedure PollTelemetry;
        procedure RunGameSetup;
        procedure CheckXeneonPresets;
        procedure CheckUserCfg;
        procedure OfferChannelPatches(const aAChannels: TArray<TGameChannel>; bAQuiet: Boolean);
        procedure RunFirstBoot;
        function bShowDisclaimer: Boolean;
        procedure RunStartup;
        procedure StartupUpdateCheck;
        procedure StartUpdateCheck;
        procedure CheckUpdatesNow;
        procedure UpdateFound(const rAInfo: TUpdateInfo; bAManual: Boolean);
        procedure InstallUpdate(const rAInfo: TUpdateInfo);
        procedure CreateAllMfds;
        procedure OpenSetup;
        procedure SetLocked(bAValue: Boolean);
        procedure StoreMfdPositions;
        procedure MfdMoved(oSender: TObject);
        procedure MfdResized(oSender: TObject);
        procedure MfdPageChanged(oSender: TObject);
        procedure MfdMaximize(oSender: TObject);
        procedure CloseMaxViews(bAKeepWindows: Boolean = False);
        procedure FreeSpareViews;
        procedure ApplySavedMax;
        procedure UpdateMaxButtons;
        procedure OpenMaxView(hAMonitor: HMONITOR; const aAFrames: TArray<TMfdFrame>);
        procedure ToggleMaximize(iAEntry: Integer);
        function oMaxViewOf(oAFrame: TMfdFrame): TMaxView;
        function rFrameScreenCenter(oAFrame: TMfdFrame): TPoint;
        function hFrameMonitor(oAFrame: TMfdFrame; out bAPrimary: Boolean): HMONITOR;
        function rFormPoint(oAForm: TCommonCustomForm; const rAScreen: TPoint): TPointF;
        function rFramePoint(oAFrame: TMfdFrame; const rAScreen: TPoint): TPointF;
        procedure HotkeyWndProc(var rAMsg: TMessage);
        procedure UpdateTrayIcon;
        procedure RemoveTrayIcon;
        procedure ShowTaskbarButton(hAWindow: HWND; bAShow: Boolean);
        procedure SetTaskbarHidden(hAWindow: HWND; bAHide: Boolean; var bAHadAppWindow: Boolean);
        procedure SetTrayTip(const sAText: string);
        procedure TimerTick(oSender: TObject);
        procedure BtnSetupClick(oSender: TObject);
        procedure BtnGameClick(oSender: TObject);
        procedure BtnLockClick(oSender: TObject);
        procedure BtnExitClick(oSender: TObject);
    protected
        procedure DoShow; override;
    public
        constructor Create(AOwner: TComponent); override;
        destructor Destroy; override;
    end;

var
    frmMain: TfrmMain;

implementation

{$R *.fmx}

uses
    Winapi.ActiveX, Winapi.ShlObj, Winapi.MultiMon,
    Holo.Lang, Holo.Dialog, Holo.TestData, Holo.Setup, Holo.Disclaimer, Holo.About, Holo.Presets;

var
    /// True dalla distruzione della finestra principale: le azioni accodate vengono ignorate.
    bGMainClosing: Boolean = False;

type
    /// Una fila (riga o colonna) di MFD: posizioni nell'elenco del contenitore.
    TWidgetLine = TArray<Integer>;

const
    /// Classe COM della barra delle applicazioni (ITaskbarList).
    TASKBAR_LIST_CLSID: TGUID = '{56FDF344-FD6D-11D0-958A-006097C9A090}';
    TOOLBAR_H = 30;
    TOOLBAR_W = 720;
    CREDITS_GAP = 4;          // spazio tra i pulsanti e l'etichetta dei crediti
    CREDITS_H = TOOLBAR_H;    // stessa altezza dei pulsanti
    BAR_H = TOOLBAR_H + CREDITS_GAP + CREDITS_H;   // altezza totale della barra
    CREDITS_TEXT = 'HOLOTELEMETRY by CITIZEN GATTOMATTO';
    /// senza pacchetti da questo tempo (ms) i widget mostrano "nessun dato"
    STALE_MS = 3000;
    /// in chiusura: attesa massima (ms) della fine del controllo degli aggiornamenti in corso
    UPDATE_EXIT_WAIT_MS = 3000;
    /// tasto rapido globale: Ctrl+Alt+F8 blocca / sblocca il layout
    HK_LOCK = 1;
    HK_LOCK_KEY = VK_F8;
    MOD_NOREPEAT_FLAG = $4000;   // MOD_NOREPEAT: tenendo premuto il tasto non si ripete
    /// icona nella barra delle notifiche: messaggio con cui Windows avvisa dei click, Id dell'icona
    WM_HOLO_TRAY = WM_USER + 101;
    TRAY_ICON_ID = 1;
    /// clic del mouse sopra un MFD preso dall'hook (ClickHookProc): messaggio alla finestra di servizio
    /// (WParam 1 = pressione, 0 = rilascio; LParam = punto dello schermo) e distanza massima in pixel fra il
    /// punto del clic e quello in cui UpdateHotZone ha visto il mouse sopra un elemento cliccabile
    WM_HOLO_CLICK = WM_USER + 102;
    CLICK_HOT_SLOP = 24;
    /// identificativo della sottoclasse delle finestre a tutto schermo (MaxViewSubclassProc)
    MAX_SUBCLASS_ID = 1;
    /// tocco (Windows 8 e successivi): messaggi WM_POINTER, tipi di puntatore (PT_TOUCH, PT_PEN), risposta
    /// a WM_POINTERACTIVATE che non attiva la finestra (PA_NOACTIVATE), tipo di dispositivo touch
    /// (POINTER_DEVICE_TYPE_TOUCH) e ogni quanti secondi ricontrollare lo schermo touch
    WM_HOLO_POINTERUPDATE = $0245;
    WM_HOLO_POINTERDOWN = $0246;
    WM_HOLO_POINTERUP = $0247;
    WM_HOLO_POINTERACTIVATE = $024B;
    WM_HOLO_POINTERCAPTURECHANGED = $024C;
    WM_HOLO_TOUCH = $0240;
    POINTER_KIND_TOUCH = 2;
    POINTER_KIND_PEN = 3;
    POINTER_NO_ACTIVATE = 3;
    POINTER_DEVICE_TOUCH = 3;
    TOUCH_CHECK_SECONDS = 5;
    /// registro di diagnostica del tocco (opzione TouchLog): file accanto all'exe e righe al massimo
    TOUCH_LOG_FILE = 'HoloTelemetry.touch.log';
    TOUCH_LOG_MAX = 3000;
    /// hook del mouse di basso livello (WH_MOUSE_LL) e firma che Windows mette nei messaggi del mouse
    /// ricavati da un tocco o da una penna (MI_WP_SIGNATURE, nei 24 bit alti di dwExtraInfo)
    HOOK_MOUSE_LL = 14;
    MOUSE_FROM_POINTER_MASK = $FFFFFF00;
    MOUSE_FROM_POINTER_SIGNATURE = $FF515700;

type
    /// MSLLHOOKSTRUCT di Windows (hook del mouse di basso livello).
    THoloMouseHookData = record
        rPoint: TPoint;                 // punto sullo schermo (pixel fisici)
        iMouseData: DWORD;
        iFlags: DWORD;
        iTime: DWORD;
        iExtraInfo: ULONG_PTR;          // MI_WP_SIGNATURE se il messaggio viene da un tocco
    end;
    PHoloMouseHookData = ^THoloMouseHookData;

    /// Thread dell'hook del mouse per i clic sopra gli MFD (ClickHookProc): installa l'hook e fa girare il
    /// ciclo dei messaggi che Windows usa per chiamarlo; si ferma con WM_QUIT (StopClickHook).
    TClickHookThread = class(TThread)
    protected
        procedure Execute; override;
    end;

    /// POINTER_DEVICE_INFO di Windows (GetPointerDevices).
    TPointerDeviceInfo = record
        iDisplayOrientation: DWORD;
        hDevice: THandle;
        iDeviceType: Integer;           // POINTER_DEVICE_TYPE
        hScreen: HMONITOR;              // schermo del dispositivo
        iStartingCursorId: Cardinal;
        iMaxContacts: Word;
        aProduct: array[0..519] of WideChar;
    end;

/// Funzioni di user32 per il tocco (caricate al primo uso: esistono da Windows 8).
function HoloGetPointerType(iAPointerId: UINT32; out iAType: DWORD): BOOL; stdcall;
    external user32 name 'GetPointerType' delayed;
function HoloGetPointerDevices(var iACount: UINT32; pADevices: Pointer): BOOL; stdcall;
    external user32 name 'GetPointerDevices' delayed;
/// Tocco "vecchio" (Windows 7, WM_TOUCH): FMX vi registra le sue finestre; va tolto (vedi DisableLegacyTouch).
function HoloIsTouchWindow(hAWnd: HWND; pAFlags: Pointer): BOOL; stdcall;
    external user32 name 'IsTouchWindow' delayed;
function HoloUnregisterTouchWindow(hAWnd: HWND): BOOL; stdcall;
    external user32 name 'UnregisterTouchWindow' delayed;
/// Sottoclassi delle finestre (comctl32): procedura davanti a quella di FMX nelle finestre a tutto schermo.
function HoloSetWindowSubclass(hAWnd: HWND; pASubclass: Pointer; iAId: UINT_PTR; iARef: DWORD_PTR): BOOL;
    stdcall; external 'comctl32.dll' name 'SetWindowSubclass' delayed;
function HoloRemoveWindowSubclass(hAWnd: HWND; pASubclass: Pointer; iAId: UINT_PTR): BOOL; stdcall;
    external 'comctl32.dll' name 'RemoveWindowSubclass' delayed;
function HoloDefSubclassProc(hAWnd: HWND; iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM): LRESULT; stdcall;
    external 'comctl32.dll' name 'DefSubclassProc' delayed;

var
    /// finestra principale che riceve i tocchi, procedura originale della sua finestra Win32 e handle della
    /// finestra sottoclassata (InstallTouchHook)
    oGTouchForm: TfrmMain = nil;
    iGFormWndProc: LONG_PTR = 0;
    hGTouchWnd: HWND = 0;
    /// registro di diagnostica del tocco: attivo (opzione TouchLog) e righe gia' scritte
    bGTouchLog: Boolean = False;
    iGTouchLogLines: Integer = 0;
    bGTouchDevicesLogged: Boolean = False;  // elenco dei dispositivi di puntamento gia' annotato
    /// hook del mouse di basso livello (0 = non installato)
    hGMouseHook: HHOOK = 0;
    /// hook dei clic sopra gli MFD (TClickHookThread): handle dell'hook, finestra a cui mandare i clic,
    /// mouse sopra un elemento cliccabile con il cursore visibile e punto dello schermo in cui lo era
    /// (scritti da UpdateHotZone), clic sinistro preso dall'hook e non ancora rilasciato
    hGClickHook: HHOOK = 0;
    hGClickWnd: HWND = 0;
    bGClickHot: Boolean = False;
    rGClickHotPoint: TPoint;
    bGClickDown: Boolean = False;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TouchLog
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere una riga al registro di diagnostica del tocco (solo con l'opzione TouchLog).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: riga con l'ora (millisecondi) in fondo a TOUCH_LOG_FILE,
//** accanto all'exe; dopo TOUCH_LOG_MAX righe smette di scrivere. Un errore
//** di scrittura spegne il registro senza messaggi.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TouchLog(const sAText: string);
var
    oFile: TextFile;
    sName: string;
begin
    if not bGTouchLog or (iGTouchLogLines >= TOUCH_LOG_MAX) then
        Exit;
    sName := ExtractFilePath(ParamStr(0)) + TOUCH_LOG_FILE;
    try
        AssignFile(oFile, sName);
        if FileExists(sName) and (iGTouchLogLines > 0) then
            Append(oFile)
        else
            Rewrite(oFile);
        try
            Inc(iGTouchLogLines);
            Writeln(oFile, FormatDateTime('hh:nn:ss.zzz', Now) + '  ' + sAText);
            if iGTouchLogLines = TOUCH_LOG_MAX then
                Writeln(oFile, '... registro pieno');
        finally
            CloseFile(oFile);
        end;
    except
        bGTouchLog := False;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TouchLogMessage
//** Parametri di ingresso: iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM
//** Parametri di uscita: nessuno
//** Scopo: Annotare nel registro del tocco i messaggi di tocco, puntatore, gesti e clic del mouse.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: WM_GESTURE / WM_GESTURENOTIFY ($0119 / $011A), WM_TOUCH e
//** WM_POINTER* ($0240 - $024F, tranne WM_POINTERUPDATE che sarebbe troppo
//** frequente) e i clic del mouse ($0201 - $0205). Per i clic aggiunge
//** GetMessageExtraInfo: con la firma $FF5157xx il clic viene da un tocco
//** che Windows ha trasformato in mouse.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TouchLogMessage(iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM);
begin
    if not bGTouchLog then
        Exit;
    if (iAMsg = $0119) or (iAMsg = $011A) or ((iAMsg >= $0240) and (iAMsg <= $024F) and (iAMsg <> $0245)) then
        TouchLog(Format('msg $%.4x wParam $%x lParam $%x', [iAMsg, iAWParam, iALParam]))
    else if (iAMsg >= $0201) and (iAMsg <= $0205) then
        TouchLog(Format('mouse $%.4x lParam $%x extra $%x', [iAMsg, iALParam,
            NativeUInt(GetMessageExtraInfo)]));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TouchWndProc
//** Parametri di ingresso: hAWnd: HWND; iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM
//** Parametri di uscita: Result: LRESULT
//** Scopo: Procedura della finestra principale davanti a quella di FMX: intercetta i tocchi.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: i messaggi WM_POINTER dei tocchi che la finestra gestisce
//** (bHandleTouch) non arrivano a FMX ne' a DefWindowProc, cosi' Windows non
//** li trasforma in messaggi del mouse; tutto il resto va alla procedura
//** originale. Con l'opzione TouchLog annota i messaggi (TouchLogMessage).
//***********************************************************************************************************
//***********************************************************************************************************
function TouchWndProc(hAWnd: HWND; iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM): LRESULT; stdcall;
begin
    TouchLogMessage(iAMsg, iAWParam, iALParam);
    if (oGTouchForm <> nil) and oGTouchForm.bHandleTouch(iAMsg, iAWParam, iALParam, hAWnd, Result) then
        Exit;
    if iGFormWndProc = 0 then
        Result := DefWindowProc(hAWnd, iAMsg, iAWParam, iALParam)
    else
        Result := CallWindowProc(Pointer(iGFormWndProc), hAWnd, iAMsg, iAWParam, iALParam);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: MaxViewSubclassProc
//** Parametri di ingresso: hAWnd: HWND; iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM; iAId: UINT_PTR;
//**                        iARef: DWORD_PTR
//** Parametri di uscita: Result: LRESULT
//** Scopo: Procedura (sottoclasse) di una finestra a tutto schermo: intercetta i tocchi come TouchWndProc.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: installata con SetWindowSubclass (TfrmMain.OpenMaxView):
//** i messaggi WM_POINTER dei tocchi che la finestra principale gestisce
//** (bHandleTouch, con la finestra che li ha ricevuti) non arrivano a FMX,
//** cosi' Windows non li trasforma in mouse e il gioco non vede muoversi il
//** cursore; tutto il resto va alla procedura successiva (DefSubclassProc).
//***********************************************************************************************************
//***********************************************************************************************************
function MaxViewSubclassProc(hAWnd: HWND; iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM; iAId: UINT_PTR;
    iARef: DWORD_PTR): LRESULT; stdcall;
begin
    TouchLogMessage(iAMsg, iAWParam, iALParam);
    if (oGTouchForm <> nil) and oGTouchForm.bHandleTouch(iAMsg, iAWParam, iALParam, hAWnd, Result) then
        Exit;
    Result := HoloDefSubclassProc(hAWnd, iAMsg, iAWParam, iALParam);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sWindowInfo
//** Parametri di ingresso: rAPoint: TPoint
//** Parametri di uscita: Result: string
//** Scopo: Descrizione della finestra nel punto rAPoint dello schermo, per il registro del tocco.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sWindowInfo(const rAPoint: TPoint): string;
var
    hWindow, hRoot: HWND;
    aClass: array[0..255] of Char;
    iProcess: DWORD;
begin
    hWindow := WindowFromPoint(rAPoint);
    hRoot := GetAncestor(hWindow, GA_ROOT);
    aClass[0] := #0;
    GetClassName(hRoot, aClass, Length(aClass));
    iProcess := 0;
    GetWindowThreadProcessId(hRoot, iProcess);
    Result := Format('finestra $%x (radice $%x, classe "%s", processo %d)', [hWindow, hRoot, string(aClass),
        iProcess]);
    if hRoot = hGTouchWnd then
        Result := Result + ' = HoloTelemetry';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: MouseHookProc
//** Parametri di ingresso: iACode: Integer; iAWParam: WPARAM; iALParam: LPARAM
//** Parametri di uscita: Result: LRESULT
//** Scopo: Hook del mouse di basso livello: blocca i messaggi del mouse ricavati dai tocchi sugli MFD.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: considera solo i messaggi con la firma MI_WP_SIGNATURE
//** (mouse "finto" ricavato da un tocco o da una penna): se la finestra
//** principale li vuole (bHandlePromotedTouch) restituisce 1, cosi' Windows
//** non sposta il cursore e il messaggio non arriva a nessun programma,
//** gioco compreso. Tutto il resto prosegue (CallNextHookEx). Con l'opzione
//** TouchLog annota pressioni e rilasci con la finestra sotto il dito.
//***********************************************************************************************************
//***********************************************************************************************************
function MouseHookProc(iACode: Integer; iAWParam: WPARAM; iALParam: LPARAM): LRESULT; stdcall;
var
    pData: PHoloMouseHookData;
begin
    if (iACode = HC_ACTION) and (oGTouchForm <> nil) then
    begin
        pData := PHoloMouseHookData(iALParam);
        if (pData.iExtraInfo and MOUSE_FROM_POINTER_MASK) = MOUSE_FROM_POINTER_SIGNATURE then
        begin
            if bGTouchLog and ((iAWParam = WM_LBUTTONDOWN) or (iAWParam = WM_LBUTTONUP)) then
                TouchLog(Format('hook: mouse da tocco $%.4x in %d, %d sopra %s', [iAWParam, pData.rPoint.X,
                    pData.rPoint.Y, sWindowInfo(pData.rPoint)]));
            if oGTouchForm.bHandlePromotedTouch(iAWParam, pData.rPoint) then
                Exit(1);
        end;
    end;
    Result := CallNextHookEx(hGMouseHook, iACode, iAWParam, iALParam);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iPackScreenPoint
//** Parametri di ingresso: rAPoint: TPoint
//** Parametri di uscita: Result: LPARAM
//** Scopo: Mettere un punto dello schermo in un LPARAM (X nei 16 bit bassi, Y in quelli alti, con segno).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iPackScreenPoint(const rAPoint: TPoint): LPARAM;
begin
    Result := LPARAM((Cardinal(Word(SmallInt(rAPoint.Y))) shl 16) or Cardinal(Word(SmallInt(rAPoint.X))));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: ClickHookProc
//** Parametri di ingresso: iACode: Integer; iAWParam: WPARAM; iALParam: LPARAM
//** Parametri di uscita: Result: LRESULT
//** Scopo: Hook del mouse di basso livello per i clic sopra gli MFD con il layout bloccato.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: gira nel thread TClickHookThread e guarda solo pressione
//** e rilascio del tasto sinistro del mouse vero (quelli ricavati da un
//** tocco li gestisce MouseHookProc); tutto il resto, movimenti compresi,
//** prosegue subito. Una pressione viene presa (restituisce 1: non arriva
//** al gioco ne' ad altri programmi) solo se UpdateHotZone ha visto il
//** cursore visibile sopra un tasto di pagina o un comando (bGClickHot) e il
//** clic e' entro CLICK_HOT_SLOP pixel da quel punto; il clic va alla
//** finestra di servizio (WM_HOLO_CLICK) e anche il rilascio che segue
//** viene preso e mandato. Le variabili condivise sono valori semplici
//** scritti dal thread principale: al peggio un clic vale per il tick
//** prima.
//***********************************************************************************************************
//***********************************************************************************************************
function ClickHookProc(iACode: Integer; iAWParam: WPARAM; iALParam: LPARAM): LRESULT; stdcall;
var
    pData: PHoloMouseHookData;
begin
    if (iACode = HC_ACTION) and ((iAWParam = WM_LBUTTONDOWN) or (iAWParam = WM_LBUTTONUP)) and
        (hGClickWnd <> 0) then
    begin
        pData := PHoloMouseHookData(iALParam);
        if (pData.iExtraInfo and MOUSE_FROM_POINTER_MASK) <> MOUSE_FROM_POINTER_SIGNATURE then
        begin
            if iAWParam = WM_LBUTTONDOWN then
            begin
                if bGClickHot and (Abs(pData.rPoint.X - rGClickHotPoint.X) <= CLICK_HOT_SLOP) and
                    (Abs(pData.rPoint.Y - rGClickHotPoint.Y) <= CLICK_HOT_SLOP) then
                begin
                    bGClickDown := True;
                    PostMessage(hGClickWnd, WM_HOLO_CLICK, 1, iPackScreenPoint(pData.rPoint));
                    Exit(1);
                end;
            end
            else if bGClickDown then
            begin
                bGClickDown := False;
                PostMessage(hGClickWnd, WM_HOLO_CLICK, 0, iPackScreenPoint(pData.rPoint));
                Exit(1);
            end;
        end;
    end;
    Result := CallNextHookEx(hGClickHook, iACode, iAWParam, iALParam);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TClickHookThread.Execute
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Installare l'hook dei clic sopra gli MFD e far girare il ciclo dei messaggi che lo serve.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: Windows chiama un hook di basso livello nel thread che
//** l'ha installato, attraverso il suo ciclo dei messaggi: in un thread a
//** parte la risposta e' immediata anche quando il thread principale e'
//** occupato a disegnare. PeekMessage crea subito la coda dei messaggi, cosi'
//** WM_QUIT di StopClickHook arriva anche se il thread e' appena partito.
//** All'uscita l'hook viene tolto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TClickHookThread.Execute;
var
    rMsg: TMsg;
begin
    PeekMessage(rMsg, 0, WM_USER, WM_USER, PM_NOREMOVE);
    hGClickHook := SetWindowsHookEx(HOOK_MOUSE_LL, @ClickHookProc, HInstance, 0);
    TouchLog(Format('hook dei clic installato: %s', [BoolToStr(hGClickHook <> 0, True)]));
    try
        while not Terminated and (Integer(GetMessage(rMsg, 0, 0, 0)) > 0) do
            DispatchMessage(rMsg);
    finally
        if hGClickHook <> 0 then
            UnhookWindowsHookEx(hGClickHook);
        hGClickHook := 0;
        bGClickDown := False;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TMaxView.hWindow
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: HWND
//** Scopo: Finestra Win32 della finestra a tutto schermo (0 se non ancora creata).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TMaxView.hWindow: HWND;
begin
    Result := 0;
    if Handle <> nil then
        Result := FmxHandleToHWND(Handle);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMaxView.PlaceOnMonitor
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Portare la finestra a coprire tutto il suo monitor, sempre in primo piano e senza prendere il fuoco.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: stile esteso WS_EX_TOOLWINDOW (niente pulsante nella
//** barra delle applicazioni ne' Alt+Tab) e WS_EX_NOACTIVATE (un clic o un
//** tocco non toglie il fuoco al gioco); poi SetWindowPos in pixel fisici
//** sul rettangolo del monitor: cosi' la finestra prende la scala (DPI) di
//** quel monitor (Windows manda WM_DPICHANGED e FMX ricalcola le sue
//** unita'), qualunque sia quella del monitor principale. Alla fine
//** dispone gli MFD (Arrange).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMaxView.PlaceOnMonitor;
var
    hView: HWND;
    iExStyle: NativeInt;
begin
    hView := hWindow;
    if hView = 0 then
        Exit;
    iExStyle := GetWindowLongPtr(hView, GWL_EXSTYLE);
    iExStyle := (iExStyle or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE) and not NativeInt(WS_EX_APPWINDOW);
    SetWindowLongPtr(hView, GWL_EXSTYLE, iExStyle);
    bFPlacing := True;
    try
        SetWindowPos(hView, HWND_TOPMOST, rScreen.Left, rScreen.Top, rScreen.Width, rScreen.Height,
            SWP_NOACTIVATE or SWP_FRAMECHANGED);
    finally
        bFPlacing := False;
    end;
    Arrange;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMaxView.ViewResize
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Ridisporre gli MFD quando cambiano le dimensioni della finestra (o rimetterla sul monitor).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: se la finestra non copre piu' esattamente il monitor
//** (per esempio dopo WM_DPICHANGED, che propone un altro rettangolo) la
//** riporta li' (PlaceOnMonitor, che poi dispone gli MFD), altrimenti
//** dispone solo gli MFD. Durante SetWindowPos non fa nulla.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMaxView.ViewResize(oSender: TObject);
var
    rWindow: TRect;
begin
    if bFPlacing then
        Exit;
    if (hWindow <> 0) and GetWindowRect(hWindow, rWindow) and (rWindow <> rScreen) then
        PlaceOnMonitor
    else
        Arrange;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TMaxView.Arrange
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Disporre gli MFD del gruppo nella finestra: scala uniforme per starci tutti, al centro.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: i rettangoli del gruppo (aRects, nelle unita' del
//** contenitore principale) mantengono posizioni relative e proporzioni;
//** la scala e' la piu' grande con cui il rettangolo che li contiene
//** (rBox) entra nella finestra, e il gruppo viene centrato (sfondo nero
//** ai lati). Ogni MFD ridisegna il contenuto con la sua scala.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TMaxView.Arrange;
var
    dScale, dOffX, dOffY: Single;
    iFrame: Integer;
begin
    if (rBox.Width <= 0) or (rBox.Height <= 0) or (ClientWidth <= 0) or (ClientHeight <= 0) then
        Exit;
    dScale := Min(ClientWidth / rBox.Width, ClientHeight / rBox.Height);
    dOffX := (ClientWidth - rBox.Width * dScale) / 2;
    dOffY := (ClientHeight - rBox.Height * dScale) / 2;
    for iFrame := 0 to High(aFrames) do
        aFrames[iFrame].SetBounds(dOffX + (aRects[iFrame].Left - rBox.Left) * dScale,
            dOffY + (aRects[iFrame].Top - rBox.Top) * dScale, aRects[iFrame].Width * dScale,
            aRects[iFrame].Height * dScale);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.Create
//** Parametri di ingresso: AOwner: TComponent
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Inizializzare l'applicazione.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il .ini (se esiste), carica la lingua e le
//** eventuali correzioni dei numeri dei campi (HoloTelemetry.campi.ini),
//** crea il deposito della telemetria, costruisce l'interfaccia, applica la
//** configurazione (che crea gli MFD) con il layout bloccato se e' attiva
//** l'opzione "Avvia bloccato" (bStartLocked), altrimenti sbloccato, registra il
//** tasto rapido Ctrl+Alt+F8 (finestra nascosta che riceve WM_HOTKEY e i click
//** sull'icona della tray, mostrata se si parte bloccati), avvia
//** il timer (~60 fps) e il thread della telemetria (con l'opzione TestApp
//** quello dei dati simulati).
//** Mette in coda RunStartup: avviso legale (se non ancora accettato), primo
//** avvio (.ini assente, oppure opzione FirstBoot) o configurazione del gioco
//** (se non ancora fatta e non in modalita' TestApp), poi controllo degli
//** aggiornamenti; al primo avvio, finche' non ha finito, gli MFD non
//** compaiono (vedi ApplyConfig).
//** La posizione della finestra e' "Designed", cosi' va esattamente dove la
//** mette LayoutWidgets. Se l'elenco salvato viene da un preset
//** dell'Xeneon, posizioni e dimensioni si ricalcolano sullo schermo di
//** adesso (bRefitPreset).
//***********************************************************************************************************
//***********************************************************************************************************
constructor TfrmMain.Create(AOwner: TComponent);
begin
    inherited;
    bFTestApp := bCmdLineOption(OPT_TEST_APP);
    bGTouchLog := bCmdLineOption(OPT_TOUCH_LOG);
    TouchLog('HoloTelemetry avviato con TouchLog');
    if bGTouchLog then
        SetWidgetCommandLog(TouchLog);
    bFFirstBoot := bCmdLineOption(OPT_FIRST_BOOT) or not FileExists(TAppConfig.sDefaultFileName);
    oFConfig := TAppConfig.Create;
    if FileExists(TAppConfig.sDefaultFileName) then
    try
        oFConfig.LoadFromFile(TAppConfig.sDefaultFileName);
    except
        oFConfig.SetDefaults;
    end;
    // preset dell'Xeneon salvato: posizioni e dimensioni ricalcolate sullo schermo di adesso
    bRefitPreset(oFConfig.sActiveSet, oFConfig.aMfds);
    // bloccato all'avvio se e solo se l'opzione "Avvia bloccato" e' attiva
    bFLocked := oFConfig.bStartLocked;
    LoadLanguage(oFConfig.sLanguage);
    iLoadFieldTags(ExtractFilePath(ParamStr(0)) + FIELD_TAGS_FILE);

    Position := TFormPosition.Designed;
    oFStore := TTelemetryStore.Create;
    BuildUI;
    ApplyConfig;

    hFHotkeyWnd := AllocateHWnd(HotkeyWndProc);
    bFHotkeyOk := RegisterHotKey(hFHotkeyWnd, HK_LOCK, MOD_CONTROL or MOD_ALT or MOD_NOREPEAT_FLAG,
        HK_LOCK_KEY);
    // icona nella tray quando il layout e' bloccato (anche all'avvio con "Avvia bloccato")
    iFTaskbarCreatedMsg := RegisterWindowMessage('TaskbarCreated');
    iFTouchPointer := -1;
    iFTouchFrame := -1;
    iFClickFrame := -1;
    UpdateTrayIcon;

    rFClock := TStopwatch.StartNew;
    dFLastTime := 0;
    dFRateT0 := 0;
    oFTimer := TTimer.Create(Self);
    oFTimer.Interval := 15;
    oFTimer.OnTimer := TimerTick;
    oFTimer.Enabled := True;

    StartTelemetry;

    // avviso legale (finche' non viene accettato), primo avvio, configurazione del gioco, aggiornamenti
    TThread.ForceQueue(nil,
        procedure
        begin
            if not bGMainClosing then
                RunStartup;
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.Destroy
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Chiudere l'applicazione: salvare le modifiche in sospeso, fermare il thread della
//**        telemetria e liberare gli MFD.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: se ci sono posizioni, dimensioni o pagine non ancora
//** salvate (bFDirty) le scrive nel .ini senza messaggi (in chiusura un
//** errore viene ignorato); toglie l'icona della tray, gli hook del mouse
//** (SetMouseHook, StopClickHook) e rimette la procedura originale della finestra
//** (RemoveTouchHook), rilascia il tasto rapido e la sua finestra. Il
//** thread va fermato prima di liberare il deposito in cui scrive; il
//** contenitore degli MFD va liberato prima di inherited, che distrugge i
//** controlli della finestra a cui gli MFD sono agganciati.
//** Se il controllo degli aggiornamenti e' ancora in corso (richiesta HTTPS
//** in un thread) lo aspetta al massimo UPDATE_EXIT_WAIT_MS: un thread
//** ancora attivo mentre il programma libera le sue unit potrebbe usare
//** memoria gia' liberata. Se non finisce in tempo si libera da solo.
//***********************************************************************************************************
//***********************************************************************************************************
destructor TfrmMain.Destroy;
var
    iStart: UInt64;
begin
    bGMainClosing := True;
    if oFTimer <> nil then
        oFTimer.Enabled := False;
    if oFUpdateThread <> nil then
    begin
        iStart := TThread.GetTickCount64;
        while not oFUpdateThread.Finished and (TThread.GetTickCount64 - iStart < UPDATE_EXIT_WAIT_MS) do
            Sleep(20);
        if oFUpdateThread.Finished then
            FreeAndNil(oFUpdateThread)
        else
        begin
            oFUpdateThread.FreeOnTerminate := True;
            oFUpdateThread := nil;
        end;
    end;
    if bFDirty and (oFConfig <> nil) then
    try
        oFConfig.SaveToFile(TAppConfig.sDefaultFileName);
    except
        // in chiusura un errore di scrittura non si segnala
    end;
    CloseMaxViews;
    RemoveTrayIcon;
    SetMouseHook(False);
    StopClickHook;
    RemoveTouchHook;
    if hFHotkeyWnd <> 0 then
    begin
        if bFHotkeyOk then
            UnregisterHotKey(hFHotkeyWnd, HK_LOCK);
        DeallocateHWnd(hFHotkeyWnd);
        hFHotkeyWnd := 0;
    end;
    StopTelemetry;
    FreeAndNil(oFHost);
    FreeAndNil(oFStore);
    inherited;
    FreeAndNil(oFConfig);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.BuildUI
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Creare contenitore, gestore degli MFD e barra comandi.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: gli MFD non vengono creati qui ma da ApplyConfig, in base
//** all'elenco della configurazione; qui si collegano gli eventi di
//** spostamento, ridimensionamento e cambio pagina che il gestore assegna a
//** ogni MFD. Barra: Setup, Gioco, Sblocca/Blocca layout, Esci e lo stato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.BuildUI;
var
    dPosX: Single;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: oMakeButton
    //** Parametri di ingresso: sAText: string; dAWidth: Single; mAClick: TNotifyEvent
    //** Parametri di uscita: Result: THoloButton
    //** Scopo: Creare un pulsante della barra comandi con testo, larghezza e gestore del click,
    //**        accodandolo ai precedenti.
    //** Data Ultima Modifica: 27/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function oMakeButton(const sAText: string; dAWidth: Single; mAClick: TNotifyEvent): THoloButton;
    begin
        Result := THoloButton.Create(Self);
        Result.Parent := oFToolbar;
        Result.sText := sAText;
        Result.SetBounds(dPosX, 0, dAWidth, TOOLBAR_H);
        Result.OnClick := mAClick;
        dPosX := dPosX + dAWidth + 6;
    end;

begin
    oFContainer := TLayout.Create(Self);
    oFContainer.Parent := Self;
    oFContainer.Align := TAlignLayout.Client;
    oFContainer.HitTest := False;

    oFHost := TMfdHost.Create(oFContainer);
    oFHost.mOnMoved := MfdMoved;
    oFHost.mOnResized := MfdResized;
    oFHost.mOnPageChanged := MfdPageChanged;
    oFHost.mOnMaximize := MfdMaximize;

    oFToolbar := TLayout.Create(Self);
    oFToolbar.Parent := oFContainer;
    oFToolbar.HitTest := False;
    oFToolbar.Width := TOOLBAR_W;
    oFToolbar.Height := BAR_H;

    dPosX := 0;
    // i testi dei pulsanti vengono scritti (nella lingua corrente) da UpdateToolbar
    oFBtnSetup := oMakeButton('', 100, BtnSetupClick);
    oFBtnGame := oMakeButton('', 100, BtnGameClick);
    oFBtnLock := oMakeButton('', 140, BtnLockClick);
    oFBtnExit := oMakeButton('', 80, BtnExitClick);
    oFStatus := oMakeButton('', TOOLBAR_W - dPosX, nil);
    oFStatus.bPassive := True;
    oFStatus.dFontSize := 10;

    // etichetta dei crediti sotto i pulsanti, larga quanto tutta la barra
    oFCredits := THoloButton.Create(Self);
    oFCredits.Parent := oFToolbar;
    oFCredits.SetBounds(0, TOOLBAR_H + CREDITS_GAP, TOOLBAR_W, CREDITS_H);
    oFCredits.bPassive := True;
    oFCredits.bKeepCase := True;
    oFCredits.dFontSize := 11;
    oFCredits.sText := sTr('main.credits', CREDITS_TEXT);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ApplyConfig
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Applicare la configurazione corrente a tutta l'interfaccia.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: imposta "sempre in primo piano", applica la skin scelta,
//** imposta le opzioni dei widget (saldo aUEC, SetWidgetShowBalance, e
//** comandi dagli MFD con il deposito in cui accodarli, SetWidgetCommands),
//** ricrea gli MFD dall'elenco (allocazione dinamica) nella modalita'
//** attuale (bloccato / sbloccato) passando loro l'ultimo pacchetto, poi
//** ricalcola la disposizione e gli stili Win32.
//** Durante la procedura del primo avvio (bFFirstBoot) gli MFD non vengono
//** creati: compaiono solo quando RunFirstBoot ha finito.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.ApplyConfig;
begin
    if oFConfig.bStayOnTop then
    begin
        if FormStyle <> TFormStyle.StayOnTop then
            FormStyle := TFormStyle.StayOnTop;
    end
    else if FormStyle <> TFormStyle.Normal then
        FormStyle := TFormStyle.Normal;

    sFAppliedSkinId := '';
    ApplySkin(oFConfig.sSkinId);
    SetWidgetShowBalance(oFConfig.bShowBalance);
    SetWidgetCommands(oFStore, oFConfig.bMfdCommands);
    SetWidgetContent3D(oFConfig.bContent3D);
    CloseMaxViews;
    oFHost.SetEditMode(not bFLocked);
    if bFFirstBoot then
        oFHost.Clear
    else
        oFHost.Rebuild(oFConfig, rFColors);
    oFHost.UpdateAll(rFFrame, bFConnected);
    oFContainer.Opacity := oFConfig.dOpacity;

    LayoutWidgets;
    UpdateToolbar;
    ApplyWindowStyles;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ApplySkin
//** Parametri di ingresso: sASkinId: string
//** Parametri di uscita: nessuno
//** Scopo: Applicare una skin a MFD e barra comandi (solo se diversa da quella attuale).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.ApplySkin(const sASkinId: string);
var
    oSkinClass: TSkinClass;
begin
    if SameText(sASkinId, sFAppliedSkinId) and (sFAppliedSkinId <> '') then
        Exit;
    oSkinClass := oFindSkin(sASkinId);
    if oSkinClass <> nil then
        rFColors := oSkinClass.rColors
    else
        rFColors := rDefaultSkinColors;
    sFAppliedSkinId := sASkinId;
    oFHost.SetColors(rFColors);
    oFBtnSetup.SetColors(rFColors);
    oFBtnGame.SetColors(rFColors);
    oFBtnLock.SetColors(rFColors);
    oFBtnExit.SetColors(rFColors);
    oFStatus.SetColors(rFColors);
    oFCredits.SetColors(rFColors);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateTestSkin
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: In modalita' TestApp, cambiare skin a ogni cambio di nave della simulazione.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: solo con l'opzione TestApp. Quando la classe della nave
//** simulata cambia (a piedi non succede nulla) passa alla skin piu' lontana
//** per tonalita' da quella attuale tra quelle non ancora usate nel giro
//** (sContrastSkinId): blu -> rosso -> blu... La prima nave vista non cambia
//** la skin. La skin non viene salvata: aprendo e salvando il Setup torna
//** quella scelta (ApplyConfig), e il giro riparte da li'.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateTestSkin;
var
    sClass: string;
begin
    if not bFTestApp or not rFFrame.bHasVehicle then
        Exit;
    sClass := rFFrame.rVehicle.sClassName;
    if (sClass = '') or SameText(sClass, sFTestVehicle) then
        Exit;
    if sFTestVehicle <> '' then
    begin
        if Length(aFTestSkins) = 0 then
            aFTestSkins := [sFAppliedSkinId];
        ApplySkin(sContrastSkinId(sFAppliedSkinId, aFTestSkins));
    end;
    sFTestVehicle := sClass;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.rMfdBaseSize
//** Parametri di ingresso: iAEntry: Integer
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni di partenza dell'MFD in posizione iAEntry dell'elenco.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: quelle salvate nella configurazione (Larghezza /
//** Altezza) o, se sono 0, quelle automatiche delle sue pagine nello stile
//** scelto (formato rettangolare: le due pagine affiancate). Il layout
//** Cockpit parte sempre da queste, cosi' rimpicciolire gli MFD per farli
//** stare nello schermo non si somma da un ricalcolo all'altro.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.rMfdBaseSize(iAEntry: Integer): TSizeF;
var
    rNatural: TSizeF;
begin
    rNatural := TMfdFrame.rNaturalSizeOf(oFConfig.aMfds[iAEntry].aPages, oFConfig.eWidgetStyle,
        oFConfig.aMfds[iAEntry].bDouble, oFConfig.aMfds[iAEntry].bVertical);
    Result := rNatural;
    if oFConfig.aMfds[iAEntry].iW > 0 then
        Result.Width := oFConfig.aMfds[iAEntry].iW;
    if oFConfig.aMfds[iAEntry].iH > 0 then
        Result.Height := oFConfig.aMfds[iAEntry].iH;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.LayoutWidgets
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Calcolare posizione e dimensioni di MFD, barra e finestra.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento (area di lavoro dello schermo scelto per gli MFD, senza la
//** barra di Windows):
//**  1. layout predefiniti:
//**     Orizzontale (Basso/Alto): gli MFD in fila, allineati al bordo
//**       inferiore/superiore e centrati in orizzontale; se non stanno in una
//**       riga si va a capo (righe successive verso il centro dello schermo);
//**       in Basso le righe si appoggiano sopra la barra comandi;
//**     Verticale (Destra/Sinistra): gli MFD in colonna, allineati al bordo
//**       destro/sinistro e centrati in verticale; se non stanno in una
//**       colonna se ne crea un'altra verso il centro;
//**     Cockpit: due blocchi di due colonne ai lati dello schermo, centro
//**       libero (bPlaceCockpit); gli MFD si rimpiccioliscono insieme se
//**       non ci stanno e, se toccano la barra comandi, stanno sopra di essa;
//**     se un MFD finirebbe sopra la barra comandi, il gruppo sale;
//**     le posizioni calcolate vengono memorizzate in X/Y della
//**     configurazione (diventano il punto di partenza del layout
//**     Personalizzato quando si trascina un MFD);
//**  2. Personalizzato: ogni MFD usa le sue X/Y, riportate dentro il desktop
//**     se (es. dopo aver staccato un monitor) finirebbe fuori;
//**  tutto si calcola sull'area di lavoro dello schermo scelto nel Setup
//**  (iDisplay; il principale se quello scelto non c'e' piu'); la barra
//**  comandi e' sempre in basso al centro di quello schermo;
//**  3. bloccato: la finestra copre solo l'unione dei rettangoli;
//**     sbloccato: la finestra copre tutto il desktop virtuale;
//**  4. i controlli vengono posizionati relativamente all'origine della
//**     finestra. Tutti gli MFD dell'elenco hanno il loro posto, anche se in
//**     quel momento sono nascosti;
//**  5. stile corazzato: ogni MFD ha la maniglia dal lato del centro dello
//**     schermo scelto (bGripRight se il suo centro e' nella meta' sinistra).
//**     Il layout viene ricalcolato anche dopo uno spostamento col mouse,
//**     quindi la maniglia cambia lato quando l'MFD passa dall'altra parte;
//**  6. passa ai widget i limiti e le aree di lavoro di tutti gli schermi,
//**     nelle coordinate del contenitore, per l'aggancio magnetico ai bordi
//**     (SetWidgetScreens);
//**  7. ricontrolla se gli MFD sono su uno schermo touch (UpdateTouchScreen);
//**  8. prima di tutto riporta nel contenitore gli MFD delle finestre a
//**     tutto schermo, lasciando aperte le finestre (CloseMaxViews(True)),
//**     alla fine li rimette a tutto schermo secondo il segno TuttoSchermo
//**     (ApplySavedMax, che riusa le finestre dello stesso monitor), libera
//**     quelle rimaste vuote (FreeSpareViews) e aggiorna i tasti "tutto
//**     schermo" (UpdateMaxButtons).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.LayoutWidgets;
var
    aRects: TArray<TRectF>;
    aAll: TWidgetLine;
    aLines: TArray<TWidgetLine>;
    rWorkArea, rDesktop, rUnion, rBarRect, rFormRect, rArea, rScreen, rScreenWork: TRectF;
    aScreens: TArray<TRectF>;
    iDisplay: Integer;
    dMargin, dGap, dPosX, dPosY, dLineL, dLineT, dLTop, dLLeft, dBlockH, dBarX, dMidX: Single;
    iFrame, iLineIndex, iItem, iEntry: Integer;
    oFrame: TMfdFrame;
    bHoriz: Boolean;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dAlong
    //** Parametri di ingresso: iAFrame: Integer; bAHoriz: Boolean
    //** Parametri di uscita: Result: Single
    //** Scopo: Dimensione di un MFD lungo la direzione della fila (larghezza in orizzontale,
    //**        altezza in verticale).
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dAlong(iAFrame: Integer; bAHoriz: Boolean): Single;
    begin
        if bAHoriz then
            Result := oFHost.oFrame(iAFrame).Width
        else
            Result := oFHost.oFrame(iAFrame).Height;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dLineLen
    //** Parametri di ingresso: aALine: TWidgetLine; bAHoriz: Boolean
    //** Parametri di uscita: Result: Single
    //** Scopo: Lunghezza di una fila di MFD, spazi tra gli MFD compresi.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dLineLen(const aALine: TWidgetLine; bAHoriz: Boolean): Single;
    var
        iPos: Integer;
    begin
        Result := 0;
        for iPos := 0 to High(aALine) do
        begin
            if iPos > 0 then
                Result := Result + dGap;
            Result := Result + dAlong(aALine[iPos], bAHoriz);
        end;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dLineThick
    //** Parametri di ingresso: aALine: TWidgetLine; bAHoriz: Boolean
    //** Parametri di uscita: Result: Single
    //** Scopo: Spessore di una fila di MFD, cioe' la dimensione trasversale dell'MFD piu' grande.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dLineThick(const aALine: TWidgetLine; bAHoriz: Boolean): Single;
    var
        iPos: Integer;
    begin
        Result := 0;
        for iPos := 0 to High(aALine) do
            Result := Max(Result, dAlong(aALine[iPos], not bAHoriz));
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: aSplitLines
    //** Parametri di ingresso: bAHoriz: Boolean; dALimit: Single
    //** Parametri di uscita: Result: TArray<TWidgetLine>
    //** Scopo: Dividere gli MFD in file che non superano dALimit.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function aSplitLines(bAHoriz: Boolean; dALimit: Single): TArray<TWidgetLine>;
    var
        aLine: TWidgetLine;
        dLen, dSize: Single;
        iPos: Integer;
    begin
        Result := nil;
        aLine := nil;
        dLen := 0;
        for iPos := 0 to High(aAll) do
        begin
            dSize := dAlong(aAll[iPos], bAHoriz);
            if (Length(aLine) > 0) and (dLen + dGap + dSize > dALimit) then
            begin
                SetLength(Result, Length(Result) + 1);
                Result[High(Result)] := aLine;
                aLine := nil;
                dLen := 0;
            end;
            if Length(aLine) > 0 then
                dLen := dLen + dGap;
            dLen := dLen + dSize;
            SetLength(aLine, Length(aLine) + 1);
            aLine[High(aLine)] := aAll[iPos];
        end;
        if Length(aLine) > 0 then
        begin
            SetLength(Result, Length(Result) + 1);
            Result[High(Result)] := aLine;
        end;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: bPlaceCockpit
    //** Parametri di ingresso: rAArea: TRectF
    //** Parametri di uscita: Result: Boolean
    //** Scopo: Layout Cockpit: due blocchi di due colonne ai lati di rAArea, centro libero.
    //** Data Ultima Modifica: 05/12/2026
    //***********************************************************************************************************
    //** Funzionamento: la prima meta' degli MFD (arrotondata per eccesso)
    //** va nel blocco sinistro, il resto nel destro; in ogni blocco gli MFD
    //** riempiono le righe dall'alto, due per riga: nel blocco sinistro prima
    //** la colonna esterna e poi l'interna, nel destro prima l'interna e poi
    //** l'esterna. Ogni colonna e' larga quanto il suo MFD piu' largo, ogni
    //** riga alta quanto il suo MFD piu' alto; nel blocco sinistro gli MFD
    //** sono allineati a sinistra nella colonna, nel destro a destra. Se i
    //** blocchi non stanno in rAArea (in larghezza con almeno uno spazio fra
    //** i due, o in altezza) tutti gli MFD vengono rimpiccioliti dello stesso
    //** fattore (non sotto il 30%), partendo dalle dimensioni di partenza
    //** (rMfdBaseSize). I due blocchi sono centrati in verticale con la
    //** stessa cima. True se nessun MFD tocca la barra comandi.
    //***********************************************************************************************************
    //***********************************************************************************************************
    function bPlaceCockpit(const rAArea: TRectF): Boolean;
    var
        aBase: TArray<TSizeF>;
        aColW: array[0..1, 0..1] of Single;     // [blocco, colonna] (non scalate)
        aRowH: array[0..1] of TArray<Single>;   // [blocco][riga] (non scalate)
        aFirst, aCount, aRows: array[0..1] of Integer;
        dScale, dSumW, dGapsW, dSumH, dBlockH, dMaxH, dTop, dRowY, dColX, dCellW: Single;
        iBlock, iSlot, iItem, iRow, iCol: Integer;
        rBarZone: TRectF;
    begin
        Result := True;
        if Length(aAll) = 0 then
            Exit;
        SetLength(aBase, Length(aAll));
        for iItem := 0 to High(aAll) do
            aBase[iItem] := rMfdBaseSize(oFHost.oFrame(aAll[iItem]).iIndex);
        aCount[0] := (Length(aAll) + 1) div 2;
        aCount[1] := Length(aAll) - aCount[0];
        aFirst[0] := 0;
        aFirst[1] := aCount[0];

        // misure non scalate di colonne e righe
        for iBlock := 0 to 1 do
        begin
            aRows[iBlock] := (aCount[iBlock] + 1) div 2;
            SetLength(aRowH[iBlock], aRows[iBlock]);
            for iRow := 0 to aRows[iBlock] - 1 do
                aRowH[iBlock][iRow] := 0;
            aColW[iBlock, 0] := 0;
            aColW[iBlock, 1] := 0;
            for iSlot := 0 to aCount[iBlock] - 1 do
            begin
                iItem := aFirst[iBlock] + iSlot;
                iRow := iSlot div 2;
                iCol := iSlot mod 2;
                aColW[iBlock, iCol] := Max(aColW[iBlock, iCol], aBase[iItem].Width);
                aRowH[iBlock][iRow] := Max(aRowH[iBlock][iRow], aBase[iItem].Height);
            end;
        end;

        // scala comune per stare in rAArea
        dSumW := 0;
        dGapsW := dGap;                       // almeno uno spazio fra i due blocchi
        dScale := 1;
        for iBlock := 0 to 1 do
        begin
            dSumW := dSumW + aColW[iBlock, 0] + aColW[iBlock, 1];
            if aColW[iBlock, 1] > 0 then
                dGapsW := dGapsW + dGap;
            dSumH := 0;
            for iRow := 0 to aRows[iBlock] - 1 do
                dSumH := dSumH + aRowH[iBlock][iRow];
            if dSumH > 0 then
                dScale := Min(dScale, (rAArea.Height - (aRows[iBlock] - 1) * dGap) / dSumH);
        end;
        if dSumW > 0 then
            dScale := Min(dScale, (rAArea.Width - dGapsW) / dSumW);
        dScale := Max(0.3, dScale);

        // cima comune: blocchi centrati in verticale
        dMaxH := 0;
        for iBlock := 0 to 1 do
        begin
            dBlockH := 0;
            for iRow := 0 to aRows[iBlock] - 1 do
            begin
                if iRow > 0 then
                    dBlockH := dBlockH + dGap;
                dBlockH := dBlockH + aRowH[iBlock][iRow] * dScale;
            end;
            dMaxH := Max(dMaxH, dBlockH);
        end;
        dTop := Max(rAArea.Top, rAArea.Top + (rAArea.Height - dMaxH) / 2);

        rBarZone := rBarRect;
        rBarZone.Inflate(dGap, dGap);
        for iBlock := 0 to 1 do
        begin
            dRowY := dTop;
            for iRow := 0 to aRows[iBlock] - 1 do
            begin
                for iCol := 0 to 1 do
                begin
                    iSlot := iRow * 2 + iCol;
                    if iSlot >= aCount[iBlock] then
                        Break;
                    iItem := aFirst[iBlock] + iSlot;
                    dCellW := aColW[iBlock, iCol] * dScale;
                    if iBlock = 0 then
                    begin
                        dColX := rAArea.Left;
                        if iCol = 1 then
                            dColX := dColX + aColW[0, 0] * dScale + dGap;
                        aRects[aAll[iItem]] := RectF(dColX, dRowY, dColX + aBase[iItem].Width * dScale,
                            dRowY + aBase[iItem].Height * dScale);
                    end
                    else
                    begin
                        dColX := rAArea.Right;
                        if (iCol = 0) and (aColW[1, 1] > 0) then
                            dColX := dColX - aColW[1, 1] * dScale - dGap;
                        aRects[aAll[iItem]] := RectF(dColX - aBase[iItem].Width * dScale, dRowY, dColX,
                            dRowY + aBase[iItem].Height * dScale);
                    end;
                    if dCellW > 0 then
                        Result := Result and not aRects[aAll[iItem]].IntersectsWith(rBarZone);
                end;
                dRowY := dRowY + aRowH[iBlock][iRow] * dScale + dGap;
            end;
        end;
    end;

begin
    // gli MFD a tutto schermo tornano nel contenitore: il layout li considera tutti al loro posto (le
    // finestre restano aperte, vuote, e si riusano alla fine)
    CloseMaxViews(True);
    // area di lavoro dello schermo scelto per gli MFD (il principale se non c'e' piu')
    rWorkArea := rDisplayWorkArea(oFConfig.iDisplay);
    rDesktop := RectF(Screen.DesktopLeft, Screen.DesktopTop, Screen.DesktopLeft + Screen.DesktopWidth,
        Screen.DesktopTop + Screen.DesktopHeight);
    dMargin := oFConfig.iMargin;
    dGap := oFConfig.iSpacing;

    SetLength(aRects, oFHost.iCount);
    SetLength(aAll, oFHost.iCount);
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        aRects[iFrame] := RectF(0, 0, 0, 0);
        aAll[iFrame] := iFrame;
    end;

    // barra comandi: sempre in basso al centro dello schermo degli MFD
    dBarX := rWorkArea.Left + (rWorkArea.Width - TOOLBAR_W) / 2;
    rBarRect := RectF(dBarX, rWorkArea.Bottom - dMargin - BAR_H, dBarX + TOOLBAR_W, rWorkArea.Bottom - dMargin);

    if oFConfig.eLayout = lmCustom then
    begin
        for iFrame := 0 to oFHost.iCount - 1 do
        begin
            oFrame := oFHost.oFrame(iFrame);
            iEntry := oFrame.iIndex;
            dPosX := oFConfig.aMfds[iEntry].iX;
            dPosY := oFConfig.aMfds[iEntry].iY;
            // dentro il desktop (es. un monitor staccato): almeno l'MFD intero se ci sta
            dPosX := Max(rDesktop.Left, Min(dPosX, rDesktop.Right - oFrame.Width));
            dPosY := Max(rDesktop.Top, Min(dPosY, rDesktop.Bottom - oFrame.Height));
            aRects[iFrame] := RectF(dPosX, dPosY, dPosX + oFrame.Width, dPosY + oFrame.Height);
        end;
    end
    else if oFConfig.eLayout = lmCockpit then
    begin
        // prima su tutta l'altezza; se un MFD tocca la barra comandi, sopra la barra
        rArea := RectF(rWorkArea.Left + dMargin, rWorkArea.Top + dMargin, rWorkArea.Right - dMargin,
            rWorkArea.Bottom - dMargin);
        if not bPlaceCockpit(rArea) then
        begin
            rArea.Bottom := rBarRect.Top - dGap;
            bPlaceCockpit(rArea);
        end;
    end
    else if oFConfig.eLayout in [lmBottom, lmTop] then
    begin
        bHoriz := True;
        aLines := aSplitLines(bHoriz, rWorkArea.Width - 2 * dMargin);
        if oFConfig.eLayout = lmBottom then
            dPosY := rBarRect.Top - dGap          // la fila in basso si appoggia sopra la barra
        else
            dPosY := rWorkArea.Top + dMargin;
        for iLineIndex := 0 to High(aLines) do
        begin
            dLineL := dLineLen(aLines[iLineIndex], bHoriz);
            dLineT := dLineThick(aLines[iLineIndex], bHoriz);
            dPosX := rWorkArea.Left + (rWorkArea.Width - dLineL) / 2;
            if oFConfig.eLayout = lmBottom then
                dLTop := dPosY - dLineT
            else
                dLTop := dPosY;
            for iItem in aLines[iLineIndex] do
            begin
                oFrame := oFHost.oFrame(iItem);
                if oFConfig.eLayout = lmBottom then
                    aRects[iItem] := RectF(dPosX, dLTop + dLineT - oFrame.Height, dPosX + oFrame.Width,
                        dLTop + dLineT)
                else
                    aRects[iItem] := RectF(dPosX, dLTop, dPosX + oFrame.Width, dLTop + oFrame.Height);
                dPosX := dPosX + oFrame.Width + dGap;
            end;
            if oFConfig.eLayout = lmBottom then
                dPosY := dLTop - dGap
            else
                dPosY := dLTop + dLineT + dGap;
        end;
    end
    else
    begin
        bHoriz := False;
        aLines := aSplitLines(bHoriz, rWorkArea.Height - 2 * dMargin);
        dBlockH := 0;
        for iLineIndex := 0 to High(aLines) do
            dBlockH := Max(dBlockH, dLineLen(aLines[iLineIndex], bHoriz));
        dLTop := Max(rWorkArea.Top + dMargin, rWorkArea.Top + (rWorkArea.Height - dBlockH) / 2);
        if oFConfig.eLayout = lmRight then
            dPosX := rWorkArea.Right - dMargin
        else
            dPosX := rWorkArea.Left + dMargin;
        for iLineIndex := 0 to High(aLines) do
        begin
            dLineL := dLineLen(aLines[iLineIndex], bHoriz);
            dLineT := dLineThick(aLines[iLineIndex], bHoriz);
            if oFConfig.eLayout = lmRight then
                dLLeft := dPosX - dLineT
            else
                dLLeft := dPosX;
            dPosY := dLTop + (dBlockH - dLineL) / 2;
            for iItem in aLines[iLineIndex] do
            begin
                oFrame := oFHost.oFrame(iItem);
                if oFConfig.eLayout = lmRight then
                    aRects[iItem] := RectF(dLLeft + dLineT - oFrame.Width, dPosY, dLLeft + dLineT,
                        dPosY + oFrame.Height)
                else
                    aRects[iItem] := RectF(dLLeft, dPosY, dLLeft + oFrame.Width, dPosY + oFrame.Height);
                dPosY := dPosY + oFrame.Height + dGap;
            end;
            if oFConfig.eLayout = lmRight then
                dPosX := dLLeft - dGap
            else
                dPosX := dLLeft + dLineT + dGap;
        end;
    end;

    // layout verticali e in alto: se qualche MFD finirebbe sopra la barra
    // comandi, tutto il gruppo sale quanto basta (senza superare il bordo superiore)
    if oFConfig.eLayout in [lmTop, lmRight, lmLeft] then
    begin
        dPosY := 0;
        for iFrame := 0 to High(aRects) do
            if (aRects[iFrame].Right > rBarRect.Left - dGap) and
                (aRects[iFrame].Left < rBarRect.Right + dGap) then
                dPosY := Max(dPosY, aRects[iFrame].Bottom - (rBarRect.Top - dGap));
        if dPosY > 0 then
        begin
            dLTop := rWorkArea.Bottom;
            for iFrame := 0 to High(aRects) do
                dLTop := Min(dLTop, aRects[iFrame].Top);
            dPosY := Min(dPosY, Max(0, dLTop - (rWorkArea.Top + dMargin)));
            for iFrame := 0 to High(aRects) do
                aRects[iFrame].Offset(0, -dPosY);
        end;
    end;

    // posizioni calcolate -> X/Y (punto di partenza del layout Personalizzato)
    if oFConfig.eLayout <> lmCustom then
        for iFrame := 0 to High(aRects) do
        begin
            iEntry := oFHost.oFrame(iFrame).iIndex;
            oFConfig.aMfds[iEntry].iX := Round(aRects[iFrame].Left);
            oFConfig.aMfds[iEntry].iY := Round(aRects[iFrame].Top);
        end;

    // da bloccato la barra e' nascosta (icona nella tray): la finestra copre solo gli MFD
    rUnion := rBarRect;
    if bFLocked and (Length(aRects) > 0) then
        rUnion := aRects[0];
    for iFrame := 0 to High(aRects) do
        rUnion := TRectF.Union(rUnion, aRects[iFrame]);
    if bFLocked then
    begin
        rFormRect := rUnion;
        rFormRect.Inflate(2, 2);
    end
    else
        rFormRect := rDesktop;
    rFFormOrigin := rFormRect.TopLeft;
    SetBounds(Round(rFormRect.Left), Round(rFormRect.Top), Round(rFormRect.Width), Round(rFormRect.Height));

    // stile corazzato: la maniglia va dal lato del centro dello schermo (meta' della risoluzione
    // orizzontale): a destra per gli MFD nella meta' sinistra, a sinistra per quelli nella destra
    dMidX := rDisplayBounds(oFConfig.iDisplay).CenterPoint.X;
    for iFrame := 0 to High(aRects) do
    begin
        oFHost.oFrame(iFrame).SetBounds(aRects[iFrame].Left - rFFormOrigin.X,
            aRects[iFrame].Top - rFFormOrigin.Y, aRects[iFrame].Width, aRects[iFrame].Height);
        oFHost.oFrame(iFrame).bGripRight := aRects[iFrame].CenterPoint.X < dMidX;
    end;
    oFToolbar.Position.Point := PointF(rBarRect.Left - rFFormOrigin.X, rBarRect.Top - rFFormOrigin.Y);

    // bordi degli schermi (e delle aree di lavoro) che attirano gli MFD, nelle coordinate del contenitore
    aScreens := nil;
    for iDisplay := 0 to Screen.DisplayCount - 1 do
    begin
        rScreen := Screen.Displays[iDisplay].Bounds;
        rScreenWork := Screen.Displays[iDisplay].WorkArea;
        rScreen.Offset(-rFFormOrigin.X, -rFFormOrigin.Y);
        rScreenWork.Offset(-rFFormOrigin.X, -rFFormOrigin.Y);
        aScreens := aScreens + [rScreen];
        if rScreenWork <> rScreen then
            aScreens := aScreens + [rScreenWork];
    end;
    SetWidgetScreens(aScreens);
    UpdateTouchScreen;
    // gruppi a tutto schermo sugli altri monitor e stato dei tasti "tutto schermo"
    ApplySavedMax;
    FreeSpareViews;
    UpdateMaxButtons;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ApplyWindowStyles
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Applicare gli stili Win32 dell'overlay.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: in modalita' bloccata aggiunge WS_EX_NOACTIVATE (il gioco
//** non perde il fuoco) e WS_EX_TRANSPARENT (i click attraversano la
//** finestra), tranne quando il mouse e' sulla barra comandi o su un tasto di
//** cambio pagina, o e' aperta una finestra di dialogo: in quei casi la
//** finestra riceve i click. Se gli MFD sono su uno schermo touch
//** (bFTouchScreen) WS_EX_TRANSPARENT non si mette mai: col dito non c'e' il
//** passaggio del mouse che renderebbe cliccabile la finestra, e il tocco
//** deve arrivare agli MFD; la finestra copre solo gli MFD e i pixel
//** completamente trasparenti lasciano comunque passare. In modalita'
//** sbloccata li rimuove entrambi (gli MFD si trascinano). La trasparenza
//** per-pixel e' gestita da FMX (Transparency = True nel .fmx). Prima
//** installa la procedura che intercetta i tocchi (InstallTouchHook) e toglie
//** la registrazione al tocco di Windows 7 (DisableLegacyTouch).
//** Da bloccata toglie l'applicazione dalla barra delle applicazioni e da
//** Alt+Tab (SetTaskbarHidden) sia per il form sia per la finestra nascosta
//** dell'applicazione FMX (ApplicationHWND), che e' quella che possiede il
//** pulsante: resta solo l'icona nella tray. Da sbloccata li rimette.
//** Alla fine avvia o ferma l'hook dei clic sopra gli MFD (UpdateClickHook).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.ApplyWindowStyles;
var
    hWindow: HWND;
    iExStyle, iNewExStyle: NativeInt;
begin
    if Handle = nil then
        Exit;
    hWindow := FmxHandleToHWND(Handle);
    if hWindow = 0 then
        Exit;
    InstallTouchHook(hWindow);
    DisableLegacyTouch(hWindow);
    iExStyle := GetWindowLongPtr(hWindow, GWL_EXSTYLE);
    iNewExStyle := iExStyle and not NativeInt(WS_EX_TRANSPARENT or WS_EX_NOACTIVATE);
    if bFLocked then
    begin
        iNewExStyle := iNewExStyle or WS_EX_NOACTIVATE;
        if not (bFToolbarHot or bFPageButtonHot or bFDialogOpen or bFTouchScreen) then
            iNewExStyle := iNewExStyle or WS_EX_TRANSPARENT;
    end;
    if iNewExStyle <> iExStyle then
    begin
        SetWindowLongPtr(hWindow, GWL_EXSTYLE, iNewExStyle);
        TouchLog(Format('stile esteso $%x: trasparente ai click = %s, bloccato = %s, touch = %s',
            [iNewExStyle, BoolToStr((iNewExStyle and WS_EX_TRANSPARENT) <> 0, True), BoolToStr(bFLocked, True),
            BoolToStr(bFTouchScreen, True)]));
    end;
    SetTaskbarHidden(hWindow, bFLocked, bFFormAppWnd);
    SetTaskbarHidden(ApplicationHWND, bFLocked, bFAppAppWnd);
    UpdateClickHook;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.SetTaskbarHidden
//** Parametri di ingresso: hAWindow: HWND; bAHide: Boolean; var bAHadAppWindow: Boolean
//** Parametri di uscita: bAHadAppWindow (se la finestra aveva WS_EX_APPWINDOW)
//** Scopo: Togliere o rimettere una finestra nella barra delle applicazioni e in Alt+Tab.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: per nascondere aggiunge WS_EX_TOOLWINDOW e toglie
//** WS_EX_APPWINDOW (ricordando se c'era); per rimettere fa il contrario.
//** Se lo stile cambia e la finestra e' visibile aggiorna subito la barra
//** (ShowTaskbarButton); il pulsante viene rimesso solo alle finestre che lo
//** avrebbero normalmente (WS_EX_APPWINDOW o senza finestra proprietaria).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.SetTaskbarHidden(hAWindow: HWND; bAHide: Boolean; var bAHadAppWindow: Boolean);
var
    iExStyle, iNewExStyle: NativeInt;
begin
    if hAWindow = 0 then
        Exit;
    iExStyle := GetWindowLongPtr(hAWindow, GWL_EXSTYLE);
    if bAHide then
    begin
        if (iExStyle and WS_EX_APPWINDOW) <> 0 then
            bAHadAppWindow := True;
        iNewExStyle := (iExStyle and not NativeInt(WS_EX_APPWINDOW)) or WS_EX_TOOLWINDOW;
    end
    else
    begin
        iNewExStyle := iExStyle and not NativeInt(WS_EX_TOOLWINDOW);
        if bAHadAppWindow then
            iNewExStyle := iNewExStyle or WS_EX_APPWINDOW;
        bAHadAppWindow := False;
    end;
    if iNewExStyle = iExStyle then
        Exit;
    SetWindowLongPtr(hAWindow, GWL_EXSTYLE, iNewExStyle);
    if not IsWindowVisible(hAWindow) then
        Exit;
    if bAHide then
        ShowTaskbarButton(hAWindow, False)
    else if ((iNewExStyle and WS_EX_APPWINDOW) <> 0) or (GetWindow(hAWindow, GW_OWNER) = 0) then
        ShowTaskbarButton(hAWindow, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ShowTaskbarButton
//** Parametri di ingresso: hAWindow: HWND; bAShow: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Mostrare o togliere subito il pulsante della finestra nella barra delle applicazioni.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: cambiare WS_EX_TOOLWINDOW su una finestra gia' visibile
//** non aggiorna da solo la barra delle applicazioni: si usa ITaskbarList
//** (AddTab / DeleteTab). COM viene inizializzato se il thread non lo e'
//** ancora (e rilasciato alla fine). Se l'interfaccia non e' disponibile non
//** fa nulla (il pulsante si aggiorna al prossimo cambio di stato della
//** finestra).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.ShowTaskbarButton(hAWindow: HWND; bAShow: Boolean);
var
    oTaskbar: ITaskbarList;
    bComInit: Boolean;
begin
    bComInit := Succeeded(CoInitializeEx(nil, COINIT_APARTMENTTHREADED));
    try
        if Succeeded(CoCreateInstance(TASKBAR_LIST_CLSID, nil, CLSCTX_INPROC_SERVER, ITaskbarList,
            oTaskbar)) and Succeeded(oTaskbar.HrInit) then
        begin
            if bAShow then
                oTaskbar.AddTab(hAWindow)
            else
                oTaskbar.DeleteTab(hAWindow);
        end;
        oTaskbar := nil;
    finally
        if bComInit then
            CoUninitialize;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.InstallTouchHook
//** Parametri di ingresso: hAWindow: HWND
//** Parametri di uscita: nessuno
//** Scopo: Mettere TouchWndProc davanti alla procedura della finestra Win32 di FMX.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: una volta per finestra; se FMX ha ricreato la finestra
//** (handle diverso) la procedura si rimette su quella nuova.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.InstallTouchHook(hAWindow: HWND);
begin
    if (hAWindow = 0) or (hAWindow = hGTouchWnd) then
        Exit;
    oGTouchForm := Self;
    iGFormWndProc := SetWindowLongPtr(hAWindow, GWLP_WNDPROC, LONG_PTR(@TouchWndProc));
    hGTouchWnd := hAWindow;
    TouchLog(Format('procedura installata: finestra $%x, procedura originale $%x', [hAWindow, iGFormWndProc]));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.DisableLegacyTouch
//** Parametri di ingresso: hAWindow: HWND
//** Parametri di uscita: nessuno
//** Scopo: Togliere alla finestra la registrazione al tocco di Windows 7 (WM_TOUCH).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: FMX registra le sue finestre con RegisterTouchWindow per
//** ricevere WM_TOUCH; una finestra registrata cosi' non riceve i messaggi
//** WM_POINTER, quindi TouchWndProc non vedrebbe i tocchi e Windows li
//** trasformerebbe comunque in mouse. HoloTelemetry non usa i gesti di FMX:
//** se la finestra e' registrata (IsTouchWindow) la registrazione si toglie.
//** Da sbloccato i tocchi non gestiti diventano mouse come prima (DefWindowProc).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.DisableLegacyTouch(hAWindow: HWND);
begin
    if hAWindow = 0 then
        Exit;
    try
        if HoloIsTouchWindow(hAWindow, nil) then
            TouchLog(Format('finestra $%x registrata a WM_TOUCH: tolta = %s',
                [hAWindow, BoolToStr(HoloUnregisterTouchWindow(hAWindow), True)]));
    except
        // senza le funzioni del tocco (Windows molto vecchio) non c'e' nulla da togliere
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.RemoveTouchHook
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Rimettere la procedura originale della finestra (in chiusura).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: la rimette solo se nessun altro ha sostituito la
//** procedura dopo di noi; in ogni caso TouchWndProc smette di gestire i
//** tocchi (oGTouchForm = nil) e passa tutto alla procedura originale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.RemoveTouchHook;
begin
    oGTouchForm := nil;
    if (hGTouchWnd <> 0) and IsWindow(hGTouchWnd) and
        (GetWindowLongPtr(hGTouchWnd, GWLP_WNDPROC) = LONG_PTR(@TouchWndProc)) then
    begin
        SetWindowLongPtr(hGTouchWnd, GWLP_WNDPROC, iGFormWndProc);
        hGTouchWnd := 0;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateTouchScreen
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Capire se gli MFD sono su uno schermo touch.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con il layout bloccato si cercano fra i dispositivi di
//** puntamento di Windows (GetPointerDevices) quelli di tipo touch e lo
//** schermo a cui Windows associa ognuno. Gli MFD sono su uno schermo touch
//** se il centro di almeno un MFD visibile cade su uno di quegli schermi:
//** quello diventa hFTouchMonitor. Da sbloccato vale False. Viene
//** ricontrollato dopo ogni disposizione degli MFD e ogni TOUCH_CHECK_SECONDS
//** (schermo collegato dopo); se cambia, riapplica gli stili della finestra.
//** Ogni volta toglie anche la registrazione al tocco di Windows 7, se FMX
//** l'avesse rimessa (DisableLegacyTouch). Con lo schermo touch installa
//** l'hook del mouse (SetMouseHook), senza lo toglie. Ricorda anche lo
//** schermo touch degli MFD e tutti gli schermi touch.
//** Se le funzioni di Windows non ci sono vale False.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateTouchScreen;
var
    aDevices: TArray<TPointerDeviceInfo>;
    aTouch: TArray<HMONITOR>;
    iCount: UINT32;
    iDevice, iFrame, iTouch: Integer;
    hWindow: HWND;
    hTarget, hFrame: HMONITOR;
    rPoint: TPoint;
    bTouch: Boolean;
begin
    bTouch := False;
    hWindow := 0;
    hTarget := 0;
    iTouch := -1;
    aFTouchMonitors := nil;
    if Handle <> nil then
        hWindow := FmxHandleToHWND(Handle);
    DisableLegacyTouch(hWindow);
    if bFLocked and (hWindow <> 0) and (oFHost <> nil) then
    try
        iCount := 0;
        if HoloGetPointerDevices(iCount, nil) and (iCount > 0) then
        begin
            SetLength(aDevices, iCount);
            if HoloGetPointerDevices(iCount, @aDevices[0]) then
                for iDevice := 0 to Integer(iCount) - 1 do
                    if aDevices[iDevice].iDeviceType = POINTER_DEVICE_TOUCH then
                    begin
                        aTouch := aTouch + [aDevices[iDevice].hScreen];
                        if not bGTouchDevicesLogged then
                            TouchLog(Format('dispositivo %d: "%s", contatti %d, associato da Windows allo ' +
                                'schermo $%x', [iDevice, string(PWideChar(@aDevices[iDevice].aProduct[0])),
                                aDevices[iDevice].iMaxContacts, aDevices[iDevice].hScreen]));
                    end;
        end;
        aFTouchMonitors := aTouch;
        for iFrame := 0 to oFHost.iCount - 1 do
        begin
            if not oFHost.oFrame(iFrame).Visible then
                Continue;
            rPoint := rFrameScreenCenter(oFHost.oFrame(iFrame));
            hFrame := MonitorFromPoint(rPoint, MONITOR_DEFAULTTONEAREST);
            if not bGTouchDevicesLogged then
                TouchLog(Format('MFD %d: centro %d, %d sullo schermo $%x', [iFrame, rPoint.X, rPoint.Y,
                    hFrame]));
            for iDevice := 0 to High(aTouch) do
                if (iTouch < 0) and (aTouch[iDevice] = hFrame) then
                begin
                    iTouch := iDevice;
                    hTarget := hFrame;
                end;
        end;
        bGTouchDevicesLogged := True;
        bTouch := iTouch >= 0;
    except
        bTouch := False;
    end;
    if bTouch then
        hFTouchMonitor := hTarget
    else
        hFTouchMonitor := 0;
    if bTouch = bFTouchScreen then
        Exit;
    TouchLog(Format('schermo touch degli MFD: %s (schermo $%x)', [BoolToStr(bTouch, True), hTarget]));
    bFTouchScreen := bTouch;
    if not bTouch then
    begin
        iFTouchPointer := -1;
        iFTouchFrame := -1;
    end;
    SetMouseHook(bTouch);
    ApplyWindowStyles;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.rFormPoint
//** Parametri di ingresso: oAForm: TCommonCustomForm; rAScreen: TPoint
//** Parametri di uscita: Result: TPointF
//** Scopo: Punto dello schermo (pixel fisici) nelle coordinate FMX di una finestra.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: ScreenToClient di Win32 sulla finestra, poi diviso per la
//** sua scala (zoom di Windows del suo monitor): vale per la finestra
//** principale e per quelle a tutto schermo, ognuna con la sua scala. Senza
//** finestra un punto lontano da tutto.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.rFormPoint(oAForm: TCommonCustomForm; const rAScreen: TPoint): TPointF;
var
    hWindow: HWND;
    rPoint: TPoint;
    dScale: Single;
begin
    Result := PointF(-100000, -100000);
    if (oAForm = nil) or (oAForm.Handle = nil) then
        Exit;
    hWindow := FmxHandleToHWND(oAForm.Handle);
    if hWindow = 0 then
        Exit;
    rPoint := rAScreen;
    Winapi.Windows.ScreenToClient(hWindow, rPoint);
    dScale := oAForm.Handle.Scale;
    if dScale <= 0 then
        dScale := 1;
    Result := PointF(rPoint.X / dScale, rPoint.Y / dScale);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.rFramePoint
//** Parametri di ingresso: oAFrame: TMfdFrame; rAScreen: TPoint
//** Parametri di uscita: Result: TPointF
//** Scopo: Punto dello schermo (pixel fisici) nelle coordinate della finestra in cui sta l'MFD.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: la finestra e' quella a tutto schermo se l'MFD e' li'
//** (Root del controllo), altrimenti la principale; il punto si passa poi
//** ai metodi dell'MFD che lo vogliono "in coordinate della finestra".
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.rFramePoint(oAFrame: TMfdFrame; const rAScreen: TPoint): TPointF;
begin
    if (oAFrame <> nil) and (oAFrame.Root <> nil) and (oAFrame.Root.GetObject is TCommonCustomForm) then
        Result := rFormPoint(TCommonCustomForm(oAFrame.Root.GetObject), rAScreen)
    else
        Result := rFormPoint(Self, rAScreen);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.bHandleTouch
//** Parametri di ingresso: iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM
//** Parametri di uscita: iAResult: LRESULT; Result: Boolean
//** Scopo: Gestire un messaggio WM_POINTER di un tocco; True se e' gestito (non va a FMX).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: solo con il layout bloccato e per dita e penne (il mouse
//** segue la strada normale; da sbloccato il tocco resta mouse per spostare
//** gli MFD). WM_POINTERACTIVATE risponde "non attivare" (il gioco resta in
//** primo piano). Il primo dito che tocca un MFD viene seguito fino a quando
//** si alza (TouchUp dell'MFD); gli altri dita, e i tocchi fuori dagli MFD,
//** vengono solo consumati, cosi' nessun tocco diventa mouse. Se Windows
//** toglie il dito alla finestra (WM_POINTERCAPTURECHANGED) il tocco viene
//** annullato e il messaggio prosegue. Se arriva un WM_TOUCH (finestra
//** registrata al tocco di Windows 7, che non riceverebbe WM_POINTER) la
//** registrazione viene tolta subito (DisableLegacyTouch) e il messaggio
//** prosegue: dal tocco successivo arrivano i WM_POINTER.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.bHandleTouch(iAMsg: UINT; iAWParam: WPARAM; iALParam: LPARAM; hAWnd: HWND;
    out iAResult: LRESULT): Boolean;
var
    iPointer, iFrame: Integer;
    iKind: DWORD;
    rScreen: TPoint;
    rPoint: TPointF;
begin
    Result := False;
    iAResult := 0;
    if not ((iAMsg = WM_HOLO_POINTERDOWN) or (iAMsg = WM_HOLO_POINTERUPDATE) or (iAMsg = WM_HOLO_POINTERUP) or
        (iAMsg = WM_HOLO_POINTERACTIVATE) or (iAMsg = WM_HOLO_POINTERCAPTURECHANGED) or
        (iAMsg = WM_HOLO_TOUCH)) then
        Exit;
    iPointer := Integer(iAWParam and $FFFF);
    if iAMsg = WM_HOLO_TOUCH then
    begin
        DisableLegacyTouch(hAWnd);
        Exit;
    end;
    if iAMsg = WM_HOLO_POINTERCAPTURECHANGED then
    begin
        if (iPointer = iFTouchPointer) and (iFTouchFrame >= 0) and (iFTouchFrame < oFHost.iCount) then
            oFHost.oFrame(iFTouchFrame).TouchCancel;
        if iPointer = iFTouchPointer then
        begin
            iFTouchPointer := -1;
            iFTouchFrame := -1;
        end;
        Exit;
    end;
    if not bFLocked or bGMainClosing or (oFHost = nil) then
        Exit;
    iKind := 0;
    try
        if not HoloGetPointerType(UINT32(iPointer), iKind) then
        begin
            TouchLog(Format('GetPointerType(%d) fallita', [iPointer]));
            Exit;
        end;
    except
        TouchLog('GetPointerType non disponibile');
        Exit;
    end;
    if (iKind <> POINTER_KIND_TOUCH) and (iKind <> POINTER_KIND_PEN) then
        Exit;
    Result := True;
    if iAMsg = WM_HOLO_POINTERACTIVATE then
    begin
        iAResult := POINTER_NO_ACTIVATE;
        Exit;
    end;
    if bFDialogOpen then
        Exit;
    // punto dello schermo (pixel fisici): ogni MFD lo converte nelle coordinate della sua finestra
    rScreen := Point(SmallInt(iALParam and $FFFF), SmallInt((iALParam shr 16) and $FFFF));
    if iAMsg = WM_HOLO_POINTERDOWN then
    begin
        if iFTouchPointer >= 0 then
            Exit;
        for iFrame := 0 to oFHost.iCount - 1 do
            if oFHost.oFrame(iFrame).bTouchDown(rFramePoint(oFHost.oFrame(iFrame), rScreen)) then
            begin
                iFTouchPointer := iPointer;
                iFTouchFrame := iFrame;
                Break;
            end;
        TouchLog(Format('tocco %d (tipo %d) in %d, %d: MFD %d', [iPointer, iKind, rScreen.X, rScreen.Y,
            iFTouchFrame]));
    end
    else if (iAMsg = WM_HOLO_POINTERUP) and (iPointer = iFTouchPointer) then
    begin
        if (iFTouchFrame >= 0) and (iFTouchFrame < oFHost.iCount) then
        begin
            rPoint := rFramePoint(oFHost.oFrame(iFTouchFrame), rScreen);
            oFHost.oFrame(iFTouchFrame).TouchUp(rPoint);
        end;
        iFTouchPointer := -1;
        iFTouchFrame := -1;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.SetMouseHook
//** Parametri di ingresso: bAActive: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Installare o togliere l'hook del mouse di basso livello (MouseHookProc).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: l'hook gira nel thread principale (che ha il ciclo dei
//** messaggi); serve solo con gli MFD su uno schermo touch.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.SetMouseHook(bAActive: Boolean);
begin
    if bAActive and (hGMouseHook = 0) then
    begin
        oGTouchForm := Self;
        hGMouseHook := SetWindowsHookEx(HOOK_MOUSE_LL, @MouseHookProc, HInstance, 0);
        TouchLog(Format('hook del mouse installato: %s', [BoolToStr(hGMouseHook <> 0, True)]));
    end
    else if not bAActive and (hGMouseHook <> 0) then
    begin
        UnhookWindowsHookEx(hGMouseHook);
        hGMouseHook := 0;
        bFHookTouch := False;
        TouchLog('hook del mouse tolto');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateClickHook
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Avviare l'hook dei clic sopra gli MFD con il layout bloccato, fermarlo da sbloccato.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: serve la finestra di servizio (hFHotkeyWnd) a cui l'hook
//** manda i clic; se non c'e' ancora, riprova alla prossima chiamata. In
//** chiusura non riparte.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateClickHook;
begin
    if bFLocked and not bGMainClosing and (hFHotkeyWnd <> 0) then
    begin
        if oFClickHook = nil then
        begin
            hGClickWnd := hFHotkeyWnd;
            oFClickHook := TClickHookThread.Create(False);
        end;
    end
    else
        StopClickHook;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.StopClickHook
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Fermare il thread dell'hook dei clic (toglie l'hook) e dimenticare il clic in corso.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: manda WM_QUIT al thread (riprova per un attimo se la sua
//** coda dei messaggi non esiste ancora) e lo aspetta.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.StopClickHook;
var
    iTry: Integer;
begin
    bGClickHot := False;
    if oFClickHook = nil then
        Exit;
    oFClickHook.Terminate;
    for iTry := 1 to 100 do
    begin
        if PostThreadMessage(oFClickHook.ThreadID, WM_QUIT, 0, 0) or oFClickHook.Finished then
            Break;
        Sleep(5);
    end;
    oFClickHook.WaitFor;
    FreeAndNil(oFClickHook);
    hGClickWnd := 0;
    if (iFClickFrame >= 0) and (oFHost <> nil) and (iFClickFrame < oFHost.iCount) then
        oFHost.oFrame(iFClickFrame).TouchCancel;
    iFClickFrame := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.HandleHookClick
//** Parametri di ingresso: bADown: Boolean; rAScreenPoint: TPoint
//** Parametri di uscita: nessuno
//** Scopo: Usare come tocco sull'MFD un clic del mouse preso dall'hook (ClickHookProc).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: il punto dello schermo (pixel fisici) diventa, per ogni
//** MFD, un punto della sua finestra (rFramePoint: la principale o una a
//** tutto schermo). Pressione: con il layout bloccato e
//** nessuna finestra di dialogo aperta, l'MFD sotto il punto inizia un
//** tocco (bTouchDown ricorda il comando o il tasto di pagina). Rilascio:
//** l'MFD della pressione conclude il tocco (TouchUp esegue il comando o
//** cambia pagina se il mouse si alza sullo stesso elemento).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.HandleHookClick(bADown: Boolean; const rAScreenPoint: TPoint);
var
    iFrame: Integer;
begin
    if bGMainClosing or (oFHost = nil) then
        Exit;
    if bADown then
    begin
        iFClickFrame := -1;
        if not bFLocked or bFDialogOpen then
            Exit;
        for iFrame := 0 to oFHost.iCount - 1 do
            if oFHost.oFrame(iFrame).bTouchDown(rFramePoint(oFHost.oFrame(iFrame), rAScreenPoint)) then
            begin
                iFClickFrame := iFrame;
                Break;
            end;
        TouchLog(Format('hook: clic in %d, %d: MFD %d', [rAScreenPoint.X, rAScreenPoint.Y, iFClickFrame]));
    end
    else if (iFClickFrame >= 0) and (iFClickFrame < oFHost.iCount) then
    begin
        oFHost.oFrame(iFClickFrame).TouchUp(rFramePoint(oFHost.oFrame(iFClickFrame), rAScreenPoint));
        iFClickFrame := -1;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.bHandlePromotedTouch
//** Parametri di ingresso: iAMsg: WPARAM; rAScreenPoint: TPoint
//** Parametri di uscita: Result: Boolean
//** Scopo: Usare come tocco un messaggio del mouse ricavato da un tocco; True se va bloccato.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: solo con il layout bloccato, lo schermo touch e nessuna
//** finestra di dialogo aperta. Un tocco iniziato sopra un MFD (pressione
//** del tasto sinistro) viene seguito fino al rilascio: pressione =
//** bTouchDown, rilascio = TouchUp; tutti i suoi messaggi (anche i movimenti,
//** anche se il dito esce dall'MFD) vengono bloccati. Sopra un MFD si
//** bloccano anche i movimenti senza tasto premuto, che sposterebbero il
//** cursore sullo schermo touch. Fuori dagli MFD il messaggio prosegue.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.bHandlePromotedTouch(iAMsg: WPARAM; const rAScreenPoint: TPoint): Boolean;
var
    rForm: TPointF;
    iFrame, iOver: Integer;
begin
    Result := False;
    if not bFLocked or not bFTouchScreen or bFDialogOpen or bGMainClosing or (oFHost = nil) then
    begin
        bFHookTouch := False;
        Exit;
    end;
    iOver := -1;
    rForm := PointF(0, 0);
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        rForm := rFramePoint(oFHost.oFrame(iFrame), rAScreenPoint);
        if oFHost.oFrame(iFrame).Visible and
            oFHost.oFrame(iFrame).LocalRect.Contains(oFHost.oFrame(iFrame).AbsoluteToLocal(rForm)) then
        begin
            iOver := iFrame;
            Break;
        end;
    end;
    case iAMsg of
        WM_LBUTTONDOWN:
            if iOver >= 0 then
            begin
                bFHookTouch := oFHost.oFrame(iOver).bTouchDown(rForm);
                iFTouchFrame := iOver;
                TouchLog(Format('hook: tocco in %d, %d: MFD %d', [rAScreenPoint.X, rAScreenPoint.Y, iOver]));
                Result := True;
            end;
        WM_LBUTTONUP:
            if bFHookTouch then
            begin
                if (iFTouchFrame >= 0) and (iFTouchFrame < oFHost.iCount) then
                    oFHost.oFrame(iFTouchFrame).TouchUp(rFramePoint(oFHost.oFrame(iFTouchFrame),
                        rAScreenPoint));
                bFHookTouch := False;
                iFTouchFrame := -1;
                Result := True;
            end
            else
                Result := iOver >= 0;
    else
        Result := bFHookTouch or (iOver >= 0);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateHotZone
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Seguire il mouse sopra la barra comandi, i tasti di cambio pagina e i comandi degli MFD.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: a ogni tick controlla (il cursore in pixel dello schermo,
//** convertito nelle coordinate FMX della finestra di ogni MFD, quindi
//** corrette anche con lo zoom di Windows e nelle finestre a tutto schermo)
//** se il mouse e' sopra la barra e sopra quale tasto di pagina (compreso
//** il tasto "tutto schermo"); il tasto sotto il mouse si illumina
//** (SetHotButton). Con il layout bloccato e l'opzione "Comandi dagli MFD"
//** gli MFD seguono anche i comandi delle pagine (bTrackCommands): un
//** comando sotto il mouse conta come un tasto di pagina. Con il layout
//** bloccato, quando il mouse entra o esce da
//** queste zone cambia lo stile della finestra, cosi' il click arriva al
//** pulsante al primo colpo; la barra si evidenzia in entrambe le modalita'.
//** Per l'hook dei clic (ClickHookProc) scrive a ogni tick se il mouse e'
//** sopra un tasto di pagina o un comando con il layout bloccato e il
//** cursore di Windows visibile (bGClickHot) e in quale punto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateHotZone;
var
    rMousePos, rFramePos: TPointF;
    rCursor: TPoint;
    rBarRect: TRectF;
    bOverBar, bOverPage, bCommands: Boolean;
    eButton: TPageButton;
    iFrame: Integer;
    rCursorInfo: TCursorInfo;
begin
    bOverBar := False;
    bOverPage := False;
    // cursore in pixel dello schermo: ogni MFD lo converte nella sua finestra (principale o a tutto schermo)
    if not GetCursorPos(rCursor) then
        rCursor := Point(-100000, -100000);
    rMousePos := rFormPoint(Self, rCursor);
    bCommands := bFLocked and Visible and not bFDialogOpen and bWidgetCommands;
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        rFramePos := rFramePoint(oFHost.oFrame(iFrame), rCursor);
        eButton := pbNone;
        if Visible and not bFDialogOpen then
            eButton := oFHost.oFrame(iFrame).eButtonAtForm(rFramePos);
        oFHost.oFrame(iFrame).SetHotButton(eButton);
        if eButton <> pbNone then
            bOverPage := True;
        if oFHost.oFrame(iFrame).bTrackCommands(rFramePos, bCommands, bFTouchScreen) then
            bOverPage := True;
    end;
    if Visible and oFToolbar.Visible and not bFDialogOpen then
    begin
        rBarRect := oFToolbar.AbsoluteRect;
        rBarRect.Inflate(4, 4);
        bOverBar := rBarRect.Contains(rMousePos);
    end;
    // per l'hook dei clic: solo con il layout bloccato e il cursore di Windows visibile (con il cursore
    // nascosto, per esempio in volo, i clic sono del gioco anche se il cursore e' fermo sopra un MFD)
    rCursorInfo := Default(TCursorInfo);
    rCursorInfo.cbSize := SizeOf(rCursorInfo);
    bGClickHot := bFLocked and bOverPage and not bFDialogOpen and GetCursorInfo(rCursorInfo) and
        ((rCursorInfo.flags and CURSOR_SHOWING) <> 0);
    if bGClickHot then
        rGClickHotPoint := rCursorInfo.ptScreenPos;
    if (bOverBar = bFToolbarHot) and (bOverPage = bFPageButtonHot) then
        Exit;
    bFToolbarHot := bOverBar;
    bFPageButtonHot := bOverPage;
    ApplyWindowStyles;
    UpdateToolbar;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.DoShow
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Riapplicare disposizione e stili Win32 dopo che la finestra e' stata mostrata.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: FMX puo' ricreare l'handle quando cambiano alcune
//** proprieta'; al primo Show ricalcola anche la disposizione, cosi' la
//** geometria impostata nel costruttore vale per la finestra reale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.DoShow;
var
    bFirst: Boolean;
begin
    inherited;
    bFirst := not bFShownOnce;
    bFShownOnce := True;
    TThread.ForceQueue(nil,
        procedure
        begin
            if bGMainClosing then
                Exit;
            if bFirst then
                LayoutWidgets;
            ApplyWindowStyles;
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Testo dello stato mostrato nella barra comandi.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: con il layout sbloccato ricorda come si modifica il layout
//** (trascinare, Ctrl per staccare un MFD dal gruppo). Altrimenti lo stato
//** della telemetria: in attesa dei dati telemetrici (gioco non avviato o
//** telemetria non attiva), collegato in attesa di dati, collegato senza dati
//** da STALE_MS, oppure attivo con i pacchetti al secondo; se il gioco
//** rifiuta la passphrase, passphrase mancante o errata (da copiare dalle
//** opzioni del gioco nel Setup); con l'opzione TestApp il testo inizia con
//** "TEST".
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.sStatusText: string;
begin
    if not bFLocked then
        Exit(sTr('main.status.edit', 'MODIFICA  ' + #$00B7 + '  TRASCINA  ' + #$00B7 + '  CTRL=STACCA'));
    case oFStore.eState of
        csConnecting:
            Result := sTr('main.status.waiting', 'IN ATTESA DATI TELEMETRICI');
        csConnected:
            Result := sTr('main.status.connected', 'COLLEGATO  ' + #$00B7 + '  IN ATTESA DI DATI');
        csAuthFailed:
            if oFConfig.sTelemetryPassphrase = '' then
                Result := sTr('main.status.nopass', 'PASSPHRASE MANCANTE  ' + #$00B7 + '  SETUP > TELEMETRIA')
            else
                Result := sTr('main.status.badpass', 'PASSPHRASE ERRATA  ' + #$00B7 + '  SETUP > TELEMETRIA');
    else
        if bFStale then
            Result := sTr('main.status.stale', 'COLLEGATO  ' + #$00B7 + '  NESSUN DATO')
        else
            Result := sTrFmt('main.status.streaming', 'TELEMETRIA ATTIVA  ' + #$00B7 + '  %d PKT/S',
                [iFRateValue]);
    end;
    if bFTestApp then
        Result := sTr('main.status.test', 'TEST') + '  ' + #$00B7 + '  ' + Result;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateToolbar
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Aggiornare testi e trasparenza della barra comandi.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: i testi vengono riscritti solo se cambiano (ogni scrittura
//** ridisegna il pulsante); il pulsante del layout dice "Sblocca layout"
//** (evidenziato) da bloccato e "Blocca layout" da sbloccato. La barra e'
//** semitrasparente finche' il mouse non ci passa sopra. Da bloccato la
//** barra e' nascosta e lo stato va nel suggerimento dell'icona della tray.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateToolbar;
var
    sText: string;
begin
    sText := sTr('main.btn.setup', 'Setup');
    if oFBtnSetup.sText <> sText then
        oFBtnSetup.sText := sText;
    sText := sTr('main.btn.game', 'Gioco');
    if oFBtnGame.sText <> sText then
        oFBtnGame.sText := sText;
    if bFLocked then
        sText := sTr('main.btn.unlock', 'Sblocca layout')
    else
        sText := sTr('main.btn.lock', 'Blocca layout');
    if oFBtnLock.sText <> sText then
        oFBtnLock.sText := sText;
    oFBtnLock.bHighlight := bFLocked;
    sText := sTr('main.btn.exit', 'Esci');
    if oFBtnExit.sText <> sText then
        oFBtnExit.sText := sText;
    sText := sStatusText;
    if oFStatus.sText <> sText then
        oFStatus.sText := sText;
    oFStatus.bHighlight := bFLocked and (oFStore.eState = csStreaming) and not bFStale;
    // da bloccato la barra e' nascosta: lo stato va nel suggerimento dell'icona della tray
    if bFLocked then
        SetTrayTip('HoloTelemetry  ' + #$00B7 + '  ' + sText + sLineBreak +
            sTr('main.tray.unlock', 'Doppio click per sbloccare il layout'));
    if bFToolbarHot then
        oFToolbar.Opacity := 1
    else
        oFToolbar.Opacity := 0.55;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.SaveConfig
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Salvare la configurazione nel .ini segnalando eventuali errori.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.SaveConfig;
begin
    try
        oFConfig.SaveToFile(TAppConfig.sDefaultFileName);
    except
        on oError: Exception do
            HoloMessage(sTr('main.title', 'HoloTelemetry'), sTr('main.err.save',
                'Impossibile salvare la configurazione:') + sLineBreak + oError.Message, rFColors);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.StartTelemetry
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Avviare il thread della telemetria sulla porta della configurazione.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: il client riceve anche la passphrase della telemetria.
//** Con l'opzione TestApp avvia invece il thread dei dati simulati
//** (TTestTelemetrySource), che non si collega al gioco.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.StartTelemetry;
begin
    if oFClient <> nil then
        Exit;
    if bFTestApp then
        oFClient := TTestTelemetrySource.Create(oFStore)
    else
        oFClient := TTelemetryClient.Create(oFStore, oFConfig.iTelemetryPort, oFConfig.sTelemetryPassphrase);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.StopTelemetry
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Fermare e liberare il thread della telemetria.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: il thread si accorge della richiesta entro un quarto di
//** secondo (vedi Holo.Grpc), quindi l'attesa e' breve.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.StopTelemetry;
begin
    if oFClient = nil then
        Exit;
    oFClient.Terminate;
    oFClient.WaitFor;
    FreeAndNil(oFClient);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.PollTelemetry
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Prelevare l'ultimo pacchetto della telemetria e passarlo ai widget.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: chiede al deposito il pacchetto piu' recente (solo se e'
//** nuovo) e lo passa ai widget; aggiorna anche i widget quando cambia lo
//** stato della connessione. Se da STALE_MS non arrivano pacchetti (gioco
//** in pausa o bloccato) passa ai widget un pacchetto vuoto, cosi' quelli
//** "visibili se ci sono dati" si nascondono. Gli eventi del pacchetto
//** (es. salito a bordo) vengono passati una volta sola: dopo l'invio la
//** loro lista viene svuotata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.PollTelemetry;
var
    eState: TConnectionState;
    bConnected, bStale: Boolean;
begin
    eState := oFStore.eState;
    bConnected := eState in [csConnected, csStreaming];
    bStale := (eState = csStreaming) and (oFStore.iMsSinceFrame > STALE_MS);
    if oFStore.bTakeFrame(rFFrame, iFSequence) then
    begin
        Inc(iFRateFrames);
        oFHost.UpdateAll(rFFrame, bConnected);
        // gli eventi valgono una volta sola: i prossimi UpdateAll con questo pacchetto non li ripetono
        rFFrame.aEvents := nil;
        UpdateTestSkin;
    end
    else if (bConnected <> bFConnected) or (bStale and not bFStale) then
    begin
        if bStale then
            rFFrame := Default(TTelemetryFrame);
        oFHost.UpdateAll(rFFrame, bConnected);
    end;
    bFConnected := bConnected;
    bFStale := bStale;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.TimerTick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Ciclo principale (~60 fps).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: misura il tempo trascorso, ogni TOUCH_CHECK_SECONDS
//** ricontrolla se gli MFD sono su uno schermo touch (UpdateTouchScreen),
//** gestisce la zona cliccabile della barra, preleva la telemetria, fa
//** avanzare i widget e, una volta al secondo, aggiorna la misura dei
//** pacchetti al secondo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.TimerTick(oSender: TObject);
var
    dTime, dDeltaTime: Double;
begin
    dTime := rFClock.Elapsed.TotalSeconds;
    dDeltaTime := EnsureRange(dTime - dFLastTime, 0, 0.1);
    dFLastTime := dTime;
    if dTime - dFTouchCheckT >= TOUCH_CHECK_SECONDS then
    begin
        dFTouchCheckT := dTime;
        UpdateTouchScreen;
    end;
    UpdateHotZone;
    PollTelemetry;
    oFHost.TickAll(dDeltaTime, oFConfig.bAnimations);
    if dTime - dFRateT0 >= 1 then
    begin
        iFRateValue := Round(iFRateFrames / (dTime - dFRateT0));
        iFRateFrames := 0;
        dFRateT0 := dTime;
        UpdateToolbar;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.CheckXeneonPresets
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Chiedere, se c'e' un Corsair Xeneon Edge, se aggiungere i suoi preset alle configurazioni.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: solo se la domanda non e' ancora stata fatta
//** (eXeneonPresets = xpAsk) e un Xeneon Edge e' collegato
//** (bXeneonConnected); senza Xeneon non chiede nulla e la domanda resta
//** per un avvio in cui ci sara'. La risposta (Si / No) va nel .ini
//** (PresetXeneon) e non si chiede piu': con Si i preset compaiono
//** nell'elenco delle configurazioni del Setup, finche' l'Xeneon e'
//** collegato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.CheckXeneonPresets;
begin
    if bFDialogOpen or (oFConfig.eXeneonPresets <> xpAsk) or not bXeneonConnected then
        Exit;
    bFDialogOpen := True;
    ApplyWindowStyles;
    try
        if bHoloConfirm(sTr('xeneon.title', 'Corsair Xeneon Edge'), sTr('xeneon.ask',
            'E'' collegato un Corsair Xeneon Edge.' + sLineBreak + 'Aggiungere all''elenco delle ' +
            'configurazioni dei widget i preset pronti per il suo schermo (FPS, combattimento, viaggio...)?' +
            sLineBreak + 'Li trovi poi in Setup ' + #$2192 + ' Widget ' + #$2192 +
            ' Configurazioni dei widget.'),
            rFColors, sTr('xeneon.btn.yes', 'Aggiungi'), sTr('xeneon.btn.no', 'No, grazie')) then
            oFConfig.eXeneonPresets := xpYes
        else
            oFConfig.eXeneonPresets := xpNo;
        SaveConfig;
    finally
        bFDialogOpen := False;
        if not bGMainClosing then
            ApplyWindowStyles;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.RunGameSetup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Cercare il gioco e proporre di attivare la telemetria in user.cfg.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: cerca i canali del gioco (aFindGameChannels); se non ne
//** trova propone di scegliere la cartella a mano. Poi propone le modifiche
//** a user.cfg per ogni canale (OfferChannelPatches, con il riepilogo
//** completo) e segna la configurazione come fatta.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.RunGameSetup;
var
    aChannels: TArray<TGameChannel>;
    sTitle, sFolder: string;
begin
    if bFDialogOpen then
        Exit;
    bFDialogOpen := True;
    ApplyWindowStyles;
    try
        sTitle := sTr('gamesetup.title', 'Configurazione del gioco');
        aChannels := aFindGameChannels(oFConfig.sGameFolder);
        if Length(aChannels) = 0 then
        begin
            if not bHoloConfirm(sTitle, sTr('setup.notfound',
                'Star Citizen non e'' stato trovato nei percorsi abituali.' + sLineBreak +
                'Vuoi indicare tu la cartella del gioco?'), rFColors, sTr('setup.btn.choose', 'Scegli'),
                sTr('setup.btn.later', 'Piu'' tardi')) then
                Exit;
            sFolder := '';
            if not SelectDirectory(sTitle, '', sFolder) then
                Exit;
            aChannels := aFindGameChannels(sFolder);
            if Length(aChannels) = 0 then
            begin
                HoloMessage(sTitle, sTr('setup.notgame',
                    'Nella cartella scelta non c''e'' Bin64\StarCitizen.exe.'), rFColors);
                Exit;
            end;
            oFConfig.sGameFolder := sFolder;
        end;
        OfferChannelPatches(aChannels, False);
        oFConfig.bGameSetupDone := True;
        SaveConfig;
    finally
        bFDialogOpen := False;
        if not bGMainClosing then
            ApplyWindowStyles;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.CheckUserCfg
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: All'avvio, controllare che user.cfg della cartella del gioco scelta abbia le righe necessarie.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: si usa quando la configurazione del gioco e' gia' stata
//** fatta. I canali sono quelli della cartella scelta (aChannelsInFolder:
//** la cartella stessa o le sue sottocartelle LIVE, PTU...), senza cercare
//** negli altri dischi; se nel .ini non c'e' una cartella, quelli trovati nei
//** percorsi abituali. Se la cartella scelta non contiene piu' il gioco (es.
//** spostato o disco scollegato) riparte la configurazione completa
//** (RunGameSetup). Altrimenti OfferChannelPatches in modo silenzioso: se a
//** un canale manca una riga, o ne ha una disattivata, propone di
//** aggiungerla; se e' tutto a posto non mostra nulla (riprende solo la
//** porta da user.cfg, se e' cambiata).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.CheckUserCfg;
var
    aChannels: TArray<TGameChannel>;
begin
    if bFDialogOpen then
        Exit;
    if oFConfig.sGameFolder <> '' then
        aChannels := aChannelsInFolder(oFConfig.sGameFolder)
    else
        aChannels := aFindGameChannels('');
    if Length(aChannels) = 0 then
    begin
        if oFConfig.sGameFolder <> '' then
            RunGameSetup;
        Exit;
    end;
    bFDialogOpen := True;
    ApplyWindowStyles;
    try
        OfferChannelPatches(aChannels, True);
    finally
        bFDialogOpen := False;
        if not bGMainClosing then
            ApplyWindowStyles;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.OfferChannelPatches
//** Parametri di ingresso: aAChannels: TArray<TGameChannel>; bAQuiet: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Proporre di aggiungere a user.cfg dei canali aAChannels le righe della telemetria mancanti.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   1. per ogni canale supportato (versione 5 o successiva) con righe
//**      mancanti o disattivate mostra cosa verra' scritto e chiede conferma;
//**      per le righe disattivate chiede a parte se rimetterle a 1;
//**   2. se Windows nega la scrittura propone di dare all'utente, con la
//**      conferma da amministratore, il permesso di modificare il solo
//**      user.cfg (ePatchElevated) e riprova;
//**   3. alla fine riepiloga: canali aggiornati, saltati, non riusciti e (se
//**      non bAQuiet) anche quelli gia' pronti e non supportati; se ha
//**      modificato un user.cfg e Star Citizen e' in esecuzione avvisa di
//**      riavviarlo. Con bAQuiet e nulla da cambiare non mostra nulla;
//**   4. se la porta di user.cfg e' diversa da quella del .ini la salva e
//**      riavvia il thread della telemetria.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.OfferChannelPatches(const aAChannels: TArray<TGameChannel>; bAQuiet: Boolean);
var
    rChannel: TGameChannel;
    sTitle, sError, sSummary: string;
    ePatch: TPatchResult;
    bChanged, bFixDisabled: Boolean;
    iPort: Integer;
begin
    sTitle := sTr('gamesetup.title', 'Configurazione del gioco');
    bChanged := False;
    iPort := 0;
    sSummary := '';
    for rChannel in aAChannels do
    begin
        if not rChannel.bSupported then
        begin
            if not bAQuiet then
                sSummary := sSummary + sTrFmt('setup.sum.unsupported', '%s (%s): versione non supportata',
                    [rChannel.sName, rChannel.sVersion]) + sLineBreak;
            Continue;
        end;
        if not rChannel.bNeedsChanges then
        begin
            if not bAQuiet then
                sSummary := sSummary + sTrFmt('setup.sum.ready', '%s (%s): telemetria gia'' attiva',
                    [rChannel.sName, rChannel.sVersion]) + sLineBreak;
            if iPort = 0 then
                iPort := rChannel.iPort;
            Continue;
        end;
        if not bHoloConfirm(sTitle, sTrFmt('setup.ask',
            '%s (%s) - righe da aggiungere a user.cfg:' + sLineBreak + '%s' + sLineBreak +
            'Aggiungerle? Il resto del file non cambia.',
            [rChannel.sName, rChannel.sVersion, rChannel.sChangesText]), rFColors,
            sTr('setup.btn.add', 'Aggiungi'), sTr('setup.btn.skip', 'Salta')) then
        begin
            sSummary := sSummary + sTrFmt('setup.sum.skipped', '%s: saltato', [rChannel.sName]) + sLineBreak;
            Continue;
        end;
        bFixDisabled := rChannel.bHasDisabled and bHoloConfirm(sTitle, sTr('setup.askfix',
            'Alcune righe sono gia'' nel file ma disattivate (0 o porta non valida).' + sLineBreak +
            'Vuoi correggerle?'), rFColors, sTr('setup.btn.fix', 'Correggi'),
            sTr('setup.btn.keep', 'Lascia cosi'''));
        ePatch := ePatchUserCfg(rChannel.sFolder, bFixDisabled, sError);
        if (ePatch = prAccessDenied) and bHoloConfirm(sTitle, sTr('setup.askadmin',
            'Windows non permette di modificare user.cfg in questa cartella.' + sLineBreak +
            'Vuoi dare al tuo utente il permesso di modificare solo questo file? Windows chiedera'' ' +
            'la conferma da amministratore.'), rFColors,
            sTr('setup.btn.admin', 'Amministratore'), sTr('setup.btn.cancel', 'Annulla')) then
            ePatch := ePatchElevated(rChannel.sFolder, bFixDisabled, sError);
        case ePatch of
            prPatched:
                begin
                    bChanged := True;
                    if iPort = 0 then
                        iPort := rInspectChannel(rChannel.sFolder).iPort;
                    sSummary := sSummary + sTrFmt('setup.sum.patched', '%s (%s): user.cfg aggiornato',
                        [rChannel.sName, rChannel.sVersion]) + sLineBreak;
                end;
            prNothing:
                sSummary := sSummary + sTrFmt('setup.sum.nothing', '%s: nessuna modifica necessaria',
                    [rChannel.sName]) + sLineBreak;
        else
            sSummary := sSummary + sTrFmt('setup.sum.error', '%s: modifica non riuscita (%s)',
                [rChannel.sName, sError]) + sLineBreak;
        end;
    end;

    if sSummary <> '' then
        HoloMessage(sTitle, TrimRight(sSummary), rFColors);
    if bChanged and bIsGameRunning then
        HoloMessage(sTitle, sTr('setup.restart',
            'Star Citizen e'' in esecuzione: chiudilo e riavvialo perche'' la telemetria si attivi.'),
            rFColors);

    if (iPort > 0) and (iPort <> oFConfig.iTelemetryPort) then
    begin
        oFConfig.iTelemetryPort := iPort;
        SaveConfig;
        StopTelemetry;
        StartTelemetry;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.RunStartup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Fasi iniziali messe in coda dal costruttore: avviso legale, primo avvio, configurazione del gioco.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput, se l'avviso legale (Holo.Disclaimer)
//** non e' ancora stato accettato lo mostra per primo: rifiutandolo
//** l'applicazione si chiude e non si va oltre. Poi, al primo avvio, la
//** procedura RunFirstBoot; altrimenti (non in modalita' TestApp), se la
//** configurazione del gioco non e' ancora stata fatta RunGameSetup, se e'
//** gia' stata fatta il controllo di user.cfg nella cartella del gioco
//** scelta (CheckUserCfg). Poi, se c'e' un Corsair Xeneon Edge e non e'
//** ancora stato chiesto, se aggiungere i suoi preset (CheckXeneonPresets).
//** Alla fine il messaggio dopo un aggiornamento o il controllo di una nuova
//** versione su GitHub (StartupUpdateCheck).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.RunStartup;
begin
    if not oFConfig.bDisclaimerAccepted and not bShowDisclaimer then
        Exit;
    if bGMainClosing then
        Exit;
    if bFFirstBoot then
        RunFirstBoot
    else if not bFTestApp then
    begin
        if not oFConfig.bGameSetupDone then
            RunGameSetup
        else
            CheckUserCfg;
    end;
    if not bGMainClosing then
        CheckXeneonPresets;
    if not bGMainClosing then
        StartupUpdateCheck;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.bShowDisclaimer
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Mostrare l'avviso legale del primo avvio e ricordarne l'accettazione; True se accettato.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput nasconde l'overlay e ferma il timer
//** mentre l'avviso e' aperto (bFDialogOpen blocca anche il Setup e il tasto
//** rapido). Con "Accetto" salva nel .ini l'accettazione e la lingua e la
//** skin scelte nell'avviso, applica la configurazione e rimostra
//** l'overlay; con "Rifiuto" chiude l'applicazione senza salvare (l'avviso
//** ricomparira' al prossimo avvio).
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.bShowDisclaimer: Boolean;
begin
    bFDialogOpen := True;
    oFTimer.Enabled := False;
    Hide;
    try
        Result := bRunDisclaimer(oFConfig);
    finally
        bFDialogOpen := False;
    end;
    if not Result then
    begin
        Application.Terminate;
        Close;
        Exit;
    end;
    oFConfig.bDisclaimerAccepted := True;
    SaveConfig;
    ApplyConfig;
    Show;
    ApplyWindowStyles;
    oFTimer.Enabled := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.StartupUpdateCheck
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: All'avvio, segnalare un aggiornamento appena installato oppure controllare se su GitHub c'e' una
//**        nuova versione.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput, dopo un aggiornamento (avvio con
//** "--after-update") mostra la versione installata; altrimenti, se nel Setup
//** e' attivo "Controlla all'avvio", avvia il controllo in background
//** (StartUpdateCheck).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.StartupUpdateCheck;
begin
    if bJustUpdated then
        HoloMessage(sTr('update.done.title', 'HoloTelemetry aggiornato'),
            Format(sTr('update.done.text', 'HoloTelemetry e'' stato aggiornato alla versione %s.' + sLineBreak +
            sLineBreak + 'Le novita'' sono nel file CHANGELOG.md accanto all''eseguibile.'), [sAppVersion]),
            rFColors)
    else if oFConfig.bCheckUpdates then
        StartUpdateCheck;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.StartUpdateCheck
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Controllare in background se su GitHub c'e' una nuova versione.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: la richiesta a GitHub (con le novita' della nuova
//** versione) gira in un thread, cosi' l'overlay non si blocca; il risultato
//** torna nel thread principale (UpdateFound) solo se la richiesta e'
//** riuscita. Gli errori di rete vengono ignorati in silenzio. Il thread
//** non si libera da solo (oFUpdateThread): in chiusura Destroy ne aspetta
//** la fine; se ne e' gia' in corso uno non ne parte un altro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.StartUpdateCheck;
var
    sCurrent: string;
begin
    // un controllo alla volta; quello finito si libera qui
    if oFUpdateThread <> nil then
    begin
        if not oFUpdateThread.Finished then
            Exit;
        FreeAndNil(oFUpdateThread);
    end;
    sCurrent := sAppVersion;   // letta qui, nel thread principale
    oFUpdateThread := TThread.CreateAnonymousThread(
        procedure
        var
            rInfo: TUpdateInfo;
            sError: string;
        begin
            if bCheckForUpdate(sCurrent, rInfo, sError) then
                TThread.Queue(nil,
                    procedure
                    begin
                        if not bGMainClosing then
                            UpdateFound(rInfo, False);
                    end);
        end);
    // lo libera la finestra principale (Destroy), che in chiusura ne aspetta la fine
    oFUpdateThread.FreeOnTerminate := False;
    oFUpdateThread.Start;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.CheckUpdatesNow
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Controllare subito gli aggiornamenti (pulsante "Controlla aggiornamenti" del Setup).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: la richiesta e' breve e viene fatta direttamente; se non
//** riesce mostra l'errore, altrimenti passa il risultato a UpdateFound, che
//** risponde anche quando non ci sono novita'.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.CheckUpdatesNow;
var
    rInfo: TUpdateInfo;
    sError: string;
begin
    if bCheckForUpdate(sAppVersion, rInfo, sError) then
        UpdateFound(rInfo, True)
    else
        HoloMessage(sTr('update.checkfail.title', 'Controllo aggiornamenti'),
            Format(sTr('update.checkfail.text', 'Impossibile controllare gli aggiornamenti:' + sLineBreak +
            '%s'), [sError]), rFColors);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateFound
//** Parametri di ingresso: rAInfo: TUpdateInfo; bAManual: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Proporre l'aggiornamento se la release trovata e' piu' recente della versione in uso.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: senza novita' risponde solo al controllo manuale. Il
//** controllo automatico non disturba mentre e' aperta una finestra (Setup,
//** configurazione del gioco: si ripropone al prossimo avvio). Chiede
//** conferma con la finestra delle novita' (bAskUpdate: Aggiorna / Piu'
//** tardi) e con Aggiorna passa a InstallUpdate.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateFound(const rAInfo: TUpdateInfo; bAManual: Boolean);
var
    sCurrent: string;
begin
    sCurrent := sAppVersion;
    if not bUpdateAvailable(rAInfo, sCurrent) then
    begin
        if bAManual then
            HoloMessage(sTr('update.none.title', 'Nessun aggiornamento'),
                Format(sTr('update.none.text', 'Stai gia'' usando la versione piu'' recente di HoloTelemetry ' +
                '(%s).'), [sCurrent]), rFColors);
        Exit;
    end;
    if not bAManual and bFDialogOpen then
        Exit;
    if bAskUpdate(rAInfo, sCurrent, rFColors) then
        InstallUpdate(rAInfo);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.InstallUpdate
//** Parametri di ingresso: rAInfo: TUpdateInfo
//** Parametri di uscita: nessuno
//** Scopo: Scaricare e installare l'aggiornamento (finestra con la barra di progresso), poi riavviare
//**        HoloTelemetry.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: durante l'aggiornamento il Setup e il tasto rapido sono
//** bloccati (bFDialogOpen). Se l'installazione riesce avvia il nuovo exe
//** (che aspetta la chiusura di questo) e chiude l'applicazione. Se non
//** riesce mostra l'errore e propone di aprire la pagina della release per
//** scaricare la nuova versione a mano; se l'utente annulla non mostra nulla.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.InstallUpdate(const rAInfo: TUpdateInfo);
var
    bInstalled: Boolean;
    sError: string;
begin
    bFDialogOpen := True;
    try
        bInstalled := bRunUpdate(rAInfo, rFColors, sError);
    finally
        bFDialogOpen := False;
    end;
    if bInstalled then
    begin
        if bRestartAfterUpdate then
        begin
            bGMainClosing := True;
            Close;
        end
        else
            HoloMessage(sTr('update.fail.title', 'Aggiornamento non riuscito'),
                sTr('update.restart.text', 'L''aggiornamento e'' stato installato: chiudi e riapri ' +
                'HoloTelemetry per usare la nuova versione.'), rFColors);
        Exit;
    end;
    if (sError <> '') and bHoloConfirm(sTr('update.fail.title', 'Aggiornamento non riuscito'),
        Format(sTr('update.fail.text', '%s' + sLineBreak + sLineBreak + 'Puoi scaricare la nuova versione ' +
        'a mano dalla pagina della release.'), [sError]), rFColors, sTr('update.fail.open', 'Apri la pagina'),
        sTr('update.fail.close', 'Chiudi')) then
        OpenUrl(rAInfo.sPageUrl);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.RunFirstBoot
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Procedura del primo avvio (o dell'opzione FirstBoot).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   1. configurazione del gioco (RunGameSetup), sempre, anche se era gia'
//**      stata fatta; in modalita' TestApp viene saltata (il gioco non serve);
//**   2. completate le fasi iniziali, crea gli MFD predefiniti, uno per ogni
//**      tipologia di widget (CreateAllMfds), e passa al layout Cockpit, per
//**      cui l'elenco predefinito e' ordinato;
//**   3. salva il .ini, chiude la procedura (bFFirstBoot = False: fino a
//**      qui gli MFD non vengono mostrati) e applica la configurazione (gli
//**      MFD vengono creati).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.RunFirstBoot;
begin
    if not bFTestApp then
        RunGameSetup;
    if bGMainClosing then
        Exit;
    CreateAllMfds;
    oFConfig.eLayout := lmCockpit;
    SaveConfig;
    bFDirty := False;
    bFFirstBoot := False;
    ApplyConfig;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.CreateAllMfds
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Mettere nell'elenco un MFD singolo per ogni tipologia di widget.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: sostituisce l'elenco della configurazione con quello
//** predefinito (TAppConfig.SetDefaultMfds, ordinato per il layout Cockpit)
//** e aggiunge in fondo, "sempre visibile", ogni classe registrata
//** (Holo.Widget) che non vi compare in nessuna pagina, cosi' anche un widget
//** nuovo ha il suo MFD. Dimensioni automatiche.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.CreateAllMfds;
var
    iClass, iMfd, iPage: Integer;
    sId: string;
    bFound: Boolean;
begin
    oFConfig.SetDefaultMfds;
    for iClass := 0 to iWidgetClassCount - 1 do
    begin
        sId := oWidgetClassByIndex(iClass).sId;
        bFound := False;
        for iMfd := 0 to High(oFConfig.aMfds) do
            for iPage := 0 to High(oFConfig.aMfds[iMfd].aPages) do
                if SameText(oFConfig.aMfds[iMfd].aPages[iPage], sId) then
                    bFound := True;
        if not bFound then
            oFConfig.iAddMfd([sId], wvAlways);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.SetLocked
//** Parametri di ingresso: bAValue: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Passare tra layout bloccato e sbloccato.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: aggiorna gli MFD (modificabili o no), la barra e l'icona
//** della tray (da bloccato la barra sparisce e c'e' l'icona, da sbloccato
//** il contrario: UpdateTrayIcon), la geometria della finestra (tutto il
//** desktop da sbloccato) e gli stili; quando si blocca salva nel .ini
//** posizioni, dimensioni e pagine cambiate. I gruppi a tutto schermo
//** restano tali in tutte e due le modalita' (il layout li riapre).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.SetLocked(bAValue: Boolean);
begin
    if bFLocked = bAValue then
        Exit;
    bFLocked := bAValue;
    bFToolbarHot := False;
    bFPageButtonHot := False;
    oFHost.SetEditMode(not bFLocked);
    if bFLocked and bFDirty then
    begin
        SaveConfig;
        bFDirty := False;
    end;
    UpdateTrayIcon;
    LayoutWidgets;
    UpdateToolbar;
    ApplyWindowStyles;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.StoreMfdPositions
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Copiare nella configurazione le posizioni sul desktop di tutti gli MFD visibili (e le
//**        dimensioni, se non sono quelle di partenza).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con l'aggancio magnetico un trascinamento o un
//** ridimensionamento puo' spostare un intero gruppo, quindi si salvano tutti;
//** la posizione nella finestra viene convertita in coordinate del desktop.
//** Se un MFD non ha le dimensioni di partenza (rMfdBaseSize), perche' il
//** layout Cockpit l'ha rimpicciolito o perche' ha seguito un MFD agganciato
//** che si ridimensionava, si salvano anche le sue dimensioni: cosi' passando
//** a Personalizzato gli MFD restano come sono e non si sovrappongono.
//** Gli MFD in una finestra a tutto schermo vengono saltati.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.StoreMfdPositions;
var
    iFrame, iEntry: Integer;
    oFrame: TMfdFrame;
    rBase: TSizeF;
begin
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        oFrame := oFHost.oFrame(iFrame);
        iEntry := oFrame.iIndex;
        if not oFrame.Visible or (iEntry < 0) or (iEntry > High(oFConfig.aMfds)) or
            (oFrame.Parent <> oFContainer) then
            Continue;
        oFConfig.aMfds[iEntry].iX := Round(rFFormOrigin.X + oFrame.Position.X);
        oFConfig.aMfds[iEntry].iY := Round(rFFormOrigin.Y + oFrame.Position.Y);
        rBase := rMfdBaseSize(iEntry);
        if (Abs(oFrame.Width - rBase.Width) > 0.5) or (Abs(oFrame.Height - rBase.Height) > 0.5) then
        begin
            oFConfig.aMfds[iEntry].iW := iMfdSize(Round(oFrame.Width));
            oFConfig.aMfds[iEntry].iH := iMfdSize(Round(oFrame.Height));
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.MfdMoved
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Memorizzare la nuova posizione di un MFD trascinato.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput, spostare anche un solo MFD porta il
//** layout a "Personalizzato": tutti gli MFD restano dove sono (le loro X/Y
//** sono gia' quelle calcolate dal layout precedente) e da quel momento
//** usano le proprie coordinate. Il .ini viene scritto quando si blocca.
//** Se l'elenco veniva da un preset dell'Xeneon, il preset non e' piu'
//** quello attivo: all'avvio non si ricalcola e la disposizione resta questa.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.MfdMoved(oSender: TObject);
begin
    // spostato a mano: la disposizione non e' piu' quella del preset (non va ricalcolata all'avvio)
    if iPresetOfActiveSet(oFConfig.sActiveSet) >= 0 then
        oFConfig.sActiveSet := '';
    oFConfig.eLayout := lmCustom;
    StoreMfdPositions;
    bFDirty := True;
    LayoutWidgets;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.MfdResized
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Memorizzare le nuove dimensioni di un MFD ridimensionato col mouse.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: salva larghezza e altezza nella configurazione (cosi' il
//** Setup mostra i nuovi valori). Con un layout predefinito il layout resta
//** quello scelto e la disposizione viene ricalcolata con le nuove misure;
//** con Personalizzato si salvano anche le posizioni, perche' allargando dal
//** lato sinistro o superiore l'MFD si sposta e quelli agganciati lo seguono.
//** Come in MfdMoved, un preset dell'Xeneon smette di essere quello attivo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.MfdResized(oSender: TObject);
var
    oFrame: TMfdFrame;
begin
    oFrame := oSender as TMfdFrame;
    // ridimensionato a mano: la disposizione non e' piu' quella del preset
    if iPresetOfActiveSet(oFConfig.sActiveSet) >= 0 then
        oFConfig.sActiveSet := '';
    if (oFrame.iIndex >= 0) and (oFrame.iIndex <= High(oFConfig.aMfds)) then
    begin
        oFConfig.aMfds[oFrame.iIndex].iW := iMfdSize(Round(oFrame.Width));
        oFConfig.aMfds[oFrame.iIndex].iH := iMfdSize(Round(oFrame.Height));
    end;
    if oFConfig.eLayout = lmCustom then
        StoreMfdPositions;
    bFDirty := True;
    LayoutWidgets;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.MfdPageChanged
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Ricordare la pagina scelta con i tasti di un MFD multiplo.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: la pagina va nella configurazione e viene salvata nel
//** .ini quando si blocca il layout o alla chiusura del programma.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.MfdPageChanged(oSender: TObject);
var
    oFrame: TMfdFrame;
begin
    oFrame := oSender as TMfdFrame;
    if (oFrame.iIndex < 0) or (oFrame.iIndex > High(oFConfig.aMfds)) then
        Exit;
    oFConfig.aMfds[oFrame.iIndex].iPage := oFrame.iPage;
    bFDirty := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.MfdMaximize
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Tasto "tutto schermo" premuto su un MFD: ingrandire o ridurre il suo gruppo.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: il tasto puo' essere premuto dentro una finestra a
//** tutto schermo, che va chiusa: l'operazione viene messa in coda
//** (ToggleMaximize) per non distruggere la finestra mentre sta ancora
//** gestendo il clic o il tocco. Si passa l'elemento della configurazione
//** e non l'MFD, che nel frattempo potrebbe essere stato ricreato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.MfdMaximize(oSender: TObject);
var
    iEntry: Integer;
begin
    iEntry := (oSender as TMfdFrame).iIndex;
    TThread.ForceQueue(nil,
        procedure
        begin
            if not bGMainClosing then
                ToggleMaximize(iEntry);
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ToggleMaximize
//** Parametri di ingresso: iAEntry: Integer
//** Parametri di uscita: nessuno
//** Scopo: Ingrandire a tutto schermo il gruppo dell'MFD iAEntry, o ridurlo se e' gia' ingrandito.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con il layout bloccato o sbloccato, ma senza finestre di
//** dialogo aperte.
//**  1. MFD gia' in una finestra a tutto schermo: tutti gli MFD di quella
//**     finestra perdono il segno TuttoSchermo e tornano al loro posto;
//**  2. altrimenti, se l'MFD non e' sul monitor principale, il suo gruppo
//**     magnetico (aMagnetGroup) prende il segno; un monitor ha un solo
//**     gruppo a tutto schermo, quindi quello che c'era gia' su quel
//**     monitor perde il segno;
//**  3. salva la configurazione e rifa' il layout, che chiude e riapre le
//**     finestre a tutto schermo secondo i segni (ApplySavedMax).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.ToggleMaximize(iAEntry: Integer);
var
    oFrame, oItem: TMfdFrame;
    oView: TMaxView;
    hMon: HMONITOR;
    bPrimary: Boolean;
    iFrame: Integer;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: SetFlag
    //** Parametri di ingresso: oAFrame: TMfdFrame; bAValue: Boolean
    //** Parametri di uscita: nessuno
    //** Scopo: Impostare il segno TuttoSchermo dell'MFD nella configurazione.
    //** Data Ultima Modifica: 31/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure SetFlag(oAFrame: TMfdFrame; bAValue: Boolean);
    begin
        if (oAFrame.iIndex >= 0) and (oAFrame.iIndex <= High(oFConfig.aMfds)) then
            oFConfig.aMfds[oAFrame.iIndex].bMaximized := bAValue;
    end;

begin
    if bFDialogOpen or (oFHost = nil) then
        Exit;
    oFrame := nil;
    for iFrame := 0 to oFHost.iCount - 1 do
        if oFHost.oFrame(iFrame).iIndex = iAEntry then
            oFrame := oFHost.oFrame(iFrame);
    if oFrame = nil then
        Exit;
    oView := oMaxViewOf(oFrame);
    if oView <> nil then
    begin
        for oItem in oView.aFrames do
            SetFlag(oItem, False);
    end
    else
    begin
        hMon := hFrameMonitor(oFrame, bPrimary);
        if bPrimary then
            Exit;
        for oView in aFMaxViews do
            if oView.hScreen = hMon then
                for oItem in oView.aFrames do
                    SetFlag(oItem, False);
        for oItem in oFrame.aMagnetGroup do
            SetFlag(oItem, True);
    end;
    SaveConfig;
    bFDirty := False;
    LayoutWidgets;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.oMaxViewOf
//** Parametri di ingresso: oAFrame: TMfdFrame
//** Parametri di uscita: Result: TMaxView
//** Scopo: Finestra a tutto schermo che contiene l'MFD, nil se e' nella finestra principale.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.oMaxViewOf(oAFrame: TMfdFrame): TMaxView;
var
    oView: TMaxView;
    oItem: TMfdFrame;
begin
    Result := nil;
    for oView in aFMaxViews do
        for oItem in oView.aFrames do
            if oItem = oAFrame then
                Exit(oView);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.rFrameScreenCenter
//** Parametri di ingresso: oAFrame: TMfdFrame
//** Parametri di uscita: Result: TPoint
//** Scopo: Centro dell'MFD in pixel dello schermo, qualunque sia la finestra in cui si trova.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: centro in coordinate della sua finestra (LocalToAbsolute),
//** moltiplicato per la scala di quella finestra e portato sullo schermo
//** (ClientToScreen di Win32).
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.rFrameScreenCenter(oAFrame: TMfdFrame): TPoint;
var
    oForm: TCommonCustomForm;
    hForm: HWND;
    rCenter: TPointF;
    dScale: Single;
begin
    Result := Point(0, 0);
    oForm := Self;
    if (oAFrame.Root <> nil) and (oAFrame.Root.GetObject is TCommonCustomForm) then
        oForm := TCommonCustomForm(oAFrame.Root.GetObject);
    if oForm.Handle = nil then
        Exit;
    hForm := FmxHandleToHWND(oForm.Handle);
    if hForm = 0 then
        Exit;
    dScale := oForm.Handle.Scale;
    if dScale <= 0 then
        dScale := 1;
    rCenter := oAFrame.LocalToAbsolute(oAFrame.LocalRect.CenterPoint);
    Result := Point(Round(rCenter.X * dScale), Round(rCenter.Y * dScale));
    Winapi.Windows.ClientToScreen(hForm, Result);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.hFrameMonitor
//** Parametri di ingresso: oAFrame: TMfdFrame; bAPrimary: Boolean (out)
//** Parametri di uscita: Result: HMONITOR; bAPrimary: Boolean
//** Scopo: Monitor su cui si trova l'MFD (della sua finestra a tutto schermo, se c'e') e se e' il principale.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: fuori dalle finestre a tutto schermo e' il monitor del
//** centro dell'MFD (il piu' vicino se il centro e' fuori da tutti). Se le
//** informazioni del monitor non si leggono lo si considera principale
//** (niente tutto schermo).
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmMain.hFrameMonitor(oAFrame: TMfdFrame; out bAPrimary: Boolean): HMONITOR;
var
    oView: TMaxView;
    rInfo: TMonitorInfo;
begin
    oView := oMaxViewOf(oAFrame);
    if oView <> nil then
        Result := oView.hScreen
    else
        Result := MonitorFromPoint(rFrameScreenCenter(oAFrame), MONITOR_DEFAULTTONEAREST);
    FillChar(rInfo, SizeOf(rInfo), 0);
    rInfo.cbSize := SizeOf(rInfo);
    bAPrimary := not GetMonitorInfo(Result, @rInfo) or
        ((rInfo.dwFlags and MONITORINFOF_PRIMARY) <> 0);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.OpenMaxView
//** Parametri di ingresso: hAMonitor: HMONITOR; aAFrames: TArray<TMfdFrame>
//** Parametri di uscita: nessuno
//** Scopo: Aprire la finestra a tutto schermo di un gruppo di MFD sul monitor hAMonitor.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**  1. finestra FMX senza bordi, sfondo nero, creata senza il file .fmx;
//**  2. per ogni MFD si memorizza il posto nel contenitore principale
//**     (aRestore) e il rettangolo nel gruppo (aRects); un MFD doppio da
//**     solo prende l'orientamento del monitor (verticale se il monitor e'
//**     piu' alto che largo, come un telefono in piedi), con le dimensioni
//**     automatiche del nuovo formato;
//**     Se il layout ha lasciato una finestra vuota per quel monitor
//**     (aFSpareViews) si riusa quella, senza crearla e mostrarla di nuovo;
//**  3. gli MFD passano nella finestra (Parent), non modificabili anche con
//**     il layout sbloccato ma, da sbloccato, sempre visibili come nella
//**     finestra principale (bShowAll); una finestra nuova viene mostrata e
//**     portata sul monitor (PlaceOnMonitor); la sottoclasse
//**     MaxViewSubclassProc intercetta i tocchi come nella principale e si
//**     toglie il tocco di Windows 7 (DisableLegacyTouch);
//**  4. il fuoco torna alla finestra che lo aveva (il gioco).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.OpenMaxView(hAMonitor: HMONITOR; const aAFrames: TArray<TMfdFrame>);
var
    oView: TMaxView;
    rInfo: TMonitorInfo;
    oFrame: TMfdFrame;
    rNatural: TSizeF;
    hPrevious, hView: HWND;
    iFrame, iEntry: Integer;
    bPortrait, bNew: Boolean;
begin
    if Length(aAFrames) = 0 then
        Exit;
    FillChar(rInfo, SizeOf(rInfo), 0);
    rInfo.cbSize := SizeOf(rInfo);
    if not GetMonitorInfo(hAMonitor, @rInfo) then
        Exit;
    // finestra gia' aperta su questo monitor e svuotata dal layout: si riusa
    oView := nil;
    for iFrame := 0 to High(aFSpareViews) do
        if aFSpareViews[iFrame].hScreen = hAMonitor then
        begin
            oView := aFSpareViews[iFrame];
            Delete(aFSpareViews, iFrame, 1);
            Break;
        end;
    bNew := oView = nil;
    if bNew then
    begin
        oView := TMaxView.CreateNew(nil);
        oView.hScreen := hAMonitor;
        oView.Caption := 'HoloTelemetry';
        oView.BorderStyle := TFmxFormBorderStyle.None;
        oView.FormStyle := TFormStyle.StayOnTop;
        oView.Fill.Kind := TBrushKind.Solid;
        oView.Fill.Color := TAlphaColors.Black;
    end;
    oView.rScreen := rInfo.rcMonitor;
    oView.bSwapped := False;
    oView.aFrames := aAFrames;
    SetLength(oView.aRects, Length(aAFrames));
    SetLength(oView.aRestore, Length(aAFrames));
    for iFrame := 0 to High(aAFrames) do
    begin
        oFrame := aAFrames[iFrame];
        oView.aRestore[iFrame] := RectF(oFrame.Position.X, oFrame.Position.Y, oFrame.Position.X + oFrame.Width,
            oFrame.Position.Y + oFrame.Height);
        oView.aRects[iFrame] := oView.aRestore[iFrame];
    end;
    // MFD doppio da solo: orientamento del monitor
    oFrame := aAFrames[0];
    iEntry := oFrame.iIndex;
    if (Length(aAFrames) = 1) and oFrame.bDouble and (iEntry >= 0) and (iEntry <= High(oFConfig.aMfds)) then
    begin
        bPortrait := rInfo.rcMonitor.Height > rInfo.rcMonitor.Width;
        if bPortrait <> oFrame.bVertical then
        begin
            oFrame.bVertical := bPortrait;
            oView.bSwapped := True;
            rNatural := TMfdFrame.rNaturalSizeOf(oFConfig.aMfds[iEntry].aPages, oFConfig.eWidgetStyle, True,
                bPortrait);
            oView.aRects[0] := RectF(0, 0, rNatural.Width, rNatural.Height);
        end;
    end;
    oView.rBox := oView.aRects[0];
    for iFrame := 1 to High(oView.aRects) do
        oView.rBox := TRectF.Union(oView.rBox, oView.aRects[iFrame]);
    // nella finestra a tutto schermo gli MFD non si spostano ne' si ridimensionano, anche da sbloccato
    // e restano visibili come nella finestra principale: da sbloccato anche quelli "visibili se ci sono
    // dati" senza dati (bShowAll), altrimenti lascerebbero un buco nero nel gruppo
    for oFrame in aAFrames do
    begin
        oFrame.Parent := oView;
        oFrame.bEditMode := False;
        oFrame.bShowAll := not bFLocked;
    end;
    oView.OnResize := oView.ViewResize;
    aFMaxViews := aFMaxViews + [oView];
    if not bNew then
    begin
        oView.PlaceOnMonitor;
        Exit;
    end;

    hPrevious := GetForegroundWindow;
    oView.Show;
    hView := oView.hWindow;
    if hView <> 0 then
    begin
        try
            HoloSetWindowSubclass(hView, @MaxViewSubclassProc, MAX_SUBCLASS_ID, 0);
        except
            // senza comctl32 aggiornato i tocchi arrivano come mouse
        end;
        DisableLegacyTouch(hView);
    end;
    oView.PlaceOnMonitor;
    if (hPrevious <> 0) and (hPrevious <> hView) then
        SetForegroundWindow(hPrevious);
    TouchLog(Format('tutto schermo: %d MFD sul monitor $%x (%d, %d, %d x %d)', [Length(aAFrames), hAMonitor,
        oView.rScreen.Left, oView.rScreen.Top, oView.rScreen.Width, oView.rScreen.Height]));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.CloseMaxViews
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Chiudere tutte le finestre a tutto schermo e rimettere i loro MFD nel contenitore principale.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: prima di liberare la finestra gli MFD tornano nel
//** contenitore (FMX libera i figli insieme alla finestra) con il posto, le
//** dimensioni, l'orientamento e la modalita' (modificabili da sbloccato)
//** di prima; si toglie la sottoclasse e si dimentica il tocco o il clic in
//** corso. Con bAKeepWindows (usato dal layout) le finestre restano aperte,
//** vuote, in aFSpareViews: OpenMaxView le riusa per lo stesso monitor,
//** cosi' a ogni layout (per esempio dopo uno spostamento da sbloccato) non
//** si chiudono e riaprono; quelle non riusate le libera FreeSpareViews. I segni TuttoSchermo nella
//** configurazione restano: il layout successivo riapre le finestre
//** (ApplySavedMax).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.CloseMaxViews(bAKeepWindows: Boolean);
var
    oView: TMaxView;
    oFrame: TMfdFrame;
    hView: HWND;
    iFrame: Integer;
begin
    if (Length(aFMaxViews) = 0) or bFMaxBusy then
        Exit;
    bFMaxBusy := True;
    try
        if (iFTouchFrame >= 0) and (oFHost <> nil) and (iFTouchFrame < oFHost.iCount) then
            oFHost.oFrame(iFTouchFrame).TouchCancel;
        iFTouchPointer := -1;
        iFTouchFrame := -1;
        iFClickFrame := -1;
        bFHookTouch := False;
        for oView in aFMaxViews do
        begin
            oView.OnResize := nil;
            for iFrame := 0 to High(oView.aFrames) do
            begin
                oFrame := oView.aFrames[iFrame];
                oFrame.Parent := oFContainer;
                if oView.bSwapped then
                    oFrame.bVertical := not oFrame.bVertical;
                oFrame.bEditMode := not bFLocked;
                oFrame.bShowAll := False;
                oFrame.SetBounds(oView.aRestore[iFrame].Left, oView.aRestore[iFrame].Top,
                    oView.aRestore[iFrame].Width, oView.aRestore[iFrame].Height);
            end;
            oView.aFrames := nil;
            oView.aRects := nil;
            oView.aRestore := nil;
            oView.bSwapped := False;
            if bAKeepWindows then
                aFSpareViews := aFSpareViews + [oView]
            else
            begin
                hView := oView.hWindow;
                if hView <> 0 then
                try
                    HoloRemoveWindowSubclass(hView, @MaxViewSubclassProc, MAX_SUBCLASS_ID);
                except
                    // sottoclasse mai installata
                end;
                oView.Free;
            end;
        end;
        aFMaxViews := nil;
        if not bAKeepWindows then
            FreeSpareViews;
    finally
        bFMaxBusy := False;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.FreeSpareViews
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare le finestre a tutto schermo svuotate dal layout e non riusate.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: per ognuna toglie la sottoclasse dei tocchi e la libera
//** (non contiene piu' MFD).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.FreeSpareViews;
var
    oView: TMaxView;
    hView: HWND;
begin
    for oView in aFSpareViews do
    begin
        hView := oView.hWindow;
        if hView <> 0 then
        try
            HoloRemoveWindowSubclass(hView, @MaxViewSubclassProc, MAX_SUBCLASS_ID);
        except
            // sottoclasse mai installata
        end;
        oView.Free;
    end;
    aFSpareViews := nil;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ApplySavedMax
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Aprire le finestre a tutto schermo per gli MFD che nella configurazione hanno il segno TuttoSchermo.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: con il layout bloccato o sbloccato. Gli MFD con il segno
//** (anche se in quel momento nascosti dalla loro opzione di visibilita')
//** vengono raggruppati per monitor (quello del loro centro dopo il
//** layout); quelli sul monitor principale o fuori da tutti i monitor
//** vengono saltati (il segno resta, per esempio se il telefono non e'
//** collegato: il gruppo torna a tutto schermo quando lo si ricollega). Una
//** finestra per monitor (OpenMaxView).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.ApplySavedMax;
var
    aMonitors: TArray<HMONITOR>;
    aGroups: TArray<TArray<TMfdFrame>>;
    oFrame: TMfdFrame;
    hMon: HMONITOR;
    rInfo: TMonitorInfo;
    iFrame, iEntry, iGroup, iFound: Integer;
begin
    if bFMaxBusy or bGMainClosing or (oFHost = nil) or (Length(aFMaxViews) > 0) then
        Exit;
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        oFrame := oFHost.oFrame(iFrame);
        iEntry := oFrame.iIndex;
        if (iEntry < 0) or (iEntry > High(oFConfig.aMfds)) or not oFConfig.aMfds[iEntry].bMaximized then
            Continue;
        // solo se il centro dell'MFD e' davvero su un monitor (non quello piu' vicino a un monitor che non
        // c'e' piu') e non e' il principale
        hMon := MonitorFromPoint(rFrameScreenCenter(oFrame), MONITOR_DEFAULTTONULL);
        if hMon = 0 then
            Continue;
        FillChar(rInfo, SizeOf(rInfo), 0);
        rInfo.cbSize := SizeOf(rInfo);
        if not GetMonitorInfo(hMon, @rInfo) or
            ((rInfo.dwFlags and MONITORINFOF_PRIMARY) <> 0) then
            Continue;
        iFound := -1;
        for iGroup := 0 to High(aMonitors) do
            if aMonitors[iGroup] = hMon then
                iFound := iGroup;
        if iFound < 0 then
        begin
            aMonitors := aMonitors + [hMon];
            SetLength(aGroups, Length(aMonitors));
            iFound := High(aMonitors);
        end;
        aGroups[iFound] := aGroups[iFound] + [oFrame];
    end;
    if Length(aMonitors) = 0 then
        Exit;
    bFMaxBusy := True;
    try
        for iGroup := 0 to High(aMonitors) do
            OpenMaxView(aMonitors[iGroup], aGroups[iGroup]);
    finally
        bFMaxBusy := False;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateMaxButtons
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Aggiornare lo stato del tasto "tutto schermo" di ogni MFD.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: vale con il layout bloccato e sbloccato. MFD in una
//** finestra a tutto schermo = "riduci"; MFD sul monitor principale = spento (il
//** tutto schermo e' per gli altri monitor, per esempio un telefono
//** collegato come schermo); altrimenti attivo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateMaxButtons;
var
    oFrame: TMfdFrame;
    eState: TMaxButton;
    bPrimary: Boolean;
    iFrame: Integer;
begin
    if oFHost = nil then
        Exit;
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        oFrame := oFHost.oFrame(iFrame);
        if oMaxViewOf(oFrame) <> nil then
            eState := mxMaximized
        else
        begin
            hFrameMonitor(oFrame, bPrimary);
            if bPrimary then
                eState := mxOff
            else
                eState := mxOn;
        end;
        oFrame.eMaxButton := eState;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.HotkeyWndProc
//** Parametri di ingresso: rAMsg: TMessage (var)
//** Parametri di uscita: rAMsg: TMessage (var)
//** Scopo: Ricevere il tasto rapido globale Ctrl+Alt+F8 (blocca / sblocca il layout) e i click
//**        sull'icona della tray.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: finestra di servizio nascosta (AllocateHWnd) registrata
//** con RegisterHotKey; il cambio di modalita' viene messo in coda e
//** ignorato mentre e' aperta una finestra di dialogo. Il doppio click
//** sull'icona della tray (WM_HOLO_TRAY) sblocca il layout, sempre in coda e
//** non con una finestra di dialogo aperta; i clic sopra gli MFD presi
//** dall'hook (WM_HOLO_CLICK) vanno a HandleHookClick; se Esplora risorse viene
//** riavviato (messaggio TaskbarCreated) l'icona viene rimessa; se cambiano
//** i monitor (WM_DISPLAYCHANGE, per esempio un telefono collegato come
//** schermo) il layout viene rifatto in coda. Gli altri messaggi vanno a
//** DefWindowProc.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.HotkeyWndProc(var rAMsg: TMessage);
begin
    if rAMsg.Msg = WM_HOTKEY then
    begin
        if rAMsg.WParam = HK_LOCK then
            TThread.ForceQueue(nil,
                procedure
                begin
                    if not bGMainClosing and not bFDialogOpen then
                        SetLocked(not bFLocked);
                end);
        rAMsg.Result := 0;
    end
    else if rAMsg.Msg = WM_HOLO_CLICK then
    begin
        HandleHookClick(rAMsg.WParam = 1, Point(SmallInt(rAMsg.LParamLo), SmallInt(rAMsg.LParamHi)));
        rAMsg.Result := 0;
    end
    else if rAMsg.Msg = WM_HOLO_TRAY then
    begin
        if UINT(rAMsg.LParam) = WM_LBUTTONDBLCLK then
            TThread.ForceQueue(nil,
                procedure
                begin
                    if not bGMainClosing and not bFDialogOpen then
                        SetLocked(False);
                end);
        rAMsg.Result := 0;
    end
    else if rAMsg.Msg = WM_DISPLAYCHANGE then
    begin
        // monitor aggiunto, tolto o cambiato (per esempio il telefono collegato o scollegato): nuovo layout,
        // che riapre i gruppi a tutto schermo sui monitor presenti
        TThread.ForceQueue(nil,
            procedure
            begin
                if not bGMainClosing then
                    LayoutWidgets;
            end);
        rAMsg.Result := DefWindowProc(hFHotkeyWnd, rAMsg.Msg, rAMsg.WParam, rAMsg.LParam);
    end
    else if (iFTaskbarCreatedMsg <> 0) and (UINT(rAMsg.Msg) = iFTaskbarCreatedMsg) then
    begin
        // Esplora risorse riavviato: le icone della tray sono sparite, va rimessa
        if bFTrayShown then
        begin
            bFTrayShown := False;
            UpdateTrayIcon;
        end;
        rAMsg.Result := 0;
    end
    else
        rAMsg.Result := DefWindowProc(hFHotkeyWnd, rAMsg.Msg, rAMsg.WParam, rAMsg.LParam);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.UpdateTrayIcon
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Con il layout bloccato mostrare l'icona nella barra delle notifiche e nascondere la barra
//**        comandi, da sbloccato il contrario.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: da bloccato la barra comandi viene nascosta e, se non
//** c'e' gia', l'icona viene aggiunta alla tray (Shell_NotifyIcon) con
//** l'icona dell'applicazione (MAINICON, nella misura piccola di Windows);
//** il suggerimento con lo stato lo aggiorna UpdateToolbar (SetTrayTip). I
//** click arrivano alla finestra nascosta hFHotkeyWnd come WM_HOLO_TRAY.
//** Da sbloccato l'icona viene tolta e la barra torna visibile. Senza la
//** finestra nascosta (non ancora creata) cambia solo la barra.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateTrayIcon;
begin
    if oFToolbar <> nil then
        oFToolbar.Visible := not bFLocked;
    if not bFLocked then
    begin
        RemoveTrayIcon;
        Exit;
    end;
    if bFTrayShown or (hFHotkeyWnd = 0) then
        Exit;
    FillChar(rFTray, SizeOf(rFTray), 0);
    rFTray.cbSize := SizeOf(rFTray);
    rFTray.Wnd := hFHotkeyWnd;
    rFTray.uID := TRAY_ICON_ID;
    rFTray.uFlags := NIF_ICON or NIF_MESSAGE or NIF_TIP;
    rFTray.uCallbackMessage := WM_HOLO_TRAY;
    rFTray.hIcon := LoadImage(HInstance, 'MAINICON', IMAGE_ICON, GetSystemMetrics(SM_CXSMICON),
        GetSystemMetrics(SM_CYSMICON), LR_DEFAULTCOLOR);
    StrPLCopy(rFTray.szTip, sTr('main.tray.tip', 'HoloTelemetry - doppio click per sbloccare'),
        Length(rFTray.szTip) - 1);
    bFTrayShown := Shell_NotifyIcon(NIM_ADD, @rFTray);
    if not bFTrayShown and (rFTray.hIcon <> 0) then
    begin
        DestroyIcon(rFTray.hIcon);
        rFTray.hIcon := 0;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.RemoveTrayIcon
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Togliere l'icona dalla barra delle notifiche e liberarne l'immagine.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.RemoveTrayIcon;
begin
    if bFTrayShown then
    begin
        Shell_NotifyIcon(NIM_DELETE, @rFTray);
        bFTrayShown := False;
    end;
    if rFTray.hIcon <> 0 then
    begin
        DestroyIcon(rFTray.hIcon);
        rFTray.hIcon := 0;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.SetTrayTip
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: nessuno
//** Scopo: Aggiornare il suggerimento dell'icona della tray (stato della telemetria).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: lo cambia solo se il testo e' diverso da quello
//** attuale (taglia alla misura del campo di Windows, 127 caratteri).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.SetTrayTip(const sAText: string);
var
    sTip: string;
begin
    if not bFTrayShown then
        Exit;
    sTip := Copy(sAText, 1, Length(rFTray.szTip) - 1);
    if sTip = string(rFTray.szTip) then
        Exit;
    StrPLCopy(rFTray.szTip, sTip, Length(rFTray.szTip) - 1);
    rFTray.uFlags := NIF_TIP;
    Shell_NotifyIcon(NIM_MODIFY, @rFTray);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.OpenSetup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Aprire la schermata di Setup e applicare le modifiche salvate.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput nasconde l'overlay e ferma il timer, poi
//** apre il Setup (modale) su una copia della configurazione. Con Salva
//** (mrOk) la copia diventa la configurazione attuale e viene scritta nel
//** .ini; con Chiudi viene scartata. In entrambi i casi riapplica la
//** configurazione (gli MFD vengono ricreati dall'elenco), riavvia il
//** thread della telemetria se la porta o la passphrase sono cambiate e
//** rimostra l'overlay.
//** Posizioni, dimensioni e pagine cambiate con il mouse sono gia' nella
//** copia: con Salva vengono scritte anche loro.
//** Con Chiudi (annulla) gli MFD non vengono toccati: restano quelli di
//** prima, con i loro dati (es. il registro eventi).
//** Se con il layout Personalizzato cambia lo schermo degli MFD, le loro
//** posizioni vengono spostate della differenza tra le due aree di lavoro,
//** cosi' la disposizione resta la stessa sul nuovo schermo.
//** Cambiando lingua il Setup si chiude con mrRetry: si carica la nuova
//** lingua e lo si riapre sulla stessa copia; alla fine resta caricata la
//** lingua della configurazione salvata.
//** Chiuso con "Controlla aggiornamenti" (pagina Info) controlla subito gli
//** aggiornamenti (CheckUpdatesNow).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.OpenSetup;
var
    oWorkConfig: TAppConfig;
    oDialog: TfrmSetup;
    eResult: TModalResult;
    iOldPort, iMfd: Integer;
    sOldPassphrase: string;
    rOldArea, rNewArea: TRectF;
    bUpdate: Boolean;
begin
    if bFDialogOpen then
        Exit;
    bUpdate := False;
    bFDialogOpen := True;
    bFToolbarHot := False;
    bFPageButtonHot := False;
    oFTimer.Enabled := False;
    Hide;
    iOldPort := oFConfig.iTelemetryPort;
    sOldPassphrase := oFConfig.sTelemetryPassphrase;
    rOldArea := rDisplayWorkArea(oFConfig.iDisplay);
    oWorkConfig := TAppConfig.Create;
    try
        oWorkConfig.Assign(oFConfig);
        // cambiando lingua il setup si chiude con mrRetry e si riapre nella nuova lingua,
        // mantenendo le modifiche non ancora salvate (sono nella copia)
        repeat
            oDialog := TfrmSetup.CreateSetup(nil, oWorkConfig);
            try
                eResult := oDialog.ShowModal;
                bUpdate := oDialog.bUpdateRequested;
            finally
                oDialog.Free;
            end;
            if eResult = mrRetry then
                LoadLanguage(oWorkConfig.sLanguage);
        until eResult <> mrRetry;
        if eResult = mrOk then
        begin
            // layout Personalizzato e schermo cambiato: gli MFD si spostano sul nuovo schermo
            // mantenendo la loro disposizione
            rNewArea := rDisplayWorkArea(oWorkConfig.iDisplay);
            if (oWorkConfig.eLayout = lmCustom) and (rNewArea.TopLeft <> rOldArea.TopLeft) then
                for iMfd := 0 to High(oWorkConfig.aMfds) do
                begin
                    Inc(oWorkConfig.aMfds[iMfd].iX, Round(rNewArea.Left - rOldArea.Left));
                    Inc(oWorkConfig.aMfds[iMfd].iY, Round(rNewArea.Top - rOldArea.Top));
                end;
            oFConfig.Assign(oWorkConfig);
            SaveConfig;
            bFDirty := False;
        end;
    finally
        oWorkConfig.Free;
        bFDialogOpen := False;
    end;
    // lingua definitiva: quella salvata (chiudendo senza salvare torna la precedente)
    if not SameText(sCurrentLanguage, oFConfig.sLanguage) then
        LoadLanguage(oFConfig.sLanguage);
    if bGMainClosing then
        Exit;
    // solo con Salva gli MFD vengono liberati e ricreati; con Chiudi restano quelli di prima
    if eResult = mrOk then
    begin
        ApplyConfig;
        if (oFConfig.iTelemetryPort <> iOldPort) or (oFConfig.sTelemetryPassphrase <> sOldPassphrase) then
        begin
            StopTelemetry;
            StartTelemetry;
        end;
    end;
    Show;
    ApplyWindowStyles;
    oFTimer.Enabled := True;
    // pulsante "Controlla aggiornamenti" della pagina Info
    if (eResult = mrOk) and bUpdate then
        CheckUpdatesNow;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.BtnSetupClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Aprire il Setup (pulsante "Setup").
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: lo mette in coda, cosi' la finestra modale si apre fuori
//** dal gestore del click.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.BtnSetupClick(oSender: TObject);
begin
    TThread.ForceQueue(nil,
        procedure
        begin
            if not bGMainClosing then
                OpenSetup;
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.BtnGameClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Ripetere la configurazione del gioco (pulsante "Gioco").
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: la mette in coda, cosi' le finestre modali si aprono fuori
//** dal gestore del click.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.BtnGameClick(oSender: TObject);
begin
    TThread.ForceQueue(nil,
        procedure
        begin
            if not bGMainClosing then
                RunGameSetup;
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.BtnLockClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Bloccare / sbloccare il layout (pulsante "Sblocca layout" / "Blocca layout").
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: il cambio viene messo in coda, perche' cambia la geometria
//** della finestra che contiene il pulsante premuto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.BtnLockClick(oSender: TObject);
begin
    TThread.ForceQueue(nil,
        procedure
        begin
            if not bGMainClosing and not bFDialogOpen then
                SetLocked(not bFLocked);
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.BtnExitClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Chiudere l'applicazione.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.BtnExitClick(oSender: TObject);
begin
    Close;
end;

end.
