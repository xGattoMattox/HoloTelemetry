//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Volo.Assist
//** Scopo: Widget "Assistenze di volo": interruttori delle impostazioni IFCS, modalita' master e
//**        quantum.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge le impostazioni IFCS del blocco flight (ognuna con
//** "disponibile sulla nave" e "attiva"), la modalita' master e lo stato del
//** quantum. Disegno "2D futuristico" (anteprima approvata), nel riquadro di
//** riferimento di Holo.Widget:
//**   - in alto NAV / SCM / STEALTH (accesa la modalita' attuale) e il quantum
//**     (PRONTO in verde, altrimenti NON PRONTO);
//**   - dodici interruttori a levetta su tre colonne, nell'ordine di
//**     TIfcsSetting: acceso (levetta a destra, colore primario), spento
//**     (levetta a sinistra, attenuato) oppure, se la nave non ha
//**     quell'assistenza, riquadro tratteggiato con NON DISPONIBILE;
//**   - in fondo quante assistenze sono attive e, a destra, la spia LUCE
//**     AMPLIFICATA se la visione notturna e' accesa (opzione di volo o, dalla
//**     5.0.204, torretta), altrimenti quante assistenze mancano sulla nave.
//***********************************************************************************************************
//***********************************************************************************************************
unit Volo.Assist;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// chiavi di traduzione ed etichette degli interruttori, nello stesso ordine di TIfcsSetting
    SETTING_KEY: array[TIfcsSetting] of string = ('coupled', 'esp', 'compgravita', 'gsafe', 'cruise',
        'limitatore', 'prossimita', 'atterraggio', 'stabilita', 'core', 'compvento', 'comando');
    SETTING_TEXT: array[TIfcsSetting] of string = ('COUPLED', 'ESP', 'COMP. GRAVITA''', 'G-SAFE', 'CRUISE',
        'LIM. VELOCITA''', 'PROSSIMITA''', 'ATTERRAGGIO', 'STABILITA''', 'CORE', 'COMP. VENTO', 'COMANDO');

type
    TFlightAssistWidget = class(TTelemetryWidget)
    private
        procedure PaintSwitch(dAX, dAY: Single; eASetting: TIfcsSetting; dAOpacity: Single);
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
//** Nome funzione: TFlightAssistWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightAssistWidget.sId: string;
begin
    Result := 'volo.assistenze';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightAssistWidget.sDisplayName: string;
begin
    Result := sTr('widget.volo.assistenze', 'Assistenze di volo');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightAssistWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightAssistWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene le impostazioni IFCS della nave (seduti ai comandi).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightAssistWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasVehicle and rAFrame.rVehicle.bHasFlight and rAFrame.rVehicle.rFlight.bHasSettings;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.bNeedsVehicle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: I dati del widget arrivano solo da seduti in una nave o un veicolo.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TFlightAssistWidget.bNeedsVehicle: Boolean;
begin
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: modalita' master (NAV / SCM / STEALTH) se nota.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.sStatusText: string;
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
//** Nome procedura: TFlightAssistWidget.PaintSwitch
//** Parametri di ingresso: dAX, dAY: Single; eASetting: TIfcsSetting; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare l'interruttore di un'assistenza nel riquadro 108 x 42 con l'angolo in (dAX, dAY).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//** Funzionamento: assistenza non presente sulla nave = riquadro tratteggiato
//** con il nome e NON DISPONIBILE; altrimenti nome, levetta (a destra se
//** attiva) e ON / OFF.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightAssistWidget.PaintSwitch(dAX, dAY: Single; eASetting: TIfcsSetting; dAOpacity: Single);
var
    rBox: TRectF;
    rAvail: TTlmAvailability;
    sName: string;
    bOn: Boolean;
    dKnobX: Single;
