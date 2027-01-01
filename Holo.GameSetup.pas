//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.GameSetup
//** Scopo: Ricerca di Star Citizen sul disco e attivazione della telemetria nel file user.cfg.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni "canale" del gioco (LIVE, PTU, EPTU, TECH-PREVIEW,
//** ...) e' una cartella con Bin64\StarCitizen.exe e, se l'utente l'ha
//** creato, il file user.cfg con le variabili di configurazione (CVar).
//** La telemetria si attiva con cinque righe in user.cfg:
//**     grpc.client.server.enabled = 1       avvia il server gRPC locale
//**     grpc.client.server.port = 2942       porta del server
//**     server.game.telemetry.enabled = 1    pubblica la telemetria
//**     server.game.telemetry.debug.displayinfo = 1
//**                                          aggiunge ai dati le statistiche di
//**                                          prestazioni e di rete (aggiornate
//**                                          una volta al secondo), mostrate
//**                                          dall'MFD Prestazioni
//**     server.game.telemetry.trigger.actions.enabled = 1
//**                                          permette ai programmi collegati di
//**                                          eseguire le azioni ammesse dal
//**                                          gioco (comandi dagli MFD, dalla
//**                                          PTU 5.0.205)
//** HoloTelemetry e' pensato per la versione 5 del gioco e successive: il
//** numero di versione si legge dalle informazioni di versione dell'exe
//** (non e' quello mostrato dal launcher) e i canali precedenti vengono
//** elencati come "non supportati" senza toccarli.
//** aFindGameChannels cerca i canali nei percorsi abituali di ogni disco
//** fisso e nella cartella scelta a mano dall'utente; rInspectChannel legge
//** versione e righe gia' presenti; ePatchUserCfg aggiunge solo le righe che
//** mancano (e, se richiesto, rimette a 1 quelle a 0), lasciando invariato il
//** resto del file, dopo averne salvato una copia (user.cfg.holotelemetry.bak,
//** creata una sola volta). Non aggiunge mai grpc.client.server.external:
//** il server resta raggiungibile solo dal PC stesso.
//** Se Windows non permette di scrivere nella cartella del gioco (es. sotto
//** Program Files) ePatchElevated NON avvia HoloTelemetry come
//** amministratore: l'exe sta in una cartella dell'utente e un programma
//** malevolo potrebbe mettergli accanto una DLL da far caricare con i
//** privilegi di amministratore. Avvia invece come amministratore solo
//** cmd.exe e icacls.exe della cartella di sistema, che salvano la copia di
//** user.cfg, creano il file se manca e danno al solo utente attuale il
//** permesso di modificarlo; poi la modifica la fa HoloTelemetry come utente
//** normale (ePatchUserCfg). Il permesso riguarda solo user.cfg, non il resto
//** della cartella del gioco.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.GameSetup;

interface

uses
    System.SysUtils, System.Classes;

const
    GAME_EXE_NAME = 'StarCitizen.exe';
    /// prima versione del gioco con la telemetria supportata
    MIN_GAME_MAJOR = 5;
    USER_CFG_NAME = 'user.cfg';
    USER_CFG_BACKUP = 'user.cfg.holotelemetry.bak';

type
    /// Righe di user.cfg necessarie alla telemetria (ckTelemetryDebug: dati delle prestazioni;
    /// ckTriggerActions: comandi dagli MFD).
    TCfgKey = (ckServerEnabled, ckServerPort, ckTelemetryEnabled, ckTelemetryDebug, ckTriggerActions);
    /// Stato di una riga: assente, presente ma disattivata (0 o porta non valida), corretta.
    TCfgLineState = (clMissing, clDisabled, clOk);
    /// Esito della modifica di user.cfg.
    TPatchResult = (prNothing, prPatched, prAccessDenied, prError);

    /// Un canale del gioco trovato sul disco.
    TGameChannel = record
        sName: string;          // nome della cartella (LIVE, PTU, ...)
        sFolder: string;        // cartella del canale (senza separatore finale)
        sVersion: string;       // versione dell'exe, es. 5.0.202.205 ('' se non leggibile)
        iMajor: Integer;
        bSupported: Boolean;    // versione >= MIN_GAME_MAJOR
        bCfgExists: Boolean;
        aLines: array[TCfgKey] of TCfgLineState;
        iPort: Integer;         // porta letta da user.cfg (TLM_DEFAULT_PORT se assente o non valida)
        bExternal: Boolean;     // grpc.client.server.external attivo (server aperto alla rete locale)
        /// True se manca almeno una riga o ce n'e' una disattivata.
        function bNeedsChanges: Boolean;
        /// True se almeno una riga e' presente ma disattivata.
        function bHasDisabled: Boolean;
        /// Elenco leggibile delle righe da aggiungere o correggere (una per riga).
        function sChangesText: string;
    end;

