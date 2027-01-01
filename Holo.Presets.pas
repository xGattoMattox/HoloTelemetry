//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Presets
//** Scopo: Preset incorporati degli MFD per il monitor Corsair Xeneon Edge (32:9): elenco, nomi e costruzione
//**        dell'elenco degli MFD sullo schermo dell'Xeneon.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni preset e' una fila di colonne che riempie tutto lo
//** schermo dell'Xeneon (regola: i preset occupano sempre tutto lo spazio
//** disponibile), descritta nella geometria di riferimento PRESET_REF_W x
//** PRESET_REF_H (2560 x 720, la risoluzione dell'Xeneon Edge). Una colonna e':
//**   - un MFD quadrato alto quanto lo schermo, con una o piu' pagine (piu'
//**     pagine = MFD multiplo);
//**   - un MFD rettangolare (formato doppio: due widget affiancati);
//**   - una pila di MFD piccoli uno sopra l'altro, alti ciascuno una parte
//**     uguale dello schermo.
//** Le larghezze di riferimento delle colonne sommano PRESET_REF_W; sullo
//** schermo vero si scalano sulla sua larghezza e altezza (Bounds dello
//** schermo, coordinate di Windows come le X/Y degli MFD), con gli
//** arrotondamenti che fanno coincidere bordo con bordo: nessuno spazio fra
//** gli MFD e nessun margine. Lo schermo dell'Xeneon si riconosce dal
//** formato: rapporto larghezza / altezza fra PRESET_ASPECT_MIN e
//** PRESET_ASPECT_MAX (vale anche con il ridimensionamento di Windows); se
//** ce ne sono piu' d'uno si prende il piu' largo. Gli MFD dei preset sono
//** sempre visibili (lo schermo resta pieno) e il layout e' Personalizzato.
//** Nel Setup i preset compaiono in testa all'elenco delle configurazioni
//** salvate, con il nome "[PRESET] [XENEON] " e la descrizione. Il preset
//** caricato e salvato resta nella configurazione (TAppConfig.sActiveSet =
//** "preset:" e PRESET_IDS): il Setup lo mostra scelto e all'avvio
//** bRefitPreset ricalcola posizioni e dimensioni sullo schermo dell'Xeneon
//** com'e' in quel momento (schermo spostato, ridimensionamento cambiato).
//** I preset compaiono nel Setup solo se un Xeneon Edge e' collegato
//** (bXeneonConnected: il nome scritto nel monitor, letto dall'EDID, e uno
//** schermo 32:9) e l'utente, alla domanda dell'avvio, li ha voluti
//** (TAppConfig.eXeneonPresets).
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Presets;

interface

uses
    System.SysUtils, System.Types,
    Holo.Config;

const
    /// prefisso dei preset dell'Xeneon nell'elenco delle configurazioni del Setup
    PRESET_XENEON_PREFIX = '[PRESET] [XENEON] ';
    /// prefisso del preset attivo nella configurazione (TAppConfig.sActiveSet: "preset:<id>")
    PRESET_ACTIVE_PREFIX = 'preset:';

/// True se al PC e' collegato e acceso un Corsair Xeneon Edge (nome del monitor e formato 32:9).
function bXeneonConnected: Boolean;
/// Numero dei preset incorporati.
function iPresetCount: Integer;
/// Nome del preset iAIndex nell'elenco del Setup (prefisso e descrizione nella lingua corrente).
function sPresetCaption(iAIndex: Integer): string;
/// Descrizione breve del preset iAIndex (senza prefisso), per il nome della configurazione.
function sPresetName(iAIndex: Integer): string;
/// Elenco degli MFD del preset iAIndex sullo schermo dell'Xeneon; False (e sAError) se lo schermo non c'e'.
function bBuildPreset(iAIndex: Integer; out aAMfds: TArray<TMfdEntry>; out sAError: string): Boolean;
/// Valore di TAppConfig.sActiveSet per il preset iAIndex ("preset:<id>", indipendente dalla lingua).
function sPresetActiveSet(iAIndex: Integer): string;
/// Preset indicato da un valore di TAppConfig.sActiveSet, oppure -1 se non e' un preset.
function iPresetOfActiveSet(const sAActiveSet: string): Integer;
/// Riporta posizioni e dimensioni degli MFD di aAMfds a quelle del preset attivo sullo schermo dell'Xeneon,
/// se l'elenco e' ancora quello del preset; True se le ha cambiate.
function bRefitPreset(const sAActiveSet: string; var aAMfds: TArray<TMfdEntry>): Boolean;

