//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Armi
//** Scopo: Widget "Armi": preset di fuoco, armi con le spie alimentata / pronta, contromisure e
//**        opzioni delle armi, con i comandi per gimbal e fuoco alternato.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco weapons della telemetria, che il gioco
//** invia solo al pilota. Disegno con il kit comune degli MFD (Holo.Widget),
//** nel riquadro di riferimento:
//**   - in alto il preset di fuoco (numero e nome, valore grande);
//**   - a sinistra il riquadro ARMI con le armi, una per riga (al massimo
//**     MAX_ROWS; se sono di piu' l'ultima riga dice quante ne mancano): le
//**     armi del preset sono chiare, le altre attenuate, accanto le spie PWR
//**     (alimentata) e RDY (pronta);
//**   - a destra i riquadri DECOY e NOISE con il numero e le cartucce. Il
//**     gioco non invia la capienza, quindi le cartucce sono in proporzione
//**     al numero piu' alto visto nella sessione; sotto un quarto di quel
//**     numero il numero passa al colore accento;
//**   - sotto gli interruttori GIMBAL BLOCCATI e FUOCO ALTERNATO e lo stato
//**     CONVERGENZA (pillola ON / OFF da leggere: il gioco non ha un'azione
//**     per cambiarla);
//**   - la barra delle armi del preset pronte e la riga in basso (nave e,
//**     a destra, SCORTA BASSA oppure SOLO DA PILOTA).
//** Comandi (opzione "Comandi dagli MFD", vedi Holo.Widget): un clic su un
//** interruttore lo alterna nel gioco (v_weapon_gimbals_state_toggle,
//** v_weapon_staggered_fire_toggle); l'interruttore segue sempre il valore
//** della telemetria e in attesa della risposta e' disabilitato.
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
    /// comandi: gli interruttori delle opzioni
    CMD_GIMBAL = 0;
    CMD_STAGGERED = 1;
    CMD_COUNT = 2;
    /// azione del gioco e opzione di ogni comando
    CMD_ACTION: array[0..CMD_COUNT - 1] of string = ('v_weapon_gimbals_state_toggle',
        'v_weapon_staggered_fire_toggle');
    CMD_OPTION: array[0..CMD_COUNT - 1] of TWeaponOption = (woGimbalsLocked, woStaggeredFire);
    /// disposizione: riquadro delle armi (destra, alto, basso), riquadri delle contromisure (sinistra,
    /// alto, altezza, distanza), prima riga delle armi e passo, riga degli interruttori
    ARMS_RIGHT = 222;
    CARD_TOP = 54;
    CARD_BOTTOM = 166;
    CM_LEFT = 230;
    CM_H = 54;
    CM_GAP = 4;
    ROW_TOP = 74;
    ROW_STEP = 23;
    SWITCH_TOP = 174;

type
    TShipWeaponsWidget = class(TTelemetryWidget)
    private
        iFMaxDecoys: Integer;   // numero piu' alto di decoy visto nella sessione
        iFMaxNoise: Integer;    // numero piu' alto di noise visto nella sessione
        procedure PaintCountermeasure(dATop: Single; const sALabel: string; iACount, iAMax, iACells: Integer;
            iAColor: TAlphaColor; dAOpacity: Single);
        function sOptionName(iACommand: Integer): string;
    protected
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
        function sStatusText: string; override;
        function iCommandCount: Integer; override;
        function rCommandRect(iACommand: Integer): TRectF; override;
        function sCommandAction(iACommand: Integer): string; override;
        function sCommandHint(iACommand: Integer): string; override;
        function iCommandState(iACommand: Integer): Integer; override;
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
//** Parametri di ingresso: dATop: Single; sALabel: string; iACount, iAMax, iACells: Integer;
//**                        iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una contromisura: riquadro con il nome, numero e cartucce.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: le cartucce stanno su una riga da 8 (due se sono 16),
//** accese in proporzione al massimo visto; il numero passa al colore
//** accento quando la scorta e' bassa (sotto LOW_STOCK del massimo).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipWeaponsWidget.PaintCountermeasure(dATop: Single; const sALabel: string; iACount, iAMax,
    iACells: Integer; iAColor: TAlphaColor; dAOpacity: Single);
var
    iLit, iRow, iRows: Integer;
    dCellH: Single;
    sValue: string;
    iValueColor: TAlphaColor;
