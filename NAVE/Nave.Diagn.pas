//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Diagn
//** Scopo: Widget "Diagnostica": nome e tipo del veicolo, scafo, porte, luci, modalita' e avvisi.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco vehicle della telemetria. Disegno "2D
//** futuristico" (anteprima approvata), nel riquadro di riferimento di
//** Holo.Widget:
//**   - in alto nome, costruttore e classe del veicolo e, a destra, la
//**     sagoma vista dall'alto se sagome.txt la contiene (Holo.Ships),
//**     colorata secondo lo scafo; sotto il tipo (nave, veicolo di terra,
//**     gravlev, barca) con acceso quello attuale;
//**   - lo scafo in percentuale e a segmenti (accento sotto LOW_LEVEL);
//**   - due riquadri: le porte (aperte o chiuse, con il lucchetto verde se
//**     bloccate) e le luci (accese o spente, con la lampadina);
//**   - la modalita' master (NAV / SCM / STEALTH);
//**   - in fondo la modalita' operativa del personaggio (volo, combattimento,
//**     estrazione, ... dalla 5.0.204, se il gioco la trasmette), la sua
//**     posizione e il riepilogo delle spie del pannello: NESSUN GUASTO
//**     oppure il numero di avvisi e allarmi.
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
    /// segmenti della barra dello scafo
    HULL_CELLS = 20;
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
        procedure PaintLock(dAX, dAY: Single; bALocked: Boolean; dAOpacity: Single);
        function bPaintShape(dAOpacity: Single): Boolean;
    protected
        procedure Animate(dADeltaT: Single; bAAnimate: Boolean); override;
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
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
//** Scopo: Ricavare dal pacchetto lo scafo (frazione 0..1, dNormalizeRatio).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    inherited;
    if bHasData then
        dFHullTarget := dNormalizeRatio(rAFrame.rVehicle.dHealth)
    else
        dFHullTarget := 0;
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
//** Nome procedura: TShipDiagnosticsWidget.PaintLock
//** Parametri di ingresso: dAX, dAY: Single; bALocked: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il lucchetto delle porte (corpo con l'angolo in alto a sinistra in dAX, dAY).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: bloccato = verde con l'arco chiuso e la scritta BLOCC.;
//** sbloccato = attenuato con l'arco aperto e la scritta LIBERE.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.PaintLock(dAX, dAY: Single; bALocked: Boolean; dAOpacity: Single);
var
    iColor: TAlphaColor;
begin
    if bALocked then
        iColor := COLOR_LED
    else
        iColor := iMidColor;
    FillBox(RectF(dAX, dAY, dAX + 22, dAY + 18), iWithAlpha(iColor, $4C), 3, dAOpacity);
    StrokeBox(RectF(dAX, dAY, dAX + 22, dAY + 18), iColor, 1, 3, dAOpacity);
    Canvas.Stroke.Thickness := 2;
    if bALocked then
        Canvas.DrawArc(PointF(dAX + 11, dAY), PointF(7, 7), 180, 180, dAOpacity)
    else
        Canvas.DrawArc(PointF(dAX + 11, dAY - 4), PointF(7, 7), 180, 140, dAOpacity);
    if bALocked then
        DrawTextAt(dAX + 11, dAY + 31, sTr('diagn.bloccate', 'BLOCC.'), 7, iColor, TTextAlign.Center, dAOpacity,
            True)
    else
        DrawTextAt(dAX + 11, dAY + 31, sTr('diagn.libere', 'LIBERE'), 7, iColor, TTextAlign.Center, dAOpacity,
            True);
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
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDiagnosticsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
const
    VEHICLE_TYPES: array[0..3] of TVehicleType = (vtSpaceship, vtGround, vtGravlev, vtBoat);
    TYPE_KEY: array[0..3] of string = ('nave', 'terra', 'gravlev', 'barca');
    TYPE_TEXT: array[0..3] of string = ('NAVE', 'TERRA', 'GRAVLEV', 'BARCA');
    MODES: array[0..2] of TMasterMode = (mmNavigation, mmScm, mmStealth);
    MODE_TEXT: array[0..2] of string = ('NAV', 'SCM', 'STEALTH');
    MODE_LEFT: array[0..2] of Single = (80, 166, 252);
    MODE_RIGHT: array[0..2] of Single = (160, 246, 344);