implementation

uses
    Winapi.Windows, System.Math, System.Win.Registry, FMX.Forms, Holo.Lang;

type
    /// Tipo di colonna di un preset.
    TPresetColumnKind = (pcSquare, pcDouble, pcStack);

    /// Colonna di un preset: larghezza di riferimento e widget (separati da virgole).
    TPresetColumn = record
        eKind: TPresetColumnKind;
        iRefWidth: Integer;
        sPages: string;     // pcSquare: pagine dell'MFD; pcDouble: i due widget; pcStack: un widget per MFD
    end;

    /// Preset: colonne (al massimo 4); la descrizione e' in sPresetName, nello stesso ordine.
    TPreset = record
        iColumns: Integer;
        aColumns: array[0..3] of TPresetColumn;
    end;

const
    /// geometria di riferimento dei preset: lo schermo dell'Xeneon Edge
    PRESET_REF_W = 2560;
    PRESET_REF_H = 720;
    /// formato degli schermi riconosciuti come Xeneon (32:9 = 3,56)
    PRESET_ASPECT_MIN = 3.2;
    PRESET_ASPECT_MAX = 3.9;
    /// identificativi dei preset nella configurazione (stesso ordine di PRESETS, non cambiano con la lingua)
    PRESET_IDS: array[0..7] of string = ('xeneon.fps', 'xeneon.nave', 'xeneon.combattimento', 'xeneon.viaggio',
        'xeneon.atterraggio', 'xeneon.ingegneria', 'xeneon.video', 'xeneon.essenziale');

    /// i preset: 3 quadrati grandi e una pila di 2 piccoli (widget da guardare a colpo d'occhio nei
    /// piccoli, quelli con molto testo e quelli da toccare nei grandi), oppure quadrati e rettangolari.
    /// FPS e NAVE sono i preset generali, con gli MFD piu' utili a piedi e in nave: FPS e' quadrato,
    /// rettangolare, quadrato (1 - 2 - 1); NAVE tre quadrati e una pila di due piccoli (1 - 1 - 1 - 2),
    /// con piu' pagine negli MFD quadrati
    PRESETS: array[0..7] of TPreset = (
        (iColumns: 3; aColumns: (
            (eKind: pcSquare; iRefWidth: 640; sPages: 'pil.vitali,pil.mascotte'),
            (eKind: pcDouble; iRefWidth: 1280; sPages: 'pil.contratto,pil.eventi'),
            (eKind: pcSquare; iRefWidth: 640; sPages: 'pil.ambiente,pil.prestazioni'),
            (eKind: pcSquare; iRefWidth: 0; sPages: ''))),
        (iColumns: 4; aColumns: (
            (eKind: pcSquare; iRefWidth: 731; sPages: 'nave.stato,nave.difese'),
            (eKind: pcSquare; iRefWidth: 731; sPages: 'volo.strumenti,volo.quantico,volo.atterraggio'),
            (eKind: pcSquare; iRefWidth: 732;
                sPages: 'volo.assistenze,nave.armi,nave.energia,nave.diagnostica'),
            (eKind: pcStack; iRefWidth: 366; sPages: 'nave.spie,pil.mascotte'))),
        (iColumns: 4; aColumns: (
            (eKind: pcSquare; iRefWidth: 731; sPages: 'nave.stato'),
            (eKind: pcSquare; iRefWidth: 731; sPages: 'volo.strumenti'),
            (eKind: pcSquare; iRefWidth: 732; sPages: 'volo.assistenze'),
            (eKind: pcStack; iRefWidth: 366; sPages: 'nave.armi,nave.spie'))),
        (iColumns: 4; aColumns: (
            (eKind: pcSquare; iRefWidth: 731; sPages: 'volo.quantico'),
            (eKind: pcSquare; iRefWidth: 731; sPages: 'pil.contratto'),
            (eKind: pcSquare; iRefWidth: 732; sPages: 'nave.stato'),
            (eKind: pcStack; iRefWidth: 366; sPages: 'volo.strumenti,nave.spie'))),
        (iColumns: 4; aColumns: (
            (eKind: pcSquare; iRefWidth: 731; sPages: 'volo.atterraggio'),
            (eKind: pcSquare; iRefWidth: 731; sPages: 'volo.assistenze'),
            (eKind: pcSquare; iRefWidth: 732; sPages: 'nave.stato'),
            (eKind: pcStack; iRefWidth: 366; sPages: 'volo.strumenti,nave.spie'))),
        (iColumns: 4; aColumns: (
            (eKind: pcSquare; iRefWidth: 731; sPages: 'nave.energia'),
            (eKind: pcSquare; iRefWidth: 731; sPages: 'nave.diagnostica'),
            (eKind: pcSquare; iRefWidth: 732; sPages: 'nave.stato'),
            (eKind: pcStack; iRefWidth: 366; sPages: 'nave.spie,nave.armi'))),
        (iColumns: 3; aColumns: (
            (eKind: pcDouble; iRefWidth: 1120; sPages: 'nave.stato,nave.armi'),
            (eKind: pcSquare; iRefWidth: 720; sPages: 'pil.vitali'),
            (eKind: pcSquare; iRefWidth: 720; sPages: 'pil.prestazioni,pil.eventi'),
            (eKind: pcSquare; iRefWidth: 0; sPages: ''))),
        (iColumns: 2; aColumns: (
            (eKind: pcDouble; iRefWidth: 1280; sPages: 'nave.stato,volo.strumenti'),
            (eKind: pcDouble; iRefWidth: 1280; sPages: 'pil.vitali,pil.contratto'),
            (eKind: pcSquare; iRefWidth: 0; sPages: ''),
            (eKind: pcSquare; iRefWidth: 0; sPages: ''))));

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iPresetCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero dei preset incorporati.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iPresetCount: Integer;
begin
    Result := Length(PRESETS);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sPresetName
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: string
//** Scopo: Descrizione del preset iAIndex nella lingua corrente ('' se l'indice non esiste).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: una scritta per preset, nell'ordine di PRESETS (le
//** scritte sono letterali, cosi' TOOLS\lang_extract.py le trova).
//***********************************************************************************************************
//***********************************************************************************************************
function sPresetName(iAIndex: Integer): string;
begin
    case iAIndex of
        0:
            Result := sTr('preset.fps', 'FPS (a piedi)');
        1:
            Result := sTr('preset.nave', 'Nave');
        2:
            Result := sTr('preset.combattimento', 'Combattimento');
        3:
            Result := sTr('preset.viaggio', 'Viaggio ed esplorazione');
        4:
            Result := sTr('preset.atterraggio', 'Atterraggio e carico');
        5:
            Result := sTr('preset.ingegneria', 'Ingegneria e riparazioni');
        6:
            Result := sTr('preset.video', 'Video e streaming');
        7:
            Result := sTr('preset.essenziale', 'Essenziale');
    else
        Result := '';
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sPresetCaption
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: string
//** Scopo: Nome del preset iAIndex nell'elenco del Setup: "[PRESET] [XENEON] " e la descrizione.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sPresetCaption(iAIndex: Integer): string;
begin
    Result := PRESET_XENEON_PREFIX + sPresetName(iAIndex);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bFindXeneon
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean; rABounds: TRectF
//** Scopo: Trovare lo schermo dell'Xeneon Edge (formato 32:9) e i suoi limiti.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: fra gli schermi collegati quelli con rapporto larghezza /
//** altezza fra PRESET_ASPECT_MIN e PRESET_ASPECT_MAX; se sono piu' d'uno,
//** il piu' largo.
//***********************************************************************************************************
//***********************************************************************************************************
function bFindXeneon(out rABounds: TRectF): Boolean;
var
    iDisplay: Integer;
    rBounds: TRectF;
    dAspect: Single;
