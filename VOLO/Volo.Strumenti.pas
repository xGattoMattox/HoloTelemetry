//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Volo.Strumenti
//** Scopo: Widget "Strumenti di volo" in stile HUD: velocita', quota, velocita' verticale, G-meter,
//**        rotta, carburanti e spie del volo.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: legge gli strumenti del blocco flight della nave
//** (FlightInstruments, FlightState). Disegno "2D futuristico" (anteprima
//** approvata), nel riquadro di riferimento di Holo.Widget (oBeginDesign):
//**   - a sinistra il nastro della velocita' e a destra quello della quota:
//**     le tacche scorrono con il valore ricevuto, che si legge nel riquadro
//**     a freccia al centro del nastro (e' il dato a muoversi, non il widget);
//**   - accanto al nastro della quota la freccia della velocita' verticale
//**     (verde in salita, colore accento in discesa) con il valore;
//**   - al centro il G-meter ad arco: zona normale fino a G_WARNING del
//**     massimo, poi zona di avviso; l'ago segue l'accelerazione;
//**   - in alto la rotta, in basso idrogeno, quantum e riserva del boost e
//**     le spie carrello, boost e atterrato. Il fondo del nastro della
//**     velocita' ha il colore dell'indicatore dell'idrogeno (primario, o
//**     accento con il carburante basso).
//** Carburanti e boost arrivano come frazioni o percentuali
//** (dNormalizeRatio). Senza dati i valori sono "--" e l'ago e' a zero.
//***********************************************************************************************************
//***********************************************************************************************************
unit Volo.Strumenti;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// oltre questa frazione del massimo il G-meter passa al colore accento
    G_WARNING = 0.85;
    /// sotto questa frazione i carburanti passano al colore accento
    FUEL_LOW = 0.15;
    /// nastri: bordo superiore e inferiore, centro (valore attuale) e pixel fra due valori scritti
    TAPE_TOP = 14;
    TAPE_BOTTOM = 250;
    TAPE_CENTER = 132;
    TAPE_STEP_PX = 24;
    /// G-meter: centro, raggio, angolo iniziale e ampiezza (gradi, in senso orario)
    GMETER_X = 176;
    GMETER_Y = 150;
    GMETER_R = 70;
    GMETER_START = 150;
    GMETER_SWEEP = 240;
    /// fondo dei riquadri dei valori sopra i nastri
    READOUT_BACK = $FF071017;

type
    /// Valori animati del widget.
    TFlightValue = (fvSpeed, fvAltitude, fvVerticalSpeed, fvGCurrent, fvGMax, fvHydrogen, fvQuantum, fvBoost);

    TFlightInstrumentsWidget = class(TTelemetryWidget)
    private
        aFShown: array[TFlightValue] of Single;
        aFTarget: array[TFlightValue] of Single;
        dFHeading: Single;          // rotta mostrata (gradi 0..360)
        dFHeadingTarget: Single;
        procedure PaintTape(dALeft, dARight, dAValue, dAStep: Single; bARightSide, bAPositiveOnly: Boolean;
            iABackColor: TAlphaColor; dAOpacity: Single);
        function iHydrogenColor: TAlphaColor;
        procedure PaintReadout(bARightSide: Boolean; const sAValue: string; dASize, dAOpacity: Single);
        procedure PaintGMeter(dAOpacity: Single);
        function sSigned(dAValue: Single): string;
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
//** Nome funzione: TFlightInstrumentsWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightInstrumentsWidget.sId: string;
begin
    Result := 'volo.strumenti';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightInstrumentsWidget.sDisplayName: string;
begin
    Result := sTr('widget.volo.strumenti', 'Strumenti di volo');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightInstrumentsWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightInstrumentsWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene gli strumenti di volo (seduti in una nave).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightInstrumentsWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle and rAFrame.rVehicle.bHasFlight and
        rAFrame.rVehicle.rFlight.bHasInstruments;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightInstrumentsWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightInstrumentsWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto i valori da mostrare.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: carburanti e boost sono portati a frazioni 0..1
//** (dNormalizeRatio, il gioco puo' inviarli come percentuali); senza dati
//** tutti i valori tornano a zero.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightInstrumentsWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame;
    bAConnected: Boolean);
var
    eValue: TFlightValue;
    rFlight: TTlmFlight;
