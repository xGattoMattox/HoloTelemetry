//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Vitali
//** Scopo: Widget "Parametri vitali" in stile bio-monitor: salute, ossigeno, fame, sete,
//**        temperatura corporea, battito, gravita' percepita e stato del personaggio.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco actor della telemetria (ActorVitals e
//** ActorState). Disegno "2D futuristico" (anteprima approvata, simile alla
//** distribuzione dell'energia del gioco):
//**   - a sinistra la temperatura corporea, la gravita' e lo stato del
//**     personaggio (a piedi / EVA / seduto, ruolo, sedile) e, sotto, il crime
//**     stat (dalla 5.0.204) in uno scudo colorato secondo il livello (scala
//**     da 0 a 5: verde, giallo, arancio chiaro, arancio, rosso, rosso scuro)
//**     con il numero e la scritta IN REGOLA (0), RICERCATO (1-3) o
//**     PERICOLOSO (4-5);
//**   - a destra quattro colonne di dieci segmenti, uno ogni 10%: salute
//**     (rosso), ossigeno (blu), fame (verde) e sete (giallo), con il nome
//**     sopra e la percentuale sotto; i segmenti si accendono dal basso in modo
//**     morbido verso il valore ricevuto e quello a meta' si riempie solo per
//**     la parte raggiunta, piu' tenue;
//**   - in basso la traccia ECG con il battito accanto alla scritta ECG
//**     (della stessa grandezza): la traccia scorre al ritmo dei battiti
//**     ricevuti (e' un dato, non un effetto); senza battito e' piatta.
//** Allarme: quando un indicatore e' al 50% o meno lo schermo dell'MFD
//** lampeggia nel suo colore (dScreenFlash), una volta ogni 10 secondi; al
//** 20% o meno ogni 2 secondi, al 10% o meno ogni mezzo secondo. Con piu'
//** indicatori in allarme vale il piu' importante: salute, ossigeno, fame,
//** sete. Un lampeggio vira verso il colore in 0,15 s, lo tiene 0,15 s e
//** torna in 0,25 s (meta' dei tempi con il periodo di mezzo secondo); lo
//** schermo arriva al 55% del colore (MFD_FLASH_ALPHA in Holo.Widget).
//** Il disegno e' fatto in un riquadro di riferimento di
//** DESIGN_W x DESIGN_H unita', scalato e centrato nell'area ricevuta.
//** Lo schema del gioco non indica le unita' di misura: i valori sono
//** mostrati come arrivano (temperatura in gradi, battito al minuto,
//** gravita' in g).
//***********************************************************************************************************
//***********************************************************************************************************
unit Pil.Vitali;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// riquadro di riferimento del disegno (unita' scalate nell'area del widget)
    DESIGN_W = 352;
    DESIGN_H = 298;
    /// colonne nel riquadro di riferimento: sinistra della prima, passo, larghezza, segmenti
    COL_LEFT = 140;
    COL_STEP = 52;
    COL_W = 38;
    SEG_COUNT = 10;
    SEG_H = 12;
    SEG_GAP = 3;
    COL_BOTTOM = 191;
    /// allarme: soglie (percentuale, dal valore in giu') e periodo del lampeggio (secondi)
    ALARM_1_LEVEL = 50;
    ALARM_1_PERIOD = 10;
    ALARM_2_LEVEL = 20;
    ALARM_2_PERIOD = 2;
    ALARM_3_LEVEL = 10;
    ALARM_3_PERIOD = 0.5;
    /// forma di un lampeggio (secondi): salita verso il colore, tenuta al massimo, ritorno;
    /// con un periodo di FLASH_SHORT_PERIOD o meno e' dimezzata, per non riempire tutto il periodo
    FLASH_RISE = 0.15;
    FLASH_HOLD = 0.15;
    FLASH_FALL = 0.25;
    FLASH_SHORT_PERIOD = 0.5;
    /// colori degli indicatori (fissi, non seguono la skin: sono un codice)
    COLOR_HEALTH = $FFFF4F5E;
    COLOR_OXYGEN = $FF3D8EFF;
    COLOR_HUNGER = $FF3EE07F;
    COLOR_THIRST = $FFFFD23A;
    COLOR_ECG = $FF55FF9A;
    /// colori del crime stat, dal livello 0 al 5 (oltre vale il 5), e opacita' del riempimento dello scudo
    CRIME_COLORS: array[0..5] of TAlphaColor = ($FF3EE07F, $FFFFD23A, $FFFFB02E, $FFFF7A3A, $FFFF4F5E,
        $FFE0213A);
    CRIME_FILL = 0.5;
    /// traccia ECG: passo fra due campioni e forma di un battito (scostamenti dalla linea di base)
    ECG_STEP = 4;
    ECG_BEAT: array[0..17] of Single = (0, 0, -3, 0, 0, 4, -34, 18, 0, 0, -6, 0, 0, 0, 0, 0, 0, 0);

