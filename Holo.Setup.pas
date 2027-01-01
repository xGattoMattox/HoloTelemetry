//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Setup
//** Scopo: Schermata di configurazione (Setup) di HoloTelemetry.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput lavora su una COPIA della configurazione:
//** La finestra si apre sempre al centro dello schermo principale, anche se
//** gli MFD sono su un altro schermo.
//**   SALVA   -> chiude con mrOk (la finestra principale applica e scrive il .ini)
//**   CHIUDI  -> chiude con mrCancel senza applicare nulla (le modifiche vanno perse)
//**   DEFAULT -> riporta aspetto, disposizione ed elenco degli MFD ai valori
//**              di fabbrica (la configurazione del gioco resta), da confermare
//**              con Salva.
//** La finestra e' divisa in pagine (pulsanti in alto):
//**   GENERALE    skin, opacita', layout, margine, spaziatura, schermo degli MFD,
//**               sempre in primo piano, animazioni, saldo aUEC visibile,
//**               comandi dagli MFD, stile dei widget (pannello / MFD);
//**   WIDGET      elenco degli MFD da creare, nell'ordine di disposizione. Per
//**               ogni MFD si sceglie se e' SINGOLO o MULTIPLO (sotto, una riga
//**               per pagina con il suo tipo di widget e i pulsanti SU / GIU' /
//**               TOGLI, e una riga per aggiungere una pagina). Un MFD singolo
//**               ha anche il FORMATO: QUADRATO (accanto il tipo di widget che
//**               contiene), DOPPIO ORIZZONTALE (MFD rettangolare con due
//**               widget affiancati: sotto due righe, "sinistra" e "destra",
//**               con il widget di ogni meta'; SU / GIU' le scambiano) o
//**               DOPPIO VERTICALE (stessa cosa con i due widget uno sopra
//**               l'altro: righe "sopra" e "sotto"); per un multiplo il
//**               formato e' disattivato. Nella tendina i due formati doppi
//**               hanno la freccia della direzione (orizzontale / verticale). Poi
//**               la visibilita' ("Sempre
//**               visibile" o "Visibile se ci sono dati"), larghezza e altezza
//**               (0 = automatiche) e i pulsanti SU / GIU' / TOGLI dell'MFD. Si
//**               possono mescolare MFD singoli e multipli. In fondo si sceglie
//**               il tipo del nuovo MFD (singolo / multiplo e widget) e si
//**               preme AGGIUNGI. Nel riquadro CONFIGURAZIONI DEI WIDGET:
//**               SALVA CONFIGURAZIONE scrive l'elenco attuale (con formato,
//**               visibilita', dimensioni e posizioni) e il layout in un file
//**               con il nome scritto accanto (Holo.Config, SaveWidgetSet);
//**               CARICA sostituisce elenco e layout con quelli della
//**               configurazione scelta; AZZERA ELENCO toglie tutti gli MFD.
//**               In testa all'elenco delle salvate ci sono i preset
//**               incorporati per l'Xeneon Edge ("[PRESET] [XENEON] ...",
//**               Holo.Presets): CARICA li costruisce sullo schermo 32:9,
//**               che riempiono tutto;
//**               Carica e Azzera cambiano solo l'elenco di lavoro: si
//**               applicano con SALVA (CHIUDI li annulla);
//**   TELEMETRIA  porta del server della telemetria, cartella del gioco
//**               scelta a mano (la configurazione di user.cfg si fa con il
//**               pulsante "Gioco" della barra comandi) e passphrase della
//**               telemetria, copiata dalle opzioni del gioco (pulsante
//**               INCOLLA per prenderla dagli appunti);
//**   INFO        come in HoloInput: Citizen Dossier dell'autore, informazioni
//**               sul software, avviso per i fan con il sito ufficiale,
//**               pagina del progetto, pulsante "Controlla aggiornamenti"
//**               (chiude il Setup con Salva e chiede alla finestra
//**               principale il controllo, bUpdateRequested) e casella
//**               "Controlla all'avvio".
//** Le righe dell'elenco sono create da codice e ricreate quando l'elenco
//** cambia (aggiunta, rimozione, spostamento, singolo / multiplo): prima i
//** valori delle righe vengono riletti in aFMfds, poi le righe vengono
//** ricostruite. La ricostruzione e' rimandata (ForceQueue) quando il
//** controllo usato fa parte della riga che viene liberata.
//** L'interfaccia e' costruita da codice (il .fmx contiene solo la form
//** vuota); la finestra e' senza barra del titolo di Windows e si sposta
//** trascinando la fascia in alto.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Setup;

interface

uses
    System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math,
    System.Generics.Collections,
    FMX.Types, FMX.Controls, FMX.Forms, FMX.Graphics, FMX.StdCtrls, FMX.ListBox,
    FMX.Edit, FMX.NumberBox, FMX.Layouts, FMX.Controls.Presentation,
    Holo.Config, Holo.Skins, Holo.UI, Holo.Lang, Holo.About;

type
    /// Tipo di riga dell'elenco degli MFD: un MFD, una pagina di un MFD multiplo, la riga per
    /// aggiungere una pagina a un MFD multiplo.
    TSetupRowKind = (rkMfd, rkPage, rkAddPage);

    /// Controlli di una riga dell'elenco degli MFD (quelli non usati dal tipo di riga restano nil).
    TMfdRowCtl = record
        eKind: TSetupRowKind;
        iMfd: Integer;              // MFD della riga (posizione in aFMfds)
        iPage: Integer;             // pagina della riga (rkPage)
        oNumber: TLabel;            // numero dell'MFD / "pagina N"
        oMode: TComboBox;           // rkMfd: Singolo / Multiplo
        oFormat: TComboBox;         // rkMfd: Quadrato / Doppio orizzontale / Doppio verticale (solo singolo)
        oType: TComboBox;           // rkMfd singolo, rkPage: tipo di widget; rkAddPage: tipo da aggiungere
        oPages: TLabel;             // rkMfd multiplo: numero di pagine; rettangolare: "due widget affiancati"
        oVisibility: TComboBox;     // rkMfd
        oW, oH: TNumberBox;         // rkMfd
        oUp, oDown, oRemove: THoloButton;   // rkMfd, rkPage
        oAdd: THoloButton;          // rkAddPage
        sUnknownId: string;         // Id della classe se non registrata ('' = registrata)
    end;

    /// Un MFD dell'elenco di lavoro del setup.
    TSetupMfd = record
        rEntry: TMfdEntry;
        bMulti: Boolean;            // MFD multiplo (resta tale anche con una sola pagina)
    end;

    TfrmSetup = class(TForm)
    private
        oFConfig: TAppConfig;
        rFColors: TSkinColors;
        oFPage: TFmxObject;                       // contenitore dei controlli creati da oAdd*
        aFPages: array[0..3] of TLayout;
        aFPageBtns: array[0..3] of THoloButton;
        // pagina Info (Holo.About)
        oFDossier: THoloDossierCard;
        oFInfoCard: THoloInfoCard;
        oFCheckUpdates: TCheckBox;                // controlla gli aggiornamenti all'avvio
        bFUpdateRequested: Boolean;               // chiuso con "Controlla aggiornamenti"
        oFTexts: TList<TPresentedTextControl>;
        oFButtons: TList<THoloButton>;
        oFFrames: TList<THoloFrame>;
        bFLoading: Boolean;
        bFSetsFilling: Boolean;                   // FillWidgetSets sta riempiendo la combo delle configurazioni
        bFSetLoaded: Boolean;                     // l'ultimo BtnSetLoadClick ha caricato la configurazione
        iFSetIndex: Integer;                      // voce della combo delle configurazioni caricata o scelta
        iFPresetCount: Integer;                   // preset dell'Xeneon in testa alla combo (0 = nessuno)
        sFActiveSet: string;                      // configurazione attiva (TAppConfig.sActiveSet)
        // pagina Generale
        oFSkin, oFLayout, oFWidgetStyle, oFContent, oFLang: TComboBox;
        aFLangs: TArray<TLangInfo>;               // lingue elencate in oFLang (stesso ordine)
        oFOnTop, oFStartLocked, oFAnimations, oFShowBalance, oFMfdCommands: TCheckBox;
        oFOpacity: TTrackBar;
        oFMargin, oFSpacing: TNumberBox;
        oFDisplay: TComboBox;
        // pagina Widget
        oFRowsBox: TVertScrollBox;                // contenitore delle righe (scorre se sono tante)
        aFRows: TArray<TMfdRowCtl>;
        aFMfds: TArray<TSetupMfd>;                // elenco di lavoro degli MFD
        oFAddMode, oFAddType: TComboBox;
        oFCount: TLabel;
        oFSetName: TEdit;                         // nome con cui salvare la configurazione dei widget
        oFSets: TComboBox;                        // configurazioni dei widget salvate
        // pagina Telemetria
        oFPort: TNumberBox;
        oFGameFolder: TEdit;
        oFPassphrase: TEdit;
        procedure BuildUI;
        procedure LoadValues;
        procedure ReadValues;
        procedure ReadRows;
        procedure RebuildRows;
        procedure QueueRebuildRows;
        procedure ApplyColors;
        procedure ApplyRowColors(const rARow: TMfdRowCtl);
        procedure FreeRows;
        function oRowLabel(dAPosX, dAPosY, dAWidth: Single; const sAText: string): TLabel;
        function oTypeCombo(dAPosX, dAPosY: Single; const sAClassId: string;
            out sAUnknownId: string): TComboBox;
        function sRowClassId(const rARow: TMfdRowCtl): string;
        function oAddLabel(dAPosX, dAPosY, dAWidth: Single; const sAText: string; dASize: Single = 12;
            bABold: Boolean = False): TLabel;
        function oAddCheck(dAPosX, dAPosY, dAWidth: Single; const sAText: string): TCheckBox;
        function oAddCombo(dAPosX, dAPosY, dAWidth: Single): TComboBox;
        function oAddNumber(dAPosX, dAPosY, dAWidth: Single; iAMin, iAMax: Integer): TNumberBox;
        function oAddText(dAPosX, dAPosY, dAWidth, dAHeight: Single; const sAText: string): TLabel;
        function oAddFrame(dAPosX, dAPosY, dAWidth, dAHeight: Single): THoloFrame;
        function oAddButton(dAPosX, dAPosY, dAWidth: Single; const sAText: string;
            mAClick: TNotifyEvent): THoloButton;
        function oNewPage(iAIndex: Integer; const sACaption: string): TLayout;
        procedure ShowPage(iAIndex: Integer);
        procedure CenterOnPrimary;
        procedure PageClick(oSender: TObject);
        procedure SkinChange(oSender: TObject);
        procedure LangChange(oSender: TObject);
        procedure RowModeChange(oSender: TObject);
        procedure RowFormatChange(oSender: TObject);
        procedure RowUpClick(oSender: TObject);
        procedure RowDownClick(oSender: TObject);
        procedure RowRemoveClick(oSender: TObject);
        procedure RowAddPageClick(oSender: TObject);
        procedure BtnAddClick(oSender: TObject);
        procedure BtnSetSaveClick(oSender: TObject);
        procedure BtnSetLoadClick(oSender: TObject);
        procedure SetsChange(oSender: TObject);
        procedure BtnSetClearClick(oSender: TObject);
        procedure FillWidgetSets(const sASelect: string);
        procedure SetWorkMfds(const aAMfds: TArray<TMfdEntry>);
        function aWorkMfds: TArray<TMfdEntry>;
        procedure BtnBrowseClick(oSender: TObject);
        procedure BtnPasteClick(oSender: TObject);
        procedure BtnDossierClick(oSender: TObject);
        procedure BtnProjectClick(oSender: TObject);
        procedure BtnUpdateClick(oSender: TObject);
        procedure BtnOfficialSiteClick(oSender: TObject);
        procedure BtnDefaultsClick(oSender: TObject);
        procedure BtnSaveClick(oSender: TObject);
        procedure BtnCloseClick(oSender: TObject);
        procedure DragBarMouseDown(oSender: TObject; eButton: TMouseButton; eShift: TShiftState;
            dAPosX, dAPosY: Single);
    public
        /// Crea il setup collegato alla copia della configurazione oAConfig (modificata solo con Salva).
        constructor CreateSetup(oAOwner: TComponent; oAConfig: TAppConfig);
        destructor Destroy; override;
        /// True se il Setup e' stato chiuso con "Controlla aggiornamenti" (pagina Info).
        property bUpdateRequested: Boolean read bFUpdateRequested;
    end;

