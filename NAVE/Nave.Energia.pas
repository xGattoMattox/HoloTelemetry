//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Energia
//** Scopo: Widget "Alimentazione": schema elettrico della nave dal reattore ai sistemi alimentati.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: legge i sistemi alimentati del blocco vehicle
//** (PowerState) e le spie del pannello. Disegno "2D futuristico" (anteprima
//** approvata), nel riquadro di riferimento di Holo.Widget: al centro il
//** reattore (centrali elettriche), attorno gli otto sistemi collegati con
//** linee a gomito. Un sistema alimentato ha il riquadro e la linea nel
//** colore primario (linea tratteggiata con un alone, come una corrente che
//** scorre), uno spento e' nel colore attenuato. Se il reattore e' spento
//** tutto lo schema e' spento. Accanto a reattore, armi, raffreddamento e
//** generatore degli scudi compare la loro spia (PWR, WPN, COOL, SHLD) quando
//** e' in avviso (accento) o in allarme (rosso). In fondo quanti sistemi sono
//** alimentati e quali sono spenti.
//** Il disegno e' statico: cambia solo quando cambiano i dati.
//***********************************************************************************************************
//***********************************************************************************************************
unit Nave.Energia;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// centro del reattore nel riquadro di riferimento
    CORE_X = 176;
    CORE_Y = 138;

type
    /// Un sistema dello schema: sistema alimentato, posizione e spia accanto (se c'e').
    TPowerNode = record
        eSystem: TPowerSystem;
        sLabel: string;
        dX, dY: Single;
        bHasLamp: Boolean;
        eLamp: TAnnunciator;
        sLamp: string;
    end;

    TShipPowerWidget = class(TTelemetryWidget)
    private
        function bSystemOn(eASystem: TPowerSystem): Boolean;
        function iLampColor(eALamp: TAnnunciator; out bAShow: Boolean): TAlphaColor;
        procedure PaintLamp(dAX, dAY: Single; eALamp: TAnnunciator; const sAText: string; dAOpacity: Single);
    protected
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
        function sStatusText: string; override;
    public
        class function sId: string; override;
        class function sDisplayName: string; override;
        class function iDefaultWidth: Integer; override;
        class function iDefaultHeight: Integer; override;
        class function bHasDataIn(const rAFrame: TTelemetryFrame): Boolean; override;
        class function bNeedsVehicle: Boolean; override;
    end;

const
    /// sistemi attorno al reattore (il reattore e' psPowerplants, al centro)
    NODES: array[0..7] of TPowerNode = (
        (eSystem: psEngines; sLabel: 'MOTORI'; dX: 56; dY: 40; bHasLamp: False; eLamp: anPwr; sLamp: ''),
        (eSystem: psWeapons; sLabel: 'ARMI'; dX: 176; dY: 30; bHasLamp: True; eLamp: anWpn; sLamp: 'WPN'),
        (eSystem: psCoolers; sLabel: 'RAFFR'; dX: 296; dY: 40; bHasLamp: True; eLamp: anCool; sLamp: 'COOL'),
        (eSystem: psLifeSupport; sLabel: 'VITA'; dX: 40; dY: 138; bHasLamp: False; eLamp: anPwr; sLamp: ''),
        (eSystem: psSensors; sLabel: 'SENS'; dX: 312; dY: 138; bHasLamp: False; eLamp: anPwr; sLamp: ''),
        (eSystem: psGravity; sLabel: 'GRAV'; dX: 56; dY: 236; bHasLamp: False; eLamp: anPwr; sLamp: ''),
        (eSystem: psShieldGen; sLabel: 'GEN SC'; dX: 176; dY: 248; bHasLamp: True; eLamp: anShld;
            sLamp: 'SHLD'),
        (eSystem: psShieldEmit; sLabel: 'EMIT SC'; dX: 296; dY: 236; bHasLamp: False; eLamp: anPwr; sLamp: ''));

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipPowerWidget.sId: string;
begin
    Result := 'nave.energia';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipPowerWidget.sDisplayName: string;
begin
    Result := sTr('widget.nave.energia', 'Alimentazione');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipPowerWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipPowerWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene lo stato dei sistemi alimentati della nave.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipPowerWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle and rAFrame.rVehicle.bHasPower;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipPowerWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.bSystemOn
//** Parametri di ingresso: eASystem: TPowerSystem
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il sistema e' alimentato (e il reattore e' acceso).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipPowerWidget.bSystemOn(eASystem: TPowerSystem): Boolean;
begin
    Result := bHasData and rFFrame.rVehicle.aPower[psPowerplants] and rFFrame.rVehicle.aPower[eASystem];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.iLampColor