begin
    Result := False;
    rABounds := RectF(0, 0, 0, 0);
    for iDisplay := 0 to Screen.DisplayCount - 1 do
    begin
        rBounds := Screen.Displays[iDisplay].Bounds;
        if rBounds.Height <= 0 then
            Continue;
        dAspect := rBounds.Width / rBounds.Height;
        if (dAspect >= PRESET_ASPECT_MIN) and (dAspect <= PRESET_ASPECT_MAX) and
            (not Result or (rBounds.Width > rABounds.Width)) then
        begin
            rABounds := rBounds;
            Result := True;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bEdidIsXeneonEdge
//** Parametri di ingresso: aAEdid: TBytes
//** Parametri di uscita: Result: Boolean
//** Scopo: Dire se un EDID (dati che il monitor manda al PC) e' quello di un Corsair Xeneon Edge.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: nei quattro blocchi descrittori dell'EDID (18 byte dal
//** byte 54) cerca il nome del monitor (blocco che inizia con 0, 0, 0,
//** $FC: testo ASCII dal byte 5, finito da $0A) e la prima temporizzazione
//** dettagliata (blocco con il clock diverso da 0: risoluzione nativa).
//** E' un Xeneon Edge se il nome contiene XENEON e la risoluzione nativa e'
//** 32:9 (rapporto fra PRESET_ASPECT_MIN e PRESET_ASPECT_MAX): gli altri
//** monitor Xeneon non sono cosi' larghi.
//***********************************************************************************************************
//***********************************************************************************************************
function bEdidIsXeneonEdge(const aAEdid: TBytes): Boolean;
var
    iBlock, iBase, iChar, iWidth, iHeight: Integer;
    sName: string;
    bTiming: Boolean;