begin
    inherited;
    if not bHasData then
    begin
        for eValue := Low(TFlightValue) to High(TFlightValue) do
            aFTarget[eValue] := 0;
        Exit;
    end;
    rFlight := rAFrame.rVehicle.rFlight;
    aFTarget[fvSpeed] := rFlight.dSpeed;
    aFTarget[fvAltitude] := rFlight.dAltitude;
    aFTarget[fvVerticalSpeed] := rFlight.dVerticalSpeed;
    aFTarget[fvGCurrent] := rFlight.rGMeter.dCurrent;
    aFTarget[fvGMax] := rFlight.rGMeter.dMax;
    aFTarget[fvHydrogen] := dNormalizeRatio(rFlight.dHydrogen);
    aFTarget[fvQuantum] := dNormalizeRatio(rFlight.dQuantum);
    aFTarget[fvBoost] := dNormalizeRatio(rFlight.dBoostReserves);
    dFHeadingTarget := rFlight.dHeading;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightInstrumentsWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare i valori mostrati a quelli ricevuti (rotta per la via piu' breve).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightInstrumentsWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eValue: TFlightValue;
begin
    for eValue := Low(TFlightValue) to High(TFlightValue) do
        if bAAnimate then
            aFShown[eValue] := dApproach(aFShown[eValue], aFTarget[eValue], dADeltaT)
        else
            aFShown[eValue] := aFTarget[eValue];
    if bAAnimate then
        dFHeading := dApproachAngle(dFHeading, dFHeadingTarget, dADeltaT)
    else
        dFHeading := dFHeadingTarget;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.sSigned
//** Parametri di ingresso: dAValue: Single
//** Parametri di uscita: Result: string
//** Scopo: Scrivere un valore intero con il segno (+ in salita, - in discesa).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightInstrumentsWidget.sSigned(dAValue: Single): string;
begin
    Result := Format('%.0f', [Abs(dAValue)]);
    if Round(dAValue) > 0 then
        Result := '+' + Result
    else if Round(dAValue) < 0 then
        Result := '-' + Result;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: ATTERRATO oppure IN VOLO.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightInstrumentsWidget.sStatusText: string;
begin
    if rFFrame.rVehicle.rFlight.bLanded then
        Result := sTr('volo.atterrato', 'ATTERRATO')
    else
        Result := sTr('volo.involo', 'IN VOLO');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightInstrumentsWidget.PaintTape
//** Parametri di ingresso: dALeft, dARight, dAValue, dAStep: Single; bARightSide, bAPositiveOnly: Boolean;
//**                        iABackColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un nastro verticale (velocita' o quota) che scorre con il valore.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: il valore attuale e' all'altezza TAPE_CENTER; ogni dAStep
//** c'e' una tacca lunga con il valore scritto (TAPE_STEP_PX unita' piu' in
//** alto per valori maggiori), a meta' una tacca corta. Il nastro di destra
//** (bARightSide) ha le tacche sul bordo sinistro e i numeri a destra di
//** esse, quello di sinistra il contrario. Con bAPositiveOnly i valori
//** negativi non vengono scritti. Il fondo del nastro e' iABackColor. Il
//** disegno e' limitato al nastro.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightInstrumentsWidget.PaintTape(dALeft, dARight, dAValue, dAStep: Single;
    bARightSide, bAPositiveOnly: Boolean; iABackColor: TAlphaColor; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    iHalf, iFirst, iLast: Integer;
    dMark, dPosY, dTick: Single;
    bMajor: Boolean;
begin
    FillBox(RectF(dALeft, TAPE_TOP, dARight, TAPE_BOTTOM), iABackColor, 0, dAOpacity);
    StrokeBox(RectF(dALeft, TAPE_TOP, dARight, TAPE_BOTTOM), iWithAlpha(rColors.iPrimary, $5A), 1, 0,
        dAOpacity);
    oState := Canvas.SaveState;
    try
        Canvas.IntersectClipRect(RectF(dALeft, TAPE_TOP, dARight, TAPE_BOTTOM));
        // mezzi passi (tacche corte) visibili attorno al valore attuale
        iFirst := Floor(dAValue / dAStep * 2) - 12;
        iLast := Ceil(dAValue / dAStep * 2) + 12;
        for iHalf := iFirst to iLast do
        begin
            dMark := iHalf * dAStep / 2;
            if bAPositiveOnly and (dMark < 0) then
                Continue;
            dPosY := TAPE_CENTER - (dMark - dAValue) / dAStep * TAPE_STEP_PX;
            bMajor := not Odd(iHalf);
            if bMajor then
                dTick := 12
            else
                dTick := 6;
            if bARightSide then
                DrawSegment(dALeft, dPosY, dALeft + dTick, dPosY, iWithAlpha(rColors.iPrimary, $B0), 1,
                    dAOpacity)
            else
                DrawSegment(dARight - dTick, dPosY, dARight, dPosY, iWithAlpha(rColors.iPrimary, $B0), 1,
                    dAOpacity);
            if bMajor then
            begin
                if bARightSide then
                    DrawTextAt(dALeft + 16, dPosY + 4, Format('%.0f', [dMark]), 11, rColors.iText,
                        TTextAlign.Leading, dAOpacity)
                else
                    DrawTextAt(dARight - 16, dPosY + 4, Format('%.0f', [dMark]), 11, rColors.iText,
                        TTextAlign.Trailing, dAOpacity);
            end;
        end;
    finally
        Canvas.RestoreState(oState);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightInstrumentsWidget.iHydrogenColor
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore dell'indicatore dell'idrogeno: accento se il carburante e' basso, altrimenti primario.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: lo usano la barra H2 e il fondo del nastro della
//** velocita', cosi' il nastro avvisa del carburante basso come la barra.
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightInstrumentsWidget.iHydrogenColor: TAlphaColor;
begin
    if bHasData and (aFTarget[fvHydrogen] < FUEL_LOW) then
        Result := rColors.iAccent
    else
        Result := rColors.iPrimary;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightInstrumentsWidget.PaintReadout
//** Parametri di ingresso: bARightSide: Boolean; sAValue: string; dASize, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il riquadro a freccia con il valore attuale al centro di un nastro.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: la punta della freccia indica la tacca del valore attuale
//** (verso destra sul nastro di sinistra, verso sinistra su quello di
//** destra); il fondo scuro copre le tacche che passano sotto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightInstrumentsWidget.PaintReadout(bARightSide: Boolean; const sAValue: string;
    dASize, dAOpacity: Single);