var
    oState, oClip: TCanvasSaveState;
    rVehicle: TTlmVehicle;
    eLamp: TAnnunciator;
    iType, iMode, iMinors, iMajors: Integer;
    iColor: TAlphaColor;
    sValue: string;
    bData: Boolean;
    dBottomY, dBottomSize: Single;
    dTextRight: Single;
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
            DrawTextAt(8, 26, sValue, 18, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
            sValue := '';
            if bData then
            begin
                sValue := UpperCase(rVehicle.sManufacturer);
                if rVehicle.sClassName <> '' then
                    sValue := sValue + '  ' + #$00B7 + '  ' + rVehicle.sClassName;
            end;
            DrawText(RectF(8, 34, 344, 50), sValue, 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        finally
            Canvas.RestoreState(oClip);
        end;

        // tipo di veicolo
        for iType := 0 to High(VEHICLE_TYPES) do
            DrawStateLamp(RectF(8 + iType * 85, 58, 88 + iType * 85, 82), sTr('diagn.' + TYPE_KEY[iType],
                TYPE_TEXT[iType]), rColors.iPrimary, bData and (rVehicle.eType = VEHICLE_TYPES[iType]), 10,
                dAOpacity);

        // scafo
        DrawTextAt(8, 110, sTr('nave.scafo', 'SCAFO'), 11, rColors.iText, TTextAlign.Leading, dAOpacity);
        if bData and (dFHullTarget < LOW_LEVEL) then
            iColor := rColors.iAccent
        else
            iColor := rColors.iPrimary;
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%.0f%%', [dFHull * 100]);
        DrawTextAt(344, 110, sValue, 15, iColor, TTextAlign.Trailing, dAOpacity, True);
        DrawCells(RectF(8, 118, 344, 132), HULL_CELLS, Round(HULL_CELLS * EnsureRange(dFHull, 0, 1)), iColor,
            dAOpacity);

        // porte
        FillBox(RectF(8, 148, 172, 210), iWithAlpha(rColors.iPrimary, $0D), 4, dAOpacity);
        StrokeBox(RectF(8, 148, 172, 210), iWithAlpha(rColors.iPrimary, $5A), 1, 4, dAOpacity);
        DrawTextAt(18, 168, sTr('diagn.porte', 'PORTE'), 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData and rVehicle.bHasDoors then
            case rVehicle.eDoorOpen of
                doOpened:
                    sValue := sTr('diagn.aperte', 'APERTE');
                doClosed:
                    sValue := sTr('diagn.chiuse', 'CHIUSE');
            end;
        DrawTextAt(18, 196, sValue, 16, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        if bData and rVehicle.bHasDoors and (rVehicle.eDoorLock <> dlUnknown) then
            PaintLock(136, 174, rVehicle.eDoorLock = dlLocked, dAOpacity);

        // luci
        FillBox(RectF(180, 148, 344, 210), iWithAlpha(rColors.iPrimary, $0D), 4, dAOpacity);
        StrokeBox(RectF(180, 148, 344, 210), iWithAlpha(rColors.iPrimary, $5A), 1, 4, dAOpacity);
        DrawTextAt(190, 168, sTr('diagn.luci', 'LUCI'), 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData then
            if rVehicle.bLights then
                sValue := sTr('diagn.accese', 'ACCESE')
            else
                sValue := sTr('diagn.spente', 'SPENTE');
        DrawTextAt(190, 196, sValue, 16, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        if bData and rVehicle.bLights then
        begin
            FillBox(RectF(313, 173, 331, 191), iWithAlpha(COLOR_YELLOW, $D9), 9, dAOpacity);
            StrokeBox(RectF(307, 167, 337, 197), iWithAlpha(COLOR_YELLOW, $66), 1, 15, dAOpacity);
        end
        else
            StrokeBox(RectF(313, 173, 331, 191), rColors.iDim, 1.5, 9, dAOpacity);

        // modalita' master
        DrawTextAt(8, 238, sTr('diagn.modalita', 'MODALITA'''), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        for iMode := 0 to High(MODES) do
            DrawStateLamp(RectF(MODE_LEFT[iMode], 224, MODE_RIGHT[iMode], 246),
                MODE_TEXT[iMode], rColors.iPrimary, bData and rVehicle.bHasMasterMode and
                (rVehicle.eMasterMode = MODES[iMode]), 10, dAOpacity);

        // modalita' operativa (5.0.204): se c'e' la riga sotto scende di 8 punti
        dBottomY := 282;
        dBottomSize := 11;
        if bData and rFFrame.bHasActor and rFFrame.rActor.bHasState and
            (rFFrame.rActor.eOperatorMode <> omUnknown) then
        begin
            dBottomY := 290;
            dBottomSize := 10;
            DrawTextAt(8, 268, sTr('diagn.operatore', 'OPERATORE'), 10, rColors.iText, TTextAlign.Leading,
                dAOpacity);
            case rFFrame.rActor.eOperatorMode of
                omCombat, omMissile, omTurret:
                    iColor := rColors.iAccent;
                omInactive:
                    iColor := iMidColor;
            else
                iColor := rColors.iPrimary;
            end;
            FillBox(RectF(80, 254, 200, 276), iWithAlpha(iColor, $38), 3, dAOpacity);
            StrokeBox(RectF(80, 254, 200, 276), iColor, 1, 3, dAOpacity);
            DrawTextAt(140, 268.6, sOperatorModeText(rFFrame.rActor.eOperatorMode), 10, COLOR_WHITE,
                TTextAlign.Center, dAOpacity, True);
        end;

        // posizione del personaggio e riepilogo delle spie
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
        DrawTextAt(8, dBottomY, sValue, dBottomSize, rColors.iText, TTextAlign.Leading, dAOpacity, True);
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
                DrawTextAt(344, dBottomY, sTrFmt('diagn.allarmi', '%d ALLARMI  ' + #$00B7 + '  %d AVVISI',
                    [iMajors, iMinors]), 11, COLOR_RED, TTextAlign.Trailing, dAOpacity, True)
            else if iMinors > 0 then
                DrawTextAt(344, dBottomY, sTrFmt('diagn.avvisi', '%d AVVISI', [iMinors]), 11, rColors.iAccent,
                    TTextAlign.Trailing, dAOpacity, True)
            else
                DrawTextAt(344, dBottomY, sTr('diagn.nessunguasto', 'NESSUN GUASTO'), 11, COLOR_LED,
                    TTextAlign.Trailing, dAOpacity, True);
        end;
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipDiagnosticsWidget);

end.
