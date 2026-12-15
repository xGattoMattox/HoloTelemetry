//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Config
//** Scopo: Configurazione di HoloTelemetry e persistenza nel file .ini.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: il file si chiama come l'eseguibile (HoloTelemetry.ini) e si
//** trova nella stessa cartella; viene letto all'avvio se esiste.
//** I widget sono raccolti in MFD: aMfds e' un elenco dinamico, una voce per
//** MFD da creare, nell'ordine di disposizione. Ogni MFD ha una lista di
//** pagine (Id delle classi dei widget registrate in Holo.Widget): con una
//** sola pagina e' un MFD singolo, con piu' pagine un MFD multiplo con i tasti
//** per cambiare pagina. Per ogni MFD si salvano anche la visibilita'
//** ("sempre visibile" oppure "visibile se ci sono dati"), le dimensioni
//** sullo schermo (0 = automatiche, cioe' quelle della pagina piu' grande con
//** la cornice dello stile scelto), la posizione sul desktop (usata dal
//** layout Personalizzato, che si attiva da solo quando si trascina un MFD)
//** e la pagina mostrata.
//** Nel file ogni MFD ha la sua sezione [MFD.1], [MFD.2], ... con le pagine
//** separate da virgole (Pagine=pil.vitali,volo.strumenti): al salvataggio
//** le sezioni vecchie vengono cancellate e riscritte, cosi' un MFD tolto
//** sparisce anche dal file. Le sezioni [Widget.N] delle versioni precedenti
//** vengono lette come MFD singoli (una pagina ciascuno) se non ci sono
//** sezioni [MFD.N]; al primo salvataggio diventano [MFD.N].
//** La sezione [Gioco] ricorda se la configurazione del gioco del primo
//** avvio e' gia' stata fatta, la cartella scelta a mano, la porta della
//** telemetria e la passphrase che il gioco chiede alle app per collegarsi
//** (opzioni del gioco, "Passphrase telemetria di gioco"; vuota = nessuna).
//** La passphrase e' scritta cifrata con DPAPI di Windows ("dpapi:" + Base64,
//** vedi sProtectText): si legge solo con lo stesso utente Windows sullo
//** stesso PC, quindi il .ini si puo' copiare o condividere senza rivelarla.
//** Opzioni da riga di comando (bCmdLineOption): OPT_TEST_APP ("TestApp")
//** avvia i widget con dati simulati, senza il gioco (vedi Holo.TestData);
//** OPT_FIRST_BOOT ("FirstBoot") esegue la procedura del primo avvio anche
//** se il .ini esiste gia' (vedi Holo.Main).
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Config;

interface

uses
    System.SysUtils, System.Classes, System.IniFiles, System.Math;

type
    /// Disposizione degli MFD sullo schermo scelto (iDisplay, area di lavoro):
    ///   lmBottom / lmTop  : in fila orizzontale, in basso / in alto, centrati in orizzontale
    ///   lmRight / lmLeft  : in colonna, a destra / a sinistra, centrati in verticale
    ///   lmCockpit         : due blocchi di due colonne ai lati dello schermo, centro libero:
    ///                       la prima meta' dell'elenco a sinistra, il resto a destra (vedi
    ///                       Holo.Main, LayoutWidgets); e' il layout predefinito
    ///   lmCustom          : posizioni libere (X/Y di ogni MFD); si attiva da solo
    ///                       quando si trascina un MFD con il layout sbloccato.
    TLayoutMode = (lmBottom, lmTop, lmRight, lmLeft, lmCockpit, lmCustom);

    /// Quando un MFD e' visibile:
    ///   wvAlways   : sempre (senza dati mostra i valori vuoti e lo stato);
    ///   wvWithData : solo quando la telemetria contiene i dati di almeno una
    ///                delle sue pagine (es. gli strumenti di volo solo da seduti
    ///                in una nave); le pagine senza dati vengono saltate.
    TWidgetVisibility = (wvAlways, wvWithData);

    /// Aspetto degli MFD (come in HoloInput):
    ///   wsPanel : pannello con sfondo, cornice, titolo e stato;
    ///   wsMfd   : come uno schermo multifunzione (MFD) del cockpit: cornice di
    ///             metallo in rilievo con tasti, schermo incassato con titolo,
    ///             stato e contenuto;
    ///   wsMfdMilled : MFD con la cornice di metallo fresato: smussata con la luce
    ///             dall'alto a sinistra, schermo infossato a gradino, tasti in
    ///             rilievo e viti agli angoli (stesse misure di wsMfd);
    ///   wsMfdArmored : MFD corazzato militare: corpo grigio-verde con gli angoli
    ///             tagliati, maniglie ai lati (i lati sono un po' piu' larghi),
    ///             rivetti, strisce di pericolo e tasti in gomma.
    TWidgetStyle = (wsPanel, wsMfd, wsMfdMilled, wsMfdArmored);

    /// Un MFD dell'elenco.
    TMfdEntry = record
        aPages: TArray<string>;             // Id delle classi dei widget, una per pagina
        eVisibility: TWidgetVisibility;
        iW, iH: Integer;                    // dimensioni sullo schermo (0 = automatiche)
        iX, iY: Integer;                    // posizione sul desktop (layout Personalizzato)
        iPage: Integer;                     // pagina mostrata (MFD multiplo)
    end;