type
    /// Indicatori del widget, da sinistra a destra e dal piu' al meno importante (allarme).
    TVitalBar = (vbHealth, vbOxygen, vbHunger, vbThirst);

    TPilotVitalsWidget = class(TTelemetryWidget)
    private
        aFShown: array[TVitalBar] of Single;    // frazioni mostrate (animate)
        aFTarget: array[TVitalBar] of Single;   // frazioni ricevute
        dFEcgPhase: Single;                     // battiti trascorsi (scorrimento della traccia ECG)
        dFFlashClock: Single;                   // secondi dall'inizio dell'allarme attuale
        dFFlashPeriod: Single;                  // periodo del lampeggio attuale (0 = nessun allarme)
        eFFlashBar: TVitalBar;                  // indicatore dell'allarme attuale
        function sBarLabel(eABar: TVitalBar): string;
        procedure UpdateAlarm;
        function sStateText: string;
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
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
        function dScreenFlash(out iAColor: TAlphaColor): Single; override;
    end;

const
    BarColor: array[TVitalBar] of TAlphaColor = (COLOR_HEALTH, COLOR_OXYGEN, COLOR_HUNGER, COLOR_THIRST);

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotVitalsWidget.sId: string;
begin
    Result := 'pil.vitali';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotVitalsWidget.sDisplayName: string;
begin
    Result := sTr('widget.pil.vitali', 'Parametri vitali');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//** Funzionamento: con l'altezza predefinita da' un'area del contenuto con
//** circa le proporzioni del riquadro di riferimento (DESIGN_W x DESIGN_H).
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotVitalsWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 28/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotVitalsWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene i parametri vitali del personaggio.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotVitalsWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasActor and rAFrame.rActor.bHasVitals;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotVitalsWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto le frazioni da mostrare nelle colonne e l'allarme.
//** Data Ultima Modifica: 06/12/2026
//***********************************************************************************************************
//** Funzionamento: senza dati le colonne tornano a zero e l'allarme si
//** spegne; con i dati aggiorna l'allarme (UpdateAlarm).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotVitalsWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    eBar: TVitalBar;
begin
    inherited;
    if not bHasData then
    begin
        for eBar := Low(TVitalBar) to High(TVitalBar) do
            aFTarget[eBar] := 0;
        dFFlashPeriod := 0;
        Exit;
    end;
    aFTarget[vbHealth] := rAFrame.rActor.rHealth.dRatio;
    aFTarget[vbOxygen] := rAFrame.rActor.rOxygen.dRatio;
    aFTarget[vbHunger] := rAFrame.rActor.rHunger.dRatio;
    aFTarget[vbThirst] := rAFrame.rActor.rThirst.dRatio;
    UpdateAlarm;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotVitalsWidget.UpdateAlarm
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Scegliere l'indicatore in allarme e il periodo del lampeggio dello schermo.
//** Data Ultima Modifica: 06/12/2026
//***********************************************************************************************************
//** Funzionamento: scorre gli indicatori dal piu' importante (salute,
//** ossigeno, fame, sete) e prende il primo con la percentuale ricevuta,
//** arrotondata come quella mostrata, al 50% o meno: il periodo e'
//** ALARM_3_PERIOD al 10% o meno, ALARM_2_PERIOD al 20% o meno, altrimenti
//** ALARM_1_PERIOD. Nessuno in allarme: periodo 0. Se l'allarme cambia
//** (indicatore o periodo) l'orologio riparte, cosi' il primo lampeggio e'
//** subito.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotVitalsWidget.UpdateAlarm;
var
    eBar, eAlarm: TVitalBar;
    iPercent: Integer;
    dPeriod: Single;
