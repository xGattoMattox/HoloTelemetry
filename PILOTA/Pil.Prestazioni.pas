//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Prestazioni
//** Scopo: Widget "Prestazioni": FPS e tempi del client, FPS del server, rete, memoria video,
//**        pacchetti della telemetria persi e andamento degli FPS.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge le informazioni di debug della partita (dalla
//** 5.0.204: GameFrame.debug, inviate dal gioco solo se attive). Disegno con
//** il kit comune degli MFD (Holo.Widget), nel riquadro di riferimento:
//**   - in alto i riquadri FPS CLIENT e FPS SERVER (valori grandi, con gli
//**     scatti del server); in avviso sotto FPS_WARN, in rosso sotto FPS_BAD;
//**   - il riquadro CLIENT con i tempi di frame, thread principale, thread
//**     di render e GPU; il riquadro RETE con ping, pacchetti di rete persi,
//**     traffico in entrata e in uscita e pacchetti della telemetria persi
//**     (contati da Holo.Telemetry con il numero progressivo dei pacchetti);
//**   - la barra della memoria video usata sul totale;
//**   - il grafico degli FPS del client negli ultimi HISTORY_LEN secondi (un
//**     campione al secondo);
//**   - nella riga in basso lo shard e la data e l'ora dell'universo.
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
    GRAPH_BOTTOM = 266;
    GRAPH_H = 48;
    /// disposizione: riquadri degli FPS (alto, basso), riquadri dei tempi e della rete (alto, basso), barra
    /// della memoria video (alto, basso), colonna destra (sinistra)
    FPS_TOP = 6;
    FPS_BOTTOM = 62;
    INFO_TOP = 70;
    INFO_BOTTOM = 156;
    VRAM_TOP = 166;
    VRAM_BOTTOM = 188;
    RIGHT_LEFT = 180;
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
        procedure PaintFps(dALeft, dARight: Single; const sALabel: string; dAFps: Single; const sAExtra: string;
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
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.PaintRow(dAX, dARight, dAY: Single; const sALabel, sAValue: string;
    iAColor: TAlphaColor; dAOpacity: Single);
begin
    DrawLabel(dAX, dAY, sALabel, TTextAlign.Leading, dAOpacity);
    DrawValue(dARight, dAY, sAValue, iAColor, TTextAlign.Trailing, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TGamePerformanceWidget.PaintFps
//** Parametri di ingresso: dALeft, dARight: Single; sALabel: string; dAFps: Single; sAExtra: string;
//**                        dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il riquadro di un valore di FPS: titolo, valore grande e unita' (con sAExtra).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.PaintFps(dALeft, dARight: Single; const sALabel: string; dAFps: Single;
    const sAExtra: string; dAOpacity: Single);
var
    sValue, sUnit: string;
    iColor: TAlphaColor;
    dUnitX: Single;
begin
    DrawCard(RectF(dALeft, FPS_TOP, dARight, FPS_BOTTOM), sALabel, dAOpacity);
    sValue := NO_VALUE;
    iColor := COLOR_WHITE;
    if bHasData then
    begin
        sValue := IntToStr(Round(dAFps));
        iColor := iFpsColor(dAFps, COLOR_WHITE);
    end;
    DrawHero(dALeft + 8, FPS_BOTTOM - 9, sValue, iColor, TTextAlign.Leading, dAOpacity);
    dUnitX := dALeft + 8 + Canvas.TextWidth(sValue) + 6;
    sUnit := 'fps';
    if bHasData and (sAExtra <> '') then
        sUnit := sUnit + ' ' + #$00B7 + ' ' + sAExtra;
    DrawNote(dUnitX, FPS_BOTTOM - 9, sFitText(sUnit, KIT_NOTE_SIZE, True, dARight - 6 - dUnitX),
        TTextAlign.Leading, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TGamePerformanceWidget.PaintHistory
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il grafico degli FPS del client (linea verde sopra la base).
//** Data Ultima Modifica: 30/12/2026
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
    DrawLabel(KIT_MARGIN, GRAPH_BOTTOM - GRAPH_H - 6, sTrFmt('prestazioni.grafico', 'FPS ULTIMI %d s',
        [HISTORY_LEN]), TTextAlign.Leading, dAOpacity);
    DrawSegment(KIT_MARGIN, GRAPH_BOTTOM, DESIGN_W - KIT_MARGIN, GRAPH_BOTTOM,
        iWithAlpha(rColors.iPrimary, $40), 1, dAOpacity);
    if Length(aFHistory) < 2 then
        Exit;
    dScale := HISTORY_MIN_SCALE;
    for iSample := 0 to High(aFHistory) do
        dScale := Max(dScale, aFHistory[iSample] * 1.1);
    dStep := (DESIGN_W - 2 * KIT_MARGIN) / (HISTORY_LEN - 1);
    oPath := TPathData.Create;
    try
        for iSample := 0 to High(aFHistory) do
        begin
            dPosX := DESIGN_W - KIT_MARGIN - (High(aFHistory) - iSample) * dStep;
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
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TGamePerformanceWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rGame: TTlmGame;
    dRatio: Single;
    iColor: TAlphaColor;
    sValue, sLeft, sRight: string;
    bData: Boolean;

    //** Il testo se ci sono dati, altrimenti "--" **************************************************************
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
        PaintFps(KIT_MARGIN, 172, sTr('prestazioni.fpsclient', 'FPS CLIENT'), rGame.dFps, '', dAOpacity);
        PaintFps(RIGHT_LEFT, DESIGN_W - KIT_MARGIN, sTr('prestazioni.fpsserver', 'FPS SERVER'),
            rGame.dServerFps, sTrFmt('prestazioni.scatti', '%d scatti', [rGame.iServerHitches]), dAOpacity);

        // tempi del client
        DrawCard(RectF(KIT_MARGIN, INFO_TOP, 172, INFO_BOTTOM), sTr('prestazioni.client', 'CLIENT'), dAOpacity);
        PaintRow(KIT_MARGIN + 7, 165, INFO_TOP + 32, sTr('prestazioni.frame', 'FRAME'),
            sOrNone(Format('%.1f ms', [rGame.dFrameMs])), COLOR_WHITE, dAOpacity);
        PaintRow(KIT_MARGIN + 7, 165, INFO_TOP + 49, sTr('prestazioni.main', 'THREAD PRINCIPALE'),
            sOrNone(Format('%.1f ms', [rGame.dMainThreadMs])), COLOR_WHITE, dAOpacity);
        PaintRow(KIT_MARGIN + 7, 165, INFO_TOP + 66, sTr('prestazioni.render', 'THREAD RENDER'),
            sOrNone(Format('%.1f ms', [rGame.dRenderThreadMs])), COLOR_WHITE, dAOpacity);
        PaintRow(KIT_MARGIN + 7, 165, INFO_TOP + 83, 'GPU', sOrNone(Format('%.1f ms', [rGame.dGpuMs])),
            COLOR_WHITE, dAOpacity);

        // rete e telemetria
        DrawCard(RectF(RIGHT_LEFT, INFO_TOP, DESIGN_W - KIT_MARGIN, INFO_BOTTOM),
            sTr('prestazioni.rete', 'RETE'), dAOpacity);
        PaintRow(RIGHT_LEFT + 7, DESIGN_W - KIT_MARGIN - 7, INFO_TOP + 32, 'PING',
            sOrNone(Format('%.0f ms', [rGame.dPingMs])), COLOR_WHITE, dAOpacity);
        PaintRow(RIGHT_LEFT + 7, DESIGN_W - KIT_MARGIN - 7, INFO_TOP + 49, sTr('prestazioni.persi',
            'PACCHETTI PERSI'), sOrNone(Format('%.1f%%', [rGame.dPacketLoss])), COLOR_WHITE, dAOpacity);
        PaintRow(RIGHT_LEFT + 7, DESIGN_W - KIT_MARGIN - 7, INFO_TOP + 66, 'IN / OUT KBIT/S',
            sOrNone(Format('%d / %d', [rGame.iBitsIn div 1000, rGame.iBitsOut div 1000])), COLOR_WHITE,
            dAOpacity);
        if rFFrame.iLostFrames = 0 then
            iColor := COLOR_LED
        else
            iColor := rColors.iAccent;
        PaintRow(RIGHT_LEFT + 7, DESIGN_W - KIT_MARGIN - 7, INFO_TOP + 83, sTr('prestazioni.telemetria',
            'TELEMETRIA PERSA'), IntToStr(rFFrame.iLostFrames), iColor, dAOpacity);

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
        DrawTextBar(RectF(KIT_MARGIN, VRAM_TOP, DESIGN_W - KIT_MARGIN, VRAM_BOTTOM), sTr('prestazioni.vram',
            'MEMORIA VIDEO'), sValue, dRatio, iColor, dAOpacity);

        // andamento degli FPS
        PaintHistory(dAOpacity);

        // riga in basso: shard e ora dell'universo
        sLeft := '';
        if bData and (rGame.sShardName + rGame.sShardId <> '') then
        begin
            sLeft := rGame.sShardName;
            if sLeft = '' then
                sLeft := rGame.sShardId;
            sLeft := 'SHARD ' + UpperCase(sLeft);
        end;
        sRight := '';
        if bData and (rGame.iUniverseTimeMs > 0) then
            sRight := sTr('prestazioni.universo', 'UNIVERSO') + ' ' +
                FormatDateTime('yyyy-mm-dd hh:nn', UnixToDateTime(rGame.iUniverseTimeMs div 1000, True));
        if not bData then
            sLeft := NO_VALUE;
        DrawFooter(sLeft, sRight, iMidColor, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TGamePerformanceWidget);

end.
