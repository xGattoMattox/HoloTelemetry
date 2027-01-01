//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Volo.Atterr
//** Scopo: Widget "Atterraggio": quota radar, velocita' verticale, carrello, VTOL e trasformazione,
//**        con i comandi per carrello e VTOL.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco flight della nave. Disegno con il kit
//** comune degli MFD (Holo.Widget), nel riquadro di riferimento:
//**   - a sinistra il nastro della quota radar (passo 10 m) che scorre con il
//**     valore, letto nel riquadro a freccia; sotto FINAL_ZONE metri il fondo
//**     del nastro e' nel colore accento;
//**   - in alto la velocita' verticale (valore grande) con la freccia e la
//**     descrizione (stabile, salita, discesa lenta, discesa, discesa rapida);
//**   - carrello e VTOL come interruttori (acceso = aperto o in apertura;
//**     NON DISPONIBILE se la nave non li ha) e la trasformazione, solo da
//**     leggere; accanto a ognuno la fase attuale e le quattro celle delle
//**     fasi (retratto, in apertura, aperto, in chiusura), accesa quella
//**     attuale: verde se aperto, accento se in movimento;
//**   - gli stati da leggere ATTERRATO / IN VOLO e ASSIST. ATTERR.
//**     (assistenza all'atterraggio di prossimita');
//**   - nella riga in basso A TERRA o l'avviso di zona finale.
//** Comandi (opzione "Comandi dagli MFD", vedi Holo.Widget): un clic sugli
//** interruttori CARRELLO e VTOL invia l'azione "alterna" del gioco
//** (v_toggle_landing_system, v_vtol_toggle); l'interruttore segue sempre il
//** valore della telemetria e in attesa della risposta e' disabilitato. La
//** trasformazione non ha un'azione "alterna" e resta senza comando.
//***********************************************************************************************************
//***********************************************************************************************************
unit Volo.Atterr;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// nastro della quota radar: bordi, centro (valore attuale), metri e pixel fra due valori scritti
    TAPE_LEFT = 8;
    TAPE_RIGHT = 66;
    TAPE_TOP = 12;
    TAPE_BOTTOM = 252;
    TAPE_CENTER = 148;
    TAPE_STEP = 10;
    TAPE_STEP_PX = 22;
    /// sotto questa quota radar (metri) si e' nella zona finale dell'atterraggio
    FINAL_ZONE = 30;
    /// velocita' verticale (m/s): sotto STABLE_VS e' stabile, oltre FAST_VS in discesa e' rapida
    STABLE_VS = 0.3;
    SLOW_VS = 3;
    FAST_VS = 8;
    /// colonna destra: sinistra, alto della prima riga dei dispositivi e passo, sinistra delle fasi
    COL_LEFT = 82;
    DEVICE_TOP = 64;
    DEVICE_STEP = 50;
    PHASE_LEFT = 198;
    /// comandi: gli interruttori di carrello e VTOL
    CMD_GEAR = 0;
    CMD_VTOL = 1;
    CMD_COUNT = 2;

type
    /// Valori animati del widget.
    TLandingValue = (lvRadarAltitude, lvVerticalSpeed);

    TFlightLandingWidget = class(TTelemetryWidget)
    private
        aFShown: array[TLandingValue] of Single;
        aFTarget: array[TLandingValue] of Single;
        procedure PaintTape(dAOpacity: Single);
        procedure PaintDevice(dATop: Single; const sAName: string; eAState: TDeploymentState; bASwitch: Boolean;
            dAOpacity: Single);
        function eDeviceState(iACommand: Integer): TDeploymentState;
        function sDeviceName(iACommand: Integer): string;
    protected
        function iCommandCount: Integer; override;
        function rCommandRect(iACommand: Integer): TRectF; override;
        function sCommandAction(iACommand: Integer): string; override;
        function sCommandHint(iACommand: Integer): string; override;
        function iCommandState(iACommand: Integer): Integer; override;
        procedure Animate(dADeltaT: Single; bAAnimate: Boolean); override;
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
        function sStatusText: string; override;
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
//** Nome funzione: TFlightLandingWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightLandingWidget.sId: string;
begin
    Result := 'volo.atterraggio';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightLandingWidget.sDisplayName: string;
