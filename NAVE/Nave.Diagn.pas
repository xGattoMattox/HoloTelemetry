//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Diagn
//** Scopo: Widget "Diagnostica": nome e tipo del veicolo, scafo, porte, luci, modalita' e avvisi,
//**        con i comandi per porte e luci.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco vehicle della telemetria. Disegno con il
//** kit comune degli MFD (Holo.Widget), nel riquadro di riferimento:
//**   - in alto nome (valore grande), costruttore e classe del veicolo e, a
//**     destra, la sagoma vista dall'alto se sagome.txt la contiene
//**     (Holo.Ships), colorata secondo lo scafo;
//**   - gli stati da leggere TIPO (nave, veicolo di terra, gravlev, barca) e
//**     MODALITA' (NAV / SCM / STEALTH);
//**   - la barra dello scafo (accento sotto LOW_LEVEL);
//**   - quattro interruttori su due righe: porte (PORTE APERTE / PORTE
//**     CHIUSE), blocco delle porte (PORTE BLOCCATE / PORTE SBLOCCATE),
//**     attacchi dei componenti (COMPONENTI BLOCCATI / COMPONENTI
//**     SBLOCCATI) e LUCI; nei primi tre il nome dice lo stato (senza la
//**     scritta ON / OFF), LUCI ha ON / OFF;
//**   - lo stato OPERATORE, la modalita' operativa del personaggio (volo,
//**     combattimento, estrazione, ... dalla 5.0.204, se il gioco la
//**     trasmette);
//**   - nella riga in basso la posizione del personaggio e il riepilogo
//**     delle spie del pannello: NESSUN GUASTO oppure avvisi e allarmi.
//** Comandi (opzione "Comandi dagli MFD", vedi Holo.Widget): un clic su un
//** interruttore invia l'azione "alterna" del gioco (v_toggle_all_doors,
//** v_toggle_all_doorlocks, v_toggle_all_portlocks, v_lights); porte, blocco
//** e luci seguono sempre il valore della telemetria e in attesa della
//** risposta sono disabilitati. Porte e blocco sono NON DISPONIBILE (senza
//** comando) se il gioco non li invia. Lo stato dei componenti la
//** telemetria non lo manda: lo tiene il widget (CommandConfirmed), da
//** bloccati a ogni cambio di nave.
//***********************************************************************************************************
//***********************************************************************************************************
unit Nave.Diagn;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang, Holo.Ships;

const
    /// sotto questa frazione lo scafo e' in avviso
    LOW_LEVEL = 0.35;
    /// disposizione: riga degli stati (alto), barra dello scafo (alto, basso), interruttori di porte,
    /// componenti e luci su due righe e due colonne (alto, larghezza, passo orizzontale e verticale), riga
    /// dell'operatore (alto)
    STATE_TOP = 58;
    HULL_TOP = 88;
    HULL_BOTTOM = 110;
    SWITCH_TOP = 122;
    SWITCH_W = 162;
    SWITCH_STEP_X = 170;
    SWITCH_STEP_Y = 48;
    OPERATOR_TOP = 224;
    /// comandi: gli interruttori di porte aperte, porte bloccate, componenti bloccati e luci
    CMD_DOORS = 0;
    CMD_LOCK = 1;
    CMD_PORTS = 2;
    CMD_LIGHTS = 3;
    CMD_COUNT = 4;
    /// azione "alterna" del gioco di ogni comando
    CMD_ACTION: array[0..CMD_COUNT - 1] of string = ('v_toggle_all_doors', 'v_toggle_all_doorlocks',
        'v_toggle_all_portlocks', 'v_lights');
    /// riquadro della sagoma, in alto a destra, e margine destro del testo accanto
    SHAPE_LEFT = 298;
    SHAPE_TOP = 4;
    SHAPE_RIGHT = 344;
    SHAPE_BOTTOM = 52;
    TEXT_RIGHT = 290;

