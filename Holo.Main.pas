//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Main
//** Scopo: Form principale = overlay trasparente, senza bordi, sempre in primo piano, con gli MFD
//**        della telemetria.
//** Data Ultima Modifica: 18/12/2026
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
//**               multipli: quando il mouse ci passa sopra la finestra smette
//**               di essere trasparente ai click (UpdateHotZone), cosi'
//**               funzionano anche sopra il gioco.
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
//** Con "skin automatica" gli MFD prendono i colori del costruttore della
//** nave su cui si e' seduti (es. Drake), altrimenti quelli della skin scelta.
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
//** stato nella barra comandi inizia con "TEST".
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
    Holo.Config, Holo.Skins, Holo.Telemetry, Holo.Grpc, Holo.Widget, Holo.UI, Holo.Updater;

type
    TfrmMain = class(TForm)
    private
        oFConfig: TAppConfig;
        rFColors: TSkinColors;
        sFAppliedSkinId: string;    // skin applicata in questo momento (scelta o del costruttore)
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
        bFDialogOpen: Boolean;      // finestra della configurazione del gioco o Setup aperti
        bFLocked: Boolean;          // layout bloccato (overlay trasparente ai click)
        bFDirty: Boolean;           // posizioni, dimensioni o pagine da salvare nel .ini
        hFHotkeyWnd: HWND;          // finestra nascosta che riceve il tasto rapido globale e l'icona della tray
        rFTray: TNotifyIconData;    // icona nella barra delle notifiche (layout bloccato)
        bFTrayShown: Boolean;       // icona della tray presente
        bFFormAppWnd: Boolean;      // il form aveva WS_EX_APPWINDOW prima del blocco
        bFAppAppWnd: Boolean;       // la finestra dell'applicazione FMX aveva WS_EX_APPWINDOW
        iFTaskbarCreatedMsg: UINT;  // messaggio "TaskbarCreated" (Esplora risorse riavviato: rimettere l'icona)
        bFHotkeyOk: Boolean;        // tasto rapido Ctrl+Alt+F8 registrato
        rFFormOrigin: TPointF;
        bFShownOnce: Boolean;
        procedure BuildUI;
        procedure ApplyConfig;
        procedure ApplySkin(const sASkinId: string);
        procedure UpdateAutoSkin;
        function rMfdBaseSize(iAEntry: Integer): TSizeF;
        procedure LayoutWidgets;
        procedure ApplyWindowStyles;
        procedure UpdateHotZone;
        procedure UpdateToolbar;
        function sStatusText: string;
        procedure SaveConfig;
        procedure StartTelemetry;
        procedure StopTelemetry;
        procedure PollTelemetry;
        procedure RunGameSetup;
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
    Winapi.ActiveX, Winapi.ShlObj,
    Holo.Lang, Holo.Dialog, Holo.GameSetup, Holo.TestData, Holo.Setup, Holo.Disclaimer, Holo.About;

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

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.Create
//** Parametri di ingresso: AOwner: TComponent
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Inizializzare l'applicazione.
//** Data Ultima Modifica: 18/12/2026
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
//** mette LayoutWidgets.
//***********************************************************************************************************
//***********************************************************************************************************
constructor TfrmMain.Create(AOwner: TComponent);
begin
    inherited;
    bFTestApp := bCmdLineOption(OPT_TEST_APP);
    bFFirstBoot := bCmdLineOption(OPT_FIRST_BOOT) or not FileExists(TAppConfig.sDefaultFileName);
    oFConfig := TAppConfig.Create;
    if FileExists(TAppConfig.sDefaultFileName) then
    try
        oFConfig.LoadFromFile(TAppConfig.sDefaultFileName);
    except
        oFConfig.SetDefaults;
    end;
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
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: se ci sono posizioni, dimensioni o pagine non ancora
//** salvate (bFDirty) le scrive nel .ini senza messaggi (in chiusura un
//** errore viene ignorato); toglie l'icona della tray e rilascia il tasto
//** rapido e la sua finestra. Il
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
    RemoveTrayIcon;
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
//** Data Ultima Modifica: 28/11/2026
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
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: imposta "sempre in primo piano", applica la skin scelta,
//** imposta l'opzione del saldo aUEC dei widget (SetWidgetShowBalance),
//** ricrea gli MFD dall'elenco (allocazione dinamica) nella modalita'
//** attuale (bloccato / sbloccato) passando loro l'ultimo pacchetto, poi
//** ricalcola la disposizione e gli stili Win32. Con la skin automatica, al
//** pacchetto successivo UpdateAutoSkin rimette i colori del costruttore
//** della nave.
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
//** Nome procedura: TfrmMain.UpdateAutoSkin
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Con la skin automatica, usare i colori del costruttore della nave su cui si e' seduti.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: se il costruttore non e' riconosciuto (o si e' a piedi)
//** torna alla skin scelta nella configurazione.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateAutoSkin;
var
    sSkinId: string;
begin
    sSkinId := '';
    if oFConfig.bAutoSkin and rFFrame.bHasVehicle then
        sSkinId := sManufacturerSkinId(rFFrame.rVehicle.sManufacturer);
    if sSkinId = '' then
        sSkinId := oFConfig.sSkinId;
    ApplySkin(sSkinId);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmMain.rMfdBaseSize
//** Parametri di ingresso: iAEntry: Integer
//** Parametri di uscita: Result: TSizeF
//** Scopo: Dimensioni di partenza dell'MFD in posizione iAEntry dell'elenco.
//** Data Ultima Modifica: 18/12/2026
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
        oFConfig.aMfds[iAEntry].bDouble);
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
//** Data Ultima Modifica: 18/12/2026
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
//**     quindi la maniglia cambia lato quando l'MFD passa dall'altra parte.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.LayoutWidgets;
var
    aRects: TArray<TRectF>;
    aAll: TWidgetLine;
    aLines: TArray<TWidgetLine>;
    rWorkArea, rDesktop, rUnion, rBarRect, rFormRect, rArea: TRectF;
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
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmMain.ApplyWindowStyles
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Applicare gli stili Win32 dell'overlay.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: in modalita' bloccata aggiunge WS_EX_NOACTIVATE (il gioco
//** non perde il fuoco) e WS_EX_TRANSPARENT (i click attraversano la
//** finestra), tranne quando il mouse e' sulla barra comandi o su un tasto di
//** cambio pagina, o e' aperta una finestra di dialogo: in quei casi la
//** finestra riceve i click. In modalita' sbloccata li rimuove entrambi (gli
//** MFD si trascinano). La trasparenza per-pixel e' gestita da FMX
//** (Transparency = True nel .fmx).
//** Da bloccata toglie l'applicazione dalla barra delle applicazioni e da
//** Alt+Tab (SetTaskbarHidden) sia per il form sia per la finestra nascosta
//** dell'applicazione FMX (ApplicationHWND), che e' quella che possiede il
//** pulsante: resta solo l'icona nella tray. Da sbloccata li rimette.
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
    iExStyle := GetWindowLongPtr(hWindow, GWL_EXSTYLE);
    iNewExStyle := iExStyle and not NativeInt(WS_EX_TRANSPARENT or WS_EX_NOACTIVATE);
    if bFLocked then
    begin
        iNewExStyle := iNewExStyle or WS_EX_NOACTIVATE;
        if not (bFToolbarHot or bFPageButtonHot or bFDialogOpen) then
            iNewExStyle := iNewExStyle or WS_EX_TRANSPARENT;
    end;
    if iNewExStyle <> iExStyle then
        SetWindowLongPtr(hWindow, GWL_EXSTYLE, iNewExStyle);
    SetTaskbarHidden(hWindow, bFLocked, bFFormAppWnd);
    SetTaskbarHidden(ApplicationHWND, bFLocked, bFAppAppWnd);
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
//** Nome procedura: TfrmMain.UpdateHotZone
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Seguire il mouse sopra la barra comandi e i tasti di cambio pagina degli MFD.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: a ogni tick controlla (coordinate FMX, quindi corrette
//** anche con lo zoom di Windows) se il mouse e' sopra la barra e sopra
//** quale tasto di pagina; il tasto sotto il mouse si illumina
//** (SetHotButton). Con il layout bloccato, quando il mouse entra o esce da
//** queste zone cambia lo stile della finestra, cosi' il click arriva al
//** pulsante al primo colpo; la barra si evidenzia in entrambe le modalita'.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.UpdateHotZone;
var
    rMousePos: TPointF;
    rBarRect: TRectF;
    bOverBar, bOverPage: Boolean;
    eButton: TPageButton;
    iFrame: Integer;
begin
    bOverBar := False;
    bOverPage := False;
    rMousePos := ScreenToClient(Screen.MousePos);
    for iFrame := 0 to oFHost.iCount - 1 do
    begin
        eButton := pbNone;
        if Visible and not bFDialogOpen then
            eButton := oFHost.oFrame(iFrame).eButtonAtForm(rMousePos);
        oFHost.oFrame(iFrame).SetHotButton(eButton);
        if eButton <> pbNone then
            bOverPage := True;
    end;
    if Visible and oFToolbar.Visible and not bFDialogOpen then
    begin
        rBarRect := oFToolbar.AbsoluteRect;
        rBarRect.Inflate(4, 4);
        bOverBar := rBarRect.Contains(rMousePos);
    end;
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
//** Data Ultima Modifica: 29/11/2026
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
        UpdateAutoSkin;
    end
    else if (bConnected <> bFConnected) or (bStale and not bFStale) then
    begin
        if bStale then
            rFFrame := Default(TTelemetryFrame);
        oFHost.UpdateAll(rFFrame, bConnected);
        UpdateAutoSkin;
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
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: misura il tempo trascorso, gestisce la zona cliccabile
//** della barra, preleva la telemetria, fa avanzare i widget e, una volta al
//** secondo, aggiorna la misura dei pacchetti al secondo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.TimerTick(oSender: TObject);
var
    dTime, dDeltaTime: Double;
begin
    dTime := rFClock.Elapsed.TotalSeconds;
    dDeltaTime := EnsureRange(dTime - dFLastTime, 0, 0.1);
    dFLastTime := dTime;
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
//** Nome procedura: TfrmMain.RunGameSetup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Cercare il gioco e proporre di attivare la telemetria in user.cfg.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   1. cerca i canali del gioco (aFindGameChannels); se non ne trova propone
//**      di scegliere la cartella a mano;
//**   2. per ogni canale supportato (versione 5 o successiva) con righe
//**      mancanti o disattivate mostra cosa verra' scritto e chiede conferma;
//**      per le righe disattivate chiede a parte se rimetterle a 1;
//**   3. se Windows nega la scrittura propone di dare all'utente, con la
//**      conferma da amministratore, il permesso di modificare il solo
//**      user.cfg (ePatchElevated) e riprova;
//**   4. alla fine riepiloga: canali aggiornati, gia' pronti, non supportati
//**      e saltati; se ha modificato un user.cfg e Star Citizen e' in
//**      esecuzione avvisa che bisogna riavviare il gioco;
//**   5. usa la porta del primo canale pronto (riavviando il thread se cambia)
//**      e segna la configurazione come fatta.
//** Durante le finestre di dialogo l'overlay riceve i click (bFDialogOpen).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.RunGameSetup;
var
    aChannels: TArray<TGameChannel>;
    rChannel: TGameChannel;
    sTitle, sFolder, sError, sSummary: string;
    ePatch: TPatchResult;
    bChanged, bFixDisabled: Boolean;
    iPort: Integer;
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

        bChanged := False;
        iPort := 0;
        sSummary := '';
        for rChannel in aChannels do
        begin
            if not rChannel.bSupported then
            begin
                sSummary := sSummary + sTrFmt('setup.sum.unsupported', '%s (%s): versione non supportata',
                    [rChannel.sName, rChannel.sVersion]) + sLineBreak;
                Continue;
            end;
            if not rChannel.bNeedsChanges then
            begin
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
                sSummary := sSummary + sTrFmt('setup.sum.skipped', '%s: saltato', [rChannel.sName]) +
                    sLineBreak;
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
            StopTelemetry;
            StartTelemetry;
        end;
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
//** Nome procedura: TfrmMain.RunStartup
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Fasi iniziali messe in coda dal costruttore: avviso legale, primo avvio, configurazione del gioco.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput, se l'avviso legale (Holo.Disclaimer)
//** non e' ancora stato accettato lo mostra per primo: rifiutandolo
//** l'applicazione si chiude e non si va oltre. Poi, al primo avvio, la
//** procedura RunFirstBoot; altrimenti, se la configurazione del gioco non
//** e' ancora stata fatta e non si e' in modalita' TestApp, RunGameSetup.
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
    else if not oFConfig.bGameSetupDone and not bFTestApp then
        RunGameSetup;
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
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: aggiorna gli MFD (modificabili o no), la barra e l'icona
//** della tray (da bloccato la barra sparisce e c'e' l'icona, da sbloccato
//** il contrario: UpdateTrayIcon), la geometria della finestra (tutto il
//** desktop da sbloccato) e gli stili; quando si blocca salva nel .ini
//** posizioni, dimensioni e pagine cambiate.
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
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: con l'aggancio magnetico un trascinamento o un
//** ridimensionamento puo' spostare un intero gruppo, quindi si salvano tutti;
//** la posizione nella finestra viene convertita in coordinate del desktop.
//** Se un MFD non ha le dimensioni di partenza (rMfdBaseSize), perche' il
//** layout Cockpit l'ha rimpicciolito o perche' ha seguito un MFD agganciato
//** che si ridimensionava, si salvano anche le sue dimensioni: cosi' passando
//** a Personalizzato gli MFD restano come sono e non si sovrappongono.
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
        if not oFrame.Visible or (iEntry < 0) or (iEntry > High(oFConfig.aMfds)) then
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput, spostare anche un solo MFD porta il
//** layout a "Personalizzato": tutti gli MFD restano dove sono (le loro X/Y
//** sono gia' quelle calcolate dal layout precedente) e da quel momento
//** usano le proprie coordinate. Il .ini viene scritto quando si blocca.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.MfdMoved(oSender: TObject);
begin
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
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: salva larghezza e altezza nella configurazione (cosi' il
//** Setup mostra i nuovi valori). Con un layout predefinito il layout resta
//** quello scelto e la disposizione viene ricalcolata con le nuove misure;
//** con Personalizzato si salvano anche le posizioni, perche' allargando dal
//** lato sinistro o superiore l'MFD si sposta e quelli agganciati lo seguono.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmMain.MfdResized(oSender: TObject);
var
    oFrame: TMfdFrame;
begin
    oFrame := oSender as TMfdFrame;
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
//** Nome procedura: TfrmMain.HotkeyWndProc
//** Parametri di ingresso: rAMsg: TMessage (var)
//** Parametri di uscita: rAMsg: TMessage (var)
//** Scopo: Ricevere il tasto rapido globale Ctrl+Alt+F8 (blocca / sblocca il layout) e i click
//**        sull'icona della tray.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: finestra di servizio nascosta (AllocateHWnd) registrata
//** con RegisterHotKey; il cambio di modalita' viene messo in coda e
//** ignorato mentre e' aperta una finestra di dialogo. Il doppio click
//** sull'icona della tray (WM_HOLO_TRAY) sblocca il layout, sempre in coda e
//** non con una finestra di dialogo aperta; se Esplora risorse viene
//** riavviato (messaggio TaskbarCreated) l'icona viene rimessa. Gli altri
//** messaggi vanno a DefWindowProc.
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