begin
    Result := sTr('widget.volo.atterraggio', 'Atterraggio');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightLandingWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightLandingWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene lo stato di volo della nave.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightLandingWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle and rAFrame.rVehicle.bHasFlight;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightLandingWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightLandingWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto quota radar e velocita' verticale.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightLandingWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    inherited;
    if not bHasData then
    begin
        aFTarget[lvRadarAltitude] := 0;
        aFTarget[lvVerticalSpeed] := 0;
        Exit;
    end;
    aFTarget[lvRadarAltitude] := rAFrame.rVehicle.rFlight.dRadarAltitude;
    aFTarget[lvVerticalSpeed] := rAFrame.rVehicle.rFlight.dVerticalSpeed;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightLandingWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare quota radar e velocita' verticale mostrate ai valori ricevuti.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightLandingWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eValue: TLandingValue;
begin
    for eValue := Low(TLandingValue) to High(TLandingValue) do
        if bAAnimate then
            aFShown[eValue] := dApproach(aFShown[eValue], aFTarget[eValue], dADeltaT)
        else
            aFShown[eValue] := aFTarget[eValue];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: ATTERRATO oppure IN VOLO.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.sStatusText: string;
begin
    if rFFrame.rVehicle.rFlight.bLanded then
        Result := sTr('volo.atterrato', 'ATTERRATO')
    else
        Result := sTr('volo.involo', 'IN VOLO');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightLandingWidget.PaintTape
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il nastro della quota radar con la zona finale e il valore attuale.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: il valore attuale e' all'altezza TAPE_CENTER; una tacca
//** lunga con il numero ogni TAPE_STEP metri, una corta a meta'; nessun
//** valore sotto zero. La parte del nastro sotto FINAL_ZONE metri ha il fondo
//** nel colore accento. Il disegno e' limitato al nastro; sopra, il riquadro
//** a freccia con la quota (oltre 1000 m in km).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightLandingWidget.PaintTape(dAOpacity: Single);
var
    oClip: TCanvasSaveState;
    oPath: TPathData;
    dValue, dMark, dPosY, dZoneY: Single;
    iHalf: Integer;
    sValue: string;