type
    TShipDiagnosticsWidget = class(TTelemetryWidget)
    private
        dFHull: Single;         // scafo mostrato (animato, 0..1)
        dFHullTarget: Single;
        bFPortsUnlocked: Boolean;   // componenti sbloccati (stato tenuto qui: la telemetria non lo manda)
        sFPortsVehicle: string;     // nave a cui si riferisce bFPortsUnlocked
        function rSwitchRect(iACommand: Integer): TRectF;
        function sSwitchName(iACommand: Integer): string;
        function bSwitchOn(iACommand: Integer): Boolean;
        function bSwitchAvailable(iACommand: Integer): Boolean;
        function bPaintShape(dAOpacity: Single): Boolean;
    protected
        procedure Animate(dADeltaT: Single; bAAnimate: Boolean); override;
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
        function iCommandCount: Integer; override;
        function rCommandRect(iACommand: Integer): TRectF; override;
        function sCommandAction(iACommand: Integer): string; override;
        function sCommandHint(iACommand: Integer): string; override;
        function iCommandState(iACommand: Integer): Integer; override;
        procedure CommandConfirmed(iACommand: Integer); override;
    public
        class function sId: string; override;
        class function sDisplayName: string; override;
        class function iDefaultWidth: Integer; override;
        class function iDefaultHeight: Integer; override;
        class function bHasDataIn(const rAFrame: TTelemetryFrame): Boolean; override;
        class function bNeedsVehicle: Boolean; override;
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
    end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDiagnosticsWidget.sId: string;
begin
    Result := 'nave.diagnostica';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDiagnosticsWidget.sDisplayName: string;
begin
    Result := sTr('widget.nave.diagnostica', 'Diagnostica');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDiagnosticsWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDiagnosticsWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene lo stato di una nave o di un veicolo.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDiagnosticsWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDiagnosticsWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDiagnosticsWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto lo scafo (frazione 0..1, dNormalizeRatio); con un'altra nave rimettere
//**        i componenti a bloccati.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    inherited;
    if bHasData then
        dFHullTarget := dNormalizeRatio(rAFrame.rVehicle.dHealth)
    else
        dFHullTarget := 0;
    // componenti: con un'altra nave si riparte da bloccati
    if bHasData and (rAFrame.rVehicle.sName <> sFPortsVehicle) then
    begin
        sFPortsVehicle := rAFrame.rVehicle.sName;
        bFPortsUnlocked := False;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDiagnosticsWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare lo scafo mostrato al valore ricevuto.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
begin
    if bAAnimate then
        dFHull := dApproach(dFHull, dFHullTarget, dADeltaT)
    else
        dFHull := dFHullTarget;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.rSwitchRect
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro dell'interruttore del comando (quattro interruttori, due righe e due colonne).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.rSwitchRect(iACommand: Integer): TRectF;
begin
    Result.Left := KIT_MARGIN + (iACommand mod 2) * SWITCH_STEP_X;
    Result.Top := SWITCH_TOP + (iACommand div 2) * SWITCH_STEP_Y;
    Result.Right := Result.Left + SWITCH_W;
    Result.Bottom := Result.Top + KIT_SWITCH_H;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.sSwitchName
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Nome dell'interruttore del comando nella lingua corrente: dice lo stato attuale (senza dati o
//**        senza quello stato, il nome generico).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.sSwitchName(iACommand: Integer): string;
begin
    if not bHasData or not bSwitchAvailable(iACommand) then
    begin
        // senza dati, o se il gioco non manda quello stato: il nome generico, senza uno stato da dire
        case iACommand of
            CMD_DOORS:
                Result := sTr('diagn.porte', 'PORTE');
            CMD_LOCK:
                Result := sTr('diagn.bloccoporte', 'BLOCCO PORTE');
            CMD_PORTS:
                Result := sTr('diagn.componenti', 'COMPONENTI');
        else
            Result := sTr('diagn.luci', 'LUCI');
        end;
        Exit;
    end;
    case iACommand of
        CMD_DOORS:
            if bSwitchOn(iACommand) then
                Result := sTr('diagn.porteaperte', 'PORTE APERTE')
            else
                Result := sTr('diagn.portechiuse', 'PORTE CHIUSE');
        CMD_LOCK:
            if bSwitchOn(iACommand) then
                Result := sTr('diagn.portebloccate', 'PORTE BLOCCATE')
            else
                Result := sTr('diagn.portesbloccate', 'PORTE SBLOCCATE');
        CMD_PORTS:
            if bSwitchOn(iACommand) then
                Result := sTr('diagn.componentibloccati', 'COMPONENTI BLOCCATI')
            else
                Result := sTr('diagn.componentisbloccati', 'COMPONENTI SBLOCCATI');
    else
        Result := sTr('diagn.luci', 'LUCI');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.bSwitchOn
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Boolean
//** Scopo: True se l'interruttore e' acceso: porte aperte o bloccate, componenti bloccati, luci accese.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.bSwitchOn(iACommand: Integer): Boolean;
begin
    case iACommand of
        CMD_DOORS:
            Result := rFFrame.rVehicle.eDoorOpen = doOpened;
        CMD_LOCK:
            Result := rFFrame.rVehicle.eDoorLock = dlLocked;
        CMD_PORTS:
            Result := not bFPortsUnlocked;
    else
        Result := rFFrame.rVehicle.bLights;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.bSwitchAvailable
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Boolean
//** Scopo: True se la nave ha quello che l'interruttore comanda (porte e blocco: se il gioco li invia).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.bSwitchAvailable(iACommand: Integer): Boolean;
begin
    case iACommand of
        CMD_DOORS:
            Result := rFFrame.rVehicle.bHasDoors and (rFFrame.rVehicle.eDoorOpen <> doUnknown);
        CMD_LOCK:
            Result := rFFrame.rVehicle.bHasDoors and (rFFrame.rVehicle.eDoorLock <> dlUnknown);
    else
        Result := True;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.iCommandCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero dei comandi: gli interruttori di porte, blocco delle porte, componenti e luci.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.iCommandCount: Integer;