//** Parametri di ingresso: eALamp: TAnnunciator
//** Parametri di uscita: Result: TAlphaColor; bAShow: Boolean
//** Scopo: Colore della spia accanto a un sistema e se va mostrata.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: la spia compare solo in avviso (accento) o in allarme
//** (rosso); gli stati lampeggianti alternano acceso e spento (bBlinkOn).
//***********************************************************************************************************
//***********************************************************************************************************
function TShipPowerWidget.iLampColor(eALamp: TAnnunciator; out bAShow: Boolean): TAlphaColor;
var
    eState: TAnnunciatorState;
begin
    Result := rColors.iAccent;
    bAShow := False;
    if not (bHasData and rFFrame.rVehicle.bHasAnnunciators) then
        Exit;
    eState := rFFrame.rVehicle.aAnnunciators[eALamp];
    case eState of
        asMinorOn:
            bAShow := True;
        asMinorFlashing:
            bAShow := bBlinkOn;
        asMajorOn:
            begin
                bAShow := True;
                Result := COLOR_RED;
            end;
        asMajorFlashing:
            begin
                bAShow := bBlinkOn;
                Result := COLOR_RED;
            end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipPowerWidget.PaintLamp
//** Parametri di ingresso: dAX, dAY: Single; eALamp: TAnnunciator; sAText: string; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la spia in alto a destra del riquadro di un sistema (dAX, dAY = suo centro).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipPowerWidget.PaintLamp(dAX, dAY: Single; eALamp: TAnnunciator; const sAText: string;
    dAOpacity: Single);
var
    iColor: TAlphaColor;
    bShow: Boolean;
    rLamp: TRectF;
