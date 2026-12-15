//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Stato
//** Scopo: Widget "Stato della nave" in stile scudi a sagoma: facce dello scudo attorno alla nave,
//**        scafo, nome e costruttore.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco vehicle della telemetria (salute,
//** scudi e facce dello scudo, nome e costruttore). Disegno "2D futuristico"
//** (anteprima approvata), nel riquadro di riferimento di Holo.Widget:
//**   - le facce dello scudo sono archi attorno alla sagoma della nave, la
//**     prima centrata davanti (in alto) e le altre in senso orario: piu'
//**     carica la faccia, piu' spesso e luminoso l'arco; sotto LOW_LEVEL
//**     l'arco passa al colore accento. Con gli scudi ma senza facce c'e' un
//**     solo anello; senza scudi un cerchio tratteggiato;
//**   - al centro la sagoma della nave vista dall'alto, con le proporzioni
//**     reali, presa da sagome.txt secondo la classe del veicolo
//**     (Holo.Ships); se il file manca o la classe non c'e', una sagoma
//**     generica. La sagoma si riempie dal basso secondo lo scafo, in verde,
//**     giallo o rosso (iShipHullColor);
//**   - a destra scudi e scafo in percentuale e una barra per faccia (al
//**     massimo MAX_FACE_ROWS);
//**   - in fondo nome e costruttore e, a destra, l'avviso: COLPITO se la spia
//**     HIT e' accesa (avviso o allarme), altrimenti la faccia piu' scarica
//**     se e' sotto LOW_LEVEL.
//** Facce, scudi e scafo arrivano come frazioni o percentuali
//** (dNormalizeRatio) e si muovono in modo morbido verso il valore ricevuto.
//***********************************************************************************************************
//***********************************************************************************************************
unit Nave.Stato;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang, Holo.Ships;

const
    /// sotto questa frazione scafo, scudi e facce passano al colore accento
    LOW_LEVEL = 0.35;
    /// centro e raggio dell'anello delle facce, nel riquadro di riferimento
    RING_X = 150;
    RING_Y = 140;
    RING_R = 112;
    /// meta' larghezza e meta' altezza del riquadro della sagoma, centrato nell'anello
    SHIP_HALF_W = 70;
    SHIP_HALF_H = 76;
    /// sagoma generica vista dall'alto (punti nel riquadro di riferimento) e sua altezza
    SHIP_TOP = 46;
    SHIP_BOTTOM = 206;
    SHIP_POINTS: array[0..17] of Single = (150, 46, 162, 92, 196, 120, 198, 142, 164, 140, 160, 176, 176, 196,
        176, 206, 150, 198);
    /// righe delle barre delle facce a destra
    MAX_FACE_ROWS = 8;

type
    /// Valori animati del widget.
    TShipValue = (svHull, svShield);

    TShipStatusWidget = class(TTelemetryWidget)
    private
        aFShown: array[TShipValue] of Single;
        aFTarget: array[TShipValue] of Single;
        aFFaces: TArray<Single>;    // facce dello scudo mostrate (animate)
        function oShipPath(out bAReal: Boolean): TPathData;
        function sAlertText(out iAColor: TAlphaColor): string;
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
//** Nome funzione: TShipStatusWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipStatusWidget.sId: string;
begin
    Result := 'nave.stato';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipStatusWidget.sDisplayName: string;
begin
    Result := sTr('widget.nave.stato', 'Stato della nave');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipStatusWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipStatusWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene lo stato di una nave o di un veicolo.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipStatusWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipStatusWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto i livelli di scafo e scudi.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: scafo e scudi sono portati a frazioni 0..1
//** (dNormalizeRatio); il numero di facce dello scudo segue quello ricevuto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    inherited;
    if not bHasData then
    begin
        aFTarget[svHull] := 0;
        aFTarget[svShield] := 0;
        Exit;
    end;
    aFTarget[svHull] := dNormalizeRatio(rAFrame.rVehicle.dHealth);
    aFTarget[svShield] := dNormalizeRatio(rAFrame.rVehicle.dShieldLevel);
    if Length(aFFaces) <> Length(rAFrame.rVehicle.aShieldFaces) then
        SetLength(aFFaces, Length(rAFrame.rVehicle.aShieldFaces));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare scafo, scudi e facce dello scudo ai valori ricevuti.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eValue: TShipValue;
    iFace: Integer;
    dTarget: Single;
