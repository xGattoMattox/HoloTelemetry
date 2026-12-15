//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Ambiente
//** Scopo: Widget "Ambiente": radiazioni, aria respirabile, temperatura esterna, pressione,
//**        gravita' e intossicazione del personaggio.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco actor della telemetria (ActorEnvironment
//** e alcuni valori di ActorVitals). Disegno "2D futuristico" (anteprima
//** approvata), nel riquadro di riferimento di Holo.Widget:
//**   - a sinistra il dosimetro ad arco delle radiazioni con tre zone (verde,
//**     accento, rosso) e l'ago;
//**   - a destra l'aria (respirabile o no), temperatura esterna, pressione e
//**     gravita', e un termometro da TEMP_MIN a TEMP_MAX gradi;
//**   - sotto l'intossicazione a celle;
//**   - in fondo, se il gioco la trasmette (dalla 5.0.204), la posizione
//**     (sistema > pianeta > luogo), la giurisdizione e la zona di armistizio;
//**     altrimenti la posizione del personaggio (a piedi, EVA, seduto) e il
//**     livello delle radiazioni a parole.
//** Lo schema del gioco non indica le unita' di misura: radiazioni e
//** pressione sono mostrate come arrivano, la scala del dosimetro va da 0 a
//** RAD_MAX e quella dell'intossicazione da 0 a TOX_CELLS (i valori oltre
//** riempiono la scala). Se in LIVE i valori risultassero su scale diverse
//** bastera' cambiare queste costanti.
//***********************************************************************************************************
//***********************************************************************************************************
unit Pil.Ambiente;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// fondo scala del dosimetro e soglie delle zone (frazioni della scala)
    RAD_MAX = 10;
    RAD_WARN = 0.5;
    RAD_DANGER = 0.75;
    /// dosimetro: centro, raggio, angolo iniziale e ampiezza (gradi, in senso orario)
    DOSE_X = 96;
    DOSE_Y = 116;
    DOSE_R = 72;
    DOSE_START = 150;
    DOSE_SWEEP = 240;
    /// termometro esterno (gradi)
    TEMP_MIN = -80;
    TEMP_MAX = 80;
    /// oltre questa temperatura esterna il valore e' in rosso
    TEMP_HOT = 45;
    /// celle dell'intossicazione
    TOX_CELLS = 10;

type
    /// Valori animati del widget.
    TEnvValue = (evRadiation, evTemp);

    TPilotEnvironmentWidget = class(TTelemetryWidget)
    private
        aFShown: array[TEnvValue] of Single;
        aFTarget: array[TEnvValue] of Single;
        procedure PaintDosimeter(dAOpacity: Single);
        procedure PaintLocation(const rAActor: TTlmActor; dAOpacity: Single);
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
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
    end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEnvironmentWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEnvironmentWidget.sId: string;
begin
    Result := 'pil.ambiente';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEnvironmentWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEnvironmentWidget.sDisplayName: string;
begin
    Result := sTr('widget.pil.ambiente', 'Ambiente');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEnvironmentWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEnvironmentWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEnvironmentWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEnvironmentWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEnvironmentWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene l'ambiente attorno al personaggio.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEnvironmentWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasActor and rAFrame.rActor.bHasEnvironment;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEnvironmentWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto radiazioni e temperatura esterna (valori animati).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEnvironmentWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    inherited;
    if not bHasData then
    begin
        aFTarget[evRadiation] := 0;
        aFTarget[evTemp] := 0;
        Exit;
    end;
    aFTarget[evRadiation] := Max(0, rAFrame.rActor.dRadiation);
    aFTarget[evTemp] := rAFrame.rActor.dExternalTemp;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEnvironmentWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare ago del dosimetro e termometro ai valori ricevuti.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEnvironmentWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eValue: TEnvValue;
begin
    for eValue := Low(TEnvValue) to High(TEnvValue) do
        if bAAnimate then
            aFShown[eValue] := dApproach(aFShown[eValue], aFTarget[eValue], dADeltaT)
        else
            aFShown[eValue] := aFTarget[eValue];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEnvironmentWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: posizione del personaggio (A PIEDI, EVA, SEDUTO).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotEnvironmentWidget.sStatusText: string;
