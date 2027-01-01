//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Volo.Assist
//** Scopo: Widget "Assistenze di volo": interruttori delle impostazioni IFCS, modalita' master e
//**        quantum, con i comandi per cambiarli dal gioco.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: legge le impostazioni IFCS del blocco flight (ognuna con
//** "disponibile sulla nave" e "attiva"), la modalita' master e lo stato del
//** quantum. Disegno con il kit comune degli MFD (Holo.Widget), nel riquadro
//** di riferimento:
//**   - in alto la scelta NAV / SCM / STEALTH (selettore: pieno il segmento
//**     della modalita' attuale) e lo stato del quantum (pillola: QUANTUM
//**     PRONTO in verde, altrimenti QUANTUM NON PRONTO nel colore accento);
//**   - dodici interruttori (DrawSwitch) su tre colonne, nell'ordine di
//**     TIfcsSetting: acceso, spento oppure, se la nave non ha
//**     quell'assistenza, riquadro tratteggiato con NON DISPONIBILE;
//**   - in fondo l'interruttore LUCE AMPLIFICATA (visione notturna: opzione
//**     di volo o, dalla 5.0.204, torretta) e la barra delle assistenze
//**     attive; nella riga in basso il nome della nave e quante assistenze
//**     mancano sulla nave.
//** Comandi (opzione "Comandi dagli MFD", vedi Holo.Widget): con il layout
//** bloccato un clic su un interruttore lo cambia nel gioco
//** (TriggerGameAction) con l'azione "alterna" (v_ifcs_..._toggle):
//** l'interruttore resta dov'e' finche' la telemetria non porta il nuovo
//** valore, e intanto e' disabilitato (strisce grigie, vedi Holo.Widget),
//** cosi' un secondo tocco non annulla il primo. La levetta segue sempre il
//** valore della telemetria, anche quando lo si cambia dalla tastiera.
//** COUPLED acceso significa disaccoppiamento spento: si alterna
//** v_ifcs_vector_decoupling_toggle. CRUISE e ATTERRAGGIO non hanno un'azione
//** fra quelle ammesse dal gioco, come la modalita' STEALTH: restano senza
//** comando, cosi' come gli interruttori NON DISPONIBILE. NAV e SCM passano a
//** quella modalita' (quella attuale non ha comando); l'interruttore LUCE
//** AMPLIFICATA la alterna (v_light_amplification_toggle). L'elenco CMD_* da' a ogni comando il
//** suo indice: prima i dodici interruttori nell'ordine di TIfcsSetting.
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
    /// azione del gioco che alterna ogni assistenza ('' = nessuna fra quelle ammesse); COUPLED alterna il
    /// disaccoppiamento
    SETTING_ACTION: array[TIfcsSetting] of string = ('v_ifcs_vector_decoupling_toggle', 'v_ifcs_toggle_esp',
        'v_ifcs_gravity_compensation_toggle', 'v_ifcs_toggle_gforce_safety', '', 'v_ifcs_speed_limiter_toggle',
        'v_ifcs_proximity_assist_toggle', '', 'v_ifcs_stability_toggle', 'v_ifcs_core_toggle',
        'v_ifcs_wind_compensation_toggle', 'v_ifcs_command_toggle');
    /// comandi oltre i dodici interruttori (indici di iCommandCount)
    CMD_NAV = Ord(High(TIfcsSetting)) + 1;
    CMD_SCM = CMD_NAV + 1;
    CMD_LIGHT = CMD_SCM + 1;
    CMD_COUNT = CMD_LIGHT + 1;
    /// disposizione (kit comune): selettore della modalita' (sinistra, alto, larghezza di un segmento,
    /// altezza), interruttori (sinistra, alto della prima riga, passo orizzontale e verticale), alto
    /// dell'interruttore della luce amplificata
    MODE_LEFT = KIT_MARGIN;
    MODE_TOP = 8;
    MODE_W = 68;
    MODE_H = 22;
    SWITCH_LEFT = 8;
    SWITCH_TOP = 38;
    SWITCH_STEP_X = 114;
    SWITCH_STEP_Y = 47;
    LIGHT_TOP = 227;

type
    TFlightAssistWidget = class(TTelemetryWidget)
    private
        function bLightAmpOn: Boolean;
        function rSwitchRect(iAItem: Integer): TRectF;
        function sSettingName(eASetting: TIfcsSetting): string;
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
//** Nome procedura: TFlightAssistWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare modalita' master, quantum, interruttori, luce amplificata e riepilogo.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TFlightAssistWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
const
    MODES: array[0..2] of TMasterMode = (mmNavigation, mmScm, mmStealth);
var
    oState: TCanvasSaveState;
    rVehicle: TTlmVehicle;
    eSetting: TIfcsSetting;
    iMode, iSelected, iItem, iActive, iEnabled, iMissing: Integer;
    rBar: TRectF;
    bData: Boolean;