begin
    dPeriod := 0;
    eAlarm := vbHealth;
    for eBar := Low(TVitalBar) to High(TVitalBar) do
    begin
        iPercent := Round(EnsureRange(aFTarget[eBar], 0, 1) * 100);
        if iPercent > ALARM_1_LEVEL then
            Continue;
        if iPercent <= ALARM_3_LEVEL then
            dPeriod := ALARM_3_PERIOD
        else if iPercent <= ALARM_2_LEVEL then
            dPeriod := ALARM_2_PERIOD
        else
            dPeriod := ALARM_1_PERIOD;
        eAlarm := eBar;
        Break;
    end;
    if (dPeriod <> dFFlashPeriod) or (eAlarm <> eFFlashBar) then
        dFFlashClock := 0;
    dFFlashPeriod := dPeriod;
    eFFlashBar := eAlarm;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.dScreenFlash
//** Parametri di ingresso: nessuno
//** Parametri di uscita: iAColor: TAlphaColor; Result: Single
//** Scopo: Intensita' (0..1) e colore del lampeggio dello schermo dell'MFD per l'allarme.
//** Data Ultima Modifica: 06/12/2026
//***********************************************************************************************************
//** Funzionamento: all'inizio di ogni periodo (dFFlashPeriod) l'intensita'
//** sale da 0 a 1 in FLASH_RISE secondi, resta a 1 per FLASH_HOLD e torna a
//** 0 in FLASH_FALL (0,55 secondi in tutto); per il resto del periodo e' 0.
//** Con un periodo di FLASH_SHORT_PERIOD o meno i tre tempi sono dimezzati,
//** cosi' lo schermo non resta sempre colorato. Il colore e' quello
//** dell'indicatore in allarme. Nessun allarme: 0.
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotVitalsWidget.dScreenFlash(out iAColor: TAlphaColor): Single;
var
    dTime, dFactor, dRise, dHold, dFall: Single;
begin
    iAColor := BarColor[eFFlashBar];
    Result := 0;
    if not bHasData or (dFFlashPeriod <= 0) then
        Exit;
    dFactor := 1;
    if dFFlashPeriod <= FLASH_SHORT_PERIOD then
        dFactor := 0.5;
    dRise := FLASH_RISE * dFactor;
    dHold := FLASH_HOLD * dFactor;
    dFall := FLASH_FALL * dFactor;
    dTime := dFFlashClock - Floor(dFFlashClock / dFFlashPeriod) * dFFlashPeriod;
    if dTime < dRise then
        Result := dTime / dRise
    else if dTime < dRise + dHold then
        Result := 1
    else if dTime < dRise + dHold + dFall then
        Result := 1 - (dTime - dRise - dHold) / dFall;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotVitalsWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare le colonne mostrate ai valori ricevuti, far scorrere la traccia ECG e
//**        avanzare l'orologio del lampeggio d'allarme.
//** Data Ultima Modifica: 06/12/2026
//***********************************************************************************************************
//** Funzionamento: la traccia avanza di un battito ogni 60 / battito secondi
//** (il ritmo ricevuto dal gioco); senza battito resta ferma. L'orologio del
//** lampeggio avanza sempre, anche senza animazioni: e' un allarme.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotVitalsWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eBar: TVitalBar;
begin
    for eBar := Low(TVitalBar) to High(TVitalBar) do
        if bAAnimate then
            aFShown[eBar] := dApproach(aFShown[eBar], aFTarget[eBar], dADeltaT)
        else
            aFShown[eBar] := aFTarget[eBar];
    if bHasData and (rFFrame.rActor.dHeartRate > 0) then
        dFEcgPhase := Frac(dFEcgPhase + dADeltaT * rFFrame.rActor.dHeartRate / 60);
    dFFlashClock := dFFlashClock + dADeltaT;
    if dFFlashClock > 3600 then
        dFFlashClock := dFFlashClock - 3600;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.sBarLabel
//** Parametri di ingresso: eABar: TVitalBar
//** Parametri di uscita: Result: string
//** Scopo: Etichetta di un indicatore nella lingua corrente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotVitalsWidget.sBarLabel(eABar: TVitalBar): string;
begin
    case eABar of
        vbHealth:
            Result := sTr('vitali.salute', 'SALUTE');
        vbOxygen:
            Result := sTr('vitali.ossigeno', 'OSSIGENO');
        vbHunger:
            Result := sTr('vitali.fame', 'FAME');
    else
        Result := sTr('vitali.sete', 'SETE');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.sStateText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Riga di stato del personaggio: posizione (a piedi / EVA / seduto), ruolo e sedile.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotVitalsWidget.sStateText: string;