begin
    case rFFrame.rActor.eLocomotion of
        loOnFoot:
            Result := sTr('vitali.apiedi', 'A PIEDI');
        loEva:
            Result := sTr('vitali.eva', 'EVA');
        loSeated:
            Result := sTr('vitali.seduto', 'SEDUTO');
    else
        Result := inherited sStatusText;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEnvironmentWidget.PaintDosimeter
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il dosimetro delle radiazioni: zone, tacche, ago e valore.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: l'arco va da DOSE_START per DOSE_SWEEP gradi: verde fino a
//** RAD_WARN della scala, accento fino a RAD_DANGER, rosso oltre; nove tacche
//** e l'ago proporzionale a radiazioni / RAD_MAX (al massimo fondo scala).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEnvironmentWidget.PaintDosimeter(dAOpacity: Single);
var
    rCenter, rRadius: TPointF;
    dAngle, dRatio: Single;
    iTick: Integer;
    sValue: string;
begin
    rCenter := PointF(DOSE_X, DOSE_Y);
    rRadius := PointF(DOSE_R, DOSE_R);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Flat;
    Canvas.Stroke.Thickness := 10;
    Canvas.Stroke.Color := COLOR_GREEN;
    Canvas.DrawArc(rCenter, rRadius, DOSE_START + 1, DOSE_SWEEP * RAD_WARN - 2, dAOpacity * 0.85);
    Canvas.Stroke.Color := rColors.iAccent;
    Canvas.DrawArc(rCenter, rRadius, DOSE_START + DOSE_SWEEP * RAD_WARN + 1,
        DOSE_SWEEP * (RAD_DANGER - RAD_WARN) - 2, dAOpacity * 0.85);
    Canvas.Stroke.Color := COLOR_RED;
    Canvas.DrawArc(rCenter, rRadius, DOSE_START + DOSE_SWEEP * RAD_DANGER + 1,
        DOSE_SWEEP * (1 - RAD_DANGER) - 2, dAOpacity * 0.85);
    for iTick := 0 to 8 do
    begin
        dAngle := DegToRad(DOSE_START + iTick * DOSE_SWEEP / 8);
        DrawSegment(DOSE_X + (DOSE_R - 14) * Cos(dAngle), DOSE_Y + (DOSE_R - 14) * Sin(dAngle),
            DOSE_X + (DOSE_R - 8) * Cos(dAngle), DOSE_Y + (DOSE_R - 8) * Sin(dAngle),
            iWithAlpha(rColors.iText, $B0), 1, dAOpacity);
    end;
    dRatio := 0;
    if bHasData then
        dRatio := EnsureRange(aFShown[evRadiation] / RAD_MAX, 0, 1);
    dAngle := DegToRad(DOSE_START + DOSE_SWEEP * dRatio);
    DrawSegment(DOSE_X, DOSE_Y, DOSE_X + 60 * Cos(dAngle), DOSE_Y + 60 * Sin(dAngle), COLOR_WHITE, 2.5,
        dAOpacity);
    FillBox(RectF(DOSE_X - 5, DOSE_Y - 5, DOSE_X + 5, DOSE_Y + 5), rColors.iAccent, 5, dAOpacity);
    sValue := NO_VALUE;
    if bHasData then
        sValue := Format('%.1f', [aFShown[evRadiation]]);
    DrawTextAt(DOSE_X, DOSE_Y + 36, sValue, 22, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
    DrawTextAt(DOSE_X, DOSE_Y + 52, sTr('ambiente.radiazioni', 'RADIAZIONI'), 9, rColors.iText,
        TTextAlign.Center, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEnvironmentWidget.PaintLocation
//** Parametri di ingresso: rAActor: TTlmActor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare in fondo posizione, giurisdizione e zona di armistizio.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: i luoghi vanno dal piu' generale al piu' preciso, uniti
//** da LOCATION_SEP; se non ci stanno si tolgono quelli iniziali (sostituiti
//** da "...") perche' il luogo piu' preciso e' il piu' utile. A destra la
//** zona di armistizio: verde se ci si e' dentro, colore d'accento se no.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEnvironmentWidget.PaintLocation(const rAActor: TTlmActor; dAOpacity: Single);
const
    LOCATION_SEP = ' ' + #$203A + ' ';
    LOCATION_X = 64;
    RIGHT_X = 344;
var
    aParts: TArray<string>;
    sPath, sValue: string;
    iFirst, iPart: Integer;
    iColor: TAlphaColor;
    rChip: TRectF;
begin
    DrawTextAt(8, 262, sTr('ambiente.posizione', 'POSIZIONE'), 10, iMidColor, TTextAlign.Leading, dAOpacity);
    aParts := nil;
    for iPart := 0 to High(rAActor.aLocation) do
        if Trim(rAActor.aLocation[iPart]) <> '' then
            aParts := aParts + [UpperCase(Trim(rAActor.aLocation[iPart]))];
    sPath := NO_VALUE;
    iFirst := 0;
    while iFirst <= High(aParts) do
    begin
        sPath := '';
        if iFirst > 0 then
            sPath := '...' + LOCATION_SEP;
        for iPart := iFirst to High(aParts) do
        begin
            if iPart > iFirst then
                sPath := sPath + LOCATION_SEP;
            sPath := sPath + aParts[iPart];
        end;
        if (iFirst = High(aParts)) or (sFitText(sPath, 11, True, RIGHT_X - LOCATION_X) = sPath) then
            Break;
        Inc(iFirst);
    end;
    sPath := sFitText(sPath, 11, True, RIGHT_X - LOCATION_X);
    DrawTextAt(LOCATION_X, 262, sPath, 11, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);

    sValue := sTr('ambiente.giurisdizione', 'GIURISDIZIONE') + '  ';
    if rAActor.sJurisdiction <> '' then
        sValue := sValue + UpperCase(rAActor.sJurisdiction)
    else
        sValue := sValue + NO_VALUE;
    DrawTextAt(8, 284, sFitText(sValue, 10, False, 224), 10, rColors.iText, TTextAlign.Leading, dAOpacity);

    rChip := RectF(240, 270, RIGHT_X, 290);
    if rAActor.bArmistice then
    begin
        iColor := COLOR_LED;
        sValue := sTr('ambiente.armistizio', 'ARMISTIZIO');
    end
    else
    begin
        iColor := rColors.iAccent;
        sValue := sTr('ambiente.noarmistizio', 'NO ARMISTIZIO');
    end;
    FillBox(rChip, iWithAlpha(iColor, $33), 3, dAOpacity);
    StrokeBox(rChip, iColor, 1, 3, dAOpacity);
    DrawTextAt(rChip.CenterPoint.X, 284, sValue, 10, iColor, TTextAlign.Center, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEnvironmentWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare dosimetro, aria, valori, termometro, intossicazione e riepilogo.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEnvironmentWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rActor: TTlmActor;
    rBox: TRectF;
    dRatio, dZeroX: Single;
    iColor: TAlphaColor;
    sValue, sState: string;
    bData: Boolean;
begin
    bData := bHasData;
    rActor := rFFrame.rActor;
    oState := oBeginDesign(rARect);
    try
        PaintDosimeter(dAOpacity);

        // aria respirabile
        rBox := RectF(184, 14, 344, 54);
        if not bData then
            iColor := rColors.iDim
        else if rActor.bBreathable then
            iColor := COLOR_LED
        else
            iColor := rColors.iAccent;
        FillBox(rBox, iWithAlpha(iColor, $33), 4, dAOpacity);
        StrokeBox(rBox, iColor, 1.5, 4, dAOpacity);
        DrawTextAt(264, 31, sTr('ambiente.aria', 'ARIA'), 10, iColor, TTextAlign.Center, dAOpacity, True);
        if not bData then
            sValue := NO_VALUE
        else if rActor.bBreathable then
            sValue := sTr('ambiente.respirabile', 'RESPIRABILE')
        else
            sValue := sTr('ambiente.nonrespirabile', 'NON RESPIRABILE');
        DrawTextAt(264, 47, sValue, 13, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);

        // temperatura esterna, pressione, gravita'
        DrawTextAt(184, 82, sTr('ambiente.temperatura', 'TEMP. ESTERNA'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        iColor := rColors.iPrimary;
        if bData then
        begin
            sValue := Format('%.0f', [aFShown[evTemp]]) + #$00B0 + 'C';
            if aFShown[evTemp] < 0 then
                iColor := COLOR_BLUE
            else if aFShown[evTemp] > TEMP_HOT then
                iColor := COLOR_RED;
        end;
        DrawTextAt(344, 82, sValue, 14, iColor, TTextAlign.Trailing, dAOpacity, True);
        DrawTextAt(184, 110, sTr('ambiente.pressione', 'PRESSIONE'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%.2f', [rActor.dPressure]);
        DrawTextAt(344, 110, sValue, 14, rColors.iPrimary, TTextAlign.Trailing, dAOpacity, True);
        DrawTextAt(184, 138, sTr('vitali.gravita', 'GRAVITA'''), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%.2f g', [rActor.dGravity]);
        DrawTextAt(344, 138, sValue, 14, rColors.iPrimary, TTextAlign.Trailing, dAOpacity, True);

        // termometro esterno: da TEMP_MIN a TEMP_MAX, con lo zero segnato
        DrawTextAt(184, 172, IntToStr(TEMP_MIN), 9, iMidColor, TTextAlign.Leading, dAOpacity);
        DrawTextAt(344, 172, '+' + IntToStr(TEMP_MAX), 9, iMidColor, TTextAlign.Trailing, dAOpacity);
        dRatio := 0;
        if bData then
            dRatio := (aFShown[evTemp] - TEMP_MIN) / (TEMP_MAX - TEMP_MIN);
        if aFShown[evTemp] < 0 then
            iColor := COLOR_BLUE
        else if aFShown[evTemp] > TEMP_HOT then
            iColor := COLOR_RED
        else
            iColor := rColors.iPrimary;
        DrawLevelBar(RectF(184, 178, 344, 186), dRatio, iColor, dAOpacity);
        dZeroX := 184 + 160 * (0 - TEMP_MIN) / (TEMP_MAX - TEMP_MIN);
        DrawSegment(dZeroX, 174, dZeroX, 190, iWithAlpha(rColors.iText, $99), 1, dAOpacity);

        // intossicazione
        DrawSegment(8, 214, 344, 214, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);
        DrawTextAt(8, 238, sTr('ambiente.intossicazione', 'INTOSSICAZIONE'), 10, rColors.iText,
            TTextAlign.Leading, dAOpacity);
        if bData then
            DrawCells(RectF(120, 227, 296, 241), TOX_CELLS, Min(rActor.iIntoxication, TOX_CELLS), COLOR_YELLOW,
                dAOpacity)
        else
            DrawCells(RectF(120, 227, 296, 241), TOX_CELLS, 0, COLOR_YELLOW, dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%d/%d', [rActor.iIntoxication, TOX_CELLS]);
        DrawTextAt(344, 238, sValue, 13, COLOR_YELLOW, TTextAlign.Trailing, dAOpacity, True);

        // posizione nel mondo (5.0.204), altrimenti posizione del personaggio e livello delle radiazioni
        if bData and rActor.bHasLocation then
        begin
            PaintLocation(rActor, dAOpacity);
            Exit;
        end;
        sState := '';
        if bData and rActor.bHasState then
            case rActor.eLocomotion of
                loOnFoot:
                    sState := sTr('vitali.apiedi', 'A PIEDI');
                loEva:
                    sState := sTr('vitali.eva', 'EVA');
                loSeated:
                    sState := sTr('vitali.seduto', 'SEDUTO');
            end;
        DrawTextAt(8, 282, sState, 11, rColors.iText, TTextAlign.Leading, dAOpacity, True);
        if bData then
        begin
            dRatio := aFShown[evRadiation] / RAD_MAX;
            if dRatio >= RAD_DANGER then
                DrawTextAt(344, 282, sTr('ambiente.radalte', 'RADIAZIONI ALTE'), 10, COLOR_RED,
                    TTextAlign.Trailing, dAOpacity, True)
            else if dRatio >= RAD_WARN then
                DrawTextAt(344, 282, sTr('ambiente.radmoderate', 'RADIAZIONI MODERATE'), 10, rColors.iAccent,
                    TTextAlign.Trailing, dAOpacity, True)
            else
                DrawTextAt(344, 282, sTr('ambiente.radbasse', 'RADIAZIONI BASSE'), 10, COLOR_GREEN,
                    TTextAlign.Trailing, dAOpacity, True);
        end;
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TPilotEnvironmentWidget);

end.