begin
    dValue := Max(0, aFShown[lvRadarAltitude]);
    FillBox(RectF(TAPE_LEFT, TAPE_TOP, TAPE_RIGHT, TAPE_BOTTOM), iWithAlpha(rColors.iPrimary, $0D), 0,
        dAOpacity);
    oClip := Canvas.SaveState;
    try
        Canvas.IntersectClipRect(RectF(TAPE_LEFT, TAPE_TOP, TAPE_RIGHT, TAPE_BOTTOM));
        // zona finale: dalla quota FINAL_ZONE in giu'
        dZoneY := TAPE_CENTER - (FINAL_ZONE - dValue) / TAPE_STEP * TAPE_STEP_PX;
        FillBox(RectF(TAPE_LEFT, dZoneY, TAPE_RIGHT, TAPE_BOTTOM), iWithAlpha(rColors.iAccent, $2E), 0,
            dAOpacity);
        for iHalf := Floor(dValue / TAPE_STEP * 2) - 12 to Ceil(dValue / TAPE_STEP * 2) + 12 do
        begin
            dMark := iHalf * TAPE_STEP / 2;
            if dMark < 0 then
                Continue;
            dPosY := TAPE_CENTER - (dMark - dValue) / TAPE_STEP * TAPE_STEP_PX;
            if Odd(iHalf) then
                DrawSegment(TAPE_RIGHT - 6, dPosY, TAPE_RIGHT, dPosY, iWithAlpha(rColors.iPrimary, $B0), 1,
                    dAOpacity)
            else
            begin
                DrawSegment(TAPE_RIGHT - 12, dPosY, TAPE_RIGHT, dPosY, iWithAlpha(rColors.iPrimary, $B0), 1,
                    dAOpacity);
                DrawTextAt(TAPE_RIGHT - 16, dPosY + 4, Format('%.0f', [dMark]), 10, rColors.iText,
                    TTextAlign.Trailing, dAOpacity);
            end;
        end;
    finally
        Canvas.RestoreState(oClip);
    end;
    StrokeBox(RectF(TAPE_LEFT, TAPE_TOP, TAPE_RIGHT, TAPE_BOTTOM), iWithAlpha(rColors.iPrimary, $5A), 1, 0,
        dAOpacity);

    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(4, TAPE_CENTER - 11));
        oPath.LineTo(PointF(60, TAPE_CENTER - 11));
        oPath.LineTo(PointF(70, TAPE_CENTER));
        oPath.LineTo(PointF(60, TAPE_CENTER + 11));
        oPath.LineTo(PointF(4, TAPE_CENTER + 11));
        oPath.ClosePath;
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := $FF071017;
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Thickness := 1.5;
        Canvas.Stroke.Color := rColors.iPrimary;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    sValue := NO_VALUE;
    if bHasData then
        if dValue >= 1000 then
            sValue := Format('%.1fk', [dValue / 1000])
        else
            sValue := Format('%.0f', [dValue]);
    DrawText(RectF(4, TAPE_CENTER - 11, 62, TAPE_CENTER + 11), sValue, 16, COLOR_WHITE, TTextAlign.Center,
        dAOpacity, True);
    DrawTextAt(8, 270, sTr('atterr.quotaradar', 'QUOTA RADAR m'), 10, rColors.iText, TTextAlign.Leading,
        dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightLandingWidget.PaintDevice
//** Parametri di ingresso: dATop: Single; sAName: string; eAState: TDeploymentState; bASwitch: Boolean;
//**                        dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un dispositivo (carrello, VTOL, trasformazione): interruttore o nome, fase e celle.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: bASwitch = interruttore del kit (DrawSwitch: acceso se
//** aperto o in apertura, NON DISPONIBILE se la fase e' sconosciuta);
//** altrimenti solo il nome, da leggere. A destra la fase attuale e sotto
//** quattro celle (retratto, in apertura, aperto, in chiusura) con accesa
//** quella attuale: verde se aperto, accento se in movimento, primario se
//** retratto. Fase sconosciuta = dispositivo non presente sulla nave.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightLandingWidget.PaintDevice(dATop: Single; const sAName: string; eAState: TDeploymentState;
    bASwitch: Boolean; dAOpacity: Single);
const
    STEPS: array[0..3] of TDeploymentState = (dsRetracted, dsDeploying, dsDeployed, dsRetracting);
    STEP_KEY: array[0..3] of string = ('retratto', 'inapertura', 'aperto', 'inchiusura');
    STEP_TEXT: array[0..3] of string = ('RETRATTO', 'IN APERTURA', 'APERTO', 'IN CHIUSURA');
var
    iStep: Integer;
    dPosX, dCellW: Single;
    iColor: TAlphaColor;
    bPresent: Boolean;