begin
    iLit := 0;
    if bHasData and (iAMax > 0) then
        iLit := Ceil(iACells * EnsureRange(iACount / iAMax, 0, 1));
    sValue := NO_VALUE;
    if bHasData then
        sValue := IntToStr(iACount);
    iValueColor := COLOR_WHITE;
    if bHasData and (iAMax > 0) and (iACount <= iAMax * LOW_STOCK) then
        iValueColor := rColors.iAccent;
    DrawCard(RectF(CM_LEFT, dATop, DESIGN_W - KIT_MARGIN, dATop + CM_H), sALabel, dAOpacity);
    DrawValue(DESIGN_W - KIT_MARGIN - 7, dATop + 15, sValue, iValueColor, TTextAlign.Trailing, dAOpacity);
    iRows := (iACells + 7) div 8;
    dCellH := 22 / iRows - 3;
    for iRow := 0 to iRows - 1 do
        DrawCells(RectF(CM_LEFT + 7, dATop + 24 + iRow * (dCellH + 3), DESIGN_W - KIT_MARGIN - 7,
            dATop + 24 + iRow * (dCellH + 3) + dCellH), 8, EnsureRange(iLit - iRow * 8, 0, 8), iAColor,
            dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.sOptionName
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Nome dell'opzione del comando nella lingua corrente.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.sOptionName(iACommand: Integer): string;
begin
    if iACommand = CMD_GIMBAL then
        Result := sTr('armi.gimbal', 'GIMBAL BLOCCATI')
    else
        Result := sTr('armi.alternato', 'FUOCO ALTERNATO');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.iCommandCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero dei comandi: gli interruttori GIMBAL BLOCCATI e FUOCO ALTERNATO.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.iCommandCount: Integer;
begin
    Result := CMD_COUNT;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.rCommandRect
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro del comando, lo stesso dell'interruttore disegnato in PaintContent.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.rCommandRect(iACommand: Integer): TRectF;
begin
    Result := TRectF.Empty;
    if (iACommand >= 0) and (iACommand < CMD_COUNT) then
        Result := RectF(8 + iACommand * 114, SWITCH_TOP, 8 + iACommand * 114 + KIT_SWITCH_W,
            SWITCH_TOP + KIT_SWITCH_H);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.sCommandAction
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Azione "alterna" del gioco del comando ('' = nessuna).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.sCommandAction(iACommand: Integer): string;
begin
    Result := '';
    if (iACommand >= 0) and (iACommand < CMD_COUNT) then
        Result := CMD_ACTION[iACommand];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.sCommandHint
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Testo della targhetta: cosa fa il clic.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.sCommandHint(iACommand: Integer): string;
begin
    Result := '';
    if (iACommand < 0) or (iACommand >= CMD_COUNT) then
        Exit;
    if rFFrame.rWeapons.aOptions[CMD_OPTION[iACommand]] then
        Result := sTrFmt('cmd.assist.off', 'DISATTIVA %s', [sOptionName(iACommand)])
    else
        Result := sTrFmt('cmd.assist.on', 'ATTIVA %s', [sOptionName(iACommand)]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipWeaponsWidget.iCommandState
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Stato dei dati che il comando cambia: opzione accesa (1) o spenta (0).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipWeaponsWidget.iCommandState(iACommand: Integer): Integer;
begin
    Result := 0;
    if (iACommand >= 0) and (iACommand < CMD_COUNT) then
        Result := Ord(rFFrame.rWeapons.aOptions[CMD_OPTION[iACommand]]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipWeaponsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare preset, armi, contromisure, opzioni e riepilogo.
//** Data Ultima Modifica: 30/12/2026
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
    iWeapon, iRows, iReady, iInPreset, iCommand: Integer;
    dPosY: Single;
    sName, sRight: string;
    bData, bLow: Boolean;
    iRightColor, iNameColor: TAlphaColor;

    //** Spia rotonda di un'arma (PWR, RDY) *********************************************************************
    procedure PaintDot(dAX, dAY: Single; bAOn: Boolean; iAColor: TAlphaColor);
    begin
        if bAOn then
            FillEllipseFlat(RectF(dAX - 4, dAY - 4, dAX + 4, dAY + 4), iAColor, dAOpacity)
        else
            FillEllipseFlat(RectF(dAX - 4, dAY - 4, dAX + 4, dAY + 4), iWithAlpha(rColors.iDim, $C0),
                dAOpacity);
    end;

begin
    bData := bHasData;
    rWeapons := rFFrame.rWeapons;
    oState := oBeginDesign(rARect);
    try
        // preset
        DrawLabel(KIT_MARGIN, 18, sTr('armi.preset', 'PRESET'), TTextAlign.Leading, dAOpacity);
        if bData then
        begin
            sName := IntToStr(rWeapons.iPresetIndex + 1);
            if rWeapons.sPresetName <> '' then
                sName := sName + ' ' + #$00B7 + ' ' + UpperCase(rWeapons.sPresetName);
        end
        else
            sName := NO_VALUE;
        DrawHero(KIT_MARGIN, 44, sFitText(sName, 22, True, DESIGN_W - 2 * KIT_MARGIN), COLOR_WHITE,
            TTextAlign.Leading, dAOpacity, 22);

        // armi
        DrawCard(RectF(KIT_MARGIN, CARD_TOP, ARMS_RIGHT, CARD_BOTTOM), sTr('armi.titolo', 'ARMI'), dAOpacity);
        DrawNote(ARMS_RIGHT - 34, CARD_TOP + 13, 'PWR', TTextAlign.Center, dAOpacity);
        DrawNote(ARMS_RIGHT - 14, CARD_TOP + 13, 'RDY', TTextAlign.Center, dAOpacity);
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
            dPosY := ROW_TOP + iWeapon * ROW_STEP;
            if (iWeapon = MAX_ROWS - 1) and (Length(rWeapons.aWeapons) > MAX_ROWS) then
            begin
                DrawNote(KIT_MARGIN + 8, dPosY + 12, sTrFmt('armi.altre', '+%d ALTRE ARMI',
                    [Length(rWeapons.aWeapons) - iWeapon]), TTextAlign.Leading, dAOpacity);
                Break;
            end;
            rWeapon := rWeapons.aWeapons[iWeapon];
            sName := UpperCase(rWeapon.sName);
            if Length(sName) > NAME_MAX then
                sName := Copy(sName, 1, NAME_MAX - 1) + '.';
            if rWeapon.bInPreset then
                iNameColor := COLOR_WHITE
            else
                iNameColor := iMidColor;
            DrawTextAt(KIT_MARGIN + 8, dPosY + 12, sName, KIT_VALUE_SIZE - 2, iNameColor, TTextAlign.Leading,
                dAOpacity, True);
            PaintDot(ARMS_RIGHT - 34, dPosY + 8, rWeapon.bPowered, rColors.iPrimary);
            PaintDot(ARMS_RIGHT - 14, dPosY + 8, rWeapon.bReady, COLOR_LED);
        end;
        if bData and (Length(rWeapons.aWeapons) = 0) then
            DrawNote(KIT_MARGIN + 8, ROW_TOP + 12, sTr('armi.nessuna', 'NESSUNA ARMA'), TTextAlign.Leading,
                dAOpacity);

        // contromisure
        PaintCountermeasure(CARD_TOP, sTr('armi.decoy', 'DECOY'), rWeapons.iDecoys, iFMaxDecoys, DECOY_CELLS,
            rColors.iPrimary, dAOpacity);
        PaintCountermeasure(CARD_TOP + CM_H + CM_GAP, sTr('armi.noise', 'NOISE'), rWeapons.iNoise, iFMaxNoise,
            NOISE_CELLS, rColors.iAccent, dAOpacity);
        bLow := bData and (((iFMaxDecoys > 0) and (rWeapons.iDecoys <= iFMaxDecoys * LOW_STOCK)) or
            ((iFMaxNoise > 0) and (rWeapons.iNoise <= iFMaxNoise * LOW_STOCK)));

        // opzioni delle armi: interruttori (comandi) e convergenza (da leggere)
        for iCommand := 0 to CMD_COUNT - 1 do
            DrawSwitch(rCommandRect(iCommand), sOptionName(iCommand), rWeapons.aOptions[CMD_OPTION[iCommand]],
                True, bData, dAOpacity);
        DrawLabel(8 + 2 * 114, SWITCH_TOP + 15, sTr('armi.convergenza', 'CONVERGENZA'), TTextAlign.Leading,
            dAOpacity);
        if bData and rWeapons.aOptions[woFallbackConvergence] then
            dDrawStatus(8 + 2 * 114, SWITCH_TOP + 22, 'ON', rColors.iPrimary, dAOpacity)
        else if bData then
            dDrawStatus(8 + 2 * 114, SWITCH_TOP + 22, 'OFF', iMidColor, dAOpacity);

        // armi pronte
        if bData and (iInPreset > 0) then
            DrawTextBar(RectF(KIT_MARGIN, 230, DESIGN_W - KIT_MARGIN, 252), sTr('armi.pronte', 'ARMI PRONTE'),
                Format('%d / %d', [iReady, iInPreset]), iReady / iInPreset, COLOR_LED, dAOpacity)
        else
            DrawTextBar(RectF(KIT_MARGIN, 230, DESIGN_W - KIT_MARGIN, 252), sTr('armi.pronte', 'ARMI PRONTE'),
                NO_VALUE, 0, COLOR_LED, dAOpacity);

        // riga in basso
        sRight := sTr('armi.solopilota', 'SOLO DA PILOTA');
        iRightColor := iMidColor;
        if bLow then
        begin
            sRight := sTr('armi.scortabassa', 'SCORTA BASSA');
            iRightColor := rColors.iAccent;
        end;
        if bData then
            DrawFooter(UpperCase(rFFrame.rVehicle.sName), sRight, iRightColor, dAOpacity)
        else
            DrawFooter(NO_VALUE, sRight, iRightColor, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipWeaponsWidget);

end.