begin
    Result := '';
    if not (bHasData and rFFrame.rActor.bHasState) then
        Exit;
    case rFFrame.rActor.eLocomotion of
        loOnFoot:
            Result := sTr('vitali.apiedi', 'A PIEDI');
        loEva:
            Result := sTr('vitali.eva', 'EVA');
        loSeated:
            Result := sTr('vitali.seduto', 'SEDUTO');
    end;
    case rFFrame.rActor.eCrewRole of
        crPilot:
            Result := Result + '  ' + #$00B7 + '  ' + sTr('vitali.pilota', 'PILOTA');
        crGunner:
            Result := Result + '  ' + #$00B7 + '  ' + sTr('vitali.artigliere', 'ARTIGLIERE');
        crCrew:
            Result := Result + '  ' + #$00B7 + '  ' + sTr('vitali.equipaggio', 'EQUIPAGGIO');
    end;
    if rFFrame.rActor.sSeatName <> '' then
        Result := Result + '  ' + #$00B7 + '  ' + UpperCase(rFFrame.rActor.sSeatName);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotVitalsWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: battito cardiaco, oppure LIVE se non e' noto.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotVitalsWidget.sStatusText: string;
begin
    if rFFrame.rActor.dHeartRate > 0 then
        Result := Format('%.0f BPM', [rFFrame.rActor.dHeartRate])
    else
        Result := inherited sStatusText;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotVitalsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare temperatura, gravita', stato del personaggio, colonne e traccia ECG.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: tutte le misure sono nel riquadro di riferimento
//** DESIGN_W x DESIGN_H e passano dalle funzioni dX / dY / dS, che le scalano
//** (fattore dScale, il minore fra i due) e le centrano in rARect.
//** Colonne: SEG_COUNT segmenti dal basso, ognuno il 10%; quelli entro la
//** frazione mostrata sono nel colore dell'indicatore, gli altri nel colore
//** attenuato della skin; il primo non pieno si riempie dal basso per la
//** parte raggiunta, al 55%. Il lampeggio d'allarme non e' qui: e' lo
//** schermo dell'MFD (dScreenFlash). Senza dati i valori sono "--" e la
//** traccia ECG e' piatta.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotVitalsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    eBar: TVitalBar;
    dScale, dOffsetX, dOffsetY, dPosY, dPosX, dBase, dShift, dLeft, dCenter, dTop, dRatio, dPart: Single;
    iSegment, iFull, iSample, iSamples: Integer;
    sValue, sTemp, sHeart, sGravity: string;
    rActor: TTlmActor;
    oPath: TPathData;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dX
    //** Parametri di ingresso: dAValue: Single
    //** Parametri di uscita: Result: Single
    //** Scopo: Coordinata X del riquadro di riferimento convertita in quella del canvas.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dX(dAValue: Single): Single;
    begin
        Result := dOffsetX + dAValue * dScale;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dY
    //** Parametri di ingresso: dAValue: Single
    //** Parametri di uscita: Result: Single
    //** Scopo: Coordinata Y del riquadro di riferimento convertita in quella del canvas.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dY(dAValue: Single): Single;
    begin
        Result := dOffsetY + dAValue * dScale;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dS
    //** Parametri di ingresso: dAValue: Single
    //** Parametri di uscita: Result: Single
    //** Scopo: Misura (lunghezza, spessore, corpo del testo) del riquadro di riferimento scalata.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dS(dAValue: Single): Single;
    begin
        Result := dAValue * dScale;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: rR
    //** Parametri di ingresso: dALeft, dATop, dARight, dABottom: Single
    //** Parametri di uscita: Result: TRectF
    //** Scopo: Rettangolo del riquadro di riferimento convertito in quello del canvas.
    //** Data Ultima Modifica: 28/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function rR(dALeft, dATop, dARight, dABottom: Single): TRectF;
    begin
        Result := RectF(dX(dALeft), dY(dATop), dX(dARight), dY(dABottom));
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: PaintCrimeStat
    //** Parametri di ingresso: nessuno
    //** Parametri di uscita: nessuno
    //** Scopo: Disegnare a sinistra in basso lo scudo del crime stat con numero e scritta.
    //** Data Ultima Modifica: 14/12/2026
    //***********************************************************************************************************
    //** Funzionamento: lo scudo (punta in basso, x 14-50, y 152-191) e'
    //** riempito al CRIME_FILL del colore del livello e bordato del colore
    //** pieno; dentro il numero in bianco, a destra CRIME STAT e la scritta del
    //** livello nel suo colore. Il crime stat esiste solo dalla 5.0.204: se il
    //** pacchetto non ha l'intestazione (versioni precedenti) o non ci sono
    //** dati lo scudo e' attenuato con "--". Le scritte sono posizionate per
    //** linea di base come nell'anteprima (rettangolo da base - 1,05 corpi a
    //** base + 0,35 corpi).
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure PaintCrimeStat;
    var
        oShield: TPathData;
        iLevel: Integer;
        iColor: TAlphaColor;
        sNumber, sLabel: string;
    begin
        if bHasData and rFFrame.bHasHeader and rActor.bHasState then
        begin
            iLevel := Max(0, rActor.iCrimeStat);
            iColor := CRIME_COLORS[Min(iLevel, High(CRIME_COLORS))];
            sNumber := IntToStr(iLevel);
            if iLevel = 0 then
                sLabel := sTr('vitali.inregola', 'IN REGOLA')
            else if iLevel <= 3 then
                sLabel := sTr('vitali.ricercato', 'RICERCATO')
            else
                sLabel := sTr('vitali.pericoloso', 'PERICOLOSO');
        end
        else
        begin
            iColor := rColors.iDim;
            sNumber := NO_VALUE;
            sLabel := NO_VALUE;
        end;
        oShield := TPathData.Create;
        try
            oShield.MoveTo(PointF(dX(32), dY(152)));
            oShield.LineTo(PointF(dX(50), dY(159)));
            oShield.LineTo(PointF(dX(50), dY(172)));
            oShield.CurveTo(PointF(dX(50), dY(182)), PointF(dX(41), dY(188)), PointF(dX(32), dY(191)));
            oShield.CurveTo(PointF(dX(23), dY(188)), PointF(dX(14), dY(182)), PointF(dX(14), dY(172)));
            oShield.LineTo(PointF(dX(14), dY(159)));
            oShield.ClosePath;
            Canvas.Fill.Kind := TBrushKind.Solid;
            Canvas.Fill.Color := iColor;
            Canvas.FillPath(oShield, dAOpacity * CRIME_FILL);
            Canvas.Stroke.Kind := TBrushKind.Solid;
            Canvas.Stroke.Dash := TStrokeDash.Solid;
            Canvas.Stroke.Join := TStrokeJoin.Round;
            Canvas.Stroke.Thickness := dS(2);
            Canvas.Stroke.Color := iColor;
            Canvas.DrawPath(oShield, dAOpacity);
        finally
            oShield.Free;
        end;
        DrawText(rR(14, 178 - 15 * 1.05, 50, 178 + 15 * 0.35), sNumber, dS(15), COLOR_WHITE, TTextAlign.Center,
            dAOpacity, True);
        DrawText(rR(58, 166 - 9 * 1.05, 124, 166 + 9 * 0.35), 'CRIME STAT', dS(9), rColors.iText,
            TTextAlign.Leading, dAOpacity);
        DrawText(rR(58, 180 - 10 * 1.05, 124, 180 + 10 * 0.35), sLabel, dS(10), iColor, TTextAlign.Leading,
            dAOpacity, True);
    end;