begin
    for eValue := Low(TShipValue) to High(TShipValue) do
        if bAAnimate then
            aFShown[eValue] := dApproach(aFShown[eValue], aFTarget[eValue], dADeltaT)
        else
            aFShown[eValue] := aFTarget[eValue];
    for iFace := 0 to High(aFFaces) do
    begin
        dTarget := 0;
        if bHasData and (iFace <= High(rFFrame.rVehicle.aShieldFaces)) then
            dTarget := dNormalizeRatio(rFFrame.rVehicle.aShieldFaces[iFace]);
        if bAAnimate then
            aFFaces[iFace] := dApproach(aFFaces[iFace], dTarget, dADeltaT)
        else
            aFFaces[iFace] := dTarget;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: master mode (NAV / SCM / STEALTH) se noto.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipStatusWidget.sStatusText: string;
begin
    case rFFrame.rVehicle.eMasterMode of
        mmNavigation:
            Result := 'NAV';
        mmScm:
            Result := 'SCM';
        mmStealth:
            Result := 'STEALTH';
    else
        Result := inherited sStatusText;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.oShipPath
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TPathData; bAReal: Boolean
//** Scopo: Costruire la sagoma della nave vista dall'alto (va liberata da chi chiama).
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: con i dati e una sagoma per la classe del veicolo
//** (oFindShipShape) il contorno reale, il piu' grande possibile nel
//** riquadro di SHIP_HALF_W x SHIP_HALF_H attorno al centro dell'anello
//** (bAReal = True). Altrimenti la sagoma generica: SHIP_POINTS descrive la
//** meta' destra (dal muso alla coda), la meta' sinistra e' la stessa
//** specchiata attorno a RING_X.
//***********************************************************************************************************
//***********************************************************************************************************
function TShipStatusWidget.oShipPath(out bAReal: Boolean): TPathData;
var
    iPoint: Integer;
    oShape: TShipShape;
begin
    Result := TPathData.Create;
    oShape := nil;
    if bHasData then
        oShape := oFindShipShape(rFFrame.rVehicle.sClassName);
    bAReal := oShape <> nil;
    if bAReal then
    begin
        oShape.BuildPath(Result, RectF(RING_X - SHIP_HALF_W, RING_Y - SHIP_HALF_H, RING_X + SHIP_HALF_W,
            RING_Y + SHIP_HALF_H));
        Exit;
    end;
    Result.MoveTo(PointF(SHIP_POINTS[0], SHIP_POINTS[1]));
    iPoint := 1;
    while iPoint <= High(SHIP_POINTS) div 2 do
    begin
        Result.LineTo(PointF(SHIP_POINTS[iPoint * 2], SHIP_POINTS[iPoint * 2 + 1]));
        Inc(iPoint);
    end;
    iPoint := High(SHIP_POINTS) div 2 - 1;
    while iPoint >= 1 do
    begin
        Result.LineTo(PointF(2 * RING_X - SHIP_POINTS[iPoint * 2], SHIP_POINTS[iPoint * 2 + 1]));
        Dec(iPoint);
    end;
    Result.ClosePath;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.sAlertText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string; iAColor: TAlphaColor
//** Scopo: Avviso in fondo a destra: nave colpita o faccia dello scudo scarica.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: COLPITO (rosso) se la spia HIT e' in avviso o allarme;
//** altrimenti la faccia piu' scarica (accento) se e' sotto LOW_LEVEL;
//** altrimenti nessun avviso.
//***********************************************************************************************************
//***********************************************************************************************************
function TShipStatusWidget.sAlertText(out iAColor: TAlphaColor): string;
var
    iFace, iLowest: Integer;
