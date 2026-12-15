//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Prestazioni
//** Scopo: Widget "Prestazioni": FPS e tempi del client, FPS del server, rete, memoria video,
//**        pacchetti della telemetria persi e andamento degli FPS.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge le informazioni di debug della partita (dalla
//** 5.0.204: GameFrame.debug, inviate dal gioco solo se attive). Disegno "2D
//** futuristico" (anteprima approvata), nel riquadro di riferimento di
//** Holo.Widget:
//**   - in alto gli FPS del client e del server (con gli scatti del server);
//**     in avviso sotto FPS_WARN, in rosso sotto FPS_BAD;
//**   - a sinistra i tempi di frame, thread principale, thread di render e
//**     GPU; a destra ping, pacchetti di rete persi, traffico in entrata e in
//**     uscita e pacchetti della telemetria persi (contati da Holo.Telemetry
//**     con il numero progressivo dei pacchetti);
//**   - la memoria video usata sul totale, con la barra;
//**   - il grafico degli FPS del client negli ultimi HISTORY_LEN secondi (un
//**     campione al secondo);
//**   - in fondo lo shard e la data e l'ora dell'universo.
//***********************************************************************************************************
//***********************************************************************************************************
unit Pil.Prestazioni;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math, System.DateUtils,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// soglie degli FPS (sotto FPS_WARN avviso, sotto FPS_BAD allarme)
    FPS_WARN = 30;
    FPS_BAD = 20;
    /// campioni del grafico (uno al secondo) e fondo scala minimo
    HISTORY_LEN = 20;
    HISTORY_MIN_SCALE = 60;
    /// grafico: base e altezza
    GRAPH_BOTTOM = 262;
    GRAPH_H = 34;
    /// oltre questa frazione della memoria video la barra e' in avviso
    VRAM_WARN = 0.9;

type
    TGamePerformanceWidget = class(TTelemetryWidget)
    private
        aFHistory: TArray<Single>;      // FPS del client, il piu' vecchio per primo
        dFSampleClock: Single;          // secondi dall'ultimo campione
        function iFpsColor(dAFps: Single; iANormal: TAlphaColor): TAlphaColor;
        procedure PaintRow(dAX, dARight, dAY: Single; const sALabel, sAValue: string; iAColor: TAlphaColor;
            dAOpacity: Single);
        procedure PaintHistory(dAOpacity: Single);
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
        function sNoDataHint: string; override;
    end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TGamePerformanceWidget.sId: string;
begin
    Result := 'pil.prestazioni';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TGamePerformanceWidget.sDisplayName: string;
begin
    Result := sTr('widget.pil.prestazioni', 'Prestazioni');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TGamePerformanceWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TGamePerformanceWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene le informazioni di debug della partita (dalla 5.0.204).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TGamePerformanceWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasGame and rAFrame.rGame.bHasDebug;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.sNoDataHint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Spiegazione dell'MFD attenuato: il gioco invia le prestazioni solo con le informazioni di debug.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TGamePerformanceWidget.sNoDataHint: string;
begin
    if bConnected and rFFrame.bHasGame then
        Result := sTr('prestazioni.nodata.hint', 'IL GIOCO INVIA LE PRESTAZIONI SOLO CON IL DEBUG ATTIVO')
    else
        Result := inherited sNoDataHint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: FPS del client.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TGamePerformanceWidget.sStatusText: string;