implementation

{$R *.fmx}

uses
    System.Rtti, FMX.Dialogs, FMX.Platform,
    Holo.Widget, Holo.Grpc, Holo.Dialog, Holo.Presets;

const
    PAGE_BTN_Y = 54;     // riga dei pulsanti delle pagine
    PAGE_TOP = 100;      // inizio dell'area delle pagine
    PAGE_BTN_STEP = 168; // passo dei pulsanti delle pagine
    PAGE_BTN_W = 160;    // larghezza dei pulsanti delle pagine
    ROW_DY = 36;         // altezza di una riga dell'elenco degli MFD
    /// colonne dell'elenco degli MFD (pixel dal bordo sinistro del riquadro)
    COL_NUMBER = 12;
    COL_MODE = 40;
    COL_FORMAT = 158;
    COL_TYPE = 296;
    COL_VISIBILITY = 534;
    COL_WIDTH = 742;
    COL_HEIGHT = 814;
    COL_UP = 888;
    COL_DOWN = 938;
    COL_REMOVE = 988;
    COL_FORMAT_W = 130;  // larghezza della combo del formato
    COL_TYPE_W = 230;    // larghezza della combo del tipo di widget
    /// testi del setup: font di sistema, piu' leggibile (come HoloInput)
    SETUP_FONT = 'Segoe UI';
    SETUP_MIN_SIZE: Single = 11;

var
    /// Setup aperto in questo momento (nil se nessuno): le ricostruzioni rimandate lo controllano.
    oGActiveSetup: TfrmSetup = nil;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.CreateSetup
//** Parametri di ingresso: oAOwner: TComponent; oAConfig: TAppConfig
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare il setup collegato alla copia della configurazione.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: carica il .fmx (form vuota), costruisce i controlli e
//** popola i campi con i valori della copia.
//***********************************************************************************************************
//***********************************************************************************************************
constructor TfrmSetup.CreateSetup(oAOwner: TComponent; oAConfig: TAppConfig);
begin
    inherited Create(oAOwner);
    oGActiveSetup := Self;
    oFConfig := oAConfig;
    oFTexts := TList<TPresentedTextControl>.Create;
    oFButtons := TList<THoloButton>.Create;
    oFFrames := TList<THoloFrame>.Create;
    Caption := sTr('setup.caption', 'HoloTelemetry - Setup');
    BuildUI;
    LoadValues;
    CenterOnPrimary;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.CenterOnPrimary
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Mettere la finestra di Setup al centro dello schermo principale.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: gli MFD possono stare su un altro schermo (opzione
//** Schermo), ma il Setup si apre sempre sul principale, dove c'e' di solito
//** il mouse; se la finestra e' piu' grande dell'area di lavoro si allinea
//** in alto a sinistra.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.CenterOnPrimary;
var
    rArea: TRectF;
begin
    rArea := rPrimaryWorkArea;
    Position := TFormPosition.Designed;
    Left := Round(rArea.Left + Max(0, (rArea.Width - Width) / 2));
    Top := Round(rArea.Top + Max(0, (rArea.Height - Height) / 2));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.Destroy
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare le liste di testi, pulsanti e cornici.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: azzera oGActiveSetup, cosi' una ricostruzione delle righe
//** ancora in coda non tocca la finestra liberata.
//***********************************************************************************************************
//***********************************************************************************************************
destructor TfrmSetup.Destroy;
begin
    if oGActiveSetup = Self then
        oGActiveSetup := nil;
    oFTexts.Free;
    oFButtons.Free;
    oFFrames.Free;
    inherited;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.DragBarMouseDown
//** Parametri di ingresso: oSender: TObject; eButton: TMouseButton; eShift: TShiftState; dAPosX, dAPosY:
//**                        Single
//** Parametri di uscita: nessuno
//** Scopo: Spostare la finestra trascinando la fascia del titolo.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.DragBarMouseDown(oSender: TObject; eButton: TMouseButton; eShift: TShiftState;
    dAPosX, dAPosY: Single);
begin
    if eButton = TMouseButton.mbLeft then
        StartWindowDrag;
end;

//** Costruttori di controlli *******************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddLabel
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth: Single; sAText: string; dASize: Single; bABold: Boolean
//** Parametri di uscita: Result: TLabel
//** Scopo: Creare un'etichetta con font e colore dell'app (non quelli dello stile).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: i titoli (grassetto da 12 in su) usano il font olografico
//** HOLO_FONT; gli altri testi SETUP_FONT, non sotto SETUP_MIN_SIZE.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddLabel(dAPosX, dAPosY, dAWidth: Single; const sAText: string; dASize: Single;
    bABold: Boolean): TLabel;
begin
    Result := TLabel.Create(Self);
    Result.Parent := oFPage;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, 22);
    Result.StyledSettings := Result.StyledSettings - [TStyledSetting.Family,
        TStyledSetting.Size, TStyledSetting.Style, TStyledSetting.FontColor];
    if bABold and (dASize >= 12) then
    begin
        Result.TextSettings.Font.Family := HOLO_FONT;
        Result.TextSettings.Font.Size := dASize;
    end
    else
    begin
        Result.TextSettings.Font.Family := SETUP_FONT;
        Result.TextSettings.Font.Size := Max(dASize, SETUP_MIN_SIZE);
    end;
    if bABold then
        Result.TextSettings.Font.Style := [TFontStyle.fsBold];
    Result.Text := sAText;
    oFTexts.Add(Result);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddCheck
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth: Single; sAText: string
//** Parametri di uscita: Result: TCheckBox
//** Scopo: Creare una casella di spunta con testo nel colore dell'app.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddCheck(dAPosX, dAPosY, dAWidth: Single; const sAText: string): TCheckBox;
begin
    Result := TCheckBox.Create(Self);
    Result.Parent := oFPage;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, 22);
    Result.StyledSettings := Result.StyledSettings - [TStyledSetting.Family,
        TStyledSetting.Size, TStyledSetting.FontColor];
    Result.TextSettings.Font.Family := SETUP_FONT;
    Result.TextSettings.Font.Size := 12;
    Result.Text := sAText;
    oFTexts.Add(Result);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddCombo
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth: Single
//** Parametri di uscita: Result: TComboBox
//** Scopo: Creare una combo box.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddCombo(dAPosX, dAPosY, dAWidth: Single): TComboBox;
begin
    Result := TComboBox.Create(Self);
    Result.Parent := oFPage;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, 24);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddNumber
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth: Single; iAMin, iAMax: Integer
//** Parametri di uscita: Result: TNumberBox
//** Scopo: Creare un campo numerico intero con limiti.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddNumber(dAPosX, dAPosY, dAWidth: Single; iAMin, iAMax: Integer): TNumberBox;
begin
    Result := TNumberBox.Create(Self);
    Result.Parent := oFPage;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, 24);
    Result.DecimalDigits := 0;
    Result.Min := iAMin;
    Result.Max := iAMax;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddText
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth, dAHeight: Single; sAText: string
//** Parametri di uscita: Result: TLabel
//** Scopo: Creare un testo su piu' righe, allineato in alto e a capo automatico.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddText(dAPosX, dAPosY, dAWidth, dAHeight: Single; const sAText: string): TLabel;
begin
    Result := oAddLabel(dAPosX, dAPosY, dAWidth, sAText, 10);
    Result.StyledSettings := Result.StyledSettings - [TStyledSetting.Other];
    Result.TextSettings.VertAlign := TTextAlign.Leading;
    Result.TextSettings.HorzAlign := TTextAlign.Leading;
    Result.TextSettings.WordWrap := True;
    Result.Height := dAHeight;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddFrame
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth, dAHeight: Single
//** Parametri di uscita: Result: THoloFrame
//** Scopo: Creare una cornice nei colori della skin attorno a un gruppo di controlli.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddFrame(dAPosX, dAPosY, dAWidth, dAHeight: Single): THoloFrame;
begin
    Result := THoloFrame.Create(Self);
    Result.Parent := oFPage;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, dAHeight);
    oFFrames.Add(Result);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oAddButton
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth: Single; sAText: string; mAClick: TNotifyEvent
//** Parametri di uscita: Result: THoloButton
//** Scopo: Creare un pulsante con lo stesso stile della barra dell'overlay.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oAddButton(dAPosX, dAPosY, dAWidth: Single; const sAText: string;
    mAClick: TNotifyEvent): THoloButton;
begin
    Result := THoloButton.Create(Self);
    Result.Parent := oFPage;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, 34);
    Result.sText := sAText;
    Result.OnClick := mAClick;
    oFButtons.Add(Result);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oNewPage
//** Parametri di ingresso: iAIndex: Integer; sACaption: string
//** Parametri di uscita: Result: TLayout
//** Scopo: Creare una pagina (parte centrale della finestra) e il pulsante che la seleziona.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oNewPage(iAIndex: Integer; const sACaption: string): TLayout;
begin
    oFPage := Self;
    aFPageBtns[iAIndex] := oAddButton(20 + iAIndex * PAGE_BTN_STEP, PAGE_BTN_Y, PAGE_BTN_W, sACaption,
        PageClick);
    aFPageBtns[iAIndex].Tag := iAIndex;
    Result := TLayout.Create(Self);
    Result.Parent := Self;
    Result.SetBounds(0, PAGE_TOP, ClientWidth, ClientHeight - PAGE_TOP - 64);
    Result.Visible := False;
    aFPages[iAIndex] := Result;
    oFPage := Result;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.ShowPage
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: nessuno
//** Scopo: Mostrare una pagina ed evidenziarne il pulsante.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.ShowPage(iAIndex: Integer);
var
    iPage: Integer;
begin
    for iPage := 0 to High(aFPages) do
    begin
        aFPages[iPage].Visible := iPage = iAIndex;
        aFPageBtns[iPage].bHighlight := iPage = iAIndex;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.PageClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Mostrare la pagina associata al pulsante cliccato (Tag).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.PageClick(oSender: TObject);
begin
    ShowPage((oSender as THoloButton).Tag);
end;

//** Interfaccia ********************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BuildUI
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Costruire tutta l'interfaccia del setup.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: cornice attorno alla finestra, titolo e pulsanti delle
//** pagine in alto, tre pagine (Generale, Widget, Telemetria) al centro,
//** pulsanti Default / Salva / Chiudi in basso. Le righe dell'elenco degli
//** MFD non sono create qui ma da RebuildRows (chiamata da LoadValues).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BuildUI;
var
    eMode: TLayoutMode;
    iItem: Integer;
    dPosY, dFormWidth: Single;
    oDragBar: TLayout;
