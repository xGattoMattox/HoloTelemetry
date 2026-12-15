//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Armi
//** Scopo: Widget "Armi": preset di fuoco, armi con le spie alimentata / pronta, contromisure e
//**        opzioni delle armi.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco weapons della telemetria, che il gioco
//** invia solo al pilota. Disegno "2D futuristico" (anteprima approvata),
//** nel riquadro di riferimento di Holo.Widget:
//**   - in alto il preset di fuoco (numero e nome);
//**   - a sinistra le armi, una per riga (al massimo MAX_ROWS; se sono di
//**     piu' l'ultima riga dice quante ne mancano): le armi del preset sono
//**     evidenziate, accanto le spie PWR (alimentata) e RDY (pronta);
//**   - a destra le contromisure come cartucce: decoy e noise. Il gioco non
//**     invia la capienza, quindi le cartucce sono in proporzione al numero
//**     piu' alto visto nella sessione; sotto un quarto di quel numero
//**     compare SCORTA BASSA;
//**   - sotto le opzioni: gimbal bloccati, fuoco alternato, convergenza;
//**   - in fondo quante armi del preset sono pronte.
//***********************************************************************************************************
//***********************************************************************************************************
unit Nave.Armi;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// righe delle armi
    MAX_ROWS = 4;
    /// cartucce disegnate per i decoy e per i noise
    DECOY_CELLS = 16;
    NOISE_CELLS = 8;
    /// sotto questa frazione del massimo visto le contromisure sono in avviso
    LOW_STOCK = 0.25;
    /// lunghezza massima del nome di un'arma
    NAME_MAX = 20;

type
    TShipWeaponsWidget = class(TTelemetryWidget)
    private
        iFMaxDecoys: Integer;   // numero piu' alto di decoy visto nella sessione
        iFMaxNoise: Integer;    // numero piu' alto di noise visto nella sessione
        procedure PaintCountermeasure(dAY: Single; const sALabel: string; iACount, iAMax, iACells: Integer;
            iAColor: TAlphaColor; dAOpacity: Single);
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
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
    end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipWeaponsWidget.sId: string;
begin
    Result := 'nave.armi';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipWeaponsWidget.sDisplayName: string;
begin
    Result := sTr('widget.nave.armi', 'Armi');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipWeaponsWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipWeaponsWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene le armi (solo da pilota).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipWeaponsWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasWeapons;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipWeaponsWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipWeaponsWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricordare il numero piu' alto di contromisure visto (la capienza non arriva dal gioco).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipWeaponsWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
begin
    inherited;
    if not bHasData then
        Exit;
    iFMaxDecoys := Max(iFMaxDecoys, rAFrame.rWeapons.iDecoys);
    iFMaxNoise := Max(iFMaxNoise, rAFrame.rWeapons.iNoise);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: numero del preset di fuoco.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.sStatusText: string;
begin
    Result := sTrFmt('armi.preset.stato', 'PRESET %d', [rFFrame.rWeapons.iPresetIndex + 1]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipWeaponsWidget.PaintCountermeasure
//** Parametri di ingresso: dAY: Single; sALabel: string; iACount, iAMax, iACells: Integer;
//**                        iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una contromisura: nome, numero e cartucce (accese in proporzione al massimo).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: le cartucce stanno su righe da 8; il numero passa al
//** colore accento quando la scorta e' bassa (sotto LOW_STOCK del massimo).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipWeaponsWidget.PaintCountermeasure(dAY: Single; const sALabel: string; iACount, iAMax,
    iACells: Integer; iAColor: TAlphaColor; dAOpacity: Single);
var
    iLit, iRow, iRows: Integer;
    sValue: string;
    iValueColor: TAlphaColor;