begin
    Result := False;
    if Length(aAEdid) < 128 then
        Exit;
    sName := '';
    bTiming := False;
    iWidth := 0;
    iHeight := 0;
    for iBlock := 0 to 3 do
    begin
        iBase := 54 + iBlock * 18;
        if (aAEdid[iBase] <> 0) or (aAEdid[iBase + 1] <> 0) then
        begin
            // temporizzazione dettagliata: la prima e' la risoluzione nativa
            if not bTiming then
            begin
                iWidth := aAEdid[iBase + 2] or ((aAEdid[iBase + 4] shr 4) shl 8);
                iHeight := aAEdid[iBase + 5] or ((aAEdid[iBase + 7] shr 4) shl 8);
                bTiming := True;
            end;
        end
        else if (aAEdid[iBase + 2] = 0) and (aAEdid[iBase + 3] = $FC) then
        begin
            // nome del monitor
            for iChar := iBase + 5 to iBase + 17 do
            begin
                if aAEdid[iChar] = $0A then
                    Break;
                sName := sName + Char(aAEdid[iChar]);
            end;
        end;
    end;
    if not bTiming or (iHeight <= 0) then
        Exit;
    Result := (Pos('XENEON', UpperCase(sName)) > 0) and (iWidth / iHeight >= PRESET_ASPECT_MIN) and
        (iWidth / iHeight <= PRESET_ASPECT_MAX);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bXeneonConnected
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Dire se al PC e' collegato e acceso un Corsair Xeneon Edge.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: elenca i monitor attivi delle schede video
//** (EnumDisplayDevices con EDD_GET_DEVICE_INTERFACE_NAME, che da' il
//** percorso del dispositivo "\\?\DISPLAY#<modello>#<istanza>#{...}"); da
//** quel percorso ricava la chiave del registro
//** HKLM\SYSTEM\CurrentControlSet\Enum\DISPLAY\<modello>\<istanza>\Device
//** Parameters e ne legge l'EDID (solo lettura, non servono permessi di
//** amministratore), che controlla con bEdidIsXeneonEdge. Basta un monitor
//** Xeneon Edge, purche' Windows mostri anche uno schermo 32:9
//** (bFindXeneon: e' quello su cui si costruiscono i preset). Ogni errore
//** (registro non leggibile, EDID mancante) vale "non c'e'".
//***********************************************************************************************************
//***********************************************************************************************************
function bXeneonConnected: Boolean;
const
    EDD_INTERFACE_NAME = $00000001;
    STATE_ACTIVE = $00000001;
    STATE_ON_DESKTOP = $00000001;
    ENUM_KEY = 'SYSTEM\CurrentControlSet\Enum\DISPLAY\';
var
    rAdapter, rMonitor: TDisplayDevice;
    iAdapter, iMonitor, iSize: Integer;
    aParts: TArray<string>;
    aEdid: TBytes;
    oReg: TRegistry;
    rBounds: TRectF;
