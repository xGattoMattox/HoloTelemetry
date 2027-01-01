//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Volo.Quantico
//** Scopo: Widget "Viaggio quantico": destinazione, stato del motore quantico, carica, calibrazione,
//**        tempo all'arrivo, distanza e avanzamento del tragitto.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il viaggio quantico del blocco vehicle (dalla
//** 5.0.204: VehicleQuantumTravel). Disegno con il kit comune degli MFD
//** (Holo.Widget), nel riquadro di riferimento:
//**   - in alto la destinazione (valore grande) e, sotto, la posizione
//**     attuale (luoghi del personaggio, se il gioco li trasmette);
//**   - le fasi del motore (DrawSteps, da leggere): SPENTO, PRONTO,
//**     ALLINEAMENTO, IN VIAGGIO (colore d'accento), RAFFREDDAMENTO;
//**   - le barre della carica del motore e della calibrazione;
//**   - i riquadri ARRIVO TRA e DISTANZA;
//**   - la barra del tragitto percorso (colore d'accento);
//**   - nella riga in basso la partenza e, a destra, la fase attuale.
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
//** Nome procedura: TQuantumTravelWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare destinazione, fasi, carica, calibrazione, arrivo, distanza e tragitto.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TQuantumTravelWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rVehicle: TTlmVehicle;
    rActor: TTlmActor;
    iState, iPart, iCurrent: Integer;
    dRatio: Single;
    sValue, sLeft, sRight: string;
    aNames: array[0..High(STATES)] of string;
    iCurrentColor: TAlphaColor;
    bData, bTravel: Boolean;

    //** Barra di un valore animato (carica, calibrazione) ******************************************************
    procedure PaintRatio(dATop: Single; const sALabel: string; dARatio: Single);
    begin
        dARatio := EnsureRange(dARatio, 0, 1);
        if bData then
            DrawTextBar(RectF(KIT_MARGIN, dATop, DESIGN_W - KIT_MARGIN, dATop + 20), sALabel,
                Format('%d %%', [Round(dARatio * 100)]), dARatio, rColors.iPrimary, dAOpacity)
        else
            DrawTextBar(RectF(KIT_MARGIN, dATop, DESIGN_W - KIT_MARGIN, dATop + 20), sALabel, NO_VALUE, 0,
                rColors.iPrimary, dAOpacity);
    end;

begin
    bData := bHasData;
    rVehicle := rFFrame.rVehicle;
    rActor := rFFrame.rActor;
    bTravel := bData and (rVehicle.eQuantumState = qsTraveling);
    oState := oBeginDesign(rARect);
    try
        // destinazione e posizione attuale
        DrawLabel(KIT_MARGIN, 18, sTr('quantico.destinazione', 'DESTINAZIONE'), TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData and (rVehicle.sQtDestination <> '') then
            sValue := sFitText(UpperCase(rVehicle.sQtDestination), 20, True, DESIGN_W - 2 * KIT_MARGIN);
        DrawHero(KIT_MARGIN, 41, sValue, COLOR_WHITE, TTextAlign.Leading, dAOpacity, 20);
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
            DrawNote(KIT_MARGIN, 55, sFitText(sValue, KIT_NOTE_SIZE, True, DESIGN_W - 2 * KIT_MARGIN),
                TTextAlign.Leading, dAOpacity);
        end;

        // fasi del motore
        iCurrent := -1;
        for iState := 0 to High(STATES) do
        begin
            aNames[iState] := sTr('quantico.' + STATE_KEY[iState], STATE_TEXT[iState]);
            if bData and (rVehicle.eQuantumState = STATES[iState]) then
                iCurrent := iState;
        end;
        iCurrentColor := rColors.iPrimary;
        if bTravel then
            iCurrentColor := rColors.iAccent;
        DrawSteps(KIT_MARGIN + 14, 72, DESIGN_W - 2 * KIT_MARGIN - 28, aNames, iCurrent, iCurrentColor,
            dAOpacity);

        // carica e calibrazione
        PaintRatio(100, sTr('quantico.carica', 'CARICA MOTORE'), aFShown[qvSpool]);
        PaintRatio(125, sTr('quantico.calibrazione', 'CALIBRAZIONE'), aFShown[qvCalibration]);

        // arrivo e distanza
        DrawCard(RectF(KIT_MARGIN, 153, 172, 213), sTr('quantico.arrivo', 'ARRIVO TRA'), dAOpacity);
        sValue := NO_VALUE;
        if bTravel then
            sValue := sDurationText(rVehicle.dQtEta);
        DrawHero(KIT_MARGIN + 8, 202, sValue, COLOR_WHITE, TTextAlign.Leading, dAOpacity);
        DrawCard(RectF(180, 153, DESIGN_W - KIT_MARGIN, 213), sTr('quantico.distanza', 'DISTANZA'), dAOpacity);
        sValue := NO_VALUE;
        if bTravel or (bData and (rVehicle.dQtDistance > 0)) then
            sValue := sDistanceText(rVehicle.dQtDistance);
        DrawHero(188, 202, sValue, COLOR_WHITE, TTextAlign.Leading, dAOpacity);

        // tragitto
        dRatio := dProgress;
        sValue := NO_VALUE;
        if bTravel and (dFStartDistance > 0) then
            sValue := Format('%d %%', [Round(dRatio * 100)])
        else
            dRatio := 0;
        DrawTextBar(RectF(KIT_MARGIN, 225, DESIGN_W - KIT_MARGIN, 247),
            sTr('quantico.tragitto', 'TRAGITTO'), sValue, dRatio, rColors.iAccent, dAOpacity);

        // riga in basso: partenza e fase attuale
        sLeft := '';
        if bData and (sFDeparture <> '') and (dFStartDistance > 0) then
            sLeft := sTr('quantico.partenza', 'PARTENZA') + ': ' + sFDeparture;
        sRight := '';
        if iCurrent >= 0 then
            sRight := aNames[iCurrent];
        if bData then
            DrawFooter(sLeft, sRight, iCurrentColor, dAOpacity)
        else
            DrawFooter(NO_VALUE, '', iCurrentColor, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TQuantumTravelWidget);

end.