begin
    Result := CMD_COUNT;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.rCommandRect
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro del comando; vuoto se la nave non ha quello che comanda.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.rCommandRect(iACommand: Integer): TRectF;
begin
    Result := TRectF.Empty;
    if (iACommand >= 0) and (iACommand < CMD_COUNT) and bSwitchAvailable(iACommand) then
        Result := rSwitchRect(iACommand);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.sCommandAction
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Azione "alterna" del gioco del comando ('' = nessuna).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.sCommandAction(iACommand: Integer): string;
begin
    Result := '';
    if (iACommand >= 0) and (iACommand < CMD_COUNT) and bSwitchAvailable(iACommand) then
        Result := CMD_ACTION[iACommand];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.sCommandHint
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Testo della targhetta: cosa fa il clic.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.sCommandHint(iACommand: Integer): string;
var
    bOn: Boolean;
begin
    Result := '';
    if (iACommand < 0) or (iACommand >= CMD_COUNT) then
        Exit;
    bOn := bSwitchOn(iACommand);
    case iACommand of
        CMD_DOORS:
            if bOn then
                Result := sTr('cmd.diagn.chiudiporte', 'CHIUDI LE PORTE')
            else
                Result := sTr('cmd.diagn.apriporte', 'APRI LE PORTE');
        CMD_LOCK:
            if bOn then
                Result := sTr('cmd.diagn.sbloccaporte', 'SBLOCCA LE PORTE')
            else
                Result := sTr('cmd.diagn.bloccaporte', 'BLOCCA LE PORTE');
        CMD_PORTS:
            if bOn then
                Result := sTr('cmd.diagn.sbloccacomponenti', 'SBLOCCA I COMPONENTI')
            else
                Result := sTr('cmd.diagn.bloccacomponenti', 'BLOCCA I COMPONENTI');
    else
        if bOn then
            Result := sTr('cmd.diagn.spegniluci', 'SPEGNI LE LUCI')
        else
            Result := sTr('cmd.diagn.accendiluci', 'ACCENDI LE LUCI');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.iCommandState
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Stato dei dati che il comando cambia: porte aperte, blocco delle porte, componenti, luci.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.iCommandState(iACommand: Integer): Integer;
begin
    case iACommand of
        CMD_DOORS:
            Result := Ord(rFFrame.rVehicle.eDoorOpen);
        CMD_LOCK:
            Result := Ord(rFFrame.rVehicle.eDoorLock);
        CMD_PORTS:
            Result := Ord(bFPortsUnlocked);
    else
        Result := Ord(rFFrame.rVehicle.bLights);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDiagnosticsWidget.CommandConfirmed
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: nessuno
//** Scopo: Il gioco ha eseguito il comando: per i componenti cambia lo stato tenuto dal widget.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: la telemetria non manda se gli attacchi dei componenti
//** sono bloccati, quindi lo stato lo tiene il widget: parte da bloccati
//** (come una nave appena presa) e si inverte a ogni comando eseguito dal
//** gioco. Se i componenti vengono bloccati o sbloccati dal pannello della
//** cabina, l'interruttore non lo sa.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.CommandConfirmed(iACommand: Integer);
begin
    inherited;
    if iACommand = CMD_PORTS then
        bFPortsUnlocked := not bFPortsUnlocked;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDiagnosticsWidget.bPaintShape
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: Result: Boolean
//** Scopo: Disegnare in alto a destra la sagoma della nave; False se per la classe non c'e' sagoma.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: la sagoma (oFindShipShape) entra nel riquadro SHAPE_* con
//** le proporzioni reali; il riempimento e' colorato secondo lo scafo
//** (iShipHullColor), il contorno nel colore principale della skin.
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDiagnosticsWidget.bPaintShape(dAOpacity: Single): Boolean;
var
    oShape: TShipShape;
    oPath: TPathData;