begin
    bPresent := bHasData and (eAState <> dsUnknown);
    case eAState of
        dsDeployed:
            iColor := COLOR_LED;
        dsDeploying, dsRetracting:
            iColor := rColors.iAccent;
    else
        iColor := rColors.iPrimary;
    end;
    if bASwitch then
        DrawSwitch(RectF(COL_LEFT, dATop, COL_LEFT + KIT_SWITCH_W, dATop + KIT_SWITCH_H), sAName,
            eAState in [dsDeploying, dsDeployed], eAState <> dsUnknown, bHasData, dAOpacity)
    else if bPresent then
        DrawTextAt(COL_LEFT + 8, dATop + 17, sAName, 10, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True)
    else
        DrawTextAt(COL_LEFT + 8, dATop + 17, sAName, 10, iMidColor, TTextAlign.Leading, dAOpacity, True);
    dCellW := (DESIGN_W - KIT_MARGIN - PHASE_LEFT - 3 * 4) / 4;
    for iStep := 0 to High(STEPS) do
    begin
        dPosX := PHASE_LEFT + iStep * (dCellW + 4);
        if bPresent and (STEPS[iStep] = eAState) then
        begin
            FillBox(RectF(dPosX, dATop + 26, dPosX + dCellW, dATop + 36), iColor, 2, dAOpacity);
            DrawLabel(DESIGN_W - KIT_MARGIN, dATop + 17, sTr('atterr.' + STEP_KEY[iStep], STEP_TEXT[iStep]),
                TTextAlign.Trailing, dAOpacity);
        end
        else
            FillBox(RectF(dPosX, dATop + 26, dPosX + dCellW, dATop + 36), iWithAlpha(rColors.iDim, $90), 2,
                dAOpacity);
    end;
    if not bPresent and bHasData then
        DrawNote(DESIGN_W - KIT_MARGIN, dATop + 17, sTr('atterr.nonpresente', 'NON PRESENTE'),
            TTextAlign.Trailing, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.eDeviceState
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TDeploymentState
//** Scopo: Fase del dispositivo del comando (carrello o VTOL).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.eDeviceState(iACommand: Integer): TDeploymentState;
begin
    if iACommand = CMD_GEAR then
        Result := rFFrame.rVehicle.rFlight.eGear
    else
        Result := rFFrame.rVehicle.rFlight.eVtol;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.sDeviceName
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Nome del dispositivo del comando nella lingua corrente.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.sDeviceName(iACommand: Integer): string;
begin
    if iACommand = CMD_GEAR then
        Result := sTr('atterr.carrello', 'CARRELLO')
    else
        Result := sTr('atterr.vtol', 'VTOL');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.iCommandCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero dei comandi: gli interruttori CARRELLO e VTOL.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.iCommandCount: Integer;
begin
    Result := CMD_COUNT;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.rCommandRect
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro dell'interruttore del comando; vuoto se la nave non ha il dispositivo.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.rCommandRect(iACommand: Integer): TRectF;
begin
    Result := TRectF.Empty;
    if (iACommand >= 0) and (iACommand < CMD_COUNT) and (eDeviceState(iACommand) <> dsUnknown) then
        Result := RectF(COL_LEFT, DEVICE_TOP + iACommand * DEVICE_STEP, COL_LEFT + KIT_SWITCH_W,
            DEVICE_TOP + iACommand * DEVICE_STEP + KIT_SWITCH_H);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.sCommandAction
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Azione "alterna" del gioco del comando ('' = nessuna).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.sCommandAction(iACommand: Integer): string;
begin
    Result := '';
    if (iACommand < 0) or (iACommand >= CMD_COUNT) or (eDeviceState(iACommand) = dsUnknown) then
        Exit;
    if iACommand = CMD_GEAR then
        Result := 'v_toggle_landing_system'
    else
        Result := 'v_vtol_toggle';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.sCommandHint
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Testo della targhetta: cosa fa il clic.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.sCommandHint(iACommand: Integer): string;
begin
    Result := '';
    if (iACommand < 0) or (iACommand >= CMD_COUNT) then
        Exit;
    if eDeviceState(iACommand) in [dsDeploying, dsDeployed] then
        Result := sTrFmt('cmd.atterr.chiudi', 'CHIUDI %s', [sDeviceName(iACommand)])
    else
        Result := sTrFmt('cmd.atterr.apri', 'APRI %s', [sDeviceName(iACommand)]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightLandingWidget.iCommandState
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Stato dei dati che il comando cambia: la fase del dispositivo.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightLandingWidget.iCommandState(iACommand: Integer): Integer;
begin
    Result := 0;
    if (iACommand >= 0) and (iACommand < CMD_COUNT) then
        Result := Ord(eDeviceState(iACommand));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightLandingWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare nastro della quota radar, velocita' verticale, dispositivi, stati e avviso.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightLandingWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    oArrow: TPathData;
    rFlight: TTlmFlight;
    dVertical: Single;
    sValue, sText: string;
    iColor: TAlphaColor;
    bData: Boolean;
begin
    bData := bHasData;
    rFlight := rFFrame.rVehicle.rFlight;
    oState := oBeginDesign(rARect);
    try
        PaintTape(dAOpacity);

        // velocita' verticale
        dVertical := aFShown[lvVerticalSpeed];
        DrawLabel(COL_LEFT, 18, sTr('atterr.velverticale', 'VEL. VERTICALE'), TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%.1f', [dVertical]);
        if bData and (dVertical > 0) and (sValue[1] <> '-') then
            sValue := '+' + sValue;
        DrawHero(COL_LEFT, 48, sValue, COLOR_WHITE, TTextAlign.Leading, dAOpacity);
        DrawNote(160, 48, 'm/s', TTextAlign.Leading, dAOpacity);
        sText := '';
        iColor := rColors.iPrimary;
        if bData then
        begin
            if Abs(dVertical) < STABLE_VS then
                sText := sTr('atterr.stabile', 'STABILE')
            else if dVertical > 0 then
            begin
                sText := sTr('atterr.salita', 'SALITA');
                iColor := rColors.iPrimary;
            end
            else if -dVertical < SLOW_VS then
            begin
                sText := sTr('atterr.discesalenta', 'DISCESA LENTA');
                iColor := COLOR_LED;
            end
            else if -dVertical < FAST_VS then
            begin
                sText := sTr('atterr.discesa', 'DISCESA');
                iColor := rColors.iAccent;
            end
            else
            begin
                sText := sTr('atterr.discesarapida', 'DISCESA RAPIDA');
                iColor := COLOR_RED;
            end;
            if Abs(dVertical) >= STABLE_VS then
            begin
                oArrow := TPathData.Create;
                try
                    if dVertical > 0 then
                    begin
                        DrawSegment(206, 26, 206, 50, iColor, 2.5, dAOpacity);
                        oArrow.MoveTo(PointF(198, 32));
                        oArrow.LineTo(PointF(206, 22));
                        oArrow.LineTo(PointF(214, 32));
                    end
                    else
                    begin
                        DrawSegment(206, 22, 206, 46, iColor, 2.5, dAOpacity);
                        oArrow.MoveTo(PointF(198, 40));
                        oArrow.LineTo(PointF(206, 50));
                        oArrow.LineTo(PointF(214, 40));
                    end;
                    Canvas.Stroke.Thickness := 2.5;
                    Canvas.Stroke.Color := iColor;
                    Canvas.DrawPath(oArrow, dAOpacity);
                finally
                    oArrow.Free;
                end;
            end;
        end;
        DrawTextAt(222, 46, sText, KIT_LABEL_SIZE, iColor, TTextAlign.Leading, dAOpacity, True);

        // carrello e VTOL (interruttori), trasformazione (da leggere)
        PaintDevice(DEVICE_TOP, sDeviceName(CMD_GEAR), rFlight.eGear, True, dAOpacity);
        PaintDevice(DEVICE_TOP + DEVICE_STEP, sDeviceName(CMD_VTOL), rFlight.eVtol, True, dAOpacity);
        PaintDevice(DEVICE_TOP + 2 * DEVICE_STEP, sTr('atterr.trasformazione', 'TRASFORMAZIONE'),
            rFlight.eTransform, False, dAOpacity);

        // stati da leggere
        if bData and rFlight.bLanded then
            dDrawStatus(COL_LEFT, 222, sTr('volo.spia.atterrato', 'ATTERRATO'), COLOR_LED, dAOpacity)
        else if bData then
            dDrawStatus(COL_LEFT, 222, sTr('volo.involo', 'IN VOLO'), iMidColor, dAOpacity);
        if bData and rFlight.bHasSettings and rFlight.aIfcs[ifProxLanding].bActive then
            dDrawStatus(DESIGN_W - KIT_MARGIN, 222, sTr('atterr.assist', 'ASSIST. ATTERR.'), rColors.iPrimary,
                dAOpacity, TTextAlign.Trailing)
        else if bData then
            dDrawStatus(DESIGN_W - KIT_MARGIN, 222, sTr('atterr.assist', 'ASSIST. ATTERR.'), iMidColor,
                dAOpacity, TTextAlign.Trailing);

        // riga in basso: a terra o avviso di zona finale
        if not bData then
            DrawFooter(NO_VALUE, '', iMidColor, dAOpacity)
        else if rFlight.bLanded then
            DrawFooter(UpperCase(rFFrame.rVehicle.sName), sTr('atterr.aterra', 'A TERRA'), COLOR_LED, dAOpacity)
        else if (aFShown[lvRadarAltitude] < FINAL_ZONE) and (dVertical < 0) then
            DrawFooter(UpperCase(rFFrame.rVehicle.sName), sTrFmt('atterr.zonafinale', 'ZONA FINALE  ' + #$00B7 +
                '  SOTTO %d m', [FINAL_ZONE]), rColors.iAccent, dAOpacity)
        else
            DrawFooter(UpperCase(rFFrame.rVehicle.sName), '', iMidColor, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TFlightLandingWidget);

end.