begin
    oFPage := Self;
    oAddFrame(0, 0, ClientWidth, ClientHeight);
    oAddLabel(20, 12, 700, sTr('setup.title', 'HOLOTELEMETRY  ' + #$00B7 + '  SETUP'), 20, True).Height := 32;
    oDragBar := TLayout.Create(Self);
    oDragBar.Parent := Self;
    oDragBar.SetBounds(0, 0, ClientWidth, PAGE_BTN_Y - 4);
    oDragBar.HitTest := True;
    oDragBar.Cursor := crSizeAll;
    oDragBar.OnMouseDown := DragBarMouseDown;
    dFormWidth := ClientWidth - 16;

    //** pagina GENERALE ************************************************************************************
    oNewPage(0, sTr('setup.page.general', 'Generale'));
    oAddFrame(8, 0, dFormWidth, 84);
    oAddLabel(20, 10, 300, sTr('setup.gen.look', 'ASPETTO'), 13, True);
    oAddLabel(20, 42, 60, sTr('setup.gen.skin', 'Skin'));
    oFSkin := oAddCombo(70, 40, 210);
    for iItem := 0 to iSkinCount - 1 do
        oFSkin.Items.Add(oSkinByIndex(iItem).sDisplayName);
    oFSkin.OnChange := SkinChange;
    oAddLabel(310, 42, 70, sTr('setup.gen.opacity', 'Opacita'''));
    oFOpacity := TTrackBar.Create(Self);
    oFOpacity.Parent := oFPage;
    oFOpacity.SetBounds(380, 42, 250, 22);
    oFOpacity.Min := 20;
    oFOpacity.Max := 100;

    oAddFrame(8, 96, dFormWidth, 100);
    oAddLabel(20, 106, 300, sTr('setup.gen.arrangement', 'DISPOSIZIONE'), 13, True);
    oAddLabel(20, 138, 60, sTr('setup.gen.layout', 'Layout'));
    oFLayout := oAddCombo(80, 136, 200);
    for eMode := Low(TLayoutMode) to High(TLayoutMode) do
        oFLayout.Items.Add(sLayoutText(eMode));
    oAddLabel(310, 138, 70, sTr('setup.gen.margin', 'Margine'));
    oFMargin := oAddNumber(380, 136, 65, 0, 500);
    oAddLabel(470, 138, 80, sTr('setup.gen.spacing', 'Spaziatura'));
    oFSpacing := oAddNumber(550, 136, 60, 0, 200);
    oAddLabel(636, 138, 64, sTr('setup.gen.display', 'Schermo'));
    oFDisplay := oAddCombo(700, 136, dFormWidth - 708);
    oFDisplay.Items.Add(sDisplayCaption(0));
    for iItem := 1 to iDisplayCount do
        oFDisplay.Items.Add(sDisplayCaption(iItem));
    oAddLabel(20, 168, dFormWidth - 40, sTr('setup.gen.layout.hint',
        'Per spostare e ridimensionare gli MFD con il mouse sblocca il layout (barra comandi o ' +
        'Ctrl+Alt+F8): il layout diventa Personalizzato.'), 10);

    oAddFrame(8, 208, dFormWidth, 152);
    oAddLabel(20, 218, 300, sTr('setup.gen.options', 'OPZIONI'), 13, True);
    oFOnTop := oAddCheck(20, 250, 240, sTr('setup.gen.ontop', 'Sempre in primo piano'));
    oFStartLocked := oAddCheck(280, 250, 480, sTr('setup.gen.startlocked', 'Avvia bloccato'));
    oFAnimations := oAddCheck(20, 276, 700, sTr('setup.gen.animations',
        'Animazioni (dissolvenze dei widget e transizioni dei valori)'));
    oFShowBalance := oAddCheck(20, 302, 700, sTr('setup.gen.balance',
        'Mostra il saldo aUEC nel registro eventi (toglilo se registri o trasmetti in diretta)'));
    oFMfdCommands := oAddCheck(20, 328, dFormWidth - 40, sTr('setup.gen.commands',
        'Comandi dagli MFD: con il layout bloccato un clic su un interruttore lo cambia nel gioco'));

    oAddFrame(8, 372, dFormWidth, 124);
    oAddLabel(20, 382, 400, sTr('setup.gen.style', 'STILE DEI WIDGET'), 13, True);
    oAddLabel(20, 414, 60, sTr('setup.gen.style.label', 'Stile'));
    oFWidgetStyle := oAddCombo(80, 412, 360);
    oFWidgetStyle.Items.Add(sTr('setup.gen.style.panel', 'Pannello (sfondo, cornice e titolo)'));
    oFWidgetStyle.Items.Add(sTr('setup.gen.style.mfd', 'MFD (schermo da cockpit con cornice e tasti)'));
    oFWidgetStyle.Items.Add(sTr('setup.gen.style.mfdflat', 'MFD - Piatto'));
    oFWidgetStyle.Items.Add(sTr('setup.gen.style.mfdmilled', 'MFD - Metallo fresato'));
    oFWidgetStyle.Items.Add(sTr('setup.gen.style.mfdarmored', 'MFD - Corazzato militare'));
    // lingua dell'interfaccia: cambiandola il setup si riapre nella nuova lingua
    oAddLabel(470, 414, 60, sTr('setup.gen.language', 'Lingua'));
    oFLang := oAddCombo(530, 412, 210);
    aFLangs := aAvailableLanguages;
    for iItem := 0 to High(aFLangs) do
        oFLang.Items.Add(aFLangs[iItem].sName);
    oFLang.OnChange := LangChange;
    // aspetto del contenuto: piatto (com'era) o 3D (rilievi e ombre)
    oAddLabel(20, 444, 60, sTr('setup.gen.content', 'Contenuto'));
    oFContent := oAddCombo(80, 442, 360);
    oFContent.Items.Add(sTr('setup.gen.content.flat', 'Piatto'));
    oFContent.Items.Add(sTr('setup.gen.content.3d', '3D (nave in rilievo, con luce e ombra)'));
    oAddLabel(20, 470, dFormWidth - 40, sTr('setup.gen.style.hint',
        'Con le dimensioni automatiche, nello stile MFD la cornice si aggiunge attorno al ' +
        'contenuto: gli MFD diventano un po'' piu'' grandi.'), 10);

    //** pagina WIDGET **************************************************************************************
    oNewPage(1, sTr('setup.page.widgets', 'Widget'));
    oAddFrame(8, 0, dFormWidth, 360);
    oAddLabel(COL_NUMBER + 8, 10, 30, '#', 10);
    oAddLabel(COL_MODE + 8, 10, 110, sTr('setup.wid.col.mode', 'MFD'), 10);
    oAddLabel(COL_FORMAT + 8, 10, COL_FORMAT_W, sTr('setup.wid.col.format', 'Formato'), 10);
    oAddLabel(COL_TYPE + 8, 10, COL_TYPE_W, sTr('setup.wid.col.type', 'Widget / pagine'), 10);
    oAddLabel(COL_VISIBILITY + 8, 10, 200, sTr('setup.wid.col.visibility', 'Visibilita'''), 10);
    oAddLabel(COL_WIDTH + 8, 10, 66, sTr('setup.wid.col.width', 'Largh.'), 10);
    oAddLabel(COL_HEIGHT + 8, 10, 66, sTr('setup.wid.col.height', 'Alt.'), 10);
    oFRowsBox := TVertScrollBox.Create(Self);
    oFRowsBox.Parent := oFPage;
    oFRowsBox.SetBounds(8, 36, dFormWidth, 316);

    oAddFrame(8, 372, dFormWidth, 100);
    oAddLabel(20, 382, 300, sTr('setup.wid.add', 'AGGIUNGI UN MFD'), 13, True);
    oFAddMode := oAddCombo(20, 412, 120);
    oFAddMode.Items.Add(sTr('setup.wid.mode.single', 'Singolo'));
    oFAddMode.Items.Add(sTr('setup.wid.mode.multi', 'Multiplo'));
    oAddLabel(156, 414, 60, sTr('setup.wid.add.type', 'Widget'));
    oFAddType := oAddCombo(216, 412, COL_TYPE_W);
    for iItem := 0 to iWidgetClassCount - 1 do
        oFAddType.Items.Add(oWidgetClassByIndex(iItem).sDisplayName);
    oAddButton(466, 407, 140, sTr('setup.wid.btn.add', 'Aggiungi'), BtnAddClick);
    oFCount := oAddLabel(624, 414, 300, '', 10);
    oAddLabel(20, 444, dFormWidth - 40, sTr('setup.wid.hint',
        'Larghezza e altezza 0 = automatiche. Un MFD multiplo mostra una pagina alla volta: ' +
        'si cambia con i tasti in basso sulla cornice. Un MFD singolo rettangolare mostra due widget ' +
        'affiancati.'), 10);

    // configurazioni dei widget salvate con un nome
    oAddFrame(8, 484, dFormWidth, 124);
    oAddLabel(20, 494, 400, sTr('setup.wid.sets', 'CONFIGURAZIONI DEI WIDGET'), 13, True);
    oAddLabel(20, 526, 60, sTr('setup.wid.sets.name', 'Nome'));
    oFSetName := TEdit.Create(Self);
    oFSetName.Parent := oFPage;
    oFSetName.SetBounds(80, 524, 250, 24);
    oFSetName.MaxLength := MAX_WIDGET_SET_NAME;
    oAddButton(346, 519, 210, sTr('setup.wid.sets.save', 'Salva configurazione'), BtnSetSaveClick);
    oAddLabel(592, 526, 80, sTr('setup.wid.sets.saved', 'Salvate'));
    oFSets := oAddCombo(672, 524, 250);
    oFSets.OnChange := SetsChange;
    oAddButton(938, 519, 120, sTr('setup.wid.sets.load', 'Carica'), BtnSetLoadClick);
    oAddButton(20, 559, 210, sTr('setup.wid.sets.clear', 'Azzera elenco'), BtnSetClearClick);
    oAddText(246, 560, dFormWidth - 260, 44, sTr('setup.wid.sets.hint',
        'Salva scrive subito l''elenco qui sopra (formato, visibilita'', dimensioni e posizioni) e il ' +
        'layout nella cartella Configurazioni. Carica e Azzera cambiano l''elenco: per applicarlo premi ' +
        'Salva in basso, Chiudi lo annulla.'));

    //** pagina TELEMETRIA **********************************************************************************
    oNewPage(2, sTr('setup.page.telemetry', 'Telemetria'));
    oAddFrame(8, 0, dFormWidth, 160);
    oAddLabel(20, 10, 400, sTr('setup.tlm.server', 'SERVER DELLA TELEMETRIA'), 13, True);
    oAddLabel(20, 42, 60, sTr('setup.tlm.port', 'Porta'));
    oFPort := oAddNumber(80, 40, 90, 1024, 65535);
    oAddText(20, 74, dFormWidth - 40, 80, sTr('setup.tlm.port.hint',
        'Deve essere la stessa di grpc.client.server.port nel file user.cfg del gioco (predefinita 2942). ' +
        'HoloTelemetry si collega solo al server sul tuo PC (127.0.0.1).'));

    oAddFrame(8, 172, dFormWidth, 140);
    oAddLabel(20, 182, 400, sTr('setup.tlm.game', 'CARTELLA DEL GIOCO'), 13, True);
    oFGameFolder := TEdit.Create(Self);
    oFGameFolder.Parent := oFPage;
    oFGameFolder.SetBounds(20, 214, dFormWidth - 200, 24);
    oAddButton(dFormWidth - 166, 209, 150, sTr('setup.tlm.btn.browse', 'Sfoglia'), BtnBrowseClick);
    oAddText(20, 248, dFormWidth - 40, 60, sTr('setup.tlm.game.hint',
        'Vuota = ricerca automatica nei percorsi abituali. Per aggiungere a user.cfg le righe che ' +
        'attivano la telemetria usa il pulsante "Gioco" della barra comandi.'));

    oAddFrame(8, 324, dFormWidth, 140);
    oAddLabel(20, 334, 400, sTr('setup.tlm.pass', 'PASSPHRASE DELLA TELEMETRIA'), 13, True);
    oFPassphrase := TEdit.Create(Self);
    oFPassphrase.Parent := oFPage;
    oFPassphrase.SetBounds(20, 366, dFormWidth - 200, 24);
    oFPassphrase.MaxLength := MAX_PASSPHRASE;
    oAddButton(dFormWidth - 166, 361, 150, sTr('setup.tlm.btn.paste', 'Incolla'), BtnPasteClick);
    oAddText(20, 400, dFormWidth - 40, 60, sTr('setup.tlm.pass.hint',
        'Nel gioco: Opzioni, "Passphrase telemetria di gioco": selezionala per copiarla, poi premi ' +
        'Incolla. Se nel gioco premi Rigenera, va copiata di nuovo. Vuota = nessuna passphrase.'));

    //** pagina INFO (come in HoloInput) *******************************************************************
    oNewPage(3, sTr('setup.page.info', 'Info'));
    oFDossier := THoloDossierCard.Create(Self);
    oFDossier.Parent := oFPage;
    oFDossier.SetBounds(20, 10, 600, 340);
    oFInfoCard := THoloInfoCard.Create(Self);
    oFInfoCard.Parent := oFPage;
    oFInfoCard.SetBounds(640, 10, 480, 340);
    oAddButton(20, 364, 300, sTr('setup.info.btn.dossier', 'Apri il Citizen Dossier su RSI'),
        BtnDossierClick);
    oAddButton(336, 364, 284, sTr('setup.info.btn.project', 'Pagina del progetto su GitHub'), BtnProjectClick);
    // aggiornamenti dalla pagina delle release su GitHub (Holo.Updater)
    oAddButton(640, 364, 260, sTr('setup.info.btn.update', 'Controlla aggiornamenti'), BtnUpdateClick);
    oFCheckUpdates := oAddCheck(915, 370, 210, sTr('setup.info.checkupdates', 'Controlla all''avvio'));
    // avviso per i fan richiesto da RSI: testo esatto (FAN_NOTICE), ben visibile, con il link al sito
    // ufficiale; sotto, la traduzione (o, in inglese, da dove viene l'avviso)
    oAddFrame(8, 412, dFormWidth, 160);
    oAddLabel(20, 422, 600, sTr('setup.info.fan.title', 'PROGETTO DI FAN NON UFFICIALE'), 13, True);
    oAddText(20, 450, dFormWidth - 40, 44, FAN_NOTICE).TextSettings.Font.Size := 12;
    oAddText(20, 494, dFormWidth - 40, 30, sTr('fan.notice.note', 'Traduzione: questo e'' un ' +
        'fansite non ufficiale di Star Citizen, non affiliato al gruppo di societa'' Cloud Imperium. ' +
        'Tutti i contenuti non creati dall''autore o dagli utenti appartengono ai rispettivi proprietari.'));
    oAddButton(20, 526, 300, sTr('setup.info.btn.official', 'Sito ufficiale di Star Citizen'),
        BtnOfficialSiteClick);

    //** comandi in basso ***********************************************************************************
    oFPage := Self;
    dPosY := ClientHeight - 52;
    oAddButton(20, dPosY, 130, sTr('setup.btn.default', 'Default'), BtnDefaultsClick);
    oAddButton(ClientWidth - 290, dPosY, 130, sTr('setup.btn.save', 'Salva'), BtnSaveClick);
    oAddButton(ClientWidth - 150, dPosY, 130, sTr('setup.btn.close', 'Chiudi'), BtnCloseClick);

    ShowPage(0);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.LoadValues
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Popolare i campi con i valori della configurazione di lavoro.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: bFLoading evita che i gestori OnChange reagiscano ai
//** valori scritti da qui. L'elenco degli MFD viene copiato in aFMfds (le
//** liste delle pagine con Copy, cosi' le modifiche non toccano la
//** configurazione finche' non si salva); un MFD con piu' pagine e'
//** multiplo. I preset dell'Xeneon vanno in testa alla combo delle
//** configurazioni (iFPresetCount) solo se nel .ini l'utente li ha voluti
//** (eXeneonPresets = xpYes) e l'Xeneon Edge e' collegato
//** (bXeneonConnected). Alla fine applica i colori della skin scelta e
//** ricostruisce le righe dell'elenco.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.LoadValues;
var
    iLang: Integer;
begin
    bFLoading := True;
    try
        oFSkin.ItemIndex := Max(0, iSkinIndexOf(oFConfig.sSkinId));
        oFOpacity.Value := Round(oFConfig.dOpacity * 100);
        oFLayout.ItemIndex := Ord(oFConfig.eLayout);
        oFWidgetStyle.ItemIndex := Ord(oFConfig.eWidgetStyle);
        oFContent.ItemIndex := Ord(oFConfig.bContent3D);
        oFLang.ItemIndex := -1;
        for iLang := 0 to High(aFLangs) do
            if SameText(aFLangs[iLang].sId, oFConfig.sLanguage) then
                oFLang.ItemIndex := iLang;
        oFMargin.Value := oFConfig.iMargin;
        oFSpacing.Value := oFConfig.iSpacing;
        oFDisplay.ItemIndex := Min(oFConfig.iDisplay, oFDisplay.Count - 1);
        oFOnTop.IsChecked := oFConfig.bStayOnTop;
        oFStartLocked.IsChecked := oFConfig.bStartLocked;
        oFCheckUpdates.IsChecked := oFConfig.bCheckUpdates;
        oFAnimations.IsChecked := oFConfig.bAnimations;
        oFShowBalance.IsChecked := oFConfig.bShowBalance;
        oFMfdCommands.IsChecked := oFConfig.bMfdCommands;
        oFPort.Value := oFConfig.iTelemetryPort;
        oFGameFolder.Text := oFConfig.sGameFolder;
        oFPassphrase.Text := oFConfig.sTelemetryPassphrase;
        oFAddMode.ItemIndex := 0;
        if oFAddType.Count > 0 then
            oFAddType.ItemIndex := 0;
        SetWorkMfds(oFConfig.aMfds);
        // preset dell'Xeneon nella combo solo se l'Xeneon Edge e' collegato e l'utente li ha voluti
        iFPresetCount := 0;
        if (oFConfig.eXeneonPresets = xpYes) and bXeneonConnected then
            iFPresetCount := iPresetCount;
        // configurazione attiva: preset (nome nella lingua corrente) o configurazione salvata
        sFActiveSet := oFConfig.sActiveSet;
        if (iFPresetCount > 0) and (iPresetOfActiveSet(sFActiveSet) >= 0) then
        begin
            oFSetName.Text := 'Xeneon ' + sPresetName(iPresetOfActiveSet(sFActiveSet));
            FillWidgetSets(sPresetCaption(iPresetOfActiveSet(sFActiveSet)));
        end
        else
        begin
            oFSetName.Text := sFActiveSet;
            FillWidgetSets(sFActiveSet);
        end;
    finally
        bFLoading := False;
    end;
    ApplyColors;
    RebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.ReadValues
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Copiare i valori dei campi nella configurazione di lavoro (premendo Salva).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: l'elenco degli MFD viene prima riletto dalle righe
//** (ReadRows), poi copiato nella configurazione (liste delle pagine con
//** Copy); la pagina mostrata da ogni MFD viene riportata nei limiti, perche'
//** le pagine possono essere cambiate. Con l'elenco va anche la
//** configurazione da cui viene (sFActiveSet), cosi' al prossimo avvio il
//** preset si ricalcola sullo schermo e il Setup lo mostra scelto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.ReadValues;
var
    oSkinClass: TSkinClass;
begin
    oSkinClass := oSkinByIndex(oFSkin.ItemIndex);
    if oSkinClass <> nil then
        oFConfig.sSkinId := oSkinClass.sId;
    oFConfig.dOpacity := EnsureRange(oFOpacity.Value / 100, 0.2, 1);
    if oFLayout.ItemIndex >= 0 then
        oFConfig.eLayout := TLayoutMode(oFLayout.ItemIndex);
    if oFWidgetStyle.ItemIndex >= 0 then
        oFConfig.eWidgetStyle := TWidgetStyle(EnsureRange(oFWidgetStyle.ItemIndex, 0,
            Ord(High(TWidgetStyle))));
    oFConfig.bContent3D := oFContent.ItemIndex = 1;
    if oFLang.ItemIndex >= 0 then
        oFConfig.sLanguage := aFLangs[oFLang.ItemIndex].sId;
    oFConfig.iMargin := Round(oFMargin.Value);
    oFConfig.iSpacing := Round(oFSpacing.Value);
    if oFDisplay.ItemIndex >= 0 then
        oFConfig.iDisplay := oFDisplay.ItemIndex;
    oFConfig.bStayOnTop := oFOnTop.IsChecked;
    oFConfig.bStartLocked := oFStartLocked.IsChecked;
    oFConfig.bCheckUpdates := oFCheckUpdates.IsChecked;
    oFConfig.bAnimations := oFAnimations.IsChecked;
    oFConfig.bShowBalance := oFShowBalance.IsChecked;
    oFConfig.bMfdCommands := oFMfdCommands.IsChecked;
    oFConfig.iTelemetryPort := Round(oFPort.Value);
    oFConfig.sGameFolder := Trim(oFGameFolder.Text);
    oFConfig.sTelemetryPassphrase := sCleanPassphrase(oFPassphrase.Text);
    oFConfig.aMfds := aWorkMfds;
    oFConfig.sActiveSet := sFActiveSet;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.SetWorkMfds
//** Parametri di ingresso: aAMfds: TArray<TMfdEntry>
//** Parametri di uscita: nessuno
//** Scopo: Riempire l'elenco di lavoro degli MFD (aFMfds) da un elenco della configurazione.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: copia ogni voce con le sue pagine; il formato
//** rettangolare resta solo con due pagine e un MFD con piu' pagine non
//** rettangolare e' multiplo. Le righe le ricrea chi chiama (RebuildRows).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.SetWorkMfds(const aAMfds: TArray<TMfdEntry>);
var
    iMfd: Integer;
begin
    SetLength(aFMfds, Length(aAMfds));
    for iMfd := 0 to High(aFMfds) do
    begin
        aFMfds[iMfd].rEntry := aAMfds[iMfd];
        aFMfds[iMfd].rEntry.aPages := Copy(aAMfds[iMfd].aPages);
        aFMfds[iMfd].rEntry.bDouble := aFMfds[iMfd].rEntry.bDouble and
            (Length(aFMfds[iMfd].rEntry.aPages) = 2);
        aFMfds[iMfd].rEntry.bVertical := aFMfds[iMfd].rEntry.bVertical and aFMfds[iMfd].rEntry.bDouble;
        aFMfds[iMfd].bMulti := (Length(aFMfds[iMfd].rEntry.aPages) > 1) and not aFMfds[iMfd].rEntry.bDouble;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.aWorkMfds
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TArray<TMfdEntry>
//** Scopo: Elenco degli MFD della configurazione ricavato dalle righe del Setup.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: rilegge le righe (ReadRows) e copia l'elenco di lavoro
//** con le pagine; la pagina mostrata resta nei limiti e il formato
//** rettangolare vale solo per un MFD singolo con due pagine.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.aWorkMfds: TArray<TMfdEntry>;
var
    iMfd: Integer;
begin
    ReadRows;
    SetLength(Result, Length(aFMfds));
    for iMfd := 0 to High(aFMfds) do
    begin
        Result[iMfd] := aFMfds[iMfd].rEntry;
        Result[iMfd].aPages := Copy(aFMfds[iMfd].rEntry.aPages);
        Result[iMfd].iPage := EnsureRange(Result[iMfd].iPage, 0, Max(0, High(Result[iMfd].aPages)));
        // rettangolare: solo un MFD singolo con le sue due pagine
        Result[iMfd].bDouble := aFMfds[iMfd].rEntry.bDouble and not aFMfds[iMfd].bMulti and
            (Length(Result[iMfd].aPages) = 2);
        Result[iMfd].bVertical := aFMfds[iMfd].rEntry.bVertical and Result[iMfd].bDouble;
    end;
end;

//** Elenco dei widget **************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.ReadRows
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Rileggere dalle righe a schermo l'elenco di lavoro degli MFD (aFMfds).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: dalla riga di un MFD si leggono visibilita', larghezza e
//** altezza (iMfdSize: 0 = automatiche) e, se l'MFD e' singolo, il tipo della
//** sua unica pagina; dalle righe delle pagine il tipo di ogni pagina. Una
//** riga con una classe non registrata mantiene il suo Id originale
//** (sRowClassId). Singolo / multiplo non si legge qui: lo cambia subito
//** RowModeChange.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.ReadRows;
var
    iRow, iMfd: Integer;
    rRow: TMfdRowCtl;
begin
    for iRow := 0 to High(aFRows) do
    begin
        rRow := aFRows[iRow];
        iMfd := rRow.iMfd;
        if (iMfd < 0) or (iMfd > High(aFMfds)) then
            Continue;
        case rRow.eKind of
            rkMfd:
                begin
                    if rRow.oVisibility.ItemIndex = Ord(wvWithData) then
                        aFMfds[iMfd].rEntry.eVisibility := wvWithData
                    else
                        aFMfds[iMfd].rEntry.eVisibility := wvAlways;
                    aFMfds[iMfd].rEntry.iW := iMfdSize(Round(rRow.oW.Value));
                    aFMfds[iMfd].rEntry.iH := iMfdSize(Round(rRow.oH.Value));
                    if not aFMfds[iMfd].bMulti and (rRow.oType <> nil) and
                        (Length(aFMfds[iMfd].rEntry.aPages) > 0) then
                        aFMfds[iMfd].rEntry.aPages[0] := sRowClassId(rRow);
                end;
            rkPage:
                if (rRow.iPage >= 0) and (rRow.iPage <= High(aFMfds[iMfd].rEntry.aPages)) then
                    aFMfds[iMfd].rEntry.aPages[rRow.iPage] := sRowClassId(rRow);
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oRowLabel
//** Parametri di ingresso: dAPosX, dAPosY, dAWidth: Single; sAText: string
//** Parametri di uscita: Result: TLabel
//** Scopo: Creare un'etichetta di una riga dell'elenco degli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: come oAddLabel ma senza registrarla in oFTexts (le righe
//** vengono liberate e ricreate spesso); il colore lo da' ApplyRowColors.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oRowLabel(dAPosX, dAPosY, dAWidth: Single; const sAText: string): TLabel;
begin
    Result := TLabel.Create(Self);
    Result.Parent := oFRowsBox;
    Result.SetBounds(dAPosX, dAPosY, dAWidth, 22);
    Result.StyledSettings := Result.StyledSettings - [TStyledSetting.Family,
        TStyledSetting.Size, TStyledSetting.FontColor];
    Result.TextSettings.Font.Family := SETUP_FONT;
    Result.TextSettings.Font.Size := 12;
    Result.Text := sAText;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.oTypeCombo
//** Parametri di ingresso: dAPosX, dAPosY: Single; sAClassId: string
//** Parametri di uscita: Result: TComboBox; sAUnknownId: string
//** Scopo: Creare la combo del tipo di widget di una riga, con la classe sAClassId scelta.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: elenca le classi registrate; una classe sconosciuta
//** (sAUnknownId <> '') compare in fondo come "sconosciuto: <id>" e resta
//** scelta finche' non se ne sceglie un'altra.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.oTypeCombo(dAPosX, dAPosY: Single; const sAClassId: string;
    out sAUnknownId: string): TComboBox;
var
    iClass: Integer;
    oClass: TTelemetryWidgetClass;
begin
    sAUnknownId := '';
    Result := oAddCombo(dAPosX, dAPosY, COL_TYPE_W);
    for iClass := 0 to iWidgetClassCount - 1 do
        Result.Items.Add(oWidgetClassByIndex(iClass).sDisplayName);
    oClass := oFindWidgetClass(sAClassId);
    if oClass <> nil then
    begin
        for iClass := 0 to iWidgetClassCount - 1 do
            if oWidgetClassByIndex(iClass) = oClass then
                Result.ItemIndex := iClass;
    end
    else if sAClassId <> '' then
    begin
        sAUnknownId := sAClassId;
        Result.Items.Add(sTrFmt('setup.wid.unknown', 'sconosciuto: %s', [sAClassId]));
        Result.ItemIndex := Result.Count - 1;
    end
    else if Result.Count > 0 then
        Result.ItemIndex := 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TfrmSetup.sRowClassId
//** Parametri di ingresso: rARow: TMfdRowCtl
//** Parametri di uscita: Result: string
//** Scopo: Id della classe scelta nella combo del tipo di una riga.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: una voce delle classi registrate da' il loro Id; la voce
//** "sconosciuto" (in fondo) da' l'Id originale della riga.
//***********************************************************************************************************
//***********************************************************************************************************
function TfrmSetup.sRowClassId(const rARow: TMfdRowCtl): string;
var
    oClass: TTelemetryWidgetClass;
begin
    Result := rARow.sUnknownId;
    if rARow.oType = nil then
        Exit;
    oClass := oWidgetClassByIndex(rARow.oType.ItemIndex);
    if oClass <> nil then
        Result := oClass.sId;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.FreeRows
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare tutti i controlli delle righe dell'elenco degli MFD.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: i pulsanti vengono prima tolti da oFButtons (la lista che
//** ApplyColors colora); i controlli non usati da una riga sono nil e Free li
//** ignora.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.FreeRows;
var
    iRow: Integer;
begin
    for iRow := 0 to High(aFRows) do
    begin
        oFButtons.Remove(aFRows[iRow].oUp);
        oFButtons.Remove(aFRows[iRow].oDown);
        oFButtons.Remove(aFRows[iRow].oRemove);
        oFButtons.Remove(aFRows[iRow].oAdd);
        aFRows[iRow].oNumber.Free;
        aFRows[iRow].oMode.Free;
        aFRows[iRow].oFormat.Free;
        aFRows[iRow].oType.Free;
        aFRows[iRow].oPages.Free;
        aFRows[iRow].oVisibility.Free;
        aFRows[iRow].oW.Free;
        aFRows[iRow].oH.Free;
        aFRows[iRow].oUp.Free;
        aFRows[iRow].oDown.Free;
        aFRows[iRow].oRemove.Free;
        aFRows[iRow].oAdd.Free;
    end;
    aFRows := nil;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RebuildRows
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Ricreare le righe dell'elenco degli MFD da aFMfds.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: libera le righe esistenti e, dentro il riquadro a
//** scorrimento, crea per ogni MFD:
//**   - la riga dell'MFD: numero, Singolo / Multiplo, formato (Quadrato /
//**     Doppio orizzontale / Doppio verticale, disattivato per un multiplo),
//**     il tipo di widget (MFD singolo quadrato), "due widget affiancati" o
//**     "due widget uno sopra l'altro" (doppio) oppure il numero di pagine
//**     (MFD multiplo), visibilita', larghezza e altezza (0 = automatiche) e
//**     i pulsanti SU / GIU' / TOGLI;
//**   - solo per un MFD doppio, le righe "sinistra" e "destra" (verticale:
//**     "sopra" e "sotto") con il tipo di widget di ogni meta' e SU / GIU'
//**     (che le scambiano), senza TOGLI: le pagine sono sempre due;
//**   - solo per un MFD multiplo, una riga per pagina ("pagina N", tipo di
//**     widget, SU / GIU' / TOGLI; TOGLI manca se la pagina e' l'unica) e,
//**     se le pagine sono meno di MAX_PAGES, la riga con il tipo da aggiungere
//**     e il pulsante AGGIUNGI PAGINA.
//** Il Tag dei controlli e' la posizione della riga in aFRows. SU sulla prima
//** riga e GIU' sull'ultima (dell'elenco o delle pagine) sono nascosti.
//** Aggiorna il conteggio degli MFD.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RebuildRows;
var
    iMfd, iPage, iRow: Integer;
    dPosY: Single;
    eVisibility: TWidgetVisibility;
    rRow: TMfdRowCtl;
    sUnknownId, sHalf: string;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: AddButtons
    //** Parametri di ingresso: bAFirst, bALast, bACanRemove: Boolean
    //** Parametri di uscita: nessuno
    //** Scopo: Creare i pulsanti SU / GIU' / TOGLI della riga in costruzione (rRow).
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure AddButtons(bAFirst, bALast, bACanRemove: Boolean);
    begin
        rRow.oUp := oAddButton(COL_UP, dPosY - 3, 46, sTr('setup.wid.btn.up', 'Su'), RowUpClick);
        rRow.oDown := oAddButton(COL_DOWN, dPosY - 3, 46, sTr('setup.wid.btn.down', 'Giu'''), RowDownClick);
        rRow.oRemove := oAddButton(COL_REMOVE, dPosY - 3, 66, sTr('setup.wid.btn.remove', 'Togli'),
            RowRemoveClick);
        rRow.oUp.Height := 30;
        rRow.oDown.Height := 30;
        rRow.oRemove.Height := 30;
        rRow.oUp.Tag := iRow;
        rRow.oDown.Tag := iRow;
        rRow.oRemove.Tag := iRow;
        rRow.oUp.Visible := not bAFirst;
        rRow.oDown.Visible := not bALast;
        rRow.oRemove.Visible := bACanRemove;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: AddRow
    //** Parametri di ingresso: nessuno
    //** Parametri di uscita: nessuno
    //** Scopo: Aggiungere a aFRows la riga in costruzione (rRow) e passare alla riga successiva.
    //** Data Ultima Modifica: 05/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure AddRow;
    begin
        ApplyRowColors(rRow);
        aFRows := aFRows + [rRow];
        Inc(iRow);
        dPosY := dPosY + ROW_DY;
    end;

begin
    FreeRows;
    bFLoading := True;
    try
        oFPage := oFRowsBox;
        iRow := 0;
        dPosY := 4;
        for iMfd := 0 to High(aFMfds) do
        begin
            // riga dell'MFD
            rRow := Default(TMfdRowCtl);
            rRow.eKind := rkMfd;
            rRow.iMfd := iMfd;
            rRow.iPage := -1;
            rRow.oNumber := oRowLabel(COL_NUMBER, dPosY + 2, 26, IntToStr(iMfd + 1));
            rRow.oMode := oAddCombo(COL_MODE, dPosY, 110);
            rRow.oMode.Items.Add(sTr('setup.wid.mode.single', 'Singolo'));
            rRow.oMode.Items.Add(sTr('setup.wid.mode.multi', 'Multiplo'));
            rRow.oMode.ItemIndex := Ord(aFMfds[iMfd].bMulti);
            rRow.oMode.Tag := iRow;
            rRow.oMode.OnChange := RowModeChange;
            // formato: solo per un MFD singolo (per un multiplo resta Quadrato e disattivato)
            rRow.oFormat := oAddCombo(COL_FORMAT, dPosY, COL_FORMAT_W);
            rRow.oFormat.Items.Add(sTr('setup.wid.format.square', 'Quadrato'));
            rRow.oFormat.Items.Add(sTr('setup.wid.format.rect', 'Doppio ' + #$2194));
            rRow.oFormat.Items.Add(sTr('setup.wid.format.vrect', 'Doppio ' + #$2195));
            if aFMfds[iMfd].rEntry.bDouble and not aFMfds[iMfd].bMulti then
                rRow.oFormat.ItemIndex := 1 + Ord(aFMfds[iMfd].rEntry.bVertical)
            else
                rRow.oFormat.ItemIndex := 0;
            rRow.oFormat.Enabled := not aFMfds[iMfd].bMulti;
            rRow.oFormat.Tag := iRow;
            rRow.oFormat.OnChange := RowFormatChange;
            if aFMfds[iMfd].bMulti then
                rRow.oPages := oRowLabel(COL_TYPE + 8, dPosY + 2, COL_TYPE_W - 8,
                    sTrFmt('setup.wid.pages', 'Pagine: %d (massimo %d)',
                    [Length(aFMfds[iMfd].rEntry.aPages), MAX_PAGES]))
            else if aFMfds[iMfd].rEntry.bDouble and aFMfds[iMfd].rEntry.bVertical then
                rRow.oPages := oRowLabel(COL_TYPE + 8, dPosY + 2, COL_TYPE_W - 8,
                    sTr('setup.wid.vdouble', 'Due widget uno sopra l''altro'))
            else if aFMfds[iMfd].rEntry.bDouble then
                rRow.oPages := oRowLabel(COL_TYPE + 8, dPosY + 2, COL_TYPE_W - 8,
                    sTr('setup.wid.double', 'Due widget affiancati'))
            else if Length(aFMfds[iMfd].rEntry.aPages) > 0 then
            begin
                rRow.oType := oTypeCombo(COL_TYPE, dPosY, aFMfds[iMfd].rEntry.aPages[0], sUnknownId);
                rRow.sUnknownId := sUnknownId;
            end;
            rRow.oVisibility := oAddCombo(COL_VISIBILITY, dPosY, 200);
            for eVisibility := Low(TWidgetVisibility) to High(TWidgetVisibility) do
                rRow.oVisibility.Items.Add(sVisibilityText(eVisibility));
            rRow.oVisibility.ItemIndex := Ord(aFMfds[iMfd].rEntry.eVisibility);
            rRow.oW := oAddNumber(COL_WIDTH, dPosY, 66, 0, MFD_SIZE_MAX);
            rRow.oH := oAddNumber(COL_HEIGHT, dPosY, 66, 0, MFD_SIZE_MAX);
            rRow.oW.Value := aFMfds[iMfd].rEntry.iW;
            rRow.oH.Value := aFMfds[iMfd].rEntry.iH;
            AddButtons(iMfd = 0, iMfd = High(aFMfds), True);
            AddRow;

            // righe delle due meta' dell'MFD rettangolare
            if aFMfds[iMfd].rEntry.bDouble and (Length(aFMfds[iMfd].rEntry.aPages) = 2) then
            begin
                for iPage := 0 to 1 do
                begin
                    rRow := Default(TMfdRowCtl);
                    rRow.eKind := rkPage;
                    rRow.iMfd := iMfd;
                    rRow.iPage := iPage;
                    if aFMfds[iMfd].rEntry.bVertical and (iPage = 0) then
                        sHalf := sTr('setup.wid.top', 'sopra')
                    else if aFMfds[iMfd].rEntry.bVertical then
                        sHalf := sTr('setup.wid.bottom', 'sotto')
                    else if iPage = 0 then
                        sHalf := sTr('setup.wid.left', 'sinistra')
                    else
                        sHalf := sTr('setup.wid.right', 'destra');
                    rRow.oNumber := oRowLabel(COL_FORMAT + 16, dPosY + 2, COL_FORMAT_W - 16, sHalf);
                    rRow.oType := oTypeCombo(COL_TYPE, dPosY, aFMfds[iMfd].rEntry.aPages[iPage], sUnknownId);
                    rRow.sUnknownId := sUnknownId;
                    AddButtons(iPage = 0, iPage = 1, False);
                    AddRow;
                end;
                Continue;
            end;
            if not aFMfds[iMfd].bMulti then
                Continue;
            // righe delle pagine dell'MFD multiplo
            for iPage := 0 to High(aFMfds[iMfd].rEntry.aPages) do
            begin
                rRow := Default(TMfdRowCtl);
                rRow.eKind := rkPage;
                rRow.iMfd := iMfd;
                rRow.iPage := iPage;
                rRow.oNumber := oRowLabel(COL_MODE + 16, dPosY + 2, 94,
                    sTrFmt('setup.wid.page', 'pagina %d', [iPage + 1]));
                rRow.oType := oTypeCombo(COL_TYPE, dPosY, aFMfds[iMfd].rEntry.aPages[iPage], sUnknownId);
                rRow.sUnknownId := sUnknownId;
                AddButtons(iPage = 0, iPage = High(aFMfds[iMfd].rEntry.aPages),
                    Length(aFMfds[iMfd].rEntry.aPages) > 1);
                AddRow;
            end;
            // riga per aggiungere una pagina
            if Length(aFMfds[iMfd].rEntry.aPages) < MAX_PAGES then
            begin
                rRow := Default(TMfdRowCtl);
                rRow.eKind := rkAddPage;
                rRow.iMfd := iMfd;
                rRow.iPage := -1;
                rRow.oType := oTypeCombo(COL_TYPE, dPosY, '', sUnknownId);
                rRow.oAdd := oAddButton(COL_VISIBILITY, dPosY - 3, 170,
                    sTr('setup.wid.btn.addpage', 'Aggiungi pagina'), RowAddPageClick);
                rRow.oAdd.Height := 30;
                rRow.oAdd.Tag := iRow;
                AddRow;
            end;
        end;
    finally
        oFPage := Self;
        bFLoading := False;
    end;
    oFCount.Text := sTrFmt('setup.wid.count', 'MFD nell''elenco: %d (massimo %d)',
        [Length(aFMfds), MAX_MFDS]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.QueueRebuildRows
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Ricostruire le righe dopo che il gestore del click in corso e' terminato.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: il pulsante premuto (SU / GIU' / TOGLI) appartiene a una
//** riga che RebuildRows libera: la ricostruzione viene messa in coda e
//** saltata se nel frattempo il setup e' stato chiuso (oGActiveSetup).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.QueueRebuildRows;
var
    oSetup: TfrmSetup;
begin
    oSetup := Self;
    TThread.ForceQueue(nil,
        procedure
        begin
            if oGActiveSetup = oSetup then
                oSetup.RebuildRows;
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RowModeChange
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Cambiato Singolo / Multiplo di un MFD: rifare le sue righe.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: da singolo a multiplo la pagina attuale diventa la prima
//** pagina (sotto compaiono le righe delle pagine; un rettangolare porta le
//** sue due pagine) e il formato torna quadrato; da multiplo a singolo
//** resta solo la prima pagina, nel formato quadrato. La ricostruzione e'
//** rimandata perche' la combo fa parte della riga che viene liberata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RowModeChange(oSender: TObject);
var
    iRow, iMfd: Integer;
    bMulti: Boolean;
begin
    if bFLoading then
        Exit;
    iRow := (oSender as TComboBox).Tag;
    if (iRow < 0) or (iRow > High(aFRows)) then
        Exit;
    ReadRows;
    iMfd := aFRows[iRow].iMfd;
    bMulti := aFRows[iRow].oMode.ItemIndex = 1;
    if bMulti = aFMfds[iMfd].bMulti then
        Exit;
    aFMfds[iMfd].bMulti := bMulti;
    aFMfds[iMfd].rEntry.bDouble := False;
    aFMfds[iMfd].rEntry.bVertical := False;
    if not bMulti and (Length(aFMfds[iMfd].rEntry.aPages) > 1) then
        SetLength(aFMfds[iMfd].rEntry.aPages, 1);
    QueueRebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RowFormatChange
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Cambiato il formato (Quadrato / Doppio orizzontale / Doppio verticale) di un MFD singolo.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: da quadrato a doppio il widget attuale diventa la
//** prima meta' (sinistra o sopra) e per la seconda si propone il widget
//** successivo nell'elenco (si cambia dalla sua riga); da doppio a quadrato
//** resta solo il widget della prima meta'; fra doppio orizzontale e
//** verticale i due widget restano e cambia solo come sono disposti. Poi
//** rifa' le righe. Le dimensioni salvate diventano
//** automatiche, perche' la forma dell'MFD cambia. La ricostruzione e'
//** rimandata perche' la combo fa parte della riga che viene liberata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RowFormatChange(oSender: TObject);
var
    iRow, iMfd, iClass: Integer;
    bDouble, bVertical: Boolean;
    oClass: TTelemetryWidgetClass;
    sRight: string;
begin
    if bFLoading then
        Exit;
    iRow := (oSender as TComboBox).Tag;
    if (iRow < 0) or (iRow > High(aFRows)) then
        Exit;
    ReadRows;
    iMfd := aFRows[iRow].iMfd;
    if (iMfd < 0) or (iMfd > High(aFMfds)) or aFMfds[iMfd].bMulti then
        Exit;
    bDouble := aFRows[iRow].oFormat.ItemIndex >= 1;
    bVertical := aFRows[iRow].oFormat.ItemIndex = 2;
    if (bDouble = aFMfds[iMfd].rEntry.bDouble) and (bVertical = aFMfds[iMfd].rEntry.bVertical) then
        Exit;
    // da orizzontale a verticale o viceversa le due pagine restano: cambia solo come sono disposte
    if bDouble and not aFMfds[iMfd].rEntry.bDouble then
    begin
        if Length(aFMfds[iMfd].rEntry.aPages) = 0 then
            Exit;
        // destra: il widget che segue quello di sinistra nell'elenco delle classi
        sRight := aFMfds[iMfd].rEntry.aPages[0];
        oClass := oFindWidgetClass(sRight);
        for iClass := 0 to iWidgetClassCount - 1 do
            if (oClass <> nil) and (oWidgetClassByIndex(iClass) = oClass) then
            begin
                sRight := oWidgetClassByIndex((iClass + 1) mod iWidgetClassCount).sId;
                Break;
            end;
        SetLength(aFMfds[iMfd].rEntry.aPages, 1);
        aFMfds[iMfd].rEntry.aPages := aFMfds[iMfd].rEntry.aPages + [sRight];
    end
    else if not bDouble then
        SetLength(aFMfds[iMfd].rEntry.aPages, 1);
    aFMfds[iMfd].rEntry.bDouble := bDouble;
    aFMfds[iMfd].rEntry.bVertical := bVertical;
    aFMfds[iMfd].rEntry.iPage := 0;
    aFMfds[iMfd].rEntry.iW := 0;
    aFMfds[iMfd].rEntry.iH := 0;
    QueueRebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RowUpClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Spostare un MFD, o una pagina dentro il suo MFD, di un posto verso l'inizio (pulsante SU).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RowUpClick(oSender: TObject);
var
    iRow, iMfd, iPage: Integer;
    rMfd: TSetupMfd;
    sPage: string;
begin
    iRow := (oSender as THoloButton).Tag;
    if (iRow < 0) or (iRow > High(aFRows)) then
        Exit;
    ReadRows;
    iMfd := aFRows[iRow].iMfd;
    iPage := aFRows[iRow].iPage;
    if aFRows[iRow].eKind = rkMfd then
    begin
        if (iMfd <= 0) or (iMfd > High(aFMfds)) then
            Exit;
        rMfd := aFMfds[iMfd - 1];
        aFMfds[iMfd - 1] := aFMfds[iMfd];
        aFMfds[iMfd] := rMfd;
    end
    else
    begin
        if (iPage <= 0) or (iPage > High(aFMfds[iMfd].rEntry.aPages)) then
            Exit;
        sPage := aFMfds[iMfd].rEntry.aPages[iPage - 1];
        aFMfds[iMfd].rEntry.aPages[iPage - 1] := aFMfds[iMfd].rEntry.aPages[iPage];
        aFMfds[iMfd].rEntry.aPages[iPage] := sPage;
    end;
    QueueRebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RowDownClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Spostare un MFD, o una pagina dentro il suo MFD, di un posto verso la fine (pulsante
//**        GIU').
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RowDownClick(oSender: TObject);
var
    iRow, iMfd, iPage: Integer;
    rMfd: TSetupMfd;
    sPage: string;
begin
    iRow := (oSender as THoloButton).Tag;
    if (iRow < 0) or (iRow > High(aFRows)) then
        Exit;
    ReadRows;
    iMfd := aFRows[iRow].iMfd;
    iPage := aFRows[iRow].iPage;
    if aFRows[iRow].eKind = rkMfd then
    begin
        if (iMfd < 0) or (iMfd >= High(aFMfds)) then
            Exit;
        rMfd := aFMfds[iMfd + 1];
        aFMfds[iMfd + 1] := aFMfds[iMfd];
        aFMfds[iMfd] := rMfd;
    end
    else
    begin
        if (iPage < 0) or (iPage >= High(aFMfds[iMfd].rEntry.aPages)) then
            Exit;
        sPage := aFMfds[iMfd].rEntry.aPages[iPage + 1];
        aFMfds[iMfd].rEntry.aPages[iPage + 1] := aFMfds[iMfd].rEntry.aPages[iPage];
        aFMfds[iMfd].rEntry.aPages[iPage] := sPage;
    end;
    QueueRebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RowRemoveClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Togliere un MFD dall'elenco, o una pagina dal suo MFD (pulsante TOGLI).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: l'ultima pagina di un MFD non si toglie (il pulsante e'
//** nascosto): per eliminarlo si toglie l'MFD.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RowRemoveClick(oSender: TObject);
var
    iRow, iMfd, iPage: Integer;
begin
    iRow := (oSender as THoloButton).Tag;
    if (iRow < 0) or (iRow > High(aFRows)) then
        Exit;
    ReadRows;
    iMfd := aFRows[iRow].iMfd;
    iPage := aFRows[iRow].iPage;
    if aFRows[iRow].eKind = rkMfd then
    begin
        if (iMfd < 0) or (iMfd > High(aFMfds)) then
            Exit;
        Delete(aFMfds, iMfd, 1);
    end
    else
    begin
        if (iPage < 0) or (iPage > High(aFMfds[iMfd].rEntry.aPages)) or
            (Length(aFMfds[iMfd].rEntry.aPages) <= 1) then
            Exit;
        Delete(aFMfds[iMfd].rEntry.aPages, iPage, 1);
    end;
    QueueRebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.RowAddPageClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere in fondo a un MFD multiplo una pagina del tipo scelto (pulsante AGGIUNGI
//**        PAGINA).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: oltre MAX_PAGES pagine non aggiunge nulla (la riga non
//** c'e'). La ricostruzione e' rimandata perche' il pulsante fa parte della
//** riga che viene liberata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.RowAddPageClick(oSender: TObject);
var
    iRow, iMfd: Integer;
    sClassId: string;
begin
    iRow := (oSender as THoloButton).Tag;
    if (iRow < 0) or (iRow > High(aFRows)) then
        Exit;
    sClassId := sRowClassId(aFRows[iRow]);
    if sClassId = '' then
        Exit;
    ReadRows;
    iMfd := aFRows[iRow].iMfd;
    if (iMfd < 0) or (iMfd > High(aFMfds)) or (Length(aFMfds[iMfd].rEntry.aPages) >= MAX_PAGES) then
        Exit;
    aFMfds[iMfd].rEntry.aPages := aFMfds[iMfd].rEntry.aPages + [sClassId];
    QueueRebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnAddClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere in fondo all'elenco un MFD del tipo scelto (pulsante AGGIUNGI).
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: il nuovo MFD e' singolo o multiplo come scelto, con il
//** widget scelto come (prima) pagina, "sempre visibile" e con le
//** dimensioni automatiche; a un multiplo si aggiungono poi le altre pagine
//** dalla sua riga AGGIUNGI PAGINA. Oltre MAX_MFDS non aggiunge nulla. La
//** pagina scorre fino in fondo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnAddClick(oSender: TObject);
var
    oClass: TTelemetryWidgetClass;
    rMfd: TSetupMfd;
begin
    oClass := oWidgetClassByIndex(oFAddType.ItemIndex);
    if oClass = nil then
        Exit;
    ReadRows;
    if Length(aFMfds) >= MAX_MFDS then
        Exit;
    rMfd := Default(TSetupMfd);
    rMfd.rEntry.aPages := [oClass.sId];
    rMfd.rEntry.eVisibility := wvAlways;
    rMfd.bMulti := oFAddMode.ItemIndex = 1;
    aFMfds := aFMfds + [rMfd];
    RebuildRows;
    oFRowsBox.ViewportPosition := PointF(0, Max(0, Length(aFRows) * ROW_DY - oFRowsBox.Height + 8));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.FillWidgetSets
//** Parametri di ingresso: sASelect: string
//** Parametri di uscita: nessuno
//** Scopo: Elencare nella combo i preset dell'Xeneon e le configurazioni dei widget salvate.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: prima i preset incorporati (sPresetCaption, nell'ordine
//** di Holo.Presets: le loro posizioni nella combo sono 0..iFPresetCount-1),
//** solo se l'Xeneon Edge e' collegato e l'utente li ha voluti (LoadValues;
//** altrimenti iFPresetCount e' 0 e non ce ne sono),
//** poi le configurazioni salvate in ordine alfabetico (aWidgetSetNames);
//** sceglie quella con il nome sASelect; se non c'e' (es. l'elenco attuale
//** non viene da una configurazione) nessuna voce e' scelta. Durante il riempimento bFSetsFilling
//** impedisce che la scelta fatta qui carichi la configurazione (SetsChange);
//** la voce scelta diventa quella di partenza (iFSetIndex).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.FillWidgetSets(const sASelect: string);
var
    sName: string;
    iPreset: Integer;
begin
    bFSetsFilling := True;
    oFSets.BeginUpdate;
    try
        oFSets.Items.Clear;
        for iPreset := 0 to iFPresetCount - 1 do
            oFSets.Items.Add(sPresetCaption(iPreset));
        for sName in aWidgetSetNames do
            oFSets.Items.Add(sName);
        // nessuna voce scelta se sASelect non c'e' (elenco che non viene da una configurazione)
        oFSets.ItemIndex := oFSets.Items.IndexOf(sASelect);
    finally
        oFSets.EndUpdate;
        bFSetsFilling := False;
    end;
    iFSetIndex := oFSets.ItemIndex;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnSetSaveClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Salvare l'elenco attuale degli MFD e il layout come configurazione dei widget con il nome scritto.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: il nome viene ripulito (sCleanWidgetSetName) e non puo'
//** essere vuoto; se la configurazione esiste gia' chiede se sostituirla.
//** Salva l'elenco come e' nelle righe in questo momento (anche se non
//** ancora confermato con Salva) e il layout scelto nella pagina Generale,
//** in un file della cartella delle configurazioni (SaveWidgetSet); poi
//** aggiorna l'elenco delle configurazioni salvate, dove sceglie quella
//** appena salvata, che diventa la configurazione attiva (sFActiveSet).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnSetSaveClick(oSender: TObject);
var
    oSet: TAppConfig;
    sTitle, sName, sFile: string;
begin
    sTitle := sTr('setup.wid.sets.title', 'Configurazioni dei widget');
    sName := sCleanWidgetSetName(oFSetName.Text);
    if sName = '' then
    begin
        HoloMessage(sTitle, sTr('setup.wid.sets.noname', 'Scrivi il nome della configurazione da salvare.'),
            rFColors);
        Exit;
    end;
    sFile := sWidgetSetFileName(sName);
    if FileExists(sFile) and not bHoloConfirm(sTitle, sTrFmt('setup.wid.sets.overwrite',
        'La configurazione "%s" esiste gia''. Vuoi sostituirla?', [sName]), rFColors,
        sTr('setup.wid.sets.replace', 'Sostituisci'), sTr('setup.btn.cancel', 'Annulla')) then
        Exit;
    oSet := TAppConfig.Create;
    try
        oSet.aMfds := aWorkMfds;
        if oFLayout.ItemIndex >= 0 then
            oSet.eLayout := TLayoutMode(oFLayout.ItemIndex)
        else
            oSet.eLayout := oFConfig.eLayout;
        try
            oSet.SaveWidgetSet(sFile, sName);
        except
            on oError: Exception do
            begin
                HoloMessage(sTitle, sTrFmt('setup.wid.sets.savefail', 'Salvataggio non riuscito:' + sLineBreak +
                    '%s', [oError.Message]), rFColors);
                Exit;
            end;
        end;
    finally
        oSet.Free;
    end;
    oFSetName.Text := sName;
    sFActiveSet := sName;
    FillWidgetSets(sName);
    HoloMessage(sTitle, sTrFmt('setup.wid.sets.saved.text', 'Configurazione "%s" salvata (%d MFD).',
        [sName, Length(aFMfds)]), rFColors);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnSetLoadClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Sostituire l'elenco degli MFD e il layout con quelli della configurazione dei widget scelta.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: le prime voci della combo sono i preset dell'Xeneon:
//** chiede conferma e costruisce l'elenco sullo schermo 32:9
//** (bBuildPreset), con il layout Personalizzato; nella casella del nome va
//** "Xeneon " e la descrizione, cosi' Salva configurazione ne fa una copia
//** modificabile. Per le altre voci chiede conferma, poi legge il file
//** (bLoadWidgetSet) in
//** una configurazione di appoggio e ne copia elenco (SetWorkMfds) e
//** layout nelle pagine del Setup; si applicano con Salva (Chiudi li
//** annulla). Il nome della configurazione caricata va nella casella del
//** nome, cosi' risalvarla la aggiorna. Se il caricamento riesce,
//** bFSetLoaded diventa True, la voce diventa quella caricata (iFSetIndex)
//** e la configurazione quella attiva (sFActiveSet: "preset:<id>" o il
//** nome), che Salva scrive nel .ini.
//** Lo chiama anche SetsChange, quando si sceglie una voce nella combo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnSetLoadClick(oSender: TObject);
var
    oSet: TAppConfig;
    sTitle, sName, sError: string;
    aPreset: TArray<TMfdEntry>;
begin
    bFSetLoaded := False;
    if oFSets.ItemIndex < 0 then
        Exit;
    sTitle := sTr('setup.wid.sets.title', 'Configurazioni dei widget');
    sName := oFSets.Items[oFSets.ItemIndex];
    // preset incorporato dell'Xeneon
    if oFSets.ItemIndex < iFPresetCount then
    begin
        if not bHoloConfirm(sTitle, sTrFmt('setup.wid.sets.askpreset', 'Sostituire l''elenco attuale ' +
            'degli MFD con il preset "%s"?' + sLineBreak + 'Gli MFD riempiono lo schermo dell''Xeneon Edge. ' +
            'Per applicarlo premi poi Salva.', [sName]), rFColors, sTr('setup.wid.sets.load', 'Carica'),
            sTr('setup.btn.cancel', 'Annulla')) then
            Exit;
        if not bBuildPreset(oFSets.ItemIndex, aPreset, sError) then
        begin
            HoloMessage(sTitle, sTrFmt('setup.wid.sets.loadfail', 'Impossibile caricare "%s":' + sLineBreak +
                '%s', [sName, sError]), rFColors);
            Exit;
        end;
        ReadRows;
        SetWorkMfds(aPreset);
        bFLoading := True;
        try
            oFLayout.ItemIndex := Ord(lmCustom);
        finally
            bFLoading := False;
        end;
        oFSetName.Text := 'Xeneon ' + sPresetName(oFSets.ItemIndex);
        RebuildRows;
        oFRowsBox.ViewportPosition := PointF(0, 0);
        bFSetLoaded := True;
        iFSetIndex := oFSets.ItemIndex;
        sFActiveSet := sPresetActiveSet(oFSets.ItemIndex);
        Exit;
    end;
    if not bHoloConfirm(sTitle, sTrFmt('setup.wid.sets.askload', 'Sostituire l''elenco attuale degli MFD ' +
        'con la configurazione "%s"?' + sLineBreak + 'Per applicarla premi poi Salva.', [sName]), rFColors,
        sTr('setup.wid.sets.load', 'Carica'), sTr('setup.btn.cancel', 'Annulla')) then
        Exit;
    oSet := TAppConfig.Create;
    try
        oSet.Assign(oFConfig);
        if oFLayout.ItemIndex >= 0 then
            oSet.eLayout := TLayoutMode(oFLayout.ItemIndex);
        if not oSet.bLoadWidgetSet(sWidgetSetFileName(sName), sError) then
        begin
            HoloMessage(sTitle, sTrFmt('setup.wid.sets.loadfail', 'Impossibile caricare "%s":' + sLineBreak +
                '%s', [sName, sError]), rFColors);
            Exit;
        end;
        ReadRows;
        SetWorkMfds(oSet.aMfds);
        bFLoading := True;
        try
            oFLayout.ItemIndex := Ord(oSet.eLayout);
        finally
            bFLoading := False;
        end;
    finally
        oSet.Free;
    end;
    oFSetName.Text := sName;
    RebuildRows;
    oFRowsBox.ViewportPosition := PointF(0, 0);
    bFSetLoaded := True;
    iFSetIndex := oFSets.ItemIndex;
    sFActiveSet := sName;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.SetsChange
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Scelta una voce nella combo delle configurazioni: caricarla subito (con la conferma).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: non durante il riempimento della combo (bFSetsFilling)
//** ne' il caricamento dei valori (bFLoading). Il caricamento
//** (BtnSetLoadClick, con la sua richiesta di conferma) e' messo in coda
//** (ForceQueue), cosi' la finestra di conferma si apre a tendina chiusa, ed
//** e' saltato se nel frattempo il setup e' stato chiuso (oGActiveSetup). Se
//** si annulla o il caricamento non riesce, la combo torna alla voce di
//** prima (iFSetIndex), che corrisponde all'elenco ancora in uso.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.SetsChange(oSender: TObject);
var
    oSetup: TfrmSetup;
begin
    if bFSetsFilling or bFLoading or (oFSets.ItemIndex < 0) or (oFSets.ItemIndex = iFSetIndex) then
        Exit;
    oSetup := Self;
    TThread.ForceQueue(nil,
        procedure
        begin
            if oGActiveSetup <> oSetup then
                Exit;
            oSetup.BtnSetLoadClick(nil);
            if not oSetup.bFSetLoaded then
            begin
                oSetup.bFSetsFilling := True;
                try
                    if oSetup.iFSetIndex < oSetup.oFSets.Count then
                        oSetup.oFSets.ItemIndex := oSetup.iFSetIndex;
                finally
                    oSetup.bFSetsFilling := False;
                end;
            end;
        end);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnSetClearClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Azzerare l'elenco degli MFD (pulsante AZZERA ELENCO).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: chiede conferma e toglie tutte le righe; si applica con
//** Salva (Chiudi lo annulla). Gli MFD si aggiungono poi dal riquadro
//** AGGIUNGI UN MFD o caricando una configurazione salvata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnSetClearClick(oSender: TObject);
begin
    if Length(aFMfds) = 0 then
        Exit;
    if not bHoloConfirm(sTr('setup.wid.sets.title', 'Configurazioni dei widget'), sTr('setup.wid.sets.askclear',
        'Togliere tutti gli MFD dall''elenco?' + sLineBreak + 'Per applicare premi poi Salva; Chiudi annulla.'),
        rFColors, sTr('setup.wid.sets.clear', 'Azzera elenco'), sTr('setup.btn.cancel', 'Annulla')) then
        Exit;
    aFMfds := nil;
    // l'elenco vuoto non viene da nessuna configurazione
    sFActiveSet := '';
    bFSetsFilling := True;
    try
        oFSets.ItemIndex := -1;
    finally
        bFSetsFilling := False;
    end;
    iFSetIndex := -1;
    RebuildRows;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnBrowseClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Scegliere la cartella del gioco (pulsante SFOGLIA).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnBrowseClick(oSender: TObject);
var
    sFolder: string;
begin
    sFolder := Trim(oFGameFolder.Text);
    if SelectDirectory(sTr('setup.tlm.game', 'CARTELLA DEL GIOCO'), '', sFolder) then
        oFGameFolder.Text := sFolder;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnDossierClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Aprire il Citizen Dossier dell'autore su RSI (pagina Info).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnDossierClick(oSender: TObject);
begin
    OpenUrl(DOSSIER_URL);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnProjectClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Aprire la pagina del progetto su GitHub (sorgenti, release, segnalazioni).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnProjectClick(oSender: TObject);
begin
    OpenUrl(PROJECT_URL);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnUpdateClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Chiudere il Setup e chiedere alla finestra principale di controllare gli aggiornamenti.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput applica e salva le modifiche fatte nel
//** Setup (mrOk); il controllo, l'eventuale download con la barra di
//** progresso e il riavvio li esegue la finestra principale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnUpdateClick(oSender: TObject);
begin
    ReadValues;
    bFUpdateRequested := True;
    ModalResult := mrOk;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnOfficialSiteClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Aprire il sito ufficiale di Star Citizen (link richiesto accanto all'avviso per i fan).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnOfficialSiteClick(oSender: TObject);
begin
    OpenUrl(OFFICIAL_SITE_URL);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnPasteClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Copiare nel campo la passphrase dagli appunti (pulsante INCOLLA).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: il gioco copia la passphrase negli appunti quando la si
//** seleziona nelle opzioni. Il testo viene ripulito come lo accetta il
//** gioco (sCleanPassphrase); se gli appunti sono vuoti o non contengono
//** testo il campo non cambia.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnPasteClick(oSender: TObject);
var
    oClipboard: IFMXClipboardService;
    sText: string;
begin
    if not TPlatformServices.Current.SupportsPlatformService(IFMXClipboardService, oClipboard) then
        Exit;
    sText := sCleanPassphrase(oClipboard.GetClipboard.ToString);
    if sText <> '' then
        oFPassphrase.Text := sText;
end;

//** Colori e comandi ***************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.ApplyColors
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Colorare la finestra di Setup con la skin scelta nella combo.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.ApplyColors;
var
    oTextControl: TPresentedTextControl;
    oButton: THoloButton;
    oFrame: THoloFrame;
    oSkinClass: TSkinClass;
    iRow: Integer;
begin
    oSkinClass := oSkinByIndex(oFSkin.ItemIndex);
    if oSkinClass <> nil then
        rFColors := oSkinClass.rColors
    else
        rFColors := rDefaultSkinColors;
    Fill.Kind := TBrushKind.Solid;
    Fill.Color := iWithAlpha(iMixColors(rFColors.iPanelBack, TAlphaColors.Black, 0.35), $FF);
    for oTextControl in oFTexts do
        oTextControl.TextSettings.FontColor := rFColors.iText;
    for oButton in oFButtons do
        oButton.SetColors(rFColors);
    for oFrame in oFFrames do
        oFrame.SetColors(rFColors);
    for iRow := 0 to High(aFRows) do
        ApplyRowColors(aFRows[iRow]);
    if oFDossier <> nil then
        oFDossier.SetColors(rFColors);
    if oFInfoCard <> nil then
        oFInfoCard.SetColors(rFColors);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.ApplyRowColors
//** Parametri di ingresso: rARow: TMfdRowCtl
//** Parametri di uscita: nessuno
//** Scopo: Colorare le etichette e i pulsanti di una riga dell'elenco degli MFD.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.ApplyRowColors(const rARow: TMfdRowCtl);
begin
    if rARow.oNumber <> nil then
        rARow.oNumber.TextSettings.FontColor := rFColors.iText;
    if rARow.oPages <> nil then
        rARow.oPages.TextSettings.FontColor := rFColors.iText;
    if rARow.oUp <> nil then
        rARow.oUp.SetColors(rFColors);
    if rARow.oDown <> nil then
        rARow.oDown.SetColors(rFColors);
    if rARow.oRemove <> nil then
        rARow.oRemove.SetColors(rFColors);
    if rARow.oAdd <> nil then
        rARow.oAdd.SetColors(rFColors);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.SkinChange
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Applicare subito i colori della skin scelta alla finestra di Setup.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.SkinChange(oSender: TObject);
begin
    if not bFLoading then
        ApplyColors;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.LangChange
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Cambiare la lingua dell'interfaccia dalla pagina Generale.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput raccoglie tutti i valori del setup
//** nella configurazione di lavoro (lingua compresa) e chiude con mrRetry: la
//** finestra principale carica la nuova lingua e riapre il setup, che mostra
//** i testi tradotti senza perdere le modifiche non ancora salvate.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.LangChange(oSender: TObject);
begin
    if bFLoading or (oFLang.ItemIndex < 0) then
        Exit;
    ReadValues;
    ModalResult := mrRetry;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnDefaultsClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Riportare aspetto, disposizione ed elenco dei widget ai valori di fabbrica (da
//**        confermare con Salva).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: la configurazione del gioco (fatta / cartella / porta /
//** passphrase) non viene toccata: resta quella attuale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnDefaultsClick(oSender: TObject);
var
    bGameSetupDone: Boolean;
    sGameFolder, sPassphrase: string;
    iTelemetryPort: Integer;
begin
    ReadValues;
    bGameSetupDone := oFConfig.bGameSetupDone;
    sGameFolder := oFConfig.sGameFolder;
    iTelemetryPort := oFConfig.iTelemetryPort;
    sPassphrase := oFConfig.sTelemetryPassphrase;
    oFConfig.SetDefaults;
    oFConfig.bGameSetupDone := bGameSetupDone;
    oFConfig.sGameFolder := sGameFolder;
    oFConfig.iTelemetryPort := iTelemetryPort;
    oFConfig.sTelemetryPassphrase := sPassphrase;
    LoadValues;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnSaveClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Copiare i valori nella configurazione di lavoro e chiudere con mrOk (pulsante SALVA).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnSaveClick(oSender: TObject);
begin
    ReadValues;
    ModalResult := mrOk;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TfrmSetup.BtnCloseClick
//** Parametri di ingresso: oSender: TObject
//** Parametri di uscita: nessuno
//** Scopo: Chiudere il Setup senza applicare le modifiche (pulsante CHIUDI).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TfrmSetup.BtnCloseClick(oSender: TObject);
begin
    ModalResult := mrCancel;
end;

end.