const
    LayoutCaption: array[TLayoutMode] of string = (
        'Orizzontale (Basso)', 'Orizzontale (Alto)', 'Verticale (Destra)', 'Verticale (Sinistra)',
        'Cockpit (ai lati)', 'Personalizzato');
    LayoutIniText: array[TLayoutMode] of string = (
        'OrizzontaleBasso', 'OrizzontaleAlto', 'VerticaleDestra', 'VerticaleSinistra', 'Cockpit',
        'Personalizzato');
    VisibilityCaption: array[TWidgetVisibility] of string = ('Sempre visibile', 'Visibile se ci sono dati');
    VisibilityIniText: array[TWidgetVisibility] of string = ('Sempre', 'ConDati');
    WidgetStyleIniText: array[TWidgetStyle] of string = ('Pannello', 'MFD', 'MFDFresato',
        'MFDCorazzato');

    /// versione dell'avviso legale del primo avvio (Holo.Disclaimer): aumentandola, chi aveva accettato
    /// una versione precedente lo rivede al prossimo avvio
    DISCLAIMER_VERSION = 1;

    /// limiti delle dimensioni di un MFD (pixel)
    MFD_SIZE_MIN = 140;
    MFD_SIZE_MAX = 4000;
    /// numero massimo di MFD nell'elenco e di pagine in un MFD
    MAX_MFDS = 32;
    MAX_PAGES = 8;

    /// opzione da riga di comando: widget con dati simulati, senza gioco ne' server della telemetria
    OPT_TEST_APP = 'TestApp';
    /// opzione da riga di comando: esegue la procedura del primo avvio
    OPT_FIRST_BOOT = 'FirstBoot';

type
    TAppConfig = class
    public
        eLayout: TLayoutMode;
        sSkinId: string;
        eWidgetStyle: TWidgetStyle;  // pannello / MFD
        bAutoSkin: Boolean;          // skin del costruttore della nave su cui si e' seduti
        iMargin: Integer;            // distanza degli MFD dal bordo dello schermo
        iSpacing: Integer;           // spazio tra gli MFD
        iDisplay: Integer;           // schermo degli MFD: 0 = principale, N = N-esimo schermo (Holo.UI)
        dOpacity: Single;            // opacita' globale dell'overlay (0.2..1)
        bAnimations: Boolean;        // dissolvenze e transizioni dei valori
        bShowBalance: Boolean;       // il registro eventi mostra il saldo aUEC (no per chi registra video)
        bStayOnTop: Boolean;
        bStartLocked: Boolean;       // all'avvio il layout e' bloccato (no = sbloccato, MFD modificabili)
        bDisclaimerAccepted: Boolean; // avviso del primo avvio (versione DISCLAIMER_VERSION) accettato
        bCheckUpdates: Boolean;      // all'avvio controlla su GitHub se c'e' una nuova versione
        sLanguage: string;           // lingua dell'interfaccia: file LANG\<Language>.ini (vedi Holo.Lang)
        bGameSetupDone: Boolean;     // configurazione del gioco del primo avvio gia' proposta
        sGameFolder: string;         // cartella del gioco scelta a mano ('' = ricerca automatica)
        iTelemetryPort: Integer;     // porta del server della telemetria del gioco
        sTelemetryPassphrase: string; // passphrase della telemetria ('' = non inviata)
        aMfds: TArray<TMfdEntry>;
        constructor Create;
        procedure SetDefaults;
        /// Sostituisce l'elenco degli MFD con quello predefinito (vedi SetDefaults).
        procedure SetDefaultMfds;
        procedure Assign(oASource: TAppConfig);
        procedure LoadFromFile(const sAFileName: string);
        procedure SaveToFile(const sAFileName: string);
        class function sDefaultFileName: string;
        /// Aggiunge un MFD in fondo all'elenco con le pagine aAPages (una = MFD singolo);
        /// restituisce la sua posizione (-1 se l'elenco e' pieno o non ci sono pagine).
        function iAddMfd(const aAPages: array of string; eAVisibility: TWidgetVisibility; iAW: Integer = 0;
            iAH: Integer = 0): Integer;
        /// Toglie l'MFD in posizione iAIndex.
        procedure RemoveMfd(iAIndex: Integer);
    end;