const
    CFG_KEYS: array[TCfgKey] of string = ('grpc.client.server.enabled', 'grpc.client.server.port',
        'server.game.telemetry.enabled', 'server.game.telemetry.debug.displayinfo',
        'server.game.telemetry.trigger.actions.enabled');

/// Canali del gioco trovati nei percorsi abituali e nella cartella sACustomFolder (se non vuota).
function aFindGameChannels(const sACustomFolder: string): TArray<TGameChannel>;
/// Canali della sola cartella sAFolder (la cartella stessa se contiene Bin64\StarCitizen.exe, altrimenti
/// le sue sottocartelle e quelle di sAFolder\StarCitizen che lo contengono), senza cercare negli altri dischi.
function aChannelsInFolder(const sAFolder: string): TArray<TGameChannel>;
/// Versione e stato di user.cfg di un canale (cartella che contiene Bin64\StarCitizen.exe).
function rInspectChannel(const sAFolder: string): TGameChannel;
/// Aggiunge a user.cfg le righe mancanti (e rimette a 1 quelle disattivate se bAFixDisabled).
function ePatchUserCfg(const sAFolder: string; bAFixDisabled: Boolean; out sAError: string): TPatchResult;
/// Come ePatchUserCfg, dopo aver dato all'utente il permesso di modificare user.cfg (richiesta UAC).
function ePatchElevated(const sAFolder: string; bAFixDisabled: Boolean; out sAError: string): TPatchResult;
/// True se StarCitizen.exe e' in esecuzione.
function bIsGameRunning: Boolean;

implementation

uses
    Winapi.Windows, Winapi.ShellAPI, Winapi.TlHelp32, System.IOUtils, System.StrUtils,
    Holo.Telemetry;

const
    /// sottocartelle (relative alla radice di ogni disco fisso) in cui si cerca il gioco
    SEARCH_FOLDERS: array[0..3] of string = (
        'Program Files\Roberts Space Industries\StarCitizen',
        'Roberts Space Industries\StarCitizen',
        'Games\Roberts Space Industries\StarCitizen',
        'StarCitizen');
    EXTERNAL_KEY = 'grpc.client.server.external';
    /// attesa massima dei comandi avviati come amministratore (ms)
    ELEVATED_TIMEOUT_MS = 60000;

/// SID dell'utente in forma testuale (S-1-5-21-...); la stringa va liberata con LocalFree.
function HoloConvertSidToStringSid(pASid: PSID; out pAText: PWideChar): BOOL; stdcall;
    external advapi32 name 'ConvertSidToStringSidW';

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sExePath
//** Parametri di ingresso: sAFolder: string
//** Parametri di uscita: Result: string
//** Scopo: Percorso di Bin64\StarCitizen.exe in una cartella di canale.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sExePath(const sAFolder: string): string;
begin
    Result := IncludeTrailingPathDelimiter(sAFolder) + 'Bin64' + PathDelim + GAME_EXE_NAME;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bIsTrueValue
//** Parametri di ingresso: sAValue: string
//** Parametri di uscita: Result: Boolean
//** Scopo: Interpretare il valore di una CVar booleana (1, true, yes, on).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function bIsTrueValue(const sAValue: string): Boolean;
begin
    Result := MatchText(sAValue, ['1', 'true', 'yes', 'on']);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bParseCfgLine