begin
    bData := bHasData;
    rVehicle := rFFrame.rVehicle;
    oState := oBeginDesign(rARect);
    try
        // modalita' master: scelta fra NAV, SCM e STEALTH
        iSelected := -1;
        if bData and rVehicle.bHasMasterMode then
            for iMode := 0 to High(MODES) do
                if rVehicle.eMasterMode = MODES[iMode] then
                    iSelected := iMode;
        DrawSelector(RectF(MODE_LEFT, MODE_TOP, MODE_LEFT + 3 * MODE_W, MODE_TOP + MODE_H),
            ['NAV', 'SCM', 'STEALTH'], iSelected, dAOpacity);

        // quantum: stato da leggere
        if bData and rVehicle.bSpooled then
            dDrawStatus(DESIGN_W - KIT_MARGIN, MODE_TOP + 3, sTr('assist.qtpronto', 'QUANTUM PRONTO'),
                COLOR_LED, dAOpacity, TTextAlign.Trailing)
        else if bData then
            dDrawStatus(DESIGN_W - KIT_MARGIN, MODE_TOP + 3, sTr('assist.qtnonpronto', 'QUANTUM NON PRONTO'),
                rColors.iAccent, dAOpacity, TTextAlign.Trailing);

        // interruttori
        iItem := 0;
        iActive := 0;
        iEnabled := 0;
        iMissing := 0;
        for eSetting := Low(TIfcsSetting) to High(TIfcsSetting) do
        begin
            DrawSwitch(rSwitchRect(iItem), sSettingName(eSetting), rVehicle.rFlight.aIfcs[eSetting].bActive,
                rVehicle.rFlight.aIfcs[eSetting].bEnabled, bData, dAOpacity);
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

        // luce amplificata e assistenze attive
        DrawSwitch(RectF(SWITCH_LEFT, LIGHT_TOP, SWITCH_LEFT + KIT_SWITCH_W, LIGHT_TOP + KIT_SWITCH_H),
            sTr('assist.luceamplificata', 'LUCE AMPLIF.'), bLightAmpOn, True, bData, dAOpacity);
        rBar := RectF(SWITCH_LEFT + SWITCH_STEP_X, LIGHT_TOP + 12, DESIGN_W - KIT_MARGIN, LIGHT_TOP + 30);
        if bData and (iEnabled > 0) then
            DrawTextBar(rBar, sTr('assist.attive', 'ASSISTENZE ATTIVE'), Format('%d / %d', [iActive, iEnabled]),
                iActive / iEnabled, rColors.iPrimary, dAOpacity)
        else
            DrawTextBar(rBar, sTr('assist.attive', 'ASSISTENZE ATTIVE'), NO_VALUE, 0, rColors.iPrimary,
                dAOpacity);

        // riga in basso: nave e assistenze che mancano
        if not bData then
            DrawFooter(NO_VALUE, '', iMidColor, dAOpacity)
        else if iMissing > 0 then
            DrawFooter(UpperCase(rVehicle.sName), sTrFmt('assist.mancanti', '%d NON PRESENTI', [iMissing]),
                iMidColor, dAOpacity)
        else
            DrawFooter(UpperCase(rVehicle.sName), '', iMidColor, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.sSettingName
//** Parametri di ingresso: eASetting: TIfcsSetting
//** Parametri di uscita: Result: string
//** Scopo: Nome dell'assistenza nella lingua corrente.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.sSettingName(eASetting: TIfcsSetting): string;
begin
    Result := sTr('assist.' + SETTING_KEY[eASetting], SETTING_TEXT[eASetting]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.rSwitchRect
//** Parametri di ingresso: iAItem: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro dell'interruttore iAItem (0..11, ordine di TIfcsSetting) su tre colonne.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.rSwitchRect(iAItem: Integer): TRectF;
begin
    Result := RectF(SWITCH_LEFT + (iAItem mod 3) * SWITCH_STEP_X, SWITCH_TOP + (iAItem div 3) * SWITCH_STEP_Y,
        SWITCH_LEFT + (iAItem mod 3) * SWITCH_STEP_X + KIT_SWITCH_W,
        SWITCH_TOP + (iAItem div 3) * SWITCH_STEP_Y + KIT_SWITCH_H);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.bLightAmpOn
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: True se la luce amplificata e' accesa (opzione di volo o torretta).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.bLightAmpOn: Boolean;
begin
    Result := (rFFrame.bHasTurret and rFFrame.bTurretLightAmp) or rFFrame.rVehicle.rFlight.aOptions[foLightAmp];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.iCommandCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero dei comandi: dodici interruttori, NAV, SCM e luce amplificata.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.iCommandCount: Integer;
begin
    Result := CMD_COUNT;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.rCommandRect
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: TRectF
//** Scopo: Riquadro del comando, gli stessi di PaintContent; vuoto se ora l'elemento non c'e'.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: interruttori su tre colonne (rSwitchRect) solo se
//** l'assistenza e' presente sulla nave; NAV e SCM sono i primi due
//** segmenti del selettore in alto; l'interruttore LUCE AMPLIFICATA in
//** basso a sinistra.
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.rCommandRect(iACommand: Integer): TRectF;
var
    eSetting: TIfcsSetting;
begin
    Result := TRectF.Empty;
    if (iACommand >= 0) and (iACommand <= Ord(High(TIfcsSetting))) then
    begin
        eSetting := TIfcsSetting(iACommand);
        if rFFrame.rVehicle.rFlight.aIfcs[eSetting].bEnabled then
            Result := rSwitchRect(iACommand);
    end
    else
        case iACommand of
            CMD_NAV:
                Result := RectF(MODE_LEFT, MODE_TOP, MODE_LEFT + MODE_W, MODE_TOP + MODE_H);
            CMD_SCM:
                Result := RectF(MODE_LEFT + MODE_W, MODE_TOP, MODE_LEFT + 2 * MODE_W, MODE_TOP + MODE_H);
            CMD_LIGHT:
                Result := RectF(SWITCH_LEFT, LIGHT_TOP, SWITCH_LEFT + KIT_SWITCH_W, LIGHT_TOP + KIT_SWITCH_H);
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.sCommandAction
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Azione del gioco che il comando invia in questo momento ('' = nessuna).
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//** Funzionamento: interruttore = la sua azione "alterna" (SETTING_ACTION);
//** NAV / SCM solo se non e' gia' la modalita' attuale
//** (e la modalita' e' nota); luce amplificata = alternarla.
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.sCommandAction(iACommand: Integer): string;
var
    eSetting: TIfcsSetting;
    rVehicle: TTlmVehicle;
begin
    Result := '';
    rVehicle := rFFrame.rVehicle;
    if (iACommand >= 0) and (iACommand <= Ord(High(TIfcsSetting))) then
    begin
        eSetting := TIfcsSetting(iACommand);
        if not rVehicle.rFlight.aIfcs[eSetting].bEnabled then
            Exit;
        Result := SETTING_ACTION[eSetting];
    end
    else
        case iACommand of
            CMD_NAV:
                if rVehicle.bHasMasterMode and (rVehicle.eMasterMode <> mmNavigation) then
                    Result := 'v_master_mode_set_nav';
            CMD_SCM:
                if rVehicle.bHasMasterMode and (rVehicle.eMasterMode <> mmScm) then
                    Result := 'v_master_mode_set_scm';
            CMD_LIGHT:
                Result := 'v_light_amplification_toggle';
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.sCommandHint
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: string
//** Scopo: Testo della targhetta: cosa fa il clic.
//** Data Ultima Modifica: 30/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.sCommandHint(iACommand: Integer): string;
var
    eSetting: TIfcsSetting;
begin
    Result := '';
    if (iACommand >= 0) and (iACommand <= Ord(High(TIfcsSetting))) then
    begin
        eSetting := TIfcsSetting(iACommand);
        if rFFrame.rVehicle.rFlight.aIfcs[eSetting].bActive then
            Result := sTrFmt('cmd.assist.off', 'DISATTIVA %s', [sSettingName(eSetting)])
        else
            Result := sTrFmt('cmd.assist.on', 'ATTIVA %s', [sSettingName(eSetting)]);
    end
    else
        case iACommand of
            CMD_NAV:
                Result := sTrFmt('cmd.assist.mode', 'PASSA A %s', ['NAV']);
            CMD_SCM:
                Result := sTrFmt('cmd.assist.mode', 'PASSA A %s', ['SCM']);
            CMD_LIGHT:
                if bLightAmpOn then
                    Result := sTr('cmd.assist.lightoff', 'SPEGNI LUCE AMPLIFICATA')
                else
                    Result := sTr('cmd.assist.lighton', 'ACCENDI LUCE AMPLIFICATA');
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TFlightAssistWidget.iCommandState
//** Parametri di ingresso: iACommand: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Stato dei dati che il comando cambia: interruttore acceso, modalita' master, luce.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TFlightAssistWidget.iCommandState(iACommand: Integer): Integer;
begin
    if (iACommand >= 0) and (iACommand <= Ord(High(TIfcsSetting))) then
        Result := Ord(rFFrame.rVehicle.rFlight.aIfcs[TIfcsSetting(iACommand)].bActive)
    else if iACommand = CMD_LIGHT then
        Result := Ord(bLightAmpOn)
    else
        Result := Ord(rFFrame.rVehicle.eMasterMode);
end;

initialization
    RegisterWidget(TFlightAssistWidget);

end.