begin
    Result := Format('%d FPS', [Round(rFFrame.rGame.dFps)]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TGamePerformanceWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere al grafico un campione degli FPS del client ogni secondo.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: senza dati non si campiona (il grafico resta com'era);
//** si tengono gli ultimi HISTORY_LEN campioni.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
begin
    dFSampleClock := dFSampleClock + dADeltaT;
    if dFSampleClock < 1 then
        Exit;
    dFSampleClock := 0;
    if not bHasData then
        Exit;
    aFHistory := aFHistory + [Max(0, rFFrame.rGame.dFps)];
    if Length(aFHistory) > HISTORY_LEN then
        Delete(aFHistory, 0, Length(aFHistory) - HISTORY_LEN);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TGamePerformanceWidget.iFpsColor
//** Parametri di ingresso: dAFps: Single; iANormal: TAlphaColor
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore di un valore di FPS: rosso sotto FPS_BAD, accento sotto FPS_WARN, altrimenti iANormal.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TGamePerformanceWidget.iFpsColor(dAFps: Single; iANormal: TAlphaColor): TAlphaColor;
begin
    if dAFps < FPS_BAD then
        Result := COLOR_RED
    else if dAFps < FPS_WARN then
        Result := rColors.iAccent
    else
        Result := iANormal;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TGamePerformanceWidget.PaintRow
//** Parametri di ingresso: dAX, dARight, dAY: Single; sALabel, sAValue: string; iAColor: TAlphaColor;
//**                         dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una riga con il nome a sinistra (da dAX) e il valore a destra (fino a dARight).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.PaintRow(dAX, dARight, dAY: Single; const sALabel, sAValue: string;
    iAColor: TAlphaColor; dAOpacity: Single);
begin
    DrawTextAt(dAX, dAY, sALabel, 10, rColors.iText, TTextAlign.Leading, dAOpacity);
    DrawTextAt(dARight, dAY, sAValue, 12, iAColor, TTextAlign.Trailing, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TGamePerformanceWidget.PaintHistory
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il grafico degli FPS del client (linea verde sopra la base).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: i campioni sono distribuiti sull'intera larghezza (il
//** piu' recente a destra); il fondo scala e' il massimo fra
//** HISTORY_MIN_SCALE e il campione piu' alto aumentato del 10%.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.PaintHistory(dAOpacity: Single);
var
    oPath: TPathData;
    iSample: Integer;
    dScale, dStep, dPosX, dPosY: Single;
begin
    DrawTextAt(8, 222, sTrFmt('prestazioni.grafico', 'FPS ULTIMI %d s', [HISTORY_LEN]), 9, iMidColor,
        TTextAlign.Leading, dAOpacity);
    DrawSegment(8, GRAPH_BOTTOM, 344, GRAPH_BOTTOM, iWithAlpha(rColors.iPrimary, $40), 1, dAOpacity);
    if Length(aFHistory) < 2 then
        Exit;
    dScale := HISTORY_MIN_SCALE;
    for iSample := 0 to High(aFHistory) do
        dScale := Max(dScale, aFHistory[iSample] * 1.1);
    dStep := 336 / (HISTORY_LEN - 1);
    oPath := TPathData.Create;
    try
        for iSample := 0 to High(aFHistory) do
        begin
            dPosX := 344 - (High(aFHistory) - iSample) * dStep;
            dPosY := GRAPH_BOTTOM - GRAPH_H * aFHistory[iSample] / dScale;
            if iSample = 0 then
                oPath.MoveTo(PointF(dPosX, dPosY))
            else
                oPath.LineTo(PointF(dPosX, dPosY));
        end;
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Join := TStrokeJoin.Round;
        Canvas.Stroke.Thickness := 1.6;
        Canvas.Stroke.Color := COLOR_LED;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TGamePerformanceWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare FPS, tempi, rete, telemetria persa, memoria video, grafico, shard e ora dell'universo.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rGame: TTlmGame;
    dRatio, dUnitX: Single;
    iColor: TAlphaColor;
    sValue: string;
    bData: Boolean;

    {S}
    {S}
    //** Autore: Citizen GattoMatto
    //** Nome funzione: sOrNone
    //** Parametri di ingresso: sAText: string
    //** Parametri di uscita: Result: string
    //** Scopo: Il testo se ci sono dati, altrimenti "--".
    //** Data Ultima Modifica: 14/12/2026
    {S}
    {S}
    function sOrNone(const sAText: string): string;
    begin
        if bData then
            Result := sAText
        else
            Result := NO_VALUE;
    end;

begin
    bData := bHasData;
    rGame := rFFrame.rGame;
    oState := oBeginDesign(rARect);
    try
        // FPS del client e del server
        DrawTextAt(8, 24, sTr('prestazioni.fpsclient', 'FPS CLIENT'), 10, rColors.iText,
            TTextAlign.Leading, dAOpacity);
        sValue := sOrNone(IntToStr(Round(rGame.dFps)));
        iColor := COLOR_WHITE;
        if bData then
            iColor := iFpsColor(rGame.dFps, COLOR_WHITE);
        DrawTextAt(8, 58, sValue, 34, iColor, TTextAlign.Leading, dAOpacity, True);
        dUnitX := 8 + Canvas.TextWidth(sValue) + 6;
        DrawTextAt(dUnitX, 58, 'fps', 12, rColors.iText, TTextAlign.Leading, dAOpacity);
        DrawTextAt(184, 24, sTr('prestazioni.fpsserver', 'FPS SERVER'), 10, rColors.iText,
            TTextAlign.Leading, dAOpacity);
        sValue := sOrNone(IntToStr(Round(rGame.dServerFps)));
        iColor := COLOR_WHITE;
        if bData then
            iColor := iFpsColor(rGame.dServerFps, COLOR_WHITE);
        DrawTextAt(184, 58, sValue, 34, iColor, TTextAlign.Leading, dAOpacity, True);
        dUnitX := 184 + Canvas.TextWidth(sValue) + 6;
        sValue := 'fps';
        if bData then
            sValue := sValue + ' ' + #$00B7 + ' ' +
                sTrFmt('prestazioni.scatti', '%d scatti', [rGame.iServerHitches]);
        DrawTextAt(dUnitX, 58, sFitText(sValue, 12, False, 344 - dUnitX), 12, rColors.iText,
            TTextAlign.Leading, dAOpacity);

        // tempi del client
        PaintRow(8, 172, 86, sTr('prestazioni.frame', 'FRAME'), sOrNone(Format('%.1f ms', [rGame.dFrameMs])),
            rColors.iPrimary, dAOpacity);
        PaintRow(8, 172, 106, sTr('prestazioni.main', 'THREAD PRINCIPALE'),
            sOrNone(Format('%.1f ms', [rGame.dMainThreadMs])), rColors.iPrimary, dAOpacity);
        PaintRow(8, 172, 126, sTr('prestazioni.render', 'THREAD RENDER'),
            sOrNone(Format('%.1f ms', [rGame.dRenderThreadMs])), rColors.iPrimary, dAOpacity);
        PaintRow(8, 172, 146, 'GPU', sOrNone(Format('%.1f ms', [rGame.dGpuMs])), rColors.iPrimary, dAOpacity);

        // rete e telemetria
        PaintRow(184, 344, 86, 'PING', sOrNone(Format('%.0f ms', [rGame.dPingMs])), rColors.iPrimary,
            dAOpacity);
        PaintRow(184, 344, 106, sTr('prestazioni.persi', 'PACCHETTI PERSI'),
            sOrNone(Format('%.1f%%', [rGame.dPacketLoss])), rColors.iPrimary, dAOpacity);
        PaintRow(184, 344, 126, 'IN / OUT', sOrNone(Format('%d / %d kbit/s', [rGame.iBitsIn div 1000,
            rGame.iBitsOut div 1000])), rColors.iPrimary, dAOpacity);
        if rFFrame.iLostFrames = 0 then
            iColor := COLOR_LED
        else
            iColor := rColors.iAccent;
        PaintRow(184, 344, 146, sTr('prestazioni.telemetria', 'TELEMETRIA PERSA'),
            sTrFmt('prestazioni.pacchetti', '%d pacchetti', [rFFrame.iLostFrames]), iColor, dAOpacity);
        DrawSegment(8, 164, 344, 164, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);

        // memoria video
        dRatio := 0;
        sValue := NO_VALUE;
        if bData and (rGame.iVramBudgetMb > 0) then
        begin
            dRatio := EnsureRange(rGame.iVramUsedMb / rGame.iVramBudgetMb, 0, 1);
            sValue := Format('%.1f / %.1f GB', [rGame.iVramUsedMb / 1024, rGame.iVramBudgetMb / 1024]);
        end;
        if dRatio >= VRAM_WARN then
            iColor := rColors.iAccent
        else
            iColor := rColors.iPrimary;
        PaintRow(8, 344, 186, sTr('prestazioni.vram', 'MEMORIA VIDEO'), sValue, iColor, dAOpacity);
        FillBox(RectF(8, 194, 344, 204), iWithAlpha(rColors.iPrimary, $24), 0, dAOpacity);
        if dRatio > 0 then
            FillBox(RectF(8, 194, 8 + 336 * dRatio, 204), iColor, 0, dAOpacity);

        // andamento degli FPS
        PaintHistory(dAOpacity);

        // shard e ora dell'universo
        if bData and (rGame.sShardName + rGame.sShardId <> '') then
        begin
            sValue := rGame.sShardName;
            if sValue = '' then
                sValue := rGame.sShardId;
            DrawTextAt(8, 284, sFitText('SHARD ' + UpperCase(sValue), 10, False, 190), 10, rColors.iText,
                TTextAlign.Leading, dAOpacity);
        end;
        if bData and (rGame.iUniverseTimeMs > 0) then
            DrawTextAt(344, 284, sTr('prestazioni.universo', 'UNIVERSO') + ' ' +
                FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(rGame.iUniverseTimeMs div 1000, True)), 10,
                iMidColor, TTextAlign.Trailing, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TGamePerformanceWidget);

end.
