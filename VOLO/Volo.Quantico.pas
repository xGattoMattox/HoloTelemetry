//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Volo.Quantico
//** Scopo: Widget "Viaggio quantico": destinazione, stato del motore quantico, carica, calibrazione,
//**        tempo all'arrivo, distanza e avanzamento del tragitto.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il viaggio quantico del blocco vehicle (dalla
//** 5.0.204: VehicleQuantumTravel). Disegno "2D futuristico" (anteprima
//** approvata), nel riquadro di riferimento di Holo.Widget:
//**   - in alto la destinazione e, sotto, la posizione attuale (luoghi del
//**     personaggio, se il gioco li trasmette);
//**   - cinque spie con lo stato del motore: SPENTO, PRONTO, ALLINEAMENTO, IN
//**     VIAGGIO (colore d'accento), RAFFREDDAMENTO;
//**   - le barre della carica del motore e della calibrazione;
//**   - il tempo all'arrivo e la distanza rimanente;
//**   - la linea del tragitto con il punto raggiunto, la partenza e la
//**     percentuale percorsa.
//** Partenza e percentuale non arrivano dal gioco: all'inizio del viaggio il
//** widget annota il luogo in cui si trovava e la distanza iniziale, e
//** l'avanzamento e' 1 - distanza rimanente / distanza iniziale. Se il widget
//** nasce a viaggio iniziato la distanza iniziale e' la prima ricevuta.
//***********************************************************************************************************
//***********************************************************************************************************
unit Volo.Quantico;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// stati mostrati dalle spie, nell'ordine, con chiave di traduzione e testo
    STATES: array[0..4] of TQuantumState = (qsOff, qsIdle, qsAligning, qsTraveling, qsCooldown);
    STATE_KEY: array[0..4] of string = ('spento', 'pronto', 'allineamento', 'inviaggio', 'raffreddamento');
    STATE_TEXT: array[0..4] of string = ('SPENTO', 'PRONTO', 'ALLINEAM.', 'IN VIAGGIO', 'RAFFRED.');
    /// separatore dei luoghi
    PLACE_SEP = ' ' + #$203A + ' ';