var
    oPath: TPathData;
begin
    oPath := TPathData.Create;
    try
        if bARightSide then
        begin
            oPath.MoveTo(PointF(348, TAPE_CENTER - 12));
            oPath.LineTo(PointF(290, TAPE_CENTER - 12));
            oPath.LineTo(PointF(280, TAPE_CENTER));
            oPath.LineTo(PointF(290, TAPE_CENTER + 12));
            oPath.LineTo(PointF(348, TAPE_CENTER + 12));
        end
        else
        begin
            oPath.MoveTo(PointF(4, TAPE_CENTER - 12));
            oPath.LineTo(PointF(62, TAPE_CENTER - 12));
            oPath.LineTo(PointF(72, TAPE_CENTER));
            oPath.LineTo(PointF(62, TAPE_CENTER + 12));
            oPath.LineTo(PointF(4, TAPE_CENTER + 12));
        end;
        oPath.ClosePath;
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := READOUT_BACK;
        Canvas.FillPath(oPath, dAOpacity);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1.5;
        Canvas.Stroke.Color := rColors.iPrimary;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    if bARightSide then
        DrawText(RectF(290, TAPE_CENTER - 12, 348, TAPE_CENTER + 12), sAValue, dASize, COLOR_WHITE,
            TTextAlign.Center, dAOpacity, True)
    else
        DrawText(RectF(4, TAPE_CENTER - 12, 64, TAPE_CENTER + 12), sAValue, dASize, COLOR_WHITE,
            TTextAlign.Center, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightInstrumentsWidget.PaintGMeter
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il G-meter ad arco con l'ago, il valore e il massimo.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: l'arco va da GMETER_START per GMETER_SWEEP gradi; sotto,
//** un arco attenuato; sopra, la zona normale (colore primario tenue) fino
//** a G_WARNING del massimo e la zona di avviso (accento). I numeri 0..max
//** sono distribuiti lungo l'arco; l'ago e' proporzionale a |G| / massimo
//** (massimo predefinito 7 se il gioco non lo invia).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightInstrumentsWidget.PaintGMeter(dAOpacity: Single);
var
    dMax, dRatio, dAngle, dWarnSweep: Single;
    iMark, iMarks: Integer;
    rCenter, rRadius: TPointF;
    sValue: string;
begin
    dMax := aFShown[fvGMax];
    if dMax <= 0.5 then
        dMax := 7;
    rCenter := PointF(GMETER_X, GMETER_Y);
    rRadius := PointF(GMETER_R, GMETER_R);
    dWarnSweep := GMETER_SWEEP * G_WARNING;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Flat;
    Canvas.Stroke.Thickness := 10;
    Canvas.Stroke.Color := rColors.iDim;
    Canvas.DrawArc(rCenter, rRadius, GMETER_START, GMETER_SWEEP, dAOpacity);
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $5A);
    Canvas.DrawArc(rCenter, rRadius, GMETER_START, dWarnSweep - 2, dAOpacity);
    Canvas.Stroke.Color := rColors.iAccent;
    Canvas.DrawArc(rCenter, rRadius, GMETER_START + dWarnSweep + 2, GMETER_SWEEP - dWarnSweep - 2, dAOpacity);

    iMarks := Max(1, Round(dMax));
    for iMark := 0 to iMarks do
    begin
        dAngle := DegToRad(GMETER_START + GMETER_SWEEP * iMark / iMarks);
        DrawText(RectF(GMETER_X + 52 * Cos(dAngle) - 10, GMETER_Y + 52 * Sin(dAngle) - 7,
            GMETER_X + 52 * Cos(dAngle) + 10, GMETER_Y + 52 * Sin(dAngle) + 7), IntToStr(iMark), 10,
            rColors.iText, TTextAlign.Center, dAOpacity);
    end;

    dRatio := 0;
    if bHasData then
        dRatio := EnsureRange(Abs(aFShown[fvGCurrent]) / dMax, 0, 1);
    dAngle := DegToRad(GMETER_START + GMETER_SWEEP * dRatio);
    DrawSegment(GMETER_X, GMETER_Y, GMETER_X + 62 * Cos(dAngle), GMETER_Y + 62 * Sin(dAngle), COLOR_WHITE, 2.5,
        dAOpacity);
    FillBox(RectF(GMETER_X - 5, GMETER_Y - 5, GMETER_X + 5, GMETER_Y + 5), rColors.iPrimary, 5, dAOpacity);

    sValue := NO_VALUE;
    if bHasData then
        sValue := Format('%.1f G', [aFShown[fvGCurrent]]);
    if dRatio > G_WARNING then
        DrawTextAt(GMETER_X, GMETER_Y + 40, sValue, 20, rColors.iAccent, TTextAlign.Center, dAOpacity, True)
    else
        DrawTextAt(GMETER_X, GMETER_Y + 40, sValue, 20, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
    DrawTextAt(GMETER_X, GMETER_Y + 56, Format('MAX %.1f', [dMax]), 10, rColors.iText, TTextAlign.Center,
        dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightInstrumentsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare nastri, G-meter, rotta, carburanti e spie del volo.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: tutto nel riquadro di riferimento (oBeginDesign / EndDesign):
//** nastro della velocita' a sinistra (passo 10 m/s), della quota a destra
//** (passo 50 m, oltre 10 km scritta in km), freccia della velocita'
//** verticale, G-meter al centro, rotta in alto, tre barre (idrogeno,
//** quantum, boost) e tre spie in basso.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightInstrumentsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rFlight: TTlmFlight;
    sValue: string;
    dVertical, dPosX: Single;
    iColor: TAlphaColor;
    bData, bMoving: Boolean;
    oArrow: TPathData;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: PaintFuel
    //** Parametri di ingresso: dAX: Single; sALabel: string; dARatio: Single; bAWarning: Boolean
    //** Parametri di uscita: nessuno
    //** Scopo: Disegnare una barra dei carburanti con la sua sigla (accento se in avviso).
    //** Data Ultima Modifica: 29/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure PaintFuel(dAX: Single; const sALabel: string; dARatio: Single; bAWarning: Boolean);
    begin
        if bAWarning then
            iColor := rColors.iAccent
        else
            iColor := rColors.iPrimary;
        DrawTextAt(dAX, 262, sALabel, 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        DrawLevelBar(RectF(dAX + 20, 254, dAX + 64, 262), dARatio, iColor, dAOpacity);
    end;

begin
    bData := bHasData;
    rFlight := rFFrame.rVehicle.rFlight;
    oState := oBeginDesign(rARect);
    try
        // nastri di velocita' e quota con i valori attuali
        // il fondo del nastro della velocita' prende il colore dell'indicatore dell'idrogeno
        PaintTape(8, 70, aFShown[fvSpeed], 10, False, True, iWithAlpha(iHydrogenColor, $2E), dAOpacity);
        PaintTape(282, 344, aFShown[fvAltitude], 50, True, False, iWithAlpha(rColors.iPrimary, $0D), dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%.0f', [aFShown[fvSpeed]]);
        PaintReadout(False, sValue, 17, dAOpacity);
        sValue := NO_VALUE;
        if bData then
            if Abs(aFShown[fvAltitude]) >= 10000 then
                sValue := Format('%.1fk', [aFShown[fvAltitude] / 1000])
            else
                sValue := Format('%.0f', [aFShown[fvAltitude]]);
        PaintReadout(True, sValue, 15, dAOpacity);
        DrawTextAt(8, 270, sTr('volo.hud.vel', 'VEL m/s'), 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        DrawTextAt(344, 270, sTr('volo.hud.quota', 'QUOTA m'), 10, rColors.iText, TTextAlign.Trailing,
            dAOpacity);

        // velocita' verticale: freccia accanto al nastro della quota
        dVertical := aFShown[fvVerticalSpeed];
        if bData and (Abs(dVertical) >= 0.5) then
        begin
            if dVertical > 0 then
                iColor := COLOR_LED
            else
                iColor := rColors.iAccent;
            oArrow := TPathData.Create;
            try
                if dVertical > 0 then
                begin
                    DrawSegment(276, 86, 276, TAPE_CENTER - 14, iColor, 2, dAOpacity);
                    oArrow.MoveTo(PointF(270, 88));
                    oArrow.LineTo(PointF(276, 78));
                    oArrow.LineTo(PointF(282, 88));
                    DrawTextAt(268, 82, sSigned(dVertical), 11, iColor, TTextAlign.Trailing, dAOpacity, True);
                end
                else
                begin
                    DrawSegment(276, TAPE_CENTER + 14, 276, 178, iColor, 2, dAOpacity);
                    oArrow.MoveTo(PointF(270, 176));
                    oArrow.LineTo(PointF(276, 186));
                    oArrow.LineTo(PointF(282, 176));
                    DrawTextAt(268, 192, sSigned(dVertical), 11, iColor, TTextAlign.Trailing, dAOpacity, True);
                end;
                oArrow.ClosePath;
                Canvas.Fill.Kind := TBrushKind.Solid;
                Canvas.Fill.Color := iColor;
                Canvas.FillPath(oArrow, dAOpacity);
            finally
                oArrow.Free;
            end;
        end;

        // G-meter e rotta
        PaintGMeter(dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('HDG %.3d', [Round(dFHeading) mod 360]) + #$00B0;
        DrawTextAt(GMETER_X, 34, sValue, 14, rColors.iAccent, TTextAlign.Center, dAOpacity, True);

        // carburanti e riserva del boost
        PaintFuel(80, 'H2', aFShown[fvHydrogen], bData and (aFTarget[fvHydrogen] < FUEL_LOW));
        PaintFuel(148, 'QT', aFShown[fvQuantum], bData and (aFTarget[fvQuantum] < FUEL_LOW));
        PaintFuel(216, 'BST', aFShown[fvBoost], bData and rFlight.bBoostCritical);

        // spie: carrello, boost, atterrato
        dPosX := 80;
        bMoving := bData and (rFlight.eGear in [dsDeploying, dsRetracting]);
        if bMoving then
            DrawStateLamp(RectF(dPosX, 276, dPosX + 62, 292), sTr('volo.spia.carrello', 'CARRELLO'),
                rColors.iAccent, bBlinkOn, 8, dAOpacity)
        else
            DrawStateLamp(RectF(dPosX, 276, dPosX + 62, 292), sTr('volo.spia.carrello', 'CARRELLO'), COLOR_LED,
                bData and (rFlight.eGear = dsDeployed), 8, dAOpacity);
        dPosX := dPosX + 67;
        if bData and rFlight.bBoostCritical then
            DrawStateLamp(RectF(dPosX, 276, dPosX + 62, 292), sTr('volo.spia.boost', 'BOOST'), COLOR_RED, True,
                8, dAOpacity)
        else
            DrawStateLamp(RectF(dPosX, 276, dPosX + 62, 292), sTr('volo.spia.boost', 'BOOST'), rColors.iPrimary,
                bData and rFlight.bBoostEngaged, 8, dAOpacity);
        dPosX := dPosX + 67;
        DrawStateLamp(RectF(dPosX, 276, dPosX + 64, 292), sTr('volo.spia.atterrato', 'ATTERRATO'), COLOR_LED,
            bData and rFlight.bLanded, 8, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TFlightInstrumentsWidget);

end.