begin
    rBox := RectF(dAX, dAY, dAX + 108, dAY + 42);
    sName := sTr('assist.' + SETTING_KEY[eASetting], SETTING_TEXT[eASetting]);
    rAvail := rFFrame.rVehicle.rFlight.aIfcs[eASetting];
    if bHasData and not rAvail.bEnabled then
    begin
        Canvas.Stroke.Dash := TStrokeDash.Dash;
        StrokeBox(rBox, rColors.iDim, 1, 4, dAOpacity);
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        DrawTextAt(dAX + 54, dAY + 17, sName, 10, iMidColor, TTextAlign.Center, dAOpacity, True);
        DrawTextAt(dAX + 54, dAY + 33, sTr('assist.nondisponibile', 'NON DISPONIBILE'), 8, iMidColor,
            TTextAlign.Center, dAOpacity, True);
        Exit;
    end;
    bOn := bHasData and rAvail.bActive;
    if bOn then
    begin
        FillBox(rBox, iWithAlpha(rColors.iPrimary, $1A), 4, dAOpacity);
        StrokeBox(rBox, iWithAlpha(rColors.iPrimary, $99), 1, 4, dAOpacity);
        DrawTextAt(dAX + 8, dAY + 17, sName, 10, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        FillBox(RectF(dAX + 8, dAY + 24, dAX + 42, dAY + 36), iWithAlpha(rColors.iPrimary, $80), 6, dAOpacity);
        dKnobX := dAX + 36;
        FillBox(RectF(dKnobX - 5, dAY + 25, dKnobX + 5, dAY + 35), COLOR_WHITE, 5, dAOpacity);
        DrawTextAt(dAX + 100, dAY + 35, 'ON', 10, rColors.iPrimary, TTextAlign.Trailing, dAOpacity, True);
    end
    else
    begin
        FillBox(rBox, iWithAlpha(rColors.iPrimary, $08), 4, dAOpacity);
        StrokeBox(rBox, iWithAlpha(rColors.iPrimary, $4C), 1, 4, dAOpacity);
        DrawTextAt(dAX + 8, dAY + 17, sName, 10, rColors.iText, TTextAlign.Leading, dAOpacity, True);
        FillBox(RectF(dAX + 8, dAY + 24, dAX + 42, dAY + 36), iWithAlpha(rColors.iDim, $C0), 6, dAOpacity);
        dKnobX := dAX + 14;
        FillBox(RectF(dKnobX - 5, dAY + 25, dKnobX + 5, dAY + 35), iMidColor, 5, dAOpacity);
        if bHasData then
            DrawTextAt(dAX + 100, dAY + 35, 'OFF', 10, iMidColor, TTextAlign.Trailing, dAOpacity, True);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TFlightAssistWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare modalita' master, quantum, interruttori e riepilogo.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightAssistWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
const
    MODES: array[0..2] of TMasterMode = (mmNavigation, mmScm, mmStealth);
    MODE_TEXT: array[0..2] of string = ('NAV', 'SCM', 'STEALTH');
var
    oState: TCanvasSaveState;
    rVehicle: TTlmVehicle;
    eSetting: TIfcsSetting;
    iMode, iItem, iActive, iEnabled, iMissing: Integer;
    rBox: TRectF;
    bData: Boolean;
begin
    bData := bHasData;
    rVehicle := rFFrame.rVehicle;
    oState := oBeginDesign(rARect);
    try
        // modalita' master
        for iMode := 0 to High(MODES) do
            DrawStateLamp(RectF(8 + iMode * 84, 10, 88 + iMode * 84, 38), MODE_TEXT[iMode], rColors.iPrimary,
                bData and rVehicle.bHasMasterMode and (rVehicle.eMasterMode = MODES[iMode]), 13, dAOpacity);

        // quantum
        rBox := RectF(268, 10, 344, 38);
        if bData and rVehicle.bSpooled then
        begin
            FillBox(rBox, iWithAlpha(COLOR_LED, $33), 3, dAOpacity);
            StrokeBox(rBox, COLOR_LED, 1, 3, dAOpacity);
            DrawTextAt(306, 23, 'QUANTUM', 8, COLOR_LED, TTextAlign.Center, dAOpacity, True);
            DrawTextAt(306, 34, sTr('assist.qtpronto', 'PRONTO'), 9, COLOR_WHITE, TTextAlign.Center, dAOpacity,
                True);
        end
        else
        begin
            FillBox(rBox, iWithAlpha(rColors.iAccent, $26), 3, dAOpacity);
            StrokeBox(rBox, rColors.iAccent, 1, 3, dAOpacity);
            DrawTextAt(306, 23, 'QUANTUM', 8, rColors.iAccent, TTextAlign.Center, dAOpacity, True);
            if bData then
                DrawTextAt(306, 34, sTr('assist.qtnonpronto', 'NON PRONTO'), 9, COLOR_WHITE, TTextAlign.Center,
                    dAOpacity, True)
            else
                DrawTextAt(306, 34, NO_VALUE, 9, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
        end;

        // interruttori
        iItem := 0;
        iActive := 0;
        iEnabled := 0;
        iMissing := 0;
        for eSetting := Low(TIfcsSetting) to High(TIfcsSetting) do
        begin
            PaintSwitch(8 + (iItem mod 3) * 114, 54 + (iItem div 3) * 50, eSetting, dAOpacity);
            if rVehicle.rFlight.aIfcs[eSetting].bEnabled then
            begin
                Inc(iEnabled);
                if rVehicle.rFlight.aIfcs[eSetting].bActive then
                    Inc(iActive);
            end
            else
                Inc(iMissing);
            Inc(iItem);
        end;

        // riepilogo
        if bData then
        begin
            DrawTextAt(8, 282, sTrFmt('assist.attive', '%d/%d ASSISTENZE ATTIVE', [iActive, iEnabled]), 11,
                rColors.iText, TTextAlign.Leading, dAOpacity, True);
            if (rFFrame.bHasTurret and rFFrame.bTurretLightAmp) or rVehicle.rFlight.aOptions[foLightAmp] then
            begin
                FillBox(RectF(210, 266, 344, 290), iWithAlpha(COLOR_LED, $2E), 3, dAOpacity);
                StrokeBox(RectF(210, 266, 344, 290), COLOR_LED, 1, 3, dAOpacity);
                FillBox(RectF(220, 274, 228, 282), COLOR_LED, 4, dAOpacity);
                DrawTextAt(282, 282, sTr('assist.luceamplificata', 'LUCE AMPLIFICATA'), 10, COLOR_WHITE,
                    TTextAlign.Center, dAOpacity, True);
            end
            else if iMissing > 0 then
                DrawTextAt(344, 282, sTrFmt('assist.mancanti', '%d NON PRESENTI SU QUESTA NAVE',
                    [iMissing]),
                    10, iMidColor, TTextAlign.Trailing, dAOpacity);
        end
        else
            DrawTextAt(8, 282, NO_VALUE, 11, rColors.iText, TTextAlign.Leading, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TFlightAssistWidget);

end.