function sFloatToIni(dAValue: Single): string;
function dIniToFloat(const sAText: string; dADefault: Single): Single;
function sLayoutText(eAMode: TLayoutMode): string;
function sVisibilityText(eAVisibility: TWidgetVisibility): string;
/// True se il programma e' stato avviato con l'opzione sAName (es. "-o TestApp").
function bCmdLineOption(const sAName: string): Boolean;
/// Dimensione valida di un MFD: 0 resta 0 (automatica), le altre tra MFD_SIZE_MIN e MFD_SIZE_MAX.
function iMfdSize(iAValue: Integer): Integer;

implementation

uses
    Winapi.Windows, System.StrUtils, System.NetEncoding, Holo.Lang, Holo.Telemetry;

const
    DefLayout = lmCockpit;
    DefSkin = 'rsi';     // skin predefinita (RSI)
    DefMargin = 20;
    DefSpacing = 10;
    MFD_SECTION = 'MFD.';
    /// sezioni dei widget delle versioni precedenti (lette come MFD singoli)
    OLD_WIDGET_SECTION = 'Widget.';
    /// prefisso dei testi cifrati con DPAPI nel .ini e dati aggiuntivi della cifratura
    PROTECTED_PREFIX = 'dpapi:';
    PROTECT_ENTROPY: AnsiString = 'HoloTelemetry.Passphrase';
    /// CryptProtectData / CryptUnprotectData: nessuna finestra di dialogo
    CRYPTPROTECT_UI_FORBIDDEN = $1;

type
    /// DATA_BLOB di wincrypt.h
    THoloDataBlob = record
        cbData: DWORD;
        pbData: PByte;
    end;
    PHoloDataBlob = ^THoloDataBlob;

//** funzioni di crypt32.dll: caricate al primo uso (delayed), dopo Holo.SafeDll
function HoloCryptProtectData(pADataIn: PHoloDataBlob; pADescription: PWideChar; pAEntropy: PHoloDataBlob;
    pAReserved, pAPrompt: Pointer; iAFlags: DWORD; pADataOut: PHoloDataBlob): BOOL; stdcall;
    external 'crypt32.dll' name 'CryptProtectData' delayed;
function HoloCryptUnprotectData(pADataIn: PHoloDataBlob; pADescription: PPWideChar; pAEntropy: PHoloDataBlob;
    pAReserved, pAPrompt: Pointer; iAFlags: DWORD; pADataOut: PHoloDataBlob): BOOL; stdcall;
    external 'crypt32.dll' name 'CryptUnprotectData' delayed;

var
    rGIniFormat: TFormatSettings;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sProtectText
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: Result: string
//** Scopo: Cifrare un testo con DPAPI per l'utente Windows attuale ("dpapi:" + Base64).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: CryptProtectData usa una chiave legata all'utente
//** Windows; PROTECT_ENTROPY e' un dato in piu' che serve anche per
//** decifrare (un altro programma dello stesso utente deve conoscerlo).
//** Il Base64 e' su una sola riga (TBase64Encoding con 0 caratteri per
//** riga), adatto al .ini. Un testo vuoto resta vuoto; se la cifratura non
//** riesce si restituisce '' (la passphrase andra' incollata di nuovo),
//** mai il testo in chiaro.
//***********************************************************************************************************
//***********************************************************************************************************
function sProtectText(const sAText: string): string;
var
    aPlain: TBytes;
    rIn, rOut, rEntropy: THoloDataBlob;
    aCipher: TBytes;
    oBase64: TBase64Encoding;
begin
    Result := '';
    if sAText = '' then
        Exit;
    aPlain := TEncoding.UTF8.GetBytes(sAText);
    rIn.cbData := Length(aPlain);
    rIn.pbData := @aPlain[0];
    rEntropy.cbData := Length(PROTECT_ENTROPY);
    rEntropy.pbData := PByte(PAnsiChar(PROTECT_ENTROPY));
    rOut := Default(THoloDataBlob);
    try
        if not HoloCryptProtectData(@rIn, nil, @rEntropy, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @rOut) then
            Exit;
    except
        // crypt32.dll non disponibile
        Exit;
    end;
    try
        SetLength(aCipher, rOut.cbData);
        if rOut.cbData > 0 then
            Move(rOut.pbData^, aCipher[0], rOut.cbData);
    finally
        LocalFree(HLOCAL(rOut.pbData));
    end;
    oBase64 := TBase64Encoding.Create(0);
    try
        Result := PROTECTED_PREFIX + oBase64.EncodeBytesToString(aCipher);
    finally
        oBase64.Free;
    end;
    FillChar(aPlain[0], Length(aPlain), 0);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sUnprotectText
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: Result: string
//** Scopo: Decifrare un testo scritto da sProtectText; un testo senza prefisso e' in chiaro.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: i .ini delle versioni precedenti hanno la passphrase in
//** chiaro: viene letta cosi' com'e' e al primo salvataggio viene cifrata.
//** Se la decifratura non riesce (es. .ini copiato da un altro utente o PC)
//** il risultato e' vuoto.
//***********************************************************************************************************
//***********************************************************************************************************
function sUnprotectText(const sAText: string): string;
var
    aCipher: TBytes;
    rIn, rOut, rEntropy: THoloDataBlob;
    aPlain: TBytes;