type
    /// Valori animati del widget.
    TQtValue = (qvSpool, qvCalibration);

    TQuantumTravelWidget = class(TTelemetryWidget)
    private
        aFShown: array[TQtValue] of Single;
        aFTarget: array[TQtValue] of Single;
        eFLastState: TQuantumState;     // stato del pacchetto precedente
        dFStartDistance: Double;        // distanza all'inizio del viaggio (0 = non nota)
        sFLastPlace: string;            // luogo piu' preciso noto prima del viaggio
        sFDeparture: string;            // luogo di partenza del viaggio in corso
        function dProgress: Single;
        procedure PaintRatioBar(dAY: Single; const sALabel: string; dARatio, dAOpacity: Single);
    protected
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
//** Nome funzione: sDistanceText
//** Parametri di ingresso: dAMeters: Double
//** Parametri di uscita: Result: string
//** Scopo: Distanza con l'unita' adatta: m, km, Mm (migliaia di km) o Gm (milioni di km).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sDistanceText(dAMeters: Double): string;
begin
    if dAMeters < 1000 then
        Result := Format('%.0f m', [dAMeters])
    else if dAMeters < 1E6 then
        Result := Format('%.1f km', [dAMeters / 1E3])
    else if dAMeters < 1E9 then
        Result := Format('%.2f Mm', [dAMeters / 1E6])
    else
        Result := Format('%.2f Gm', [dAMeters / 1E9]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sDurationText
//** Parametri di ingresso: dASeconds: Single
//** Parametri di uscita: Result: string
//** Scopo: Durata come mm:ss, o h:mm:ss da un'ora in su.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sDurationText(dASeconds: Single): string;
var
    iSeconds: Integer;
begin
    iSeconds := Round(Max(0, Min(dASeconds, 359999)));
    if iSeconds >= 3600 then
        Result := Format('%d:%.2d:%.2d', [iSeconds div 3600, iSeconds div 60 mod 60, iSeconds mod 60])
    else
        Result := Format('%.2d:%.2d', [iSeconds div 60, iSeconds mod 60]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TQuantumTravelWidget.sId: string;
begin
    Result := 'volo.quantico';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TQuantumTravelWidget.sDisplayName: string;
begin
    Result := sTr('widget.volo.quantico', 'Viaggio quantico');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TQuantumTravelWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TQuantumTravelWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene il viaggio quantico della nave (dalla 5.0.204).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TQuantumTravelWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle and rAFrame.rVehicle.bHasQuantum;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Il viaggio quantico arriva solo da seduti in una nave.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TQuantumTravelWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TQuantumTravelWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto carica e calibrazione e annotare partenza e distanza iniziale del viaggio.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: finche' non si viaggia ricorda il luogo piu' preciso del
//** personaggio (ultimo della gerarchia); quando lo stato diventa IN VIAGGIO
//** quel luogo diventa la partenza e la distanza rimanente la distanza
//** iniziale (se poi ne arriva una maggiore, la si prende come iniziale).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TQuantumTravelWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    rVehicle: TTlmVehicle;
    iCount: Integer;
begin
    inherited;
    if not bHasData then
    begin
        aFTarget[qvSpool] := 0;
        aFTarget[qvCalibration] := 0;
        Exit;
    end;
    rVehicle := rAFrame.rVehicle;
    aFTarget[qvSpool] := rVehicle.dQtSpool;
    aFTarget[qvCalibration] := rVehicle.dQtCalibration;
    if rVehicle.eQuantumState = qsTraveling then
    begin
        if (eFLastState <> qsTraveling) or (rVehicle.dQtDistance > dFStartDistance) then
            dFStartDistance := rVehicle.dQtDistance;
        if eFLastState <> qsTraveling then
            sFDeparture := sFLastPlace;
    end
    else if rAFrame.bHasActor and rAFrame.rActor.bHasLocation then
    begin
        iCount := Length(rAFrame.rActor.aLocation);
        if iCount > 0 then
            sFLastPlace := UpperCase(rAFrame.rActor.aLocation[iCount - 1]);
    end;
    eFLastState := rVehicle.eQuantumState;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TQuantumTravelWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare le barre di carica e calibrazione ai valori ricevuti.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TQuantumTravelWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eValue: TQtValue;
begin
    for eValue := Low(TQtValue) to High(TQtValue) do
        if bAAnimate then
            aFShown[eValue] := dApproach(aFShown[eValue], aFTarget[eValue], dADeltaT)
        else
            aFShown[eValue] := aFTarget[eValue];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: lo stato del motore quantico.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TQuantumTravelWidget.sStatusText: string;
var
    iState: Integer;
begin
    for iState := 0 to High(STATES) do
        if STATES[iState] = rFFrame.rVehicle.eQuantumState then
            Exit(sTr('quantico.' + STATE_KEY[iState], STATE_TEXT[iState]));
    Result := inherited sStatusText;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TQuantumTravelWidget.dProgress
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Frazione del tragitto percorsa (0..1).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: in viaggio 1 - distanza rimanente / distanza iniziale;
//** nel raffreddamento subito dopo un viaggio 1 (arrivati); altrimenti 0.
//***********************************************************************************************************
//***********************************************************************************************************
function TQuantumTravelWidget.dProgress: Single;
begin
    Result := 0;
    if not bHasData then
        Exit;
    case rFFrame.rVehicle.eQuantumState of
        qsTraveling:
            if dFStartDistance > 0 then
                Result := EnsureRange(1 - rFFrame.rVehicle.dQtDistance / dFStartDistance, 0, 1);
        qsCooldown:
            if dFStartDistance > 0 then
                Result := 1;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TQuantumTravelWidget.PaintRatioBar
//** Parametri di ingresso: dAY: Single; sALabel: string; dARatio, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una barra a tutta larghezza con nome e percentuale (base del testo in dAY).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TQuantumTravelWidget.PaintRatioBar(dAY: Single; const sALabel: string; dARatio, dAOpacity: Single);
var
    sValue: string;
begin
    dARatio := EnsureRange(dARatio, 0, 1);
    DrawTextAt(8, dAY, sALabel, 10, rColors.iText, TTextAlign.Leading, dAOpacity);
    sValue := NO_VALUE;
    if bHasData then
        sValue := Format('%d%%', [Round(dARatio * 100)]);
    DrawTextAt(344, dAY, sValue, 14, rColors.iPrimary, TTextAlign.Trailing, dAOpacity, True);
    FillBox(RectF(8, dAY + 6, 344, dAY + 14), iWithAlpha(rColors.iPrimary, $24), 0, dAOpacity);
    if bHasData and (dARatio > 0) then
        FillBox(RectF(8, dAY + 6, 8 + 336 * dARatio, dAY + 14), rColors.iPrimary, 0, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TQuantumTravelWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare destinazione, stato, carica, calibrazione, arrivo, distanza e tragitto.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TQuantumTravelWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rVehicle: TTlmVehicle;
    rActor: TTlmActor;
    iState, iPart: Integer;
    dRatio, dPosX: Single;
    sValue: string;
    bData, bTravel: Boolean;
begin
    bData := bHasData;
    rVehicle := rFFrame.rVehicle;
    rActor := rFFrame.rActor;
    bTravel := bData and (rVehicle.eQuantumState = qsTraveling);
    oState := oBeginDesign(rARect);
    try
        // destinazione e posizione attuale
        DrawTextAt(8, 24, sTr('quantico.destinazione', 'DESTINAZIONE'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        if bData and (rVehicle.sQtDestination <> '') then
            sValue := sFitText(UpperCase(rVehicle.sQtDestination), 20, True, 336);
        DrawTextAt(8, 46, sValue, 20, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        if bData and rFFrame.bHasActor and rActor.bHasLocation and (Length(rActor.aLocation) > 0) then
        begin
            sValue := '';
            for iPart := 0 to High(rActor.aLocation) do
            begin
                if iPart > 0 then
                    sValue := sValue + PLACE_SEP;
                sValue := sValue + UpperCase(rActor.aLocation[iPart]);
            end;
            sValue := sTr('quantico.posizione', 'POSIZIONE') + '  ' + sValue;
            DrawTextAt(8, 62, sFitText(sValue, 10, False, 336), 10, rColors.iText, TTextAlign.Leading,
                dAOpacity);
        end;

        // stato del motore
        for iState := 0 to High(STATES) do
        begin
            if STATES[iState] = qsTraveling then
                DrawStateLamp(RectF(8 + iState * 68, 76, 72 + iState * 68, 98),
                    sTr('quantico.' + STATE_KEY[iState], STATE_TEXT[iState]), rColors.iAccent,
                    bData and (rVehicle.eQuantumState = STATES[iState]), 9, dAOpacity)
            else
                DrawStateLamp(RectF(8 + iState * 68, 76, 72 + iState * 68, 98),
                    sTr('quantico.' + STATE_KEY[iState], STATE_TEXT[iState]), rColors.iPrimary,
                    bData and (rVehicle.eQuantumState = STATES[iState]), 9, dAOpacity);
        end;

        // carica e calibrazione
        PaintRatioBar(124, sTr('quantico.carica', 'CARICA MOTORE'), aFShown[qvSpool], dAOpacity);
        PaintRatioBar(156, sTr('quantico.calibrazione', 'CALIBRAZIONE'), aFShown[qvCalibration], dAOpacity);
        DrawSegment(8, 184, 344, 184, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);

        // arrivo e distanza
        DrawTextAt(8, 206, sTr('quantico.arrivo', 'ARRIVO TRA'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        if bTravel then
            sValue := sDurationText(rVehicle.dQtEta);
        DrawTextAt(8, 236, sValue, 28, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        DrawTextAt(184, 206, sTr('quantico.distanza', 'DISTANZA'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        if bTravel or (bData and (rVehicle.dQtDistance > 0)) then
            sValue := sDistanceText(rVehicle.dQtDistance);
        DrawTextAt(184, 236, sValue, 28, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);

        // tragitto
        dRatio := dProgress;
        dPosX := 8 + 336 * dRatio;
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Dash;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $40);
        Canvas.DrawLine(PointF(8, 262), PointF(344, 262), dAOpacity);
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        if dRatio > 0 then
        begin
            DrawSegment(8, 262, dPosX, 262, rColors.iAccent, 2, dAOpacity);
            FillBox(RectF(dPosX - 5, 257, dPosX + 5, 267), rColors.iAccent, 5, dAOpacity);
        end;
        StrokeBox(RectF(339, 257, 349, 267), rColors.iPrimary, 1.5, 5, dAOpacity);
        if bData and (sFDeparture <> '') and (dFStartDistance > 0) then
        begin
            sValue := sTr('quantico.partenza', 'PARTENZA') + ': ' + sFDeparture;
            DrawTextAt(8, 284, sFitText(sValue, 10, False, 200), 10, rColors.iText, TTextAlign.Leading,
                dAOpacity);
        end;
        if bTravel and (dFStartDistance > 0) then
            DrawTextAt(344, 284, sTrFmt('quantico.tragitto', '%d%% DEL TRAGITTO', [Round(dRatio * 100)]), 10,
                rColors.iAccent, TTextAlign.Trailing, dAOpacity, True);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TQuantumTravelWidget);

end.