begin
    Result := '';
    iAColor := rColors.iAccent;
    if not bHasData then
        Exit;
    if rFFrame.rVehicle.bHasAnnunciators and (rFFrame.rVehicle.aAnnunciators[anHit] in [asMinorFlashing,
        asMinorOn, asMajorFlashing, asMajorOn]) then
    begin
        iAColor := COLOR_RED;
        Exit(sTr('nave.colpito', 'COLPITO'));
    end;
    iLowest := -1;
    for iFace := 0 to High(aFFaces) do
        if (iLowest < 0) or (aFFaces[iFace] < aFFaces[iLowest]) then
            iLowest := iFace;
    if (iLowest >= 0) and (aFFaces[iLowest] < LOW_LEVEL) then
        Result := sTrFmt('nave.facciabassa', 'F%d SCARICA', [iLowest + 1]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare facce dello scudo, sagoma, percentuali, barre delle facce e avvisi.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. La faccia i occupa
//** l'arco centrato su -90 + i * passo gradi (passo = 360 / facce), con 3
//** gradi di spazio ai lati; spessore 4..14 e opacita' 0.45..1 secondo la
//** carica. Il riempimento della sagoma e' limitato (IntersectClipRect) alla
//** parte bassa del suo riquadro (GetBounds), alta quanto lo scafo. La linea
//** tratteggiata di mezzeria c'e' solo sulla sagoma generica.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState, oClip: TCanvasSaveState;
    oPath: TPathData;
    rBounds: TRectF;
    iFace, iRows: Integer;
    dStep, dLevel, dFillTop, dPosY: Single;
    bReal: Boolean;
    iColor: TAlphaColor;
    sValue, sAlert: string;
    rVehicle: TTlmVehicle;
    bData: Boolean;
begin
    bData := bHasData;
    rVehicle := rFFrame.rVehicle;
    oState := oBeginDesign(rARect);
    try
        // facce dello scudo attorno alla nave
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Cap := TStrokeCap.Flat;
        if bData and rVehicle.bHasShields and (Length(aFFaces) > 0) then
        begin
            dStep := 360 / Length(aFFaces);
            for iFace := 0 to High(aFFaces) do
            begin
                dLevel := EnsureRange(aFFaces[iFace], 0, 1);
                if dLevel < LOW_LEVEL then
                    Canvas.Stroke.Color := rColors.iAccent
                else
                    Canvas.Stroke.Color := rColors.iPrimary;
                Canvas.Stroke.Thickness := 4 + dLevel * 10;
                Canvas.DrawArc(PointF(RING_X, RING_Y), PointF(RING_R, RING_R),
                    -90 - dStep / 2 + iFace * dStep + 3, dStep - 6, dAOpacity * (0.45 + 0.55 * dLevel));
            end;
        end
        else if bData and rVehicle.bHasShields then
        begin
            Canvas.Stroke.Color := rColors.iPrimary;
            Canvas.Stroke.Thickness := 4 + aFShown[svShield] * 10;
            Canvas.DrawEllipse(RectF(RING_X - RING_R, RING_Y - RING_R, RING_X + RING_R, RING_Y + RING_R),
                dAOpacity * (0.45 + 0.55 * aFShown[svShield]));
        end
        else
        begin
            Canvas.Stroke.Color := rColors.iDim;
            Canvas.Stroke.Thickness := 2;
            Canvas.Stroke.Dash := TStrokeDash.Dash;
            Canvas.DrawEllipse(RectF(RING_X - RING_R, RING_Y - RING_R, RING_X + RING_R, RING_Y + RING_R),
                dAOpacity);
            Canvas.Stroke.Dash := TStrokeDash.Solid;
        end;

        // sagoma della nave, riempita dal basso secondo lo scafo
        oPath := oShipPath(bReal);
        try
            rBounds := oPath.GetBounds;
            Canvas.Fill.Kind := TBrushKind.Solid;
            Canvas.Fill.Color := iWithAlpha(rColors.iPrimary, $14);
            Canvas.FillPath(oPath, dAOpacity);
            dFillTop := rBounds.Bottom - rBounds.Height * EnsureRange(aFShown[svHull], 0, 1);
            oClip := Canvas.SaveState;
            try
                Canvas.IntersectClipRect(RectF(rBounds.Left - 2, dFillTop, rBounds.Right + 2,
                    rBounds.Bottom + 2));
                Canvas.Fill.Color := iWithAlpha(iShipHullColor(aFShown[svHull]), $6A);
                Canvas.FillPath(oPath, dAOpacity);
            finally
                Canvas.RestoreState(oClip);
            end;
            Canvas.Stroke.Dash := TStrokeDash.Solid;
            Canvas.Stroke.Join := TStrokeJoin.Round;
            Canvas.Stroke.Thickness := 1.5;
            Canvas.Stroke.Color := rColors.iPrimary;
            Canvas.DrawPath(oPath, dAOpacity);
        finally
            oPath.Free;
        end;
        if not bReal then
        begin
            Canvas.Stroke.Dash := TStrokeDash.Dash;
            DrawSegment(RING_X, SHIP_TOP + 10, RING_X, SHIP_BOTTOM - 8, iWithAlpha(rColors.iPrimary, $66), 1,
                dAOpacity);
            Canvas.Stroke.Dash := TStrokeDash.Solid;
        end;

        // scudi e scafo in percentuale
        DrawTextAt(250, 40, sTr('nave.scudi', 'SCUDI'), 11, rColors.iText, TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData and rVehicle.bHasShields then
            sValue := Format('%.0f%%', [aFShown[svShield] * 100]);
        if bData and rVehicle.bHasShields and (aFTarget[svShield] < LOW_LEVEL) then
            iColor := rColors.iAccent
        else
            iColor := rColors.iPrimary;
        DrawTextAt(344, 40, sValue, 15, iColor, TTextAlign.Trailing, dAOpacity, True);
        DrawTextAt(250, 66, sTr('nave.scafo', 'SCAFO'), 11, rColors.iText, TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData then
            sValue := Format('%.0f%%', [aFShown[svHull] * 100]);
        if bData and (aFTarget[svHull] < LOW_LEVEL) then
            iColor := rColors.iAccent
        else
            iColor := rColors.iPrimary;
        DrawTextAt(344, 66, sValue, 15, iColor, TTextAlign.Trailing, dAOpacity, True);
        DrawSegment(250, 80, 344, 80, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);

        // una barra per faccia
        iRows := Min(Length(aFFaces), MAX_FACE_ROWS);
        if not (bData and rVehicle.bHasShields) then
            iRows := 0;
        for iFace := 0 to iRows - 1 do
        begin
            dPosY := 98 + iFace * 20;
            dLevel := EnsureRange(aFFaces[iFace], 0, 1);
            if dLevel < LOW_LEVEL then
                iColor := rColors.iAccent
            else
                iColor := rColors.iPrimary;
            DrawTextAt(250, dPosY + 4, 'F' + IntToStr(iFace + 1), 10, rColors.iText, TTextAlign.Leading,
                dAOpacity);
            DrawLevelBar(RectF(272, dPosY - 5, 344, dPosY + 2), dLevel, iColor, dAOpacity);
        end;
        if bData and not rVehicle.bHasShields then
            DrawTextAt(250, 102, sTr('nave.senzascudi', 'SENZA SCUDI'), 10, iMidColor, TTextAlign.Leading,
                dAOpacity, True);

        // nome, costruttore e avviso
        sValue := '';
        if bData then
            sValue := UpperCase(rVehicle.sName);
        if bData and (rVehicle.sManufacturer <> '') then
            sValue := sValue + '  ' + #$00B7 + '  ' + UpperCase(rVehicle.sManufacturer);
        // nome e costruttore troppo lunghi: resta solo il nome
        if Length(sValue) > 36 then
            sValue := UpperCase(rVehicle.sName);
        DrawText(RectF(8, 274, 260, 292), sValue, 11, rColors.iText, TTextAlign.Leading, dAOpacity);
        sAlert := sAlertText(iColor);
        if (sAlert <> '') and not ((iColor = COLOR_RED) and not bBlinkOn) then
            DrawTextAt(344, 288, sAlert, 11, iColor, TTextAlign.Trailing, dAOpacity, True);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipStatusWidget);

end.