begin
    Result := '';
    if not StartsText(PROTECTED_PREFIX, sAText) then
        Exit(sAText);
    try
        aCipher := TNetEncoding.Base64.DecodeStringToBytes(Copy(sAText, Length(PROTECTED_PREFIX) + 1, MaxInt));
    except
        Exit;
    end;
    if Length(aCipher) = 0 then
        Exit;
    rIn.cbData := Length(aCipher);
    rIn.pbData := @aCipher[0];
    rEntropy.cbData := Length(PROTECT_ENTROPY);
    rEntropy.pbData := PByte(PAnsiChar(PROTECT_ENTROPY));
    rOut := Default(THoloDataBlob);
    try
        if not HoloCryptUnprotectData(@rIn, nil, @rEntropy, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, @rOut) then
            Exit;
    except
        Exit;
    end;
    try
        SetLength(aPlain, rOut.cbData);
        if rOut.cbData > 0 then
            Move(rOut.pbData^, aPlain[0], rOut.cbData);
        Result := TEncoding.UTF8.GetString(aPlain);
    finally
        if rOut.cbData > 0 then
            FillChar(rOut.pbData^, rOut.cbData, 0);
        LocalFree(HLOCAL(rOut.pbData));
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sFloatToIni
//** Parametri di ingresso: dAValue: Single
//** Parametri di uscita: Result: string
//** Scopo: Scrivere un numero nel .ini indipendentemente dalle impostazioni internazionali (sempre
//**        con il punto decimale).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sFloatToIni(dAValue: Single): string;
begin
    Result := FormatFloat('0.###', dAValue, rGIniFormat);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: dIniToFloat
//** Parametri di ingresso: sAText: string; dADefault: Single
//** Parametri di uscita: Result: Single
//** Scopo: Leggere un numero scritto con sFloatToIni; se non valido usa il default.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function dIniToFloat(const sAText: string; dADefault: Single): Single;
begin
    Result := StrToFloatDef(Trim(sAText), dADefault, rGIniFormat);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sLayoutText
