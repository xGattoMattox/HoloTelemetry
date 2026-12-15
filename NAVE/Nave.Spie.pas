//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Spie
//** Scopo: Widget "Spie della nave": le dieci spie del pannello con il loro stato e la master
//**        caution.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: legge le spie (annunciator) del blocco vehicle. Disegno
//** "2D futuristico" (anteprima approvata), nel riquadro di riferimento di
//** Holo.Widget:
//**   - in alto la fascia della master caution: rossa con il numero delle
//**     spie in allarme, nel colore accento con il numero delle spie in
//**     avviso, spenta se va tutto bene;
//**   - due file di cinque spie (PWR, WPN, THR, SHLD, COOL, QDRV, RADR, PROX,
//**     HIT, MISL) con lo stato scritto sotto: nominale (colore primario),
//**     avviso (accento), allarme (rosso), spento (attenuato). Le spie
//**     "lampeggianti" del gioco (nuove, non ancora riconosciute) si
//**     accendono e spengono con bBlinkOn;
//**   - in fondo la legenda e i nomi delle spie in allarme (o in avviso).
//***********************************************************************************************************
//***********************************************************************************************************
unit Nave.Spie;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// etichette delle spie, nello stesso ordine di TAnnunciator
    ANNUNCIATOR_TEXT: array[TAnnunciator] of string = ('PWR', 'WPN', 'THR', 'SHLD', 'COOL', 'QDRV', 'RADR',
        'PROX', 'HIT', 'MISL');

type
    /// Gravita' di una spia.
    TLampLevel = (lvOff, lvNominal, lvMinor, lvMajor);

    TShipAnnunciatorsWidget = class(TTelemetryWidget)
    private
        function eLevel(eALamp: TAnnunciator): TLampLevel;
        function bFlashing(eALamp: TAnnunciator): Boolean;
        function iLevelColor(eALevel: TLampLevel): TAlphaColor;
        function sLevelText(eALevel: TLampLevel): string;
        function iCount(eALevel: TLampLevel; out sANames: string): Integer;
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

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipAnnunciatorsWidget.sId: string;
begin
    Result := 'nave.spie';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipAnnunciatorsWidget.sDisplayName: string;
begin
    Result := sTr('widget.nave.spie', 'Spie della nave');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipAnnunciatorsWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipAnnunciatorsWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene le spie del pannello della nave.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipAnnunciatorsWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle and rAFrame.rVehicle.bHasAnnunciators;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipAnnunciatorsWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.eLevel
//** Parametri di ingresso: eALamp: TAnnunciator
//** Parametri di uscita: Result: TLampLevel
//** Scopo: Gravita' di una spia (fissa o lampeggiante che sia).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipAnnunciatorsWidget.eLevel(eALamp: TAnnunciator): TLampLevel;
begin
    Result := lvOff;
    if not bHasData then
        Exit;
    case rFFrame.rVehicle.aAnnunciators[eALamp] of
        asNominal:
            Result := lvNominal;
        asMinorFlashing, asMinorOn:
            Result := lvMinor;
        asMajorFlashing, asMajorOn:
            Result := lvMajor;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.bFlashing