begin
    iLit := 0;
    if bHasData and (iAMax > 0) then
        iLit := Ceil(iACells * EnsureRange(iACount / iAMax, 0, 1));
    sValue := NO_VALUE;
    if bHasData then
        sValue := IntToStr(iACount);
    iValueColor := iAColor;
    if bHasData and (iAMax > 0) and (iACount <= iAMax * LOW_STOCK) then
        iValueColor := rColors.iAccent;
    DrawTextAt(240, dAY, sALabel, 11, rColors.iText, TTextAlign.Leading, dAOpacity);
    DrawTextAt(344, dAY, sValue, 15, iValueColor, TTextAlign.Trailing, dAOpacity, True);
    iRows := (iACells + 7) div 8;
    for iRow := 0 to iRows - 1 do
        DrawCells(RectF(240, dAY + 8 + iRow * 16, 344, dAY + 20 + iRow * 16), 8, EnsureRange(iLit - iRow * 8,
            0, 8),
            iAColor, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipWeaponsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare preset, armi, contromisure, opzioni e riepilogo.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. Il nome di un'arma troppo
//** lungo viene accorciato a NAME_MAX caratteri.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipWeaponsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rWeapons: TTlmWeapons;
    rWeapon: TTlmWeapon;
    iWeapon, iRows, iReady, iInPreset: Integer;
    dPosY: Single;
    rRow: TRectF;
    sName: string;
    bData, bLow: Boolean;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: PaintDot
    //** Parametri di ingresso: dAX, dAY: Single; sALabel: string; bAOn: Boolean; iAColor: TAlphaColor
    //** Parametri di uscita: nessuno
    //** Scopo: Disegnare una spia rotonda con la sua sigla sotto (PWR, RDY).
    //** Data Ultima Modifica: 05/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure PaintDot(dAX, dAY: Single; const sALabel: string; bAOn: Boolean; iAColor: TAlphaColor);
    begin
        if bAOn then
        begin
            FillBox(RectF(dAX - 4, dAY - 4, dAX + 4, dAY + 4), iAColor, 4, dAOpacity);
            DrawTextAt(dAX, dAY + 14, sALabel, 7, iAColor, TTextAlign.Center, dAOpacity, True);
        end
        else
        begin
            FillBox(RectF(dAX - 4, dAY - 4, dAX + 4, dAY + 4), iWithAlpha(rColors.iDim, $C0), 4, dAOpacity);
            DrawTextAt(dAX, dAY + 14, sALabel, 7, iMidColor, TTextAlign.Center, dAOpacity, True);
        end;
    end;

begin
    bData := bHasData;
    rWeapons := rFFrame.rWeapons;
    oState := oBeginDesign(rARect);
    try
        // preset
        DrawTextAt(8, 24, sTr('armi.preset', 'PRESET'), 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        if bData then
        begin
            sName := IntToStr(rWeapons.iPresetIndex + 1);
            if rWeapons.sPresetName <> '' then
                sName := sName + ' ' + #$00B7 + ' ' + UpperCase(rWeapons.sPresetName);
        end
        else
            sName := NO_VALUE;
        DrawTextAt(8, 46, sName, 18, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);

        // armi
        iReady := 0;
        iInPreset := 0;
        for rWeapon in rWeapons.aWeapons do
            if rWeapon.bInPreset then
            begin
                Inc(iInPreset);
                if rWeapon.bReady then
                    Inc(iReady);
            end;
        iRows := 0;
        if bData then
            iRows := Min(Length(rWeapons.aWeapons), MAX_ROWS);
        for iWeapon := 0 to iRows - 1 do
        begin
            dPosY := 66 + iWeapon * 34;
            rRow := RectF(8, dPosY, 224, dPosY + 28);
            if (iWeapon = MAX_ROWS - 1) and (Length(rWeapons.aWeapons) > MAX_ROWS) then
            begin
                StrokeBox(rRow, iWithAlpha(rColors.iPrimary, $33), 1, 3, dAOpacity);
                DrawText(rRow, sTrFmt('armi.altre', '+%d ALTRE ARMI',
                    [Length(rWeapons.aWeapons) - iWeapon]),
                    11, iMidColor, TTextAlign.Center, dAOpacity, True);
                Break;
            end;
            rWeapon := rWeapons.aWeapons[iWeapon];
            sName := UpperCase(rWeapon.sName);
            if Length(sName) > NAME_MAX then
                sName := Copy(sName, 1, NAME_MAX - 1) + '.';
            if rWeapon.bInPreset then
            begin
                FillBox(rRow, iWithAlpha(rColors.iPrimary, $14), 3, dAOpacity);
                StrokeBox(rRow, iWithAlpha(rColors.iPrimary, $73), 1, 3, dAOpacity);
                DrawTextAt(16, dPosY + 18, sName, 11, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
            end
            else
            begin
                StrokeBox(rRow, iWithAlpha(rColors.iPrimary, $33), 1, 3, dAOpacity);
                DrawTextAt(16, dPosY + 18, sName, 11, iMidColor, TTextAlign.Leading, dAOpacity, True);
            end;
            PaintDot(170, dPosY + 10, 'PWR', rWeapon.bPowered, rColors.iPrimary);
            PaintDot(198, dPosY + 10, 'RDY', rWeapon.bReady, COLOR_LED);
        end;
        if bData and (Length(rWeapons.aWeapons) = 0) then
            DrawTextAt(16, 84, sTr('armi.nessuna', 'NESSUNA ARMA'), 11, iMidColor, TTextAlign.Leading,
                dAOpacity,
                True);

        // contromisure
        PaintCountermeasure(72, sTr('armi.decoy', 'DECOY'), rWeapons.iDecoys, iFMaxDecoys, DECOY_CELLS,
            rColors.iPrimary, dAOpacity);
        PaintCountermeasure(140, sTr('armi.noise', 'NOISE'), rWeapons.iNoise, iFMaxNoise, NOISE_CELLS,
            rColors.iAccent, dAOpacity);
        bLow := bData and (((iFMaxDecoys > 0) and (rWeapons.iDecoys <= iFMaxDecoys * LOW_STOCK)) or
            ((iFMaxNoise > 0) and (rWeapons.iNoise <= iFMaxNoise * LOW_STOCK)));
        if bLow then
            DrawTextAt(240, 186, sTr('armi.scortabassa', 'SCORTA BASSA'), 9, rColors.iAccent,
                TTextAlign.Leading,
                dAOpacity, True);

        // opzioni delle armi
        DrawSegment(8, 214, 344, 214, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);
        DrawStateLamp(RectF(8, 226, 115, 250), sTr('armi.gimbal', 'GIMBAL BLOCCATI'), rColors.iPrimary,
            bData and rWeapons.aOptions[woGimbalsLocked], 10, dAOpacity);
        DrawStateLamp(RectF(121, 226, 228, 250), sTr('armi.alternato', 'FUOCO ALTERNATO'), rColors.iPrimary,
            bData and rWeapons.aOptions[woStaggeredFire], 10, dAOpacity);
        DrawStateLamp(RectF(234, 226, 344, 250), sTr('armi.convergenza', 'CONVERGENZA'), rColors.iPrimary,
            bData and rWeapons.aOptions[woFallbackConvergence], 10, dAOpacity);

        // riepilogo
        if bData then
            DrawTextAt(8, 282, sTrFmt('armi.pronte', '%d/%d ARMI PRONTE', [iReady, iInPreset]), 11,
                rColors.iText, TTextAlign.Leading, dAOpacity)
        else
            DrawTextAt(8, 282, NO_VALUE, 11, rColors.iText, TTextAlign.Leading, dAOpacity);
        DrawTextAt(344, 282, sTr('armi.solopilota', 'SOLO DA PILOTA'), 10, iMidColor, TTextAlign.Trailing,
            dAOpacity, True);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipWeaponsWidget);

end.