//** Parametri di ingresso: eAMode: TLayoutMode
//** Parametri di uscita: Result: string
//** Scopo: Nome del layout nella lingua corrente (chiave layout.<valore .ini>).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sLayoutText(eAMode: TLayoutMode): string;
begin
    Result := sTr('layout.' + LowerCase(LayoutIniText[eAMode]), LayoutCaption[eAMode]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sVisibilityText
//** Parametri di ingresso: eAVisibility: TWidgetVisibility
//** Parametri di uscita: Result: string
//** Scopo: Nome dell'opzione di visibilita' nella lingua corrente (chiave visibility.<valore .ini>).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sVisibilityText(eAVisibility: TWidgetVisibility): string;
begin
    Result := sTr('visibility.' + LowerCase(VisibilityIniText[eAVisibility]), VisibilityCaption[eAVisibility]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bCmdLineOption
//** Parametri di ingresso: sAName: string
//** Parametri di uscita: Result: Boolean
//** Scopo: Verificare se HoloTelemetry e' stato avviato con l'opzione sAName.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: come in HoloInput, cerca sAName tra i parametri della riga
//** di comando senza distinguere maiuscole e minuscole e ignorando i "-" o "/"
//** iniziali, quindi valgono "TestApp", "-TestApp", "/TestApp" e
//** "-o TestApp".
//***********************************************************************************************************
//***********************************************************************************************************
function bCmdLineOption(const sAName: string): Boolean;
var
    iParam: Integer;
    sOption: string;
begin
    for iParam := 1 to ParamCount do
    begin
        sOption := ParamStr(iParam);
        while (sOption <> '') and CharInSet(sOption[1], ['-', '/']) do
            Delete(sOption, 1, 1);
        if SameText(sOption, sAName) then
            Exit(True);
    end;
    Result := False;
end;
//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iMfdSize
//** Parametri di ingresso: iAValue: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Riportare una dimensione di un MFD nei limiti ammessi.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: 0 (o un valore negativo) significa "automatica" e resta
//** 0; gli altri valori vengono limitati tra MFD_SIZE_MIN e MFD_SIZE_MAX.
//***********************************************************************************************************
//***********************************************************************************************************
function iMfdSize(iAValue: Integer): Integer;
begin
    if iAValue <= 0 then
        Result := 0
    else
        Result := EnsureRange(iAValue, MFD_SIZE_MIN, MFD_SIZE_MAX);
end;

//** TAppConfig *********************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.Create
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare la configurazione gia' popolata con i valori di default.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
constructor TAppConfig.Create;
begin
    inherited Create;
    SetDefaults;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TAppConfig.sDefaultFileName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Percorso del file .ini (stessa cartella e nome dell'eseguibile).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TAppConfig.sDefaultFileName: string;
begin
    Result := ChangeFileExt(ParamStr(0), '.ini');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.SetDefaults
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Riportare tutte le impostazioni ai valori di fabbrica.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: oltre ai parametri generali crea l'elenco predefinito
//** degli MFD (SetDefaultMfds) con il layout Cockpit.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TAppConfig.SetDefaults;
begin
    eLayout := DefLayout;
    sSkinId := DefSkin;
    eWidgetStyle := wsPanel;
    bAutoSkin := True;
    iMargin := DefMargin;
    iSpacing := DefSpacing;
    iDisplay := 0;
    dOpacity := 0.95;
    bAnimations := True;
    bShowBalance := True;
    bStayOnTop := True;
    bStartLocked := False;
    bDisclaimerAccepted := False;
    bCheckUpdates := True;
    sLanguage := DEF_LANGUAGE;
    bGameSetupDone := False;
    sGameFolder := '';
    iTelemetryPort := TLM_DEFAULT_PORT;
    sTelemetryPassphrase := '';
    SetDefaultMfds;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.SetDefaultMfds
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Sostituire l'elenco degli MFD con quello predefinito, ordinato per il layout Cockpit.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: dodici MFD con le dimensioni automatiche. Il layout
//** Cockpit mette i primi sei nel blocco sinistro (pilota e volo) e gli altri
//** nel destro (la nave), riga per riga, partendo dalla colonna esterna a
//** sinistra e da quella interna a destra:
//**            sinistra                          destra
//**   Assistenze     | Strumenti di volo  ||  Stato della nave | Armi
//**                  | + Viaggio quantico ||                   |
//**   Ambiente       | Atterraggio        ||  Alimentazione    | Spie della nave
//**   Registro event.| Parametri vitali   ||  Diagnostica      | Prestazioni
//**   + Contratto    |                    ||                   |
//** I widget arrivati con la 5.0.204 sono pagine in piu' di MFD esistenti
//** (Viaggio quantico dopo gli Strumenti di volo, Contratto dopo il Registro
//** eventi) oppure occupano il posto libero del blocco destro (Prestazioni,
//** visibile solo quando il gioco invia le informazioni di debug), cosi' la
//** divisione in due blocchi da sei resta la stessa.
//** In alto le cose da guardare in volo e in combattimento, al centro la
//** gestione, in basso quelle da consultare ogni tanto; le piu' guardate
//** (strumenti di volo e stato della nave) stanno nelle colonne interne,
//** vicino al centro dello schermo. Ambiente e Atterraggio compaiono solo
//** quando ci sono i loro dati (a piedi / vicino al suolo), gli altri sono
//** sempre visibili.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TAppConfig.SetDefaultMfds;
begin
    aMfds := nil;
    iAddMfd(['volo.assistenze'], wvAlways);
    iAddMfd(['volo.strumenti', 'volo.quantico'], wvAlways);
    iAddMfd(['pil.ambiente'], wvWithData);
    iAddMfd(['volo.atterraggio'], wvWithData);
    iAddMfd(['pil.eventi', 'pil.contratto'], wvAlways);
    iAddMfd(['pil.vitali'], wvAlways);
    iAddMfd(['nave.stato'], wvAlways);
    iAddMfd(['nave.armi'], wvAlways);
    iAddMfd(['nave.energia'], wvAlways);
    iAddMfd(['nave.spie'], wvAlways);
    iAddMfd(['nave.diagnostica'], wvAlways);
    iAddMfd(['pil.prestazioni'], wvWithData);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.Assign
//** Parametri di ingresso: oASource: TAppConfig
//** Parametri di uscita: nessuno
//** Scopo: Copiare tutte le impostazioni da un'altra istanza (per lavorare su una copia annullabile).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: l'elenco degli MFD e le liste delle pagine vengono
//** copiati (Copy), non condivisi.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TAppConfig.Assign(oASource: TAppConfig);
var
    iMfd: Integer;
begin
    eLayout := oASource.eLayout;
    sSkinId := oASource.sSkinId;
    eWidgetStyle := oASource.eWidgetStyle;
    bAutoSkin := oASource.bAutoSkin;
    iMargin := oASource.iMargin;
    iSpacing := oASource.iSpacing;
    iDisplay := oASource.iDisplay;
    dOpacity := oASource.dOpacity;
    bAnimations := oASource.bAnimations;
    bShowBalance := oASource.bShowBalance;
    bStayOnTop := oASource.bStayOnTop;
    bStartLocked := oASource.bStartLocked;
    bDisclaimerAccepted := oASource.bDisclaimerAccepted;
    bCheckUpdates := oASource.bCheckUpdates;
    sLanguage := oASource.sLanguage;
    bGameSetupDone := oASource.bGameSetupDone;
    sGameFolder := oASource.sGameFolder;
    iTelemetryPort := oASource.iTelemetryPort;
    sTelemetryPassphrase := oASource.sTelemetryPassphrase;
    aMfds := Copy(oASource.aMfds);
    for iMfd := 0 to High(aMfds) do
        aMfds[iMfd].aPages := Copy(oASource.aMfds[iMfd].aPages);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TAppConfig.iAddMfd
//** Parametri di ingresso: aAPages: array of string; eAVisibility: TWidgetVisibility; iAW, iAH: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Aggiungere un MFD in fondo all'elenco.
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: gli Id delle pagine vengono ripuliti (spazi, minuscole)
//** e quelli vuoti scartati; oltre MAX_PAGES pagine le altre vengono
//** ignorate. Le dimensioni passano da iMfdSize (0 = automatiche). Senza
//** pagine valide, o con l'elenco pieno (MAX_MFDS), non aggiunge nulla e
//** restituisce -1. La posizione parte da 0,0 (la calcola il layout).
//***********************************************************************************************************
//***********************************************************************************************************
function TAppConfig.iAddMfd(const aAPages: array of string; eAVisibility: TWidgetVisibility; iAW: Integer;
    iAH: Integer): Integer;
var
    rEntry: TMfdEntry;
    sPage: string;
begin
    Result := -1;
    if Length(aMfds) >= MAX_MFDS then
        Exit;
    rEntry := Default(TMfdEntry);
    for sPage in aAPages do
        if (Trim(sPage) <> '') and (Length(rEntry.aPages) < MAX_PAGES) then
            rEntry.aPages := rEntry.aPages + [LowerCase(Trim(sPage))];
    if Length(rEntry.aPages) = 0 then
        Exit;
    rEntry.eVisibility := eAVisibility;
    rEntry.iW := iMfdSize(iAW);
    rEntry.iH := iMfdSize(iAH);
    SetLength(aMfds, Length(aMfds) + 1);
    Result := High(aMfds);
    aMfds[Result] := rEntry;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.RemoveMfd
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: nessuno
//** Scopo: Togliere un MFD dall'elenco (gli altri mantengono l'ordine).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TAppConfig.RemoveMfd(iAIndex: Integer);
begin
    if (iAIndex >= 0) and (iAIndex <= High(aMfds)) then
        Delete(aMfds, iAIndex, 1);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.LoadFromFile
//** Parametri di ingresso: sAFileName: string
//** Parametri di uscita: nessuno
//** Scopo: Leggere la configurazione dal file .ini.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni chiave mancante mantiene il valore attuale (default),
//** cosi' un .ini parziale resta valido. L'elenco degli MFD viene sostituito
//** solo se il file contiene la sezione [MFD.1]: si leggono le sezioni
//** [MFD.1], [MFD.2], ... fino alla prima mancante; lo stesso se c'e' la
//** chiave NumeroMFD di [Generale], cosi' un elenco salvato vuoto (tutti gli
//** MFD tolti dal Setup) resta vuoto invece di tornare a quello predefinito.
//** Se mancano entrambe ma c'e' [Widget.1] (file di una versione
//** precedente) ogni sezione [Widget.N] diventa un MFD singolo con la
//** pagina indicata da Tipo. Un MFD senza
//** pagine viene ignorato; la pagina mostrata viene riportata nei limiti.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TAppConfig.LoadFromFile(const sAFileName: string);
var
    oIni: TMemIniFile;
    sSection, sText: string;
    eMode: TLayoutMode;
    eStyle: TWidgetStyle;
    iSection, iMfd: Integer;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: eReadVisibility
    //** Parametri di ingresso: sASection: string
    //** Parametri di uscita: Result: TWidgetVisibility
    //** Scopo: Leggere la chiave Visibilita di una sezione (Sempre se mancante o sconosciuta).
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function eReadVisibility(const sASection: string): TWidgetVisibility;
    begin
        Result := wvAlways;
        if SameText(oIni.ReadString(sASection, 'Visibilita', ''), VisibilityIniText[wvWithData]) then
            Result := wvWithData;
    end;

begin
    if not FileExists(sAFileName) then
        Exit;
    oIni := TMemIniFile.Create(sAFileName, TEncoding.UTF8);
    try
        sSection := 'Generale';
        sText := oIni.ReadString(sSection, 'Layout', LayoutIniText[eLayout]);
        for eMode := Low(TLayoutMode) to High(TLayoutMode) do
            if SameText(sText, LayoutIniText[eMode]) then
                eLayout := eMode;
        sSkinId := oIni.ReadString(sSection, 'Skin', sSkinId);
        sText := oIni.ReadString(sSection, 'StileWidget', WidgetStyleIniText[eWidgetStyle]);
        for eStyle := Low(TWidgetStyle) to High(TWidgetStyle) do
            if SameText(sText, WidgetStyleIniText[eStyle]) then
                eWidgetStyle := eStyle;
        bAutoSkin := oIni.ReadBool(sSection, 'SkinAutomatica', bAutoSkin);
        iMargin := EnsureRange(oIni.ReadInteger(sSection, 'Margine', iMargin), 0, 500);
        iSpacing := EnsureRange(oIni.ReadInteger(sSection, 'Spaziatura', iSpacing), 0, 200);
        iDisplay := EnsureRange(oIni.ReadInteger(sSection, 'Schermo', iDisplay), 0, 16);
        dOpacity := EnsureRange(dIniToFloat(oIni.ReadString(sSection, 'Opacita', ''), dOpacity), 0.2, 1);
        bAnimations := oIni.ReadBool(sSection, 'Animazioni', bAnimations);
        bShowBalance := oIni.ReadBool(sSection, 'MostraSaldo', bShowBalance);
        bStayOnTop := oIni.ReadBool(sSection, 'SempreInPrimoPiano', bStayOnTop);
        bStartLocked := oIni.ReadBool(sSection, 'AvviaBloccato', bStartLocked);
        // un avviso accettato in una versione precedente va accettato di nuovo
        bCheckUpdates := oIni.ReadBool(sSection, 'ControllaAggiornamenti', bCheckUpdates);
        bDisclaimerAccepted := oIni.ReadBool(sSection, 'AvvisoAccettato', bDisclaimerAccepted) and
            (oIni.ReadInteger(sSection, 'AvvisoVersione', 0) >= DISCLAIMER_VERSION);
        sLanguage := LowerCase(Trim(oIni.ReadString(sSection, 'Lingua', sLanguage)));
        if not bIsSafeFileId(sLanguage) then
            sLanguage := DEF_LANGUAGE;

        sSection := 'Gioco';
        bGameSetupDone := oIni.ReadBool(sSection, 'ConfigurazioneFatta', bGameSetupDone);
        sGameFolder := Trim(oIni.ReadString(sSection, 'Cartella', sGameFolder));
        iTelemetryPort := EnsureRange(oIni.ReadInteger(sSection, 'Porta', iTelemetryPort), 1024, 65535);
        sTelemetryPassphrase := sUnprotectText(oIni.ReadString(sSection, 'Passphrase', ''));

        // NumeroMFD c'e' da questa versione: con 0 l'elenco e' vuoto per scelta (tutti gli MFD tolti)
        if oIni.SectionExists(MFD_SECTION + '1') or oIni.ValueExists('Generale', 'NumeroMFD') then
        begin
            aMfds := nil;
            iSection := 1;
            while (iSection <= MAX_MFDS) and oIni.SectionExists(MFD_SECTION + IntToStr(iSection)) do
            begin
                sSection := MFD_SECTION + IntToStr(iSection);
                iMfd := iAddMfd(SplitString(oIni.ReadString(sSection, 'Pagine', ''), ','),
                    eReadVisibility(sSection), oIni.ReadInteger(sSection, 'Larghezza', 0),
                    oIni.ReadInteger(sSection, 'Altezza', 0));
                if iMfd >= 0 then
                begin
                    aMfds[iMfd].iX := oIni.ReadInteger(sSection, 'X', 0);
                    aMfds[iMfd].iY := oIni.ReadInteger(sSection, 'Y', 0);
                    aMfds[iMfd].iPage := EnsureRange(oIni.ReadInteger(sSection, 'Pagina', 0), 0,
                        High(aMfds[iMfd].aPages));
                end;
                Inc(iSection);
            end;
        end
        else if oIni.SectionExists(OLD_WIDGET_SECTION + '1') then
        begin
            aMfds := nil;
            iSection := 1;
            while (iSection <= MAX_MFDS) and oIni.SectionExists(OLD_WIDGET_SECTION + IntToStr(iSection)) do
            begin
                sSection := OLD_WIDGET_SECTION + IntToStr(iSection);
                iAddMfd([oIni.ReadString(sSection, 'Tipo', '')], eReadVisibility(sSection));
                Inc(iSection);
            end;
        end;
        // senza le posizioni salvate il layout Personalizzato non ha senso
        if (eLayout = lmCustom) and (Length(aMfds) > 0) and not oIni.SectionExists(MFD_SECTION + '1') then
            eLayout := DefLayout;
    finally
        oIni.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TAppConfig.SaveToFile
//** Parametri di ingresso: sAFileName: string
//** Parametri di uscita: nessuno
//** Scopo: Salvare la configurazione nel file .ini (UTF-8).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: scrive in [Generale] anche NumeroMFD (quanti MFD ci sono,
//** 0 compreso); cancella tutte le sezioni [MFD.N] presenti (e le
//** [Widget.N] delle versioni precedenti) e le riscrive dall'elenco
//** attuale, poi scrive su disco con UpdateFile.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TAppConfig.SaveToFile(const sAFileName: string);
var
    oIni: TMemIniFile;
    oSections: TStringList;
    sSection: string;
    iMfd: Integer;
begin
    oIni := TMemIniFile.Create(sAFileName, TEncoding.UTF8);
    oSections := TStringList.Create;
    try
        sSection := 'Generale';
        oIni.WriteString(sSection, 'Layout', LayoutIniText[eLayout]);
        oIni.WriteString(sSection, 'Skin', sSkinId);
        oIni.WriteString(sSection, 'StileWidget', WidgetStyleIniText[eWidgetStyle]);
        oIni.WriteBool(sSection, 'SkinAutomatica', bAutoSkin);
        oIni.WriteInteger(sSection, 'Margine', iMargin);
        oIni.WriteInteger(sSection, 'Spaziatura', iSpacing);
        oIni.WriteInteger(sSection, 'Schermo', iDisplay);
        oIni.WriteString(sSection, 'Opacita', sFloatToIni(dOpacity));
        oIni.WriteBool(sSection, 'Animazioni', bAnimations);
        oIni.WriteBool(sSection, 'MostraSaldo', bShowBalance);
        oIni.WriteBool(sSection, 'SempreInPrimoPiano', bStayOnTop);
        oIni.WriteBool(sSection, 'AvviaBloccato', bStartLocked);
        oIni.WriteBool(sSection, 'ControllaAggiornamenti', bCheckUpdates);
        oIni.WriteBool(sSection, 'AvvisoAccettato', bDisclaimerAccepted);
        if bDisclaimerAccepted then
            oIni.WriteInteger(sSection, 'AvvisoVersione', DISCLAIMER_VERSION);
        oIni.WriteString(sSection, 'Lingua', sLanguage);
        oIni.WriteInteger(sSection, 'NumeroMFD', Length(aMfds));

        sSection := 'Gioco';
        oIni.WriteBool(sSection, 'ConfigurazioneFatta', bGameSetupDone);
        oIni.WriteString(sSection, 'Cartella', sGameFolder);
        oIni.WriteInteger(sSection, 'Porta', iTelemetryPort);
        oIni.WriteString(sSection, 'Passphrase', sProtectText(sTelemetryPassphrase));

        oIni.ReadSections(oSections);
        for sSection in oSections do
            if StartsText(MFD_SECTION, sSection) or StartsText(OLD_WIDGET_SECTION, sSection) then
                oIni.EraseSection(sSection);
        for iMfd := 0 to High(aMfds) do
        begin
            sSection := MFD_SECTION + IntToStr(iMfd + 1);
            oIni.WriteString(sSection, 'Pagine', string.Join(',', aMfds[iMfd].aPages));
            oIni.WriteString(sSection, 'Visibilita', VisibilityIniText[aMfds[iMfd].eVisibility]);
            oIni.WriteInteger(sSection, 'Larghezza', aMfds[iMfd].iW);
            oIni.WriteInteger(sSection, 'Altezza', aMfds[iMfd].iH);
            oIni.WriteInteger(sSection, 'X', aMfds[iMfd].iX);
            oIni.WriteInteger(sSection, 'Y', aMfds[iMfd].iY);
            oIni.WriteInteger(sSection, 'Pagina', aMfds[iMfd].iPage);
        end;
        oIni.UpdateFile;
    finally
        oSections.Free;
        oIni.Free;
    end;
end;

initialization
    rGIniFormat := TFormatSettings.Create;
    rGIniFormat.DecimalSeparator := '.';
    rGIniFormat.ThousandSeparator := #0;

end.