//** Parametri di ingresso: eALamp: TAnnunciator
//** Parametri di uscita: Result: Boolean
//** Scopo: True se la spia e' lampeggiante (avviso o allarme non ancora riconosciuto).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipAnnunciatorsWidget.bFlashing(eALamp: TAnnunciator): Boolean;
begin
    Result := bHasData and (rFFrame.rVehicle.aAnnunciators[eALamp] in [asMinorFlashing, asMajorFlashing]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.iLevelColor
//** Parametri di ingresso: eALevel: TLampLevel
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore di una gravita': primario, accento, rosso o attenuato.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipAnnunciatorsWidget.iLevelColor(eALevel: TLampLevel): TAlphaColor;
begin
    case eALevel of
        lvNominal:
            Result := rColors.iPrimary;
        lvMinor:
            Result := rColors.iAccent;
        lvMajor:
            Result := COLOR_RED;
    else
        Result := rColors.iDim;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.sLevelText
//** Parametri di ingresso: eALevel: TLampLevel
//** Parametri di uscita: Result: string
//** Scopo: Nome di una gravita' nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipAnnunciatorsWidget.sLevelText(eALevel: TLampLevel): string;
begin
    case eALevel of
        lvNominal:
            Result := sTr('spie.nominale', 'NOMINALE');
        lvMinor:
            Result := sTr('spie.avviso', 'AVVISO');
        lvMajor:
            Result := sTr('spie.allarme', 'ALLARME');
    else
        Result := sTr('spie.spento', 'SPENTO');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.iCount
//** Parametri di ingresso: eALevel: TLampLevel
//** Parametri di uscita: Result: Integer; sANames: string
//** Scopo: Numero di spie con la gravita' indicata e i loro nomi (separati da un punto).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipAnnunciatorsWidget.iCount(eALevel: TLampLevel; out sANames: string): Integer;
var
    eLamp: TAnnunciator;
begin
    Result := 0;
    sANames := '';
    for eLamp := Low(TAnnunciator) to High(TAnnunciator) do
        if eLevel(eLamp) = eALevel then
        begin
            Inc(Result);
            if sANames <> '' then
                sANames := sANames + ' ' + #$00B7 + ' ';
            sANames := sANames + ANNUNCIATOR_TEXT[eLamp];
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipAnnunciatorsWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: ALLARME, AVVISO oppure NOMINALE.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipAnnunciatorsWidget.sStatusText: string;
var
    sNames: string;
begin
    if iCount(lvMajor, sNames) > 0 then
        Result := sLevelText(lvMajor)
    else if iCount(lvMinor, sNames) > 0 then
        Result := sLevelText(lvMinor)
    else
        Result := sLevelText(lvNominal);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipAnnunciatorsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare master caution, spie, legenda e riepilogo.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. Una spia lampeggiante,
//** nella fase spenta, e' disegnata come spenta ma con il suo stato scritto
//** sotto, cosi' resta leggibile.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipAnnunciatorsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
const
    LEGEND: array[0..3] of TLampLevel = (lvNominal, lvMinor, lvMajor, lvOff);
var
    oState: TCanvasSaveState;
    eLamp: TAnnunciator;
    eLvl: TLampLevel;
    iLamp, iMajors, iMinors, iLegend: Integer;
    dPosX, dPosY: Single;
    iColor: TAlphaColor;
    sMajors, sMinors: string;
    rBand: TRectF;
begin
    iMajors := iCount(lvMajor, sMajors);
    iMinors := iCount(lvMinor, sMinors);
    oState := oBeginDesign(rARect);
    try
        // master caution
        rBand := RectF(8, 10, 344, 44);
        if iMajors > 0 then
            iColor := COLOR_RED
        else if iMinors > 0 then
            iColor := rColors.iAccent
        else
            iColor := rColors.iDim;
        if (iMajors > 0) or (iMinors > 0) then
            FillBox(rBand, iWithAlpha(iColor, $38), 4, dAOpacity)
        else
            FillBox(rBand, iWithAlpha(iColor, $18), 4, dAOpacity);
        StrokeBox(rBand, iColor, 1.5, 4, dAOpacity);
        if iMajors > 0 then
        begin
            DrawText(rBand, sTr('spie.master', 'MASTER CAUTION'), 17, COLOR_WHITE, TTextAlign.Center, dAOpacity,
                True);
            DrawTextAt(336, 33, IntToStr(iMajors), 15, iColor, TTextAlign.Trailing, dAOpacity, True);
        end
        else if iMinors > 0 then
        begin
            DrawText(rBand, sTr('spie.avvisi', 'AVVISI'), 17, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
            DrawTextAt(336, 33, IntToStr(iMinors), 15, iColor, TTextAlign.Trailing, dAOpacity, True);
        end
        else if bHasData then
            DrawText(rBand, sTr('spie.nessuno', 'NESSUN ALLARME'), 15, iMidColor, TTextAlign.Center, dAOpacity,
                True)
        else
            DrawText(rBand, NO_VALUE, 15, iMidColor, TTextAlign.Center, dAOpacity, True);

        // dieci spie in due file
        iLamp := 0;
        for eLamp := Low(TAnnunciator) to High(TAnnunciator) do
        begin
            dPosX := 8 + (iLamp mod 5) * 68;
            dPosY := 60 + (iLamp div 5) * 74;
            eLvl := eLevel(eLamp);
            iColor := iLevelColor(eLvl);
            DrawStateLamp(RectF(dPosX, dPosY, dPosX + 64, dPosY + 46), ANNUNCIATOR_TEXT[eLamp], iColor,
                (eLvl <> lvOff) and not (bFlashing(eLamp) and not bBlinkOn), 15, dAOpacity);
            if bHasData then
            begin
                if eLvl = lvOff then
                    iColor := iMidColor;
                DrawTextAt(dPosX + 32, dPosY + 62, sLevelText(eLvl), 9, iColor, TTextAlign.Center, dAOpacity,
                    True);
            end;
            Inc(iLamp);
        end;

        // legenda
        DrawSegment(8, 222, 344, 222, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);
        for iLegend := 0 to High(LEGEND) do
        begin
            dPosX := 8 + iLegend * 86;
            iColor := iLevelColor(LEGEND[iLegend]);
            FillBox(RectF(dPosX, 234, dPosX + 12, 246), iWithAlpha(iColor, $80), 2, dAOpacity);
            StrokeBox(RectF(dPosX, 234, dPosX + 12, 246), iColor, 1, 2, dAOpacity);
            DrawTextAt(dPosX + 18, 245, sLevelText(LEGEND[iLegend]), 10, rColors.iText, TTextAlign.Leading,
                dAOpacity);
        end;

        // riepilogo: nomi delle spie in allarme (o in avviso)
        DrawTextAt(8, 288, sTr('spie.legenda', 'LAMPEGGIA = NUOVO  ' + #$00B7 + '  FISSA = RICONOSCIUTO'), 10,
            iMidColor, TTextAlign.Leading, dAOpacity);
        if iMajors > 0 then
            DrawTextAt(344, 266, sMajors, 11, COLOR_RED, TTextAlign.Trailing, dAOpacity, True)
        else if iMinors > 0 then
            DrawTextAt(344, 266, sMinors, 11, rColors.iAccent, TTextAlign.Trailing, dAOpacity, True);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipAnnunciatorsWidget);

end.