//** Parametri di ingresso: sALine: string
//** Parametri di uscita: sAKey, sAValue: string; Result: Boolean
//** Scopo: Separare una riga di user.cfg in nome della variabile e valore.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: accetta sia "nome = valore" sia "nome valore"; le righe
//** vuote e i commenti (; -- // #) restituiscono False. Il nome viene reso
//** minuscolo e con i trattini sostituiti dai punti, perche' il gioco accetta
//** entrambe le forme (grpc-client-server-port = grpc.client.server.port);
//** del valore si tiene solo la prima parola.
//***********************************************************************************************************
//***********************************************************************************************************
function bParseCfgLine(const sALine: string; out sAKey, sAValue: string): Boolean;
var
    sText: string;
    iSeparator: Integer;
begin
    sAKey := '';
    sAValue := '';
    sText := Trim(sALine);
    if (sText = '') or StartsText(';', sText) or StartsText('--', sText) or StartsText('//', sText) or
        StartsText('#', sText) then
        Exit(False);
    iSeparator := Pos('=', sText);
    if iSeparator = 0 then
    begin
        iSeparator := Pos(' ', sText);
        if iSeparator = 0 then
            iSeparator := Pos(#9, sText);
    end;
    if iSeparator > 0 then
    begin
        sAKey := Trim(Copy(sText, 1, iSeparator - 1));
        sAValue := Trim(Copy(sText, iSeparator + 1, MaxInt));
    end
    else
        sAKey := sText;
    iSeparator := Pos(' ', sAValue);
    if iSeparator > 0 then
        sAValue := Copy(sAValue, 1, iSeparator - 1);
    sAKey := LowerCase(StringReplace(sAKey, '-', '.', [rfReplaceAll]));
    Result := sAKey <> '';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bReadFileVersion
//** Parametri di ingresso: sAFileName: string
//** Parametri di uscita: iAMajor, iAMinor, iARelease, iABuild: Integer; Result: Boolean
//** Scopo: Leggere la versione (FileVersion) dalle informazioni di versione di un exe.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco VS_FIXEDFILEINFO ("\") con le API di
//** version.dll; False se l'exe non ha informazioni di versione.
//***********************************************************************************************************
//***********************************************************************************************************
function bReadFileVersion(const sAFileName: string; out iAMajor, iAMinor, iARelease, iABuild: Integer): Boolean;
var
    iHandle, iSize: DWORD;
    iInfoSize: UINT;
    aBuffer: TBytes;
    pInfo: PVSFixedFileInfo;
begin
    Result := False;
    iAMajor := 0;
    iAMinor := 0;
    iARelease := 0;
    iABuild := 0;
    iHandle := 0;
    iSize := GetFileVersionInfoSize(PChar(sAFileName), iHandle);
    if iSize = 0 then
        Exit;
    SetLength(aBuffer, iSize);
    if not GetFileVersionInfo(PChar(sAFileName), 0, iSize, @aBuffer[0]) then
        Exit;
    pInfo := nil;
    iInfoSize := 0;
    if not VerQueryValue(@aBuffer[0], '\', Pointer(pInfo), iInfoSize) or (pInfo = nil) then
        Exit;
    iAMajor := HiWord(pInfo^.dwFileVersionMS);
    iAMinor := LoWord(pInfo^.dwFileVersionMS);
    iARelease := HiWord(pInfo^.dwFileVersionLS);
    iABuild := LoWord(pInfo^.dwFileVersionLS);
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: rInspectChannel
//** Parametri di ingresso: sAFolder: string
//** Parametri di uscita: Result: TGameChannel
//** Scopo: Leggere versione del gioco e stato delle righe della telemetria in user.cfg.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: se una variabile compare piu' volte vale l'ultima, come
//** nel gioco. Le variabili booleane (server, telemetria, dati delle
//** prestazioni) sono attive con 1 / true. La porta e' valida tra 1024 e
//** 65535 (limiti del gioco). Un user.cfg che non si riesce a leggere
//** viene trattato come assente.
//***********************************************************************************************************
//***********************************************************************************************************
function rInspectChannel(const sAFolder: string): TGameChannel;
var
    oLines: TStringList;
    sCfgFile, sKey, sValue: string;
    iLine, iMinor, iRelease, iBuild, iPort: Integer;
    eKey: TCfgKey;
begin
    Result := Default(TGameChannel);
    Result.sFolder := ExcludeTrailingPathDelimiter(sAFolder);
    Result.sName := ExtractFileName(Result.sFolder);
    Result.iPort := TLM_DEFAULT_PORT;
    if bReadFileVersion(sExePath(Result.sFolder), Result.iMajor, iMinor, iRelease, iBuild) then
        Result.sVersion := Format('%d.%d.%d.%d', [Result.iMajor, iMinor, iRelease, iBuild]);
    Result.bSupported := Result.iMajor >= MIN_GAME_MAJOR;
    for eKey := Low(TCfgKey) to High(TCfgKey) do
        Result.aLines[eKey] := clMissing;

    sCfgFile := IncludeTrailingPathDelimiter(Result.sFolder) + USER_CFG_NAME;
    if not FileExists(sCfgFile) then
        Exit;
    oLines := TStringList.Create;
    try
        try
            oLines.LoadFromFile(sCfgFile);
        except
            on Exception do
                Exit;
        end;
        Result.bCfgExists := True;
        for iLine := 0 to oLines.Count - 1 do
        begin
            if not bParseCfgLine(oLines[iLine], sKey, sValue) then
                Continue;
            if sKey = EXTERNAL_KEY then
                Result.bExternal := bIsTrueValue(sValue)
            else if sKey = CFG_KEYS[ckServerPort] then
            begin
                if TryStrToInt(sValue, iPort) and (iPort >= 1024) and (iPort <= 65535) then
                begin
                    Result.aLines[ckServerPort] := clOk;
                    Result.iPort := iPort;
                end
                else
                begin
                    Result.aLines[ckServerPort] := clDisabled;
                    Result.iPort := TLM_DEFAULT_PORT;
                end;
            end
            else
                for eKey in [ckServerEnabled, ckTelemetryEnabled, ckTelemetryDebug, ckTriggerActions] do
                    if sKey = CFG_KEYS[eKey] then
                        if bIsTrueValue(sValue) then
                            Result.aLines[eKey] := clOk
                        else
                            Result.aLines[eKey] := clDisabled;
        end;
    finally
        oLines.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: aFindGameChannels
//** Parametri di ingresso: sACustomFolder: string
//** Parametri di uscita: Result: TArray<TGameChannel>
//** Scopo: Cercare i canali del gioco installati.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: la cartella scelta a mano puo' essere un canale (contiene
//** Bin64\StarCitizen.exe), la cartella StarCitizen che contiene i canali o
//** la cartella Roberts Space Industries sopra di essa. Poi, per ogni disco
//** fisso, prova i percorsi di SEARCH_FOLDERS. Ogni cartella compare una sola
//** volta; i canali sono in ordine alfabetico.
//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: aChannelsInFolder
//** Parametri di ingresso: sAFolder: string
//** Parametri di uscita: Result: TArray<TGameChannel>
//** Scopo: Canali del gioco nella sola cartella sAFolder, con lo stato di user.cfg.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: se sAFolder contiene Bin64\StarCitizen.exe e' un canale;
//** altrimenti si guardano le sue sottocartelle e quelle di
//** sAFolder\StarCitizen (es. LIVE, PTU). Cartella assente o illeggibile =
//** nessun canale.
//***********************************************************************************************************
//***********************************************************************************************************
function aChannelsInFolder(const sAFolder: string): TArray<TGameChannel>;
var
    oFolders: TStringList;
    aBases: TArray<string>;
    sBase, sSubFolder: string;
    iFolder: Integer;
begin
    Result := nil;
    if (sAFolder = '') or not DirectoryExists(sAFolder) then
        Exit;
    aBases := [sAFolder, IncludeTrailingPathDelimiter(sAFolder) + 'StarCitizen'];
    oFolders := TStringList.Create;
    try
        oFolders.Sorted := True;
        oFolders.Duplicates := dupIgnore;
        oFolders.CaseSensitive := False;
        if FileExists(sExePath(sAFolder)) then
            oFolders.Add(ExcludeTrailingPathDelimiter(sAFolder))
        else
            for sBase in aBases do
            begin
                if not DirectoryExists(sBase) then
                    Continue;
                try
                    for sSubFolder in TDirectory.GetDirectories(sBase) do
                        if FileExists(sExePath(sSubFolder)) then
                            oFolders.Add(ExcludeTrailingPathDelimiter(sSubFolder));
                except
                    on Exception do
                        ;   // cartella non leggibile: si ignora
                end;
            end;
        SetLength(Result, oFolders.Count);
        for iFolder := 0 to oFolders.Count - 1 do
            Result[iFolder] := rInspectChannel(oFolders[iFolder]);
    finally
        oFolders.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
function aFindGameChannels(const sACustomFolder: string): TArray<TGameChannel>;
var
    oFolders: TStringList;
    iDrives: DWORD;
    iDrive, iFolder: Integer;
    sRoot: string;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: AddBase
    //** Parametri di ingresso: sABase: string
    //** Parametri di uscita: nessuno
    //** Scopo: Aggiungere all'elenco la cartella sABase se e' un canale, altrimenti le sue
    //**        sottocartelle che sono canali.
    //** Data Ultima Modifica: 27/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure AddBase(const sABase: string);
    var
        sSubFolder: string;
    begin
        if (sABase = '') or not DirectoryExists(sABase) then
            Exit;
        if FileExists(sExePath(sABase)) then
        begin
            oFolders.Add(ExcludeTrailingPathDelimiter(sABase));
            Exit;
        end;
        try
            for sSubFolder in TDirectory.GetDirectories(sABase) do
                if FileExists(sExePath(sSubFolder)) then
                    oFolders.Add(ExcludeTrailingPathDelimiter(sSubFolder));
        except
            on Exception do
                ;   // cartella non leggibile: si ignora
        end;
    end;

begin
    oFolders := TStringList.Create;
    try
        oFolders.Sorted := True;
        oFolders.Duplicates := dupIgnore;
        oFolders.CaseSensitive := False;

        if sACustomFolder <> '' then
        begin
            AddBase(sACustomFolder);
            AddBase(IncludeTrailingPathDelimiter(sACustomFolder) + 'StarCitizen');
        end;

        iDrives := GetLogicalDrives;
        for iDrive := 0 to 25 do
        begin
            if (iDrives and (DWORD(1) shl iDrive)) = 0 then
                Continue;
            sRoot := Char(Ord('A') + iDrive) + ':\';
            if GetDriveType(PChar(sRoot)) <> DRIVE_FIXED then
                Continue;
            for iFolder := Low(SEARCH_FOLDERS) to High(SEARCH_FOLDERS) do
                AddBase(sRoot + SEARCH_FOLDERS[iFolder]);
        end;

        SetLength(Result, oFolders.Count);
        for iFolder := 0 to oFolders.Count - 1 do
            Result[iFolder] := rInspectChannel(oFolders[iFolder]);
    finally
        oFolders.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sCfgLine
//** Parametri di ingresso: eAKey: TCfgKey; iAPort: Integer
//** Parametri di uscita: Result: string
//** Scopo: Riga di user.cfg da scrivere per una variabile della telemetria.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sCfgLine(eAKey: TCfgKey; iAPort: Integer): string;
begin
    if eAKey = ckServerPort then
        Result := CFG_KEYS[eAKey] + ' = ' + IntToStr(iAPort)
    else
        Result := CFG_KEYS[eAKey] + ' = 1';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: ePatchUserCfg
//** Parametri di ingresso: sAFolder: string; bAFixDisabled: Boolean
//** Parametri di uscita: sAError: string; Result: TPatchResult
//** Scopo: Aggiungere a user.cfg le righe che attivano la telemetria.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento:
//**   1. controlla che la cartella sia un canale supportato (versione >= 5);
//**   2. con bAFixDisabled riscrive le righe presenti ma disattivate (tutte le
//**      volte che compaiono), poi aggiunge in fondo quelle mancanti;
//**   3. se non c'e' nulla da cambiare restituisce prNothing senza scrivere;
//**   4. prima di scrivere copia l'originale in user.cfg.holotelemetry.bak
//**      (solo la prima volta, cosi' resta la versione dell'utente);
//**   5. salva in UTF-8 senza BOM.
//** Un errore di accesso (cartella protetta, file in uso o di sola lettura)
//** restituisce prAccessDenied, gli altri errori prError con il messaggio.
//***********************************************************************************************************
//***********************************************************************************************************
function ePatchUserCfg(const sAFolder: string; bAFixDisabled: Boolean; out sAError: string): TPatchResult;
var
    rChannel: TGameChannel;
    oLines: TStringList;
    sCfgFile, sBackupFile, sKey, sValue: string;
    iLine: Integer;
    eKey: TCfgKey;
    bChanged: Boolean;
begin
    sAError := '';
    if not FileExists(sExePath(sAFolder)) then
    begin
        sAError := 'nella cartella non c''e'' Bin64\' + GAME_EXE_NAME;
        Exit(prError);
    end;
    rChannel := rInspectChannel(sAFolder);
    if not rChannel.bSupported then
    begin
        sAError := 'versione del gioco non supportata (serve la ' + IntToStr(MIN_GAME_MAJOR) + ' o successiva)';
        Exit(prError);
    end;
    sCfgFile := IncludeTrailingPathDelimiter(rChannel.sFolder) + USER_CFG_NAME;
    sBackupFile := IncludeTrailingPathDelimiter(rChannel.sFolder) + USER_CFG_BACKUP;
    oLines := TStringList.Create;
    try
        try
            if FileExists(sCfgFile) then
                oLines.LoadFromFile(sCfgFile);
            bChanged := False;
            if bAFixDisabled then
                for iLine := 0 to oLines.Count - 1 do
                    if bParseCfgLine(oLines[iLine], sKey, sValue) then
                        for eKey := Low(TCfgKey) to High(TCfgKey) do
                            if (sKey = CFG_KEYS[eKey]) and (rChannel.aLines[eKey] = clDisabled) then
                            begin
                                oLines[iLine] := sCfgLine(eKey, rChannel.iPort);
                                bChanged := True;
                            end;
            for eKey := Low(TCfgKey) to High(TCfgKey) do
                if rChannel.aLines[eKey] = clMissing then
                begin
                    oLines.Add(sCfgLine(eKey, rChannel.iPort));
                    bChanged := True;
                end;
            if not bChanged then
                Exit(prNothing);
            if FileExists(sCfgFile) and not FileExists(sBackupFile) then
                TFile.Copy(sCfgFile, sBackupFile);
            oLines.WriteBOM := False;
            oLines.SaveToFile(sCfgFile, TEncoding.UTF8);
            Result := prPatched;
        except
            on oError: EFCreateError do
            begin
                sAError := oError.Message;
                Result := prAccessDenied;
            end;
            on oError: EFOpenError do
            begin
                sAError := oError.Message;
                Result := prAccessDenied;
            end;
            on oError: EInOutError do
            begin
                sAError := oError.Message;
                Result := prAccessDenied;
            end;
            on oError: Exception do
            begin
                sAError := oError.Message;
                Result := prError;
            end;
        end;
    finally
        oLines.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sCurrentUserSid
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: SID dell'utente che esegue HoloTelemetry (S-1-5-21-...), '' se non leggibile.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: lo legge dal token del processo prima della richiesta
//** UAC: se l'utente conferma con le credenziali di un altro amministratore,
//** il permesso va comunque all'utente che usa HoloTelemetry.
//***********************************************************************************************************
//***********************************************************************************************************
function sCurrentUserSid: string;
var
    hToken: THandle;
    aBuffer: array[0..511] of Byte;
    iSize: DWORD;
    pText: PWideChar;
begin
    Result := '';
    if not OpenProcessToken(GetCurrentProcess, TOKEN_QUERY, hToken) then
        Exit;
    try
        if GetTokenInformation(hToken, TokenUser, @aBuffer[0], SizeOf(aBuffer), iSize) and
            HoloConvertSidToStringSid(PTokenUser(@aBuffer[0])^.User.Sid, pText) then
        begin
            Result := pText;
            LocalFree(HLOCAL(pText));
        end;
    finally
        CloseHandle(hToken);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sSystemFolder
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Cartella di sistema di Windows (es. C:\Windows\System32), con il separatore finale.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sSystemFolder: string;
var
    aBuffer: array[0..MAX_PATH] of Char;
    iLength: UINT;
begin
    iLength := GetSystemDirectory(aBuffer, Length(aBuffer));
    if (iLength = 0) or (iLength >= UINT(Length(aBuffer))) then
        Exit('');
    SetString(Result, aBuffer, iLength);
    Result := IncludeTrailingPathDelimiter(Result);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: ePatchElevated
//** Parametri di ingresso: sAFolder: string; bAFixDisabled: Boolean
//** Parametri di uscita: sAError: string; Result: TPatchResult
//** Scopo: Dare all'utente il permesso di modificare user.cfg (con la conferma UAC) e poi modificarlo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: avvia come amministratore ("runas", Windows chiede
//** conferma) il cmd.exe della cartella di sistema con un'unica riga:
//**   1. se user.cfg c'e' e la copia no, salva la copia (USER_CFG_BACKUP);
//**   2. crea user.cfg vuoto se manca ("type nul >>" non cambia un file
//**      esistente) e, se ancora manca, salva come copia il file vuoto;
//**   3. icacls.exe da' all'utente attuale (per SID) il permesso di
//**      modifica (M) sul solo user.cfg.
//** Il codice di uscita e' quello di icacls (0 = riuscito). Poi chiama
//** ePatchUserCfg come utente normale.
//** Sicurezza: come amministratore girano solo programmi di sistema, non
//** l'exe di HoloTelemetry; i percorsi sono tra virgolette e quelli con % o
//** " vengono rifiutati, perche' cmd.exe sostituirebbe le variabili %NOME%
//** anche tra virgolette (la cartella va allora modificata a mano).
//***********************************************************************************************************
//***********************************************************************************************************
function ePatchElevated(const sAFolder: string; bAFixDisabled: Boolean; out sAError: string): TPatchResult;
var
    rExecInfo: TShellExecuteInfo;
    sFolder, sCfgFile, sBackupFile, sSystem, sSid, sParams: string;
    iExitCode: DWORD;
begin
    sAError := '';
    sFolder := ExcludeTrailingPathDelimiter(sAFolder);
    if not FileExists(sExePath(sFolder)) then
    begin
        sAError := 'nella cartella non c''e'' Bin64\' + GAME_EXE_NAME;
        Exit(prError);
    end;
    if (Pos('%', sFolder) > 0) or (Pos('"', sFolder) > 0) then
    begin
        sAError := 'il percorso della cartella contiene % o ": modifica user.cfg a mano';
        Exit(prError);
    end;
    sSid := sCurrentUserSid;
    sSystem := sSystemFolder;
    if (sSid = '') or (sSystem = '') then
    begin
        sAError := 'impossibile leggere l''utente o la cartella di sistema';
        Exit(prError);
    end;
    sCfgFile := sFolder + PathDelim + USER_CFG_NAME;
    sBackupFile := sFolder + PathDelim + USER_CFG_BACKUP;
    sParams := '/d /v:off /c (if not exist "' + sBackupFile + '" if exist "' + sCfgFile + '" copy /y "' +
        sCfgFile + '" "' + sBackupFile + '" >nul) & type nul >> "' + sCfgFile + '" & (if not exist "' +
        sBackupFile + '" copy /y "' + sCfgFile + '" "' + sBackupFile + '" >nul) & "' + sSystem +
        'icacls.exe" "' + sCfgFile + '" /grant "*' + sSid + ':(M)" >nul';

    FillChar(rExecInfo, SizeOf(rExecInfo), 0);
    rExecInfo.cbSize := SizeOf(rExecInfo);
    rExecInfo.fMask := SEE_MASK_NOCLOSEPROCESS;
    rExecInfo.lpVerb := 'runas';
    rExecInfo.lpFile := PChar(sSystem + 'cmd.exe');
    rExecInfo.lpParameters := PChar(sParams);
    rExecInfo.nShow := SW_HIDE;
    if not ShellExecuteEx(@rExecInfo) then
    begin
        if GetLastError = ERROR_CANCELLED then
            sAError := 'richiesta di amministratore annullata'
        else
            sAError := SysErrorMessage(GetLastError);
        Exit(prAccessDenied);
    end;
    try
        if WaitForSingleObject(rExecInfo.hProcess, ELEVATED_TIMEOUT_MS) <> WAIT_OBJECT_0 then
        begin
            sAError := 'il comando come amministratore non ha risposto';
            Exit(prError);
        end;
        iExitCode := 1;
        GetExitCodeProcess(rExecInfo.hProcess, iExitCode);
    finally
        CloseHandle(rExecInfo.hProcess);
    end;
    if iExitCode <> 0 then
    begin
        sAError := Format('impossibile dare il permesso su user.cfg (codice %d)', [iExitCode]);
        Exit(prAccessDenied);
    end;
    Result := ePatchUserCfg(sFolder, bAFixDisabled, sAError);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bIsGameRunning
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Verificare se Star Citizen e' in esecuzione.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: scorre l'elenco dei processi (Toolhelp32) cercando
//** StarCitizen.exe, senza aprirli ne' leggerne la memoria.
//***********************************************************************************************************
//***********************************************************************************************************
function bIsGameRunning: Boolean;
var
    hSnapshot: THandle;
    rEntry: TProcessEntry32;
begin
    Result := False;
    hSnapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if hSnapshot = INVALID_HANDLE_VALUE then
        Exit;
    try
        rEntry.dwSize := SizeOf(rEntry);
        if Process32First(hSnapshot, rEntry) then
            repeat
                if SameText(string(rEntry.szExeFile), GAME_EXE_NAME) then
                    Exit(True);
            until not Process32Next(hSnapshot, rEntry);
    finally
        CloseHandle(hSnapshot);
    end;
end;

//** TGameChannel *******************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGameChannel.bNeedsChanges
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se in user.cfg manca una riga della telemetria o ce n'e' una disattivata.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TGameChannel.bNeedsChanges: Boolean;
var
    eKey: TCfgKey;
begin
    for eKey := Low(TCfgKey) to High(TCfgKey) do
        if aLines[eKey] <> clOk then
            Exit(True);
    Result := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGameChannel.bHasDisabled
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se in user.cfg c'e' una riga della telemetria presente ma disattivata.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TGameChannel.bHasDisabled: Boolean;
var
    eKey: TCfgKey;
begin
    for eKey := Low(TCfgKey) to High(TCfgKey) do
        if aLines[eKey] = clDisabled then
            Exit(True);
    Result := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGameChannel.sChangesText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Elenco delle righe da aggiungere o correggere, da mostrare all'utente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: una riga per variabile, con la riga che verra' scritta e
//** "(manca)" oppure "(disattivata)".
//***********************************************************************************************************
//***********************************************************************************************************
function TGameChannel.sChangesText: string;
var
    eKey: TCfgKey;
begin
    Result := '';
    for eKey := Low(TCfgKey) to High(TCfgKey) do
        case aLines[eKey] of
            clMissing:
                Result := Result + '   ' + sCfgLine(eKey, iPort) + '   (manca)' + sLineBreak;
            clDisabled:
                Result := Result + '   ' + sCfgLine(eKey, iPort) + '   (disattivata)' + sLineBreak;
        end;
    Result := TrimRight(Result);
end;

end.