begin
    iColor := iLampColor(eALamp, bShow);
    if not bShow then
        Exit;
    rLamp := RectF(dAX + 20, dAY - 25, dAX + 54, dAY - 11);
    FillBox(rLamp, iWithAlpha(iColor, $40), 2, dAOpacity);
    StrokeBox(rLamp, iColor, 1, 2, dAOpacity);
    DrawText(rLamp, sAText, 9, iColor, TTextAlign.Center, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipPowerWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: sistemi alimentati sul totale (es. 7/8), oppure SPENTA.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipPowerWidget.sStatusText: string;
var
    iNode, iOn: Integer;
begin
    if not rFFrame.rVehicle.aPower[psPowerplants] then
        Exit(sTr('energia.spenta', 'SPENTA'));
    iOn := 0;
    for iNode := 0 to High(NODES) do
        if bSystemOn(NODES[iNode].eSystem) then
            Inc(iOn);
    Result := Format('%d/%d', [iOn, Length(NODES)]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipPowerWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare lo schema elettrico: linee, sistemi, spie, reattore e riepilogo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni linea parte dal reattore e arriva al sistema con un
//** gomito: in verticale se il sistema e' sopra o sotto il reattore, in
//** orizzontale e poi in verticale negli altri casi. Prima le linee, poi i
//** riquadri (cosi' le linee passano sotto), poi le spie e il reattore. In
//** fondo il numero di sistemi alimentati e l'elenco di quelli spenti.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipPowerWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    oPath: TPathData;
    iNode, iOn: Integer;
    rNode: TPowerNode;
    rBox: TRectF;
    bOn, bCore: Boolean;
    sOff: string;
begin
    bCore := bHasData and rFFrame.rVehicle.aPower[psPowerplants];
    oState := oBeginDesign(rARect);
    try
        // linee dal reattore ai sistemi
        for iNode := 0 to High(NODES) do
        begin
            rNode := NODES[iNode];
            bOn := bSystemOn(rNode.eSystem);
            oPath := TPathData.Create;
            try
                oPath.MoveTo(PointF(CORE_X, CORE_Y));
                if Abs(rNode.dX - CORE_X) < 5 then
                    oPath.LineTo(PointF(CORE_X, rNode.dY))
                else
                begin
                    oPath.LineTo(PointF(rNode.dX, CORE_Y));
                    oPath.LineTo(PointF(rNode.dX, rNode.dY));
                end;
                Canvas.Stroke.Kind := TBrushKind.Solid;
                if bOn then
                begin
                    Canvas.Stroke.Dash := TStrokeDash.Solid;
                    Canvas.Stroke.Thickness := 5;
                    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $40);
                    Canvas.DrawPath(oPath, dAOpacity);
                    Canvas.Stroke.Dash := TStrokeDash.Dash;
                    Canvas.Stroke.Thickness := 2;
                    Canvas.Stroke.Color := rColors.iPrimary;
                end
                else
                begin
                    Canvas.Stroke.Dash := TStrokeDash.Solid;
                    Canvas.Stroke.Thickness := 2;
                    Canvas.Stroke.Color := rColors.iDim;
                end;
                Canvas.DrawPath(oPath, dAOpacity);
                Canvas.Stroke.Dash := TStrokeDash.Solid;
            finally
                oPath.Free;
            end;
        end;

        // riquadri dei sistemi e spie
        iOn := 0;
        sOff := '';
        for iNode := 0 to High(NODES) do
        begin
            rNode := NODES[iNode];
            bOn := bSystemOn(rNode.eSystem);
            if bOn then
                Inc(iOn)
            else if bHasData then
            begin
                if sOff <> '' then
                    sOff := sOff + ' ' + #$00B7 + ' ';
                sOff := sOff + sTr('energia.' + LowerCase(StringReplace(rNode.sLabel, ' ', '', [rfReplaceAll])),
                    rNode.sLabel);
            end;
            rBox := RectF(rNode.dX - 34, rNode.dY - 12, rNode.dX + 34, rNode.dY + 12);
            FillBox(rBox, $FF071017, 3, dAOpacity);
            if bOn then
            begin
                StrokeBox(rBox, rColors.iPrimary, 1.5, 3, dAOpacity);
                DrawText(rBox, sTr('energia.' + LowerCase(StringReplace(rNode.sLabel, ' ', '', [rfReplaceAll])),
                    rNode.sLabel), 11, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
            end
            else
            begin
                StrokeBox(rBox, rColors.iDim, 1.5, 3, dAOpacity);
                DrawText(rBox, sTr('energia.' + LowerCase(StringReplace(rNode.sLabel, ' ', '', [rfReplaceAll])),
                    rNode.sLabel), 11, iMidColor, TTextAlign.Center, dAOpacity, True);
            end;
            if rNode.bHasLamp then
                PaintLamp(rNode.dX, rNode.dY, rNode.eLamp, rNode.sLamp, dAOpacity);
        end;

        // reattore al centro
        if bCore then
        begin
            FillBox(RectF(CORE_X - 30, CORE_Y - 30, CORE_X + 30, CORE_Y + 30), iWithAlpha(rColors.iPrimary,
                $1F),
                30, dAOpacity);
            StrokeBox(RectF(CORE_X - 30, CORE_Y - 30, CORE_X + 30, CORE_Y + 30), rColors.iPrimary, 2, 30,
                dAOpacity);
            Canvas.Stroke.Dash := TStrokeDash.Dash;
            StrokeBox(RectF(CORE_X - 18, CORE_Y - 18, CORE_X + 18, CORE_Y + 18), rColors.iPrimary, 1, 18,
                dAOpacity);
            Canvas.Stroke.Dash := TStrokeDash.Solid;
            DrawText(RectF(CORE_X - 30, CORE_Y - 10, CORE_X + 30, CORE_Y + 10), sTr('energia.reattore',
                'REATT'),
                11, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
        end
        else
        begin
            FillBox(RectF(CORE_X - 30, CORE_Y - 30, CORE_X + 30, CORE_Y + 30), $FF071017, 30, dAOpacity);
            StrokeBox(RectF(CORE_X - 30, CORE_Y - 30, CORE_X + 30, CORE_Y + 30), rColors.iDim, 2, 30,
                dAOpacity);
            DrawText(RectF(CORE_X - 30, CORE_Y - 10, CORE_X + 30, CORE_Y + 10), sTr('energia.reattore',
                'REATT'),
                11, iMidColor, TTextAlign.Center, dAOpacity, True);
        end;
        PaintLamp(CORE_X, CORE_Y - 8, anPwr, 'PWR', dAOpacity);

        // riepilogo
        if not bHasData then
            DrawTextAt(8, 290, NO_VALUE, 11, rColors.iText, TTextAlign.Leading, dAOpacity)
        else if not bCore then
            DrawTextAt(8, 290, sTr('energia.reattorespento', 'REATTORE SPENTO'), 11, rColors.iAccent,
                TTextAlign.Leading, dAOpacity, True)
        else
        begin
            DrawTextAt(8, 290, sTrFmt('energia.alimentati', '%d/%d SISTEMI ALIMENTATI', [iOn,
                Length(NODES)]),
                11, rColors.iText, TTextAlign.Leading, dAOpacity);
            if sOff <> '' then
                DrawText(RectF(170, 280, 344, 296), sTrFmt('energia.spenti', 'SPENTI: %s', [sOff]), 10,
                    iMidColor, TTextAlign.Trailing, dAOpacity, True)
            else
                DrawTextAt(344, 290, sTr('energia.tutto', 'TUTTO ALIMENTATO'), 11, COLOR_LED,
                    TTextAlign.Trailing, dAOpacity, True);
        end;
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipPowerWidget);

end.