begin
    oShape := oFindShipShape(rFFrame.rVehicle.sClassName);
    Result := oShape <> nil;
    if not Result then
        Exit;
    oPath := TPathData.Create;
    try
        oShape.BuildPath(oPath, RectF(SHAPE_LEFT, SHAPE_TOP, SHAPE_RIGHT, SHAPE_BOTTOM));
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := iWithAlpha(iShipHullColor(dFHull), $5A);
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Join := TStrokeJoin.Round;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := rColors.iPrimary;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDiagnosticsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare nome, sagoma, tipo, scafo, porte, luci, modalita' e riepilogo delle spie.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
const
    VEHICLE_TYPES: array[0..3] of TVehicleType = (vtSpaceship, vtGround, vtGravlev, vtBoat);
    TYPE_KEY: array[0..3] of string = ('nave', 'terra', 'gravlev', 'barca');
    TYPE_TEXT: array[0..3] of string = ('NAVE', 'TERRA', 'GRAVLEV', 'BARCA');
    MODES: array[0..2] of TMasterMode = (mmNavigation, mmScm, mmStealth);
    MODE_TEXT: array[0..2] of string = ('NAV', 'SCM', 'STEALTH');
var
    oState, oClip: TCanvasSaveState;
    rVehicle: TTlmVehicle;
    eLamp: TAnnunciator;
    iType, iMode, iMinors, iMajors: Integer;
    iColor, iRightColor: TAlphaColor;
    sValue, sRight: string;
    bData: Boolean;
    dTextRight, dRatio: Single;
    iCommand: Integer;