begin
    Result := False;
    if not bFindXeneon(rBounds) then
        Exit;
    oReg := TRegistry.Create(KEY_READ);
    try
        oReg.RootKey := HKEY_LOCAL_MACHINE;
        iAdapter := 0;
        FillChar(rAdapter, SizeOf(rAdapter), 0);
        rAdapter.cb := SizeOf(rAdapter);
        while EnumDisplayDevices(nil, iAdapter, rAdapter, 0) do
        begin
            if (rAdapter.StateFlags and STATE_ON_DESKTOP) <> 0 then
            begin
                iMonitor := 0;
                FillChar(rMonitor, SizeOf(rMonitor), 0);
                rMonitor.cb := SizeOf(rMonitor);
                while EnumDisplayDevices(@rAdapter.DeviceName[0], iMonitor, rMonitor, EDD_INTERFACE_NAME) do
                begin
                    // \\?\DISPLAY#<modello>#<istanza>#{guid}
                    aParts := string(rMonitor.DeviceID).Split(['#']);
                    if ((rMonitor.StateFlags and STATE_ACTIVE) <> 0) and (Length(aParts) >= 3) and
                        oReg.OpenKeyReadOnly(ENUM_KEY + aParts[1] + '\' + aParts[2] + '\Device Parameters') then
                    begin
                        try
                            iSize := oReg.GetDataSize('EDID');
                            if iSize >= 128 then
                            begin
                                SetLength(aEdid, iSize);
                                oReg.ReadBinaryData('EDID', aEdid[0], iSize);
                                if bEdidIsXeneonEdge(aEdid) then
                                    Exit(True);
                            end;
                        except
                            // EDID illeggibile: questo monitor non conta
                        end;
                        oReg.CloseKey;
                    end;
                    Inc(iMonitor);
                    FillChar(rMonitor, SizeOf(rMonitor), 0);
                    rMonitor.cb := SizeOf(rMonitor);
                end;
            end;
            Inc(iAdapter);
            FillChar(rAdapter, SizeOf(rAdapter), 0);
            rAdapter.cb := SizeOf(rAdapter);
        end;
    finally
        oReg.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bBuildPreset
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: Boolean; aAMfds: TArray<TMfdEntry>; sAError: string
//** Scopo: Costruire l'elenco degli MFD del preset iAIndex sullo schermo dell'Xeneon.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. Il bordo sinistro di
//** ogni colonna e' la sua larghezza di riferimento cumulata, scalata sulla
//** larghezza dello schermo e arrotondata; l'ultima finisce sul bordo
//** destro. Allo stesso modo, in una pila il bordo superiore di ogni MFD e'
//** l'altezza dello schermo divisa per il numero degli MFD, arrotondata, e
//** l'ultimo finisce sul bordo inferiore. Cosi' gli MFD si toccano senza
//** spazi e coprono tutto lo schermo. Le pagine sono gli Id dei widget.
//***********************************************************************************************************
//***********************************************************************************************************
function bBuildPreset(iAIndex: Integer; out aAMfds: TArray<TMfdEntry>; out sAError: string): Boolean;
var
    rScreen: TRectF;
    rPreset: TPreset;
    rEntry: TMfdEntry;
    aPages: TArray<string>;
    iColumn, iRefLeft, iLeft, iRight, iItem, iTop, iBottom: Integer;
    dScaleX: Single;
begin
    Result := False;
    aAMfds := nil;
    sAError := '';
    if (iAIndex < 0) or (iAIndex > High(PRESETS)) then
    begin
        sAError := sTr('preset.err.unknown', 'preset sconosciuto');
        Exit;
    end;
    if not bFindXeneon(rScreen) then
    begin
        sAError := sTr('preset.err.noxeneon', 'nessuno schermo in formato 32:9 (Xeneon Edge) collegato');
        Exit;
    end;
    rPreset := PRESETS[iAIndex];
    dScaleX := rScreen.Width / PRESET_REF_W;
    iRefLeft := 0;
    for iColumn := 0 to rPreset.iColumns - 1 do
    begin
        iLeft := Round(rScreen.Left + iRefLeft * dScaleX);
        Inc(iRefLeft, rPreset.aColumns[iColumn].iRefWidth);
        if iColumn = rPreset.iColumns - 1 then
            iRight := Round(rScreen.Right)
        else
            iRight := Round(rScreen.Left + iRefLeft * dScaleX);
        aPages := rPreset.aColumns[iColumn].sPages.Split([',']);
        rEntry := Default(TMfdEntry);
        rEntry.eVisibility := wvAlways;
        rEntry.iX := iLeft;
        rEntry.iW := iRight - iLeft;
        case rPreset.aColumns[iColumn].eKind of
            pcStack:
                for iItem := 0 to High(aPages) do
                begin
                    iTop := Round(rScreen.Top + rScreen.Height * iItem / Length(aPages));
                    if iItem = High(aPages) then
                        iBottom := Round(rScreen.Bottom)
                    else
                        iBottom := Round(rScreen.Top + rScreen.Height * (iItem + 1) / Length(aPages));
                    rEntry.aPages := [aPages[iItem]];
                    rEntry.iY := iTop;
                    rEntry.iH := iBottom - iTop;
                    aAMfds := aAMfds + [rEntry];
                end;
        else
            rEntry.aPages := aPages;
            rEntry.bDouble := (rPreset.aColumns[iColumn].eKind = pcDouble) and (Length(aPages) = 2);
            rEntry.iY := Round(rScreen.Top);
            rEntry.iH := Round(rScreen.Bottom) - rEntry.iY;
            aAMfds := aAMfds + [rEntry];
        end;
    end;
    Result := Length(aAMfds) > 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sPresetActiveSet
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: string
//** Scopo: Valore di TAppConfig.sActiveSet per il preset iAIndex ("preset:" e il suo identificativo).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sPresetActiveSet(iAIndex: Integer): string;
begin
    Result := '';
    if (iAIndex >= 0) and (iAIndex <= High(PRESET_IDS)) then
        Result := PRESET_ACTIVE_PREFIX + PRESET_IDS[iAIndex];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iPresetOfActiveSet
//** Parametri di ingresso: sAActiveSet: string
//** Parametri di uscita: Result: Integer
//** Scopo: Preset indicato da un valore di TAppConfig.sActiveSet, oppure -1.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iPresetOfActiveSet(const sAActiveSet: string): Integer;
var
    iPreset: Integer;
begin
    Result := -1;
    for iPreset := 0 to High(PRESET_IDS) do
        if SameText(sAActiveSet, PRESET_ACTIVE_PREFIX + PRESET_IDS[iPreset]) then
            Exit(iPreset);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bRefitPreset
//** Parametri di ingresso: sAActiveSet: string; aAMfds: TArray<TMfdEntry> (anche in uscita)
//** Parametri di uscita: Result: Boolean
//** Scopo: Ricalcolare posizioni e dimensioni degli MFD del preset attivo sullo schermo dell'Xeneon attuale.
//** Data Ultima Modifica: 31/12/2026
//***********************************************************************************************************
//** Funzionamento: solo se sAActiveSet e' un preset, l'Xeneon e' collegato
//** e l'elenco ha ancora gli stessi MFD del preset (stesso numero, stesse
//** pagine nello stesso ordine, stesso formato): allora copia X, Y,
//** larghezza e altezza di bBuildPreset, lasciando il resto (visibilita',
//** pagina mostrata). Un elenco cambiato nel Setup resta com'e'.
//***********************************************************************************************************
//***********************************************************************************************************
function bRefitPreset(const sAActiveSet: string; var aAMfds: TArray<TMfdEntry>): Boolean;
var
    aFit: TArray<TMfdEntry>;
    sError: string;
    iMfd, iPage, iPreset: Integer;
begin
    Result := False;
    iPreset := iPresetOfActiveSet(sAActiveSet);
    if (iPreset < 0) or not bBuildPreset(iPreset, aFit, sError) or (Length(aFit) <> Length(aAMfds)) then
        Exit;
    for iMfd := 0 to High(aFit) do
    begin
        if (Length(aFit[iMfd].aPages) <> Length(aAMfds[iMfd].aPages)) or
            (aFit[iMfd].bDouble <> aAMfds[iMfd].bDouble) or
            (aFit[iMfd].bVertical <> aAMfds[iMfd].bVertical) then
            Exit;
        for iPage := 0 to High(aFit[iMfd].aPages) do
            if not SameText(aFit[iMfd].aPages[iPage], aAMfds[iMfd].aPages[iPage]) then
                Exit;
    end;
    for iMfd := 0 to High(aFit) do
    begin
        aAMfds[iMfd].iX := aFit[iMfd].iX;
        aAMfds[iMfd].iY := aFit[iMfd].iY;
        aAMfds[iMfd].iW := aFit[iMfd].iW;
        aAMfds[iMfd].iH := aFit[iMfd].iH;
    end;
    Result := True;
end;

end.