begin
    rActor := rFFrame.rActor;
    dScale := Min(rARect.Width / DESIGN_W, rARect.Height / DESIGN_H);
    dOffsetX := rARect.Left + (rARect.Width - DESIGN_W * dScale) / 2;
    dOffsetY := rARect.Top + (rARect.Height - DESIGN_H * dScale) / 2;
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Flat;
    Canvas.Fill.Kind := TBrushKind.Solid;

    // a sinistra: temperatura corporea, gravita' e stato del personaggio
    sTemp := NO_VALUE;
    if bHasData then
        sTemp := Format('%.1f', [rActor.rBodyTemp.dCurrent]) + #$00B0;
    DrawText(rR(8, 36, 120, 68), sTemp, dS(28), TAlphaColors.White, TTextAlign.Center, dAOpacity, True);
    DrawText(rR(8, 68, 120, 82), sTr('vitali.temperatura', 'TEMP. CORPOREA'), dS(8), rColors.iText,
        TTextAlign.Center, dAOpacity);
    Canvas.Stroke.Thickness := dS(1);
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $40);
    Canvas.DrawLine(PointF(dX(14), dY(92)), PointF(dX(114), dY(92)), dAOpacity);
    sGravity := NO_VALUE;
    if bHasData then
        sGravity := Format('%.2f g', [rActor.dGravity]);
    DrawText(rR(14, 98, 70, 116), sTr('vitali.gravita', 'GRAVITA'''), dS(10), rColors.iText,
        TTextAlign.Leading, dAOpacity);
    DrawText(rR(60, 98, 114, 116), sGravity, dS(13), rColors.iPrimary, TTextAlign.Trailing, dAOpacity, True);
    DrawText(rR(8, 118, 122, 134), sStateText, dS(8), rColors.iText, TTextAlign.Leading, dAOpacity);
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $40);
    Canvas.DrawLine(PointF(dX(14), dY(142)), PointF(dX(114), dY(142)), dAOpacity);
    PaintCrimeStat;
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $2E);
    Canvas.DrawLine(PointF(dX(126), dY(20)), PointF(dX(126), dY(212)), dAOpacity);

    // a destra: una colonna di SEG_COUNT segmenti per indicatore
    for eBar := Low(TVitalBar) to High(TVitalBar) do
    begin
        dLeft := COL_LEFT + Ord(eBar) * COL_STEP;
        dCenter := dLeft + COL_W / 2;
        DrawText(rR(dCenter - 26, 22, dCenter + 26, 38), sBarLabel(eBar), dS(10), rColors.iText,
            TTextAlign.Center, dAOpacity);
        dRatio := EnsureRange(aFShown[eBar], 0, 1) * SEG_COUNT;
        iFull := Trunc(dRatio + 0.001);
        dPart := dRatio - iFull;
        for iSegment := 0 to SEG_COUNT - 1 do
        begin
            dTop := COL_BOTTOM - (iSegment + 1) * SEG_H - iSegment * SEG_GAP;
            if iSegment < iFull then
            begin
                Canvas.Fill.Color := BarColor[eBar];
                Canvas.FillRect(rR(dLeft, dTop, dLeft + COL_W, dTop + SEG_H), dS(1.5), dS(1.5), AllCorners,
                    dAOpacity);
                Continue;
            end;
            Canvas.Fill.Color := iWithAlpha(rColors.iDim, $8C);
            Canvas.FillRect(rR(dLeft, dTop, dLeft + COL_W, dTop + SEG_H), dS(1.5), dS(1.5), AllCorners,
                dAOpacity);
            if (iSegment = iFull) and (dPart > 0.01) then
            begin
                Canvas.Fill.Color := BarColor[eBar];
                Canvas.FillRect(rR(dLeft, dTop + SEG_H * (1 - dPart), dLeft + COL_W, dTop + SEG_H), dS(1.5),
                    dS(1.5), AllCorners, dAOpacity * 0.55);
            end;
        end;
        if bHasData then
            sValue := Format('%.0f%%', [aFShown[eBar] * 100])
        else
            sValue := NO_VALUE;
        DrawText(rR(dCenter - 26, COL_BOTTOM + 6, dCenter + 26, COL_BOTTOM + 24), sValue, dS(14),
            BarColor[eBar], TTextAlign.Center, dAOpacity, True);
    end;

    // traccia ECG, con il battito accanto alla scritta
    sHeart := NO_VALUE;
    if bHasData and (rActor.dHeartRate > 0) then
        sHeart := Format('%.0f BPM', [rActor.dHeartRate]);
    DrawText(rR(8, 213, 42, 232), sTr('vitali.ecg', 'ECG'), dS(13), rColors.iText, TTextAlign.Leading,
        dAOpacity);
    DrawText(rR(42, 213, 180, 232), sHeart, dS(13), COLOR_ECG, TTextAlign.Leading, dAOpacity, True);
    Canvas.Stroke.Thickness := dS(1);
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $40);
    Canvas.DrawLine(PointF(dX(8), dY(236)), PointF(dX(344), dY(236)), dAOpacity);

    dBase := 262;
    iSamples := Trunc((344 - 8) / ECG_STEP);
    // lo scorrimento sposta la forma di dShift campioni (verso sinistra, come un monitor)
    dShift := dFEcgPhase * Length(ECG_BEAT);
    oPath := TPathData.Create;
    try
        for iSample := 0 to iSamples do
        begin
            dPosX := 8 + iSample * ECG_STEP;
            if bHasData and (rActor.dHeartRate > 0) then
                dPosY := dBase + ECG_BEAT[(iSample + Trunc(dShift)) mod Length(ECG_BEAT)]
            else
                dPosY := dBase;
            if iSample = 0 then
                oPath.MoveTo(PointF(dX(dPosX), dY(dPosY)))
            else
                oPath.LineTo(PointF(dX(dPosX), dY(dPosY)));
        end;
        Canvas.Stroke.Thickness := dS(1.6);
        Canvas.Stroke.Color := COLOR_ECG;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
end;

initialization
    RegisterWidget(TPilotVitalsWidget);

end.