begin
    bData := bHasData;
    rVehicle := rFFrame.rVehicle;
    oState := oBeginDesign(rARect);
    try
        // sagoma in alto a destra; il testo accanto si ferma prima
        dTextRight := SHAPE_RIGHT;
        if bData and bPaintShape(dAOpacity) then
            dTextRight := TEXT_RIGHT;

        // nome, costruttore e classe (tagliati prima della sagoma se sono lunghi)
        oClip := Canvas.SaveState;
        try
            Canvas.IntersectClipRect(RectF(0, 0, dTextRight, SHAPE_BOTTOM));
            sValue := NO_VALUE;
            if bData then
                sValue := UpperCase(rVehicle.sName);
            DrawHero(KIT_MARGIN, 28, sValue, COLOR_WHITE, TTextAlign.Leading, dAOpacity, 20);
            sValue := '';
            if bData then
            begin
                sValue := UpperCase(rVehicle.sManufacturer);
                if rVehicle.sClassName <> '' then
                    sValue := sValue + '  ' + #$00B7 + '  ' + UpperCase(rVehicle.sClassName);
            end;
            DrawLabel(KIT_MARGIN, 45, sValue, TTextAlign.Leading, dAOpacity);
        finally
            Canvas.RestoreState(oClip);
        end;

        // tipo di veicolo e modalita' master (stati da leggere)
        DrawLabel(KIT_MARGIN, STATE_TOP + 12, sTr('diagn.tipo', 'TIPO'), TTextAlign.Leading, dAOpacity);
        DrawLabel(180, STATE_TOP + 12, sTr('diagn.modalita', 'MODALITA'''), TTextAlign.Leading, dAOpacity);
        if bData then
        begin
            for iType := 0 to High(VEHICLE_TYPES) do
                if rVehicle.eType = VEHICLE_TYPES[iType] then
                    dDrawStatus(54, STATE_TOP, sTr('diagn.' + TYPE_KEY[iType], TYPE_TEXT[iType]),
                        rColors.iPrimary, dAOpacity);
            if rVehicle.bHasMasterMode then
                for iMode := 0 to High(MODES) do
                    if rVehicle.eMasterMode = MODES[iMode] then
                        dDrawStatus(248, STATE_TOP, MODE_TEXT[iMode], rColors.iPrimary, dAOpacity);
        end;

        // scafo
        if bData and (dFHullTarget < LOW_LEVEL) then
            iColor := rColors.iAccent
        else
            iColor := rColors.iPrimary;
        sValue := NO_VALUE;
        dRatio := 0;
        if bData then
        begin
            sValue := Format('%.0f %%', [dFHull * 100]);
            dRatio := EnsureRange(dFHull, 0, 1);
        end;
        DrawTextBar(RectF(KIT_MARGIN, HULL_TOP, DESIGN_W - KIT_MARGIN, HULL_BOTTOM), sTr('nave.scafo', 'SCAFO'),
            sValue, dRatio, iColor, dAOpacity);

        // porte e luci: interruttori (comandi)
        for iCommand := 0 to CMD_COUNT - 1 do
            DrawSwitch(rSwitchRect(iCommand), sSwitchName(iCommand), bSwitchOn(iCommand),
                bSwitchAvailable(iCommand), bData, dAOpacity, iCommand = CMD_LIGHTS);

        // modalita' operativa (5.0.204)
        if bData and rFFrame.bHasActor and rFFrame.rActor.bHasState and
            (rFFrame.rActor.eOperatorMode <> omUnknown) then
        begin
            DrawLabel(KIT_MARGIN, OPERATOR_TOP + 12, sTr('diagn.operatore', 'OPERATORE'), TTextAlign.Leading,
                dAOpacity);
            case rFFrame.rActor.eOperatorMode of
                omCombat, omMissile, omTurret:
                    iColor := rColors.iAccent;
                omInactive:
                    iColor := iMidColor;
            else
                iColor := rColors.iPrimary;
            end;
            dDrawStatus(84, OPERATOR_TOP, sOperatorModeText(rFFrame.rActor.eOperatorMode), iColor, dAOpacity);
        end;

        // riga in basso: posizione del personaggio e riepilogo delle spie
        sValue := '';
        if bData and rFFrame.bHasActor and rFFrame.rActor.bHasState then
        begin
            case rFFrame.rActor.eLocomotion of
                loOnFoot:
                    sValue := sTr('vitali.apiedi', 'A PIEDI');
                loEva:
                    sValue := sTr('vitali.eva', 'EVA');
                loSeated:
                    sValue := sTr('vitali.seduto', 'SEDUTO');
            end;
            case rFFrame.rActor.eCrewRole of
                crPilot:
                    sValue := sValue + '  ' + #$00B7 + '  ' + sTr('vitali.pilota', 'PILOTA');
                crGunner:
                    sValue := sValue + '  ' + #$00B7 + '  ' + sTr('vitali.artigliere', 'ARTIGLIERE');
                crCrew:
                    sValue := sValue + '  ' + #$00B7 + '  ' + sTr('vitali.equipaggio', 'EQUIPAGGIO');
            end;
        end;
        if not bData then
            sValue := NO_VALUE;
        sRight := '';
        iRightColor := COLOR_LED;
        if bData and rVehicle.bHasAnnunciators then
        begin
            iMinors := 0;
            iMajors := 0;
            for eLamp := Low(TAnnunciator) to High(TAnnunciator) do
                case rVehicle.aAnnunciators[eLamp] of
                    asMinorFlashing, asMinorOn:
                        Inc(iMinors);
                    asMajorFlashing, asMajorOn:
                        Inc(iMajors);
                end;
            if iMajors > 0 then
            begin
                sRight := sTrFmt('diagn.allarmi', '%d ALLARMI  ' + #$00B7 + '  %d AVVISI', [iMajors, iMinors]);
                iRightColor := COLOR_RED;
            end
            else if iMinors > 0 then
            begin
                sRight := sTrFmt('diagn.avvisi', '%d AVVISI', [iMinors]);
                iRightColor := rColors.iAccent;
            end
            else
                sRight := sTr('diagn.nessunguasto', 'NESSUN GUASTO');
        end;
        DrawFooter(sValue, sRight, iRightColor, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipDiagnosticsWidget);

end.
