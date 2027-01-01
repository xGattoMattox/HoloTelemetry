//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Nave.Stato
//** Scopo: Widget "Stato della nave" in stile scudi a sagoma: facce dello scudo attorno alla nave,
//**        scafo, nome e costruttore; widget "Scudi e difese" (nave in una cupola, contromisure, armi).
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco vehicle della telemetria (salute,
//** scudi e facce dello scudo, nome e costruttore). Disegno "2D futuristico"
//** (anteprima approvata), nel riquadro di riferimento di Holo.Widget:
//**   - gli scudi come li mostra il gioco: ogni faccia e' un pannello curvo
//**     che fluttua attorno alla nave, al suo posto (la telemetria le manda
//**     nell'ordine del gioco: davanti, dietro, sinistra, destra, sopra,
//**     sotto), e si accorcia verso il centro man mano che si scarica, fino
//**     a sparire; resta solo una traccia sottile del suo posto. Sotto
//**     LOW_LEVEL il pannello passa al colore accento. Una faccia sola e' lo
//**     scudo a "bolla": BUBBLE_PANELS pannelli uguali tutto attorno; due
//**     facce: davanti e dietro; quattro o piu': i quattro quadranti, e
//**     sopra e sotto (se ci sono) come piastre diritte negli angoli a
//**     sinistra. Quando una faccia cala di colpo (piu' di HIT_DROP in un
//**     pacchetto, fuori dal master mode NAV, dove gli scudi si spengono) e'
//**     stata colpita: il pannello lampeggia rosso (HIT_COLOR) per HIT_FLASH
//**     secondi.
//**     Con gli scudi ma senza facce, una bolla con il livello complessivo;
//**     senza scudi un cerchio tratteggiato. Con l'aspetto "Contenuto: 3D"
//**     gli scudi sono un guscio 3D attorno alla nave (PaintShell), con la
//**     stessa vista della nave: le stesse facce diventano zone di un
//**     ellissoide fatto di tasselli, con le calotte sopra e sotto. Il
//**     modello vero (e con lui il guscio) si inclina secondo un assetto
//**     ricavato dai dati di volo (UpdateAttitude: la telemetria non manda
//**     beccheggio e rollio);
//**   - al centro la sagoma della nave vista dall'alto, con le proporzioni
//**     reali, presa da sagome.txt secondo la classe del veicolo
//**     (Holo.Ships); se il file manca o la classe non c'e', una sagoma
//**     generica. La sagoma si riempie dal basso secondo lo scafo, in verde,
//**     giallo o rosso (iShipHullColor). Con l'aspetto "Contenuto: 3D"
//**     (bWidgetContent3D) la nave e' il modello 3D vero visto di tre quarti
//**     se c'e' navi3d.bin (oFindShipModel, oBuildShipModel), altrimenti la
//**     sagoma in rilievo (oBuildShipRelief); in tutti e due i casi lo
//**     scafo ne colora la parte posteriore;
//**   - a destra scudi e scafo in percentuale e una barra per faccia, con il
//**     nome della faccia (al massimo MAX_FACE_ROWS);
//**   - in fondo nome e costruttore e, a destra, l'avviso: COLPITO e la
//**     faccia, se una e' stata colpita negli ultimi HIT_NAME_SECONDS
//**     secondi; altrimenti COLPITO se la spia HIT e' accesa (avviso o
//**     allarme); altrimenti la faccia piu' scarica se e' sotto LOW_LEVEL.
//** Facce, scudi e scafo arrivano come frazioni o percentuali
//** (dNormalizeRatio) e si muovono in modo morbido verso il valore ricevuto.
//** Nella stessa unit il widget "Scudi e difese" (TShipDefenseWidget,
//** derivato da questo, con gli stessi dati e la stessa nave): la nave al
//** centro di una cupola con le facce dello scudo come archi attorno
//** (davanti in alto, dietro in basso, sinistra e destra ai lati, sopra e
//** sotto come pastiglie a destra), a sinistra scafo, scudi complessivi,
//** generatore ed emettitori, a destra decoy e noise, in basso le armi
//** pronte, il preset, il nome della nave e l'avviso.
//***********************************************************************************************************
//***********************************************************************************************************
unit Nave.Stato;

interface

implementation

uses
    System.SysUtils, System.Classes, System.Types, System.UITypes, System.Math, System.Math.Vectors,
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
    /// pannelli degli scudi: spessore, gradi di spazio ai lati di ogni pannello, pannelli della bolla
    PANEL_THICKNESS = 10;
    PANEL_GAP = 5;
    BUBBLE_PANELS = 8;
    /// piastre delle facce sopra e sotto (angoli a sinistra): centro x, lunghezza massima, y
    PLATE_X = 44;
    PLATE_LENGTH = 56;
    PLATE_TOP_Y = 34;
    PLATE_BOTTOM_Y = 250;
    /// colpo: calo minimo in un pacchetto, durata del lampeggio, secondi in cui l'avviso dice la faccia
    HIT_DROP = 0.03;
    HIT_FLASH = 0.6;
    /// colore del lampeggio della faccia colpita (pannello, alone, barra, guscio 3D)
    HIT_COLOR = COLOR_RED;
    HIT_NAME_SECONDS = 3;
    /// vista del rilievo (oBuildShipRelief, inclinato di 28 gradi): camera a 62 gradi sopra l'orizzonte,
    /// altezza del rilievo come frazione del lato corto della sagoma (meta': 0.11)
    RELIEF_VIEW_ELEVATION = 62;
    RELIEF_VIEW_HALF_HEIGHT = 0.11;
    /// assetto ricavato (la telemetria non lo manda): rollio dalla velocita' di virata, beccheggio dalla
    /// traiettoria. Velocita' minima (m/s), campionamento della direzione (ms), filtro della velocita' di
    /// virata (0..1), gradi di rollio per grado al secondo di virata, limiti (gradi), velocita' con cui la
    /// nave segue l'assetto (1/s), ricostruzione dell'immagine al massimo ogni MODEL_REBUILD_MS
    ATT_MIN_SPEED = 5;
    ATT_SAMPLE_MS = 150;
    ATT_TURN_FILTER = 0.5;
    ATT_ROLL_PER_TURN = 1.5;
    ATT_MAX_ROLL = 60;
    ATT_MAX_PITCH = 45;
    ATT_FOLLOW = 4;
    MODEL_REBUILD_MS = 50;
    /// pixel dell'immagine in rilievo per unita' del riquadro di riferimento
    RELIEF_SCALE = 2;
    /// "Scudi e difese": centro e raggio della cupola, raggio e spessore degli archi delle facce, scala
    /// della nave rispetto a "Stato della nave", larghezza degli archi (gradi) con 4+ facce, con 2 facce e
    /// con la bolla, sotto questa frazione una faccia e' rossa
    DOME_X = 176;
    DOME_Y = 138;
    DOME_R = 86;
    DOME_ARC_R = 97;
    DOME_ARC_W = 10;
    DOME_SHIP_SCALE = 0.62;
    DOME_SIDE_SWEEP = 80;
    DOME_PAIR_SWEEP = 160;
    DOME_BUBBLE_SWEEP = 352;
    DEF_CRITICAL = 0.25;
    /// pastiglie delle facce sopra e sotto: sinistra, larghezza, altezza, alto di quella sopra e di quella sotto
    PAD_X = 270;
    PAD_W = 58;
    PAD_H = 22;
    PAD_TOP_Y = 36;
    PAD_BOTTOM_Y = 224;
    /// tacche: scafo (colonna a sinistra), contromisure, armi; contromisure scarse sotto questa frazione
    HULL_CELLS = 14;
    COUNTER_CELLS = 6;
    WEAPON_CELLS = 8;
    LOW_STOCK = 0.25;
    /// fondo dello schermo (riquadri scuri sopra la cupola)
    COLOR_SCREEN = $FF071017;

type
    /// Valori animati del widget.
    TShipValue = (svHull, svShield);

    TShipStatusWidget = class(TTelemetryWidget)
    private
        aFShown: array[TShipValue] of Single;
        aFTarget: array[TShipValue] of Single;
        aFFaces: TArray<Single>;    // facce dello scudo mostrate (animate)
        aFLastFaces: TArray<Single>;    // facce ricevute nel pacchetto precedente (per i colpi)
        aFHitTick: TArray<UInt64>;      // istante (ms) dell'ultimo colpo di ogni faccia, 0 = mai
        iFLastHit: Integer;             // ultima faccia colpita, -1 = nessuna
        oFRelief: TBitmap;          // sagoma in rilievo (Contenuto: 3D), ricostruita quando cambia sFReliefKey
        sFReliefKey: string;        // nave, scafo e colori con cui e' stata costruita oFRelief
        rFReliefRect: TRectF;       // dove va disegnata oFRelief, nel riquadro di riferimento
        rFView: TShipView;          // vista con cui e' disegnata oFRelief (per il guscio degli scudi)
        bFView: Boolean;            // rFView valida
        iFReliefPitch: Integer;     // assetto (gradi) con cui e' stata costruita oFRelief
        iFReliefRoll: Integer;
        iFReliefTick: UInt64;       // istante (ms) dell'ultima costruzione di oFRelief
        dFPitch: Single;            // assetto ricavato mostrato e da raggiungere (gradi)
        dFRoll: Single;
        dFPitchTarget: Single;
        dFRollTarget: Single;
        dFTurnRate: Single;         // velocita' di virata filtrata (gradi al secondo, positiva a destra)
        dFLastHeading: Single;      // direzione e istante dell'ultimo campione
        iFHeadingTick: UInt64;
        function oShipPath(out bAReal: Boolean): TPathData;
        procedure PaintRelief(oAPath: TPathData; bAReal: Boolean; dAOpacity: Single);
        procedure PaintFlatShip(oAPath: TPathData; dAOpacity: Single);
        function sAlertText(out iAColor: TAlphaColor): string;
        function dHitFlash(iAFace: Integer): Single;
        function sFaceName(iAFace: Integer; bAShort: Boolean): string;
        function bFaceArc(iAFace: Integer; out dACenter, dASweep: Single): Boolean;
        procedure PaintPanel(dACenter, dAMaxSweep, dALevel, dAFlash, dAOpacity: Single);
        procedure PaintPlate(dAY, dALevel, dAFlash: Single; const sALabel: string; dAOpacity: Single);
        procedure PaintShields(dAOpacity: Single);
        procedure PaintShell(bAFront: Boolean; dAOpacity: Single);
        procedure UpdateAttitude(const rAVehicle: TTlmVehicle);
    protected
        procedure Animate(dADeltaT: Single; bAAnimate: Boolean); override;
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
        function sStatusText: string; override;
    public
        destructor Destroy; override;
        class function sId: string; override;
        class function sDisplayName: string; override;
        class function iDefaultWidth: Integer; override;
        class function iDefaultHeight: Integer; override;
        class function bHasDataIn(const rAFrame: TTelemetryFrame): Boolean; override;
        class function bNeedsVehicle: Boolean; override;
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
    end;

    /// Widget "Scudi e difese": la nave al centro di una cupola, le facce dello scudo come archi attorno,
    /// scafo e generatori a sinistra, contromisure a destra, armi in basso (stessi dati e stesso disegno
    /// della nave di "Stato della nave").
    TShipDefenseWidget = class(TShipStatusWidget)
    private
        bFWeapons: Boolean;         // armi e contromisure ricevute (solo da pilota)
        iFDecoys: Integer;
        iFNoise: Integer;
        iFMaxDecoys: Integer;       // massimo visto da quando si e' seduti (per le tacche)
        iFMaxNoise: Integer;
        iFReady: Integer;           // armi del preset pronte e armi del preset
        iFInPreset: Integer;
        sFPreset: string;           // numero e nome del preset delle armi
        function dFaceLevel(iAFace: Integer): Single;
        function iLevelColor(dALevel, dAFlash: Single): TAlphaColor;
        procedure PaintDomeArc(iAFace: Integer; dACenter, dAMaxSweep, dAOpacity: Single);
        procedure PaintPad(dAY: Single; iAFace: Integer; const sALabel: string; dAOpacity: Single);
        procedure PaintDome(dAOpacity: Single);
        procedure PaintDomeShip(dAOpacity: Single);
        procedure PaintLeftColumn(dAOpacity: Single);
        procedure PaintCounters(dAOpacity: Single);
        procedure PaintWeaponStrip(dAOpacity: Single);
    protected
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
    public
        class function sId: string; override;
        class function sDisplayName: string; override;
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
//** Scopo: Ricavare dal pacchetto i livelli di scafo e scudi e riconoscere le facce colpite.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: scafo e scudi sono portati a frazioni 0..1
//** (dNormalizeRatio); il numero di facce dello scudo segue quello ricevuto
//** (se cambia, i colpi ricordati si azzerano). Una faccia che cala di piu'
//** di HIT_DROP rispetto al pacchetto precedente e' stata colpita (ma non
//** nel master mode NAV, dove gli scudi calano perche' si spengono): si
//** ricordano l'istante e la faccia. L'assetto ricavato lo aggiorna
//** UpdateAttitude.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    iCount, iFace: Integer;
begin
    inherited;
    if not bHasData then
    begin
        aFTarget[svHull] := 0;
        aFTarget[svShield] := 0;
        aFLastFaces := nil;
        dFPitchTarget := 0;
        dFRollTarget := 0;
        iFHeadingTick := 0;
        Exit;
    end;
    UpdateAttitude(rAFrame.rVehicle);
    aFTarget[svHull] := dNormalizeRatio(rAFrame.rVehicle.dHealth);
    aFTarget[svShield] := dNormalizeRatio(rAFrame.rVehicle.dShieldLevel);
    iCount := Length(rAFrame.rVehicle.aShieldFaces);
    if Length(aFFaces) <> iCount then
    begin
        SetLength(aFFaces, iCount);
        aFLastFaces := nil;
        SetLength(aFHitTick, iCount);
        for iFace := 0 to iCount - 1 do
            aFHitTick[iFace] := 0;
        iFLastHit := -1;
    end;
    // facce colpite: calo improvviso rispetto al pacchetto precedente
    if (Length(aFLastFaces) = iCount) and (rAFrame.rVehicle.eMasterMode <> mmNavigation) then
        for iFace := 0 to iCount - 1 do
            if aFLastFaces[iFace] - dNormalizeRatio(rAFrame.rVehicle.aShieldFaces[iFace]) > HIT_DROP then
            begin
                aFHitTick[iFace] := TThread.GetTickCount64;
                iFLastHit := iFace;
            end;
    SetLength(aFLastFaces, iCount);
    for iFace := 0 to iCount - 1 do
        aFLastFaces[iFace] := dNormalizeRatio(rAFrame.rVehicle.aShieldFaces[iFace]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.UpdateAttitude
//** Parametri di ingresso: rAVehicle: TTlmVehicle
//** Parametri di uscita: nessuno
//** Scopo: Ricavare un assetto plausibile (rollio e beccheggio) dai dati di volo, che non lo contengono.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: la telemetria manda solo direzione, velocita' e velocita'
//** verticale, quindi:
//**   - rollio: dalla velocita' di virata. La direzione si campiona ogni
//**     ATT_SAMPLE_MS millisecondi (differenza per la via piu' breve, diviso
//**     il tempo), filtrata con ATT_TURN_FILTER; virata a destra = ala destra
//**     giu', ATT_ROLL_PER_TURN gradi per grado al secondo, al massimo
//**     ATT_MAX_ROLL;
//**   - beccheggio: l'angolo della traiettoria, arcoseno di velocita'
//**     verticale / velocita', al massimo ATT_MAX_PITCH.
//** Nave atterrata, piu' lenta di ATT_MIN_SPEED o senza strumenti: in piano.
//** E' un'approssimazione: in atmosfera e' plausibile, nello spazio (dove si
//** vola anche di lato) solo indicativa.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.UpdateAttitude(const rAVehicle: TTlmVehicle);
var
    iNow: UInt64;
    dTurn: Single;
begin
    if not (rAVehicle.bHasFlight and rAVehicle.rFlight.bHasInstruments) or rAVehicle.rFlight.bLanded or
        (rAVehicle.rFlight.dSpeed < ATT_MIN_SPEED) then
    begin
        dFPitchTarget := 0;
        dFRollTarget := 0;
        dFTurnRate := 0;
        iFHeadingTick := 0;
        Exit;
    end;
    iNow := TThread.GetTickCount64;
    if iFHeadingTick = 0 then
    begin
        dFLastHeading := rAVehicle.rFlight.dHeading;
        iFHeadingTick := iNow;
    end
    else if iNow - iFHeadingTick >= ATT_SAMPLE_MS then
    begin
        dTurn := rAVehicle.rFlight.dHeading - dFLastHeading;
        while dTurn > 180 do
            dTurn := dTurn - 360;
        while dTurn < -180 do
            dTurn := dTurn + 360;
        dTurn := dTurn / ((iNow - iFHeadingTick) / 1000);
        dFTurnRate := dFTurnRate + (dTurn - dFTurnRate) * ATT_TURN_FILTER;
        dFLastHeading := rAVehicle.rFlight.dHeading;
        iFHeadingTick := iNow;
    end;
    dFRollTarget := EnsureRange(dFTurnRate * ATT_ROLL_PER_TURN, -ATT_MAX_ROLL, ATT_MAX_ROLL);
    dFPitchTarget := EnsureRange(RadToDeg(ArcSin(EnsureRange(rAVehicle.rFlight.dVerticalSpeed /
        rAVehicle.rFlight.dSpeed, -1, 1))), -ATT_MAX_PITCH, ATT_MAX_PITCH);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avvicinare scafo, scudi, facce dello scudo e assetto ricavato ai valori ricevuti.
//** Data Ultima Modifica: 20/12/2026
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
    // assetto ricavato: la nave lo segue con un ritardo morbido
    if bAAnimate then
    begin
        dFPitch := dFPitch + (dFPitchTarget - dFPitch) * Min(1, dADeltaT * ATT_FOLLOW);
        dFRoll := dFRoll + (dFRollTarget - dFRoll) * Min(1, dADeltaT * ATT_FOLLOW);
    end
    else
    begin
        dFPitch := dFPitchTarget;
        dFRoll := dFRollTarget;
    end;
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
//** Nome distruttore: TShipStatusWidget.Destroy
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare l'immagine della sagoma in rilievo.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
destructor TShipStatusWidget.Destroy;
begin
    FreeAndNil(oFRelief);
    inherited;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintFlatShip
//** Parametri di ingresso: oAPath: TPathData; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la sagoma piatta, riempita dal basso secondo lo scafo (Contenuto: piatto).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: velo del colore principale su tutta la sagoma; il
//** riempimento del colore dello scafo e' limitato (IntersectClipRect) alla
//** parte bassa del suo riquadro (GetBounds), alta quanto lo scafo; sopra,
//** il contorno.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintFlatShip(oAPath: TPathData; dAOpacity: Single);
var
    oClip: TCanvasSaveState;
    rBounds: TRectF;
    dFillTop: Single;
begin
    rBounds := oAPath.GetBounds;
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iWithAlpha(rColors.iPrimary, $14);
    Canvas.FillPath(oAPath, dAOpacity);
    dFillTop := rBounds.Bottom - rBounds.Height * EnsureRange(aFShown[svHull], 0, 1);
    oClip := Canvas.SaveState;
    try
        Canvas.IntersectClipRect(RectF(rBounds.Left - 2, dFillTop, rBounds.Right + 2,
            rBounds.Bottom + 2));
        Canvas.Fill.Color := iWithAlpha(iShipHullColor(aFShown[svHull]), $6A);
        Canvas.FillPath(oAPath, dAOpacity);
    finally
        Canvas.RestoreState(oClip);
    end;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Join := TStrokeJoin.Round;
    Canvas.Stroke.Thickness := 1.5;
    Canvas.Stroke.Color := rColors.iPrimary;
    Canvas.DrawPath(oAPath, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintRelief
//** Parametri di ingresso: oAPath: TPathData; bAReal: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la nave in 3D, con luce e ombra, dentro il guscio degli scudi (Contenuto: 3D).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: con un modello in navi3d.bin per la classe del veicolo
//** (oFindShipModel, anche senza sagome.txt) si disegna il modello 3D visto di tre quarti nel
//** riquadro della sagoma (oBuildShipModel); altrimenti la sagoma in
//** rilievo (oBuildShipRelief). L'immagine costa qualche millesimo di
//** secondo, quindi si ricostruisce solo quando cambia la chiave: modello o
//** rilievo, classe della nave (o sagoma generica), scafo a passi di 2%,
//** colore principale e colore dello scafo; oppure, per il modello vero,
//** quando cambia l'assetto ricavato (a gradi interi, dFPitch e dFRoll), ma
//** non piu' spesso di MODEL_REBUILD_MS. A ogni disegno si copia
//** soltanto, scalata, nel suo rettangolo del riquadro di riferimento.
//** Con l'immagine si ricorda la sua vista (rFView: quella del modello, o
//** l'equivalente del rilievo), e attorno alla nave si disegna il guscio 3D
//** degli scudi: la meta' dietro prima dell'immagine, quella davanti dopo
//** (PaintShell).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintRelief(oAPath: TPathData; bAReal: Boolean; dAOpacity: Single);
var
    sKey, sShip: string;
    dHull: Single;
    iHullColor: TAlphaColor;
    oModel: TShipModel;
    rBounds: TRectF;
    dReach: Single;
    iPoint, iPitch, iRoll: Integer;
    iNow: UInt64;
begin
    dHull := EnsureRange(aFShown[svHull], 0, 1);
    iHullColor := iShipHullColor(dHull);
    // il modello 3D non dipende da sagome.txt: basta la classe del veicolo
    oModel := nil;
    if bHasData then
        oModel := oFindShipModel(rFFrame.rVehicle.sClassName);
    if bAReal or (oModel <> nil) then
        sShip := LowerCase(rFFrame.rVehicle.sClassName)
    else
        sShip := '*';
    sKey := Format('%s|%s|%d|%x|%x', [BoolToStr(oModel <> nil, True), sShip, Round(dHull * 50),
        rColors.iPrimary, iHullColor]);
    // assetto: solo il modello vero si inclina; l'immagine si rifa' al massimo ogni MODEL_REBUILD_MS
    iPitch := 0;
    iRoll := 0;
    if oModel <> nil then
    begin
        iPitch := Round(dFPitch);
        iRoll := Round(dFRoll);
    end;
    iNow := TThread.GetTickCount64;
    if (sKey <> sFReliefKey) or (((iPitch <> iFReliefPitch) or (iRoll <> iFReliefRoll)) and
        (iNow - iFReliefTick >= MODEL_REBUILD_MS)) then
    begin
        iFReliefPitch := iPitch;
        iFReliefRoll := iRoll;
        iFReliefTick := iNow;
        FreeAndNil(oFRelief);
        if oModel <> nil then
            oFRelief := oBuildShipModel(oModel, RectF(RING_X - SHIP_HALF_W, RING_Y - SHIP_HALF_H,
                RING_X + SHIP_HALF_W, RING_Y + SHIP_HALF_H), RELIEF_SCALE, rColors.iPrimary, iHullColor, dHull,
                iPitch, iRoll, rFReliefRect, rFView)
        else
        begin
            oFRelief := oBuildShipRelief(oAPath, RELIEF_SCALE, rColors.iPrimary, iHullColor, dHull,
                rFReliefRect);
            // vista equivalente del rilievo: unita' = coordinate di riferimento, centro = centro della sagoma
            rBounds := oAPath.GetBounds;
            rFView := Default(TShipView);
            BuildShipMatrix(0, RELIEF_VIEW_ELEVATION, 0, 0, rFView.aMatrix);
            rFView.rOrigin := rBounds.CenterPoint;
            rFView.dUnit := 1;
            rFView.aHalf[0] := rBounds.Width / 2;
            rFView.aHalf[1] := rBounds.Height / 2;
            rFView.aHalf[2] := RELIEF_VIEW_HALF_HEIGHT * Min(rBounds.Width, rBounds.Height);
            // allargamento perche' l'ellissoide contenga il contorno (il rilievo e' al centro piu' basso)
            dReach := 1;
            if (rFView.aHalf[0] > 0) and (rFView.aHalf[1] > 0) then
                for iPoint := 0 to oAPath.Count - 1 do
                    if oAPath.Points[iPoint].Kind in [TPathPointKind.MoveTo, TPathPointKind.LineTo] then
                        dReach := Max(dReach, Sqrt(Sqr((oAPath.Points[iPoint].Point.X - rFView.rOrigin.X) /
                            rFView.aHalf[0]) + Sqr((oAPath.Points[iPoint].Point.Y - rFView.rOrigin.Y) /
                            rFView.aHalf[1])));
            rFView.dReach := dReach;
        end;
        bFView := (oFRelief <> nil) and (rFView.dUnit > 0);
        sFReliefKey := sKey;
    end;
    // guscio degli scudi: la meta' dietro sotto la nave, quella davanti sopra
    PaintShell(False, dAOpacity);
    if oFRelief <> nil then
        Canvas.DrawBitmap(oFRelief, RectF(0, 0, oFRelief.Width, oFRelief.Height), rFReliefRect, dAOpacity);
    PaintShell(True, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.sAlertText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string; iAColor: TAlphaColor
//** Scopo: Avviso in fondo a destra: nave colpita o faccia dello scudo scarica.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: COLPITO e il nome della faccia (rosso) se una faccia e'
//** stata colpita negli ultimi HIT_NAME_SECONDS secondi; altrimenti
//** COLPITO (rosso) se la spia HIT e' in avviso o allarme; altrimenti la
//** faccia piu' scarica (accento) se e' sotto LOW_LEVEL; altrimenti nessun
//** avviso.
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
    if (iFLastHit >= 0) and (iFLastHit <= High(aFHitTick)) and (aFHitTick[iFLastHit] > 0) and
        (TThread.GetTickCount64 - aFHitTick[iFLastHit] < HIT_NAME_SECONDS * 1000) then
    begin
        iAColor := COLOR_RED;
        Exit(sTrFmt('nave.colpitofaccia', 'COLPITO %s', [sFaceName(iFLastHit, False)]));
    end;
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
        Result := sTrFmt('nave.facciascarica', '%s SCARICA', [sFaceName(iLowest, False)]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.dHitFlash
//** Parametri di ingresso: iAFace: Integer
//** Parametri di uscita: Result: Single
//** Scopo: Intensita' 0..1 del lampeggio della faccia iAFace dopo un colpo.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: 1 subito dopo il colpo, poi cala fino a 0 in HIT_FLASH
//** secondi; 0 se la faccia non e' mai stata colpita.
//***********************************************************************************************************
//***********************************************************************************************************
function TShipStatusWidget.dHitFlash(iAFace: Integer): Single;
begin
    Result := 0;
    if (iAFace < 0) or (iAFace > High(aFHitTick)) or (aFHitTick[iAFace] = 0) then
        Exit;
    Result := Max(0, 1 - (TThread.GetTickCount64 - aFHitTick[iAFace]) / (HIT_FLASH * 1000));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.sFaceName
//** Parametri di ingresso: iAFace: Integer; bAShort: Boolean
//** Parametri di uscita: Result: string
//** Scopo: Nome della faccia iAFace dello scudo, breve (barre) o intero (avvisi).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: con una faccia sola e' la bolla; altrimenti l'ordine e'
//** quello del gioco: davanti, dietro, sinistra, destra, sopra, sotto. Oltre
//** la sesta (non succede) F e il numero.
//***********************************************************************************************************
//***********************************************************************************************************
function TShipStatusWidget.sFaceName(iAFace: Integer; bAShort: Boolean): string;
begin
    if Length(aFFaces) = 1 then
        Exit(sTr('nave.bolla', 'BOLLA'));
    if bAShort then
        case iAFace of
            0:
                Result := sTr('nave.faccia.ant', 'ANT');
            1:
                Result := sTr('nave.faccia.pos', 'POS');
            2:
                Result := sTr('nave.faccia.sx', 'SX');
            3:
                Result := sTr('nave.faccia.dx', 'DX');
            4:
                Result := sTr('nave.faccia.sup', 'SUP');
            5:
                Result := sTr('nave.faccia.inf', 'INF');
        else
            Result := 'F' + IntToStr(iAFace + 1);
        end
    else
        case iAFace of
            0:
                Result := sTr('nave.faccia.anteriore', 'ANTERIORE');
            1:
                Result := sTr('nave.faccia.posteriore', 'POSTERIORE');
            2:
                Result := sTr('nave.faccia.sinistra', 'SINISTRA');
            3:
                Result := sTr('nave.faccia.destra', 'DESTRA');
            4:
                Result := sTr('nave.faccia.superiore', 'SUPERIORE');
            5:
                Result := sTr('nave.faccia.inferiore', 'INFERIORE');
        else
            Result := 'F' + IntToStr(iAFace + 1);
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipStatusWidget.bFaceArc
//** Parametri di ingresso: iAFace: Integer
//** Parametri di uscita: Result: Boolean; dACenter, dASweep: Single
//** Scopo: Settore dell'anello (centro e ampiezza in gradi) della faccia iAFace, se sta sull'anello.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: angoli come in Canvas.DrawArc (0 = destra, in senso
//** orario), con il muso in alto. Due facce: davanti (-90) e dietro (90),
//** mezzo anello ciascuna. Quattro o piu': davanti, dietro, sinistra (180),
//** destra (0), un quarto ciascuna; sopra e sotto non stanno sull'anello
//** (False: sono le piastre degli angoli).
//***********************************************************************************************************
//***********************************************************************************************************
function TShipStatusWidget.bFaceArc(iAFace: Integer; out dACenter, dASweep: Single): Boolean;
const
    QUAD_CENTERS: array[0..3] of Single = (-90, 90, 180, 0);
begin
    Result := False;
    dACenter := 0;
    dASweep := 0;
    if Length(aFFaces) = 2 then
    begin
        if iAFace > 1 then
            Exit;
        dACenter := QUAD_CENTERS[iAFace];
        dASweep := 180;
        Exit(True);
    end;
    if (iAFace < 0) or (iAFace > 3) then
        Exit;
    dACenter := QUAD_CENTERS[iAFace];
    dASweep := 90;
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintPanel
//** Parametri di ingresso: dACenter, dAMaxSweep, dALevel, dAFlash, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il pannello curvo di una faccia dello scudo sull'anello.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: una traccia sottile segna il posto del pannello (ampio
//** dAMaxSweep gradi, centrato su dACenter); il pannello, spesso
//** PANEL_THICKNESS, e' largo dAMaxSweep x dALevel e centrato sullo stesso
//** punto, quindi si accorcia verso il centro scaricandosi e sparisce a
//** zero. Sotto LOW_LEVEL e' del colore accento. Il colpo (dAFlash 0..1)
//** lo porta verso il rosso (HIT_COLOR), lo ingrossa e gli mette attorno un
//** alone rosso.
//** Con l'aspetto 3D il pannello e' a tubo (DrawArc3D).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintPanel(dACenter, dAMaxSweep, dALevel, dAFlash, dAOpacity: Single);
var
    rCenter, rRadius: TPointF;
    dSweep: Single;
    iColor: TAlphaColor;
begin
    rCenter := PointF(RING_X, RING_Y);
    rRadius := PointF(RING_R, RING_R);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Flat;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    // traccia del posto del pannello
    Canvas.Stroke.Thickness := 1.5;
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $38);
    Canvas.DrawArc(rCenter, rRadius, dACenter - dAMaxSweep / 2, dAMaxSweep, dAOpacity);
    // alone del colpo
    if dAFlash > 0 then
    begin
        Canvas.Stroke.Thickness := PANEL_THICKNESS + 12;
        Canvas.Stroke.Color := iWithAlpha(HIT_COLOR, Byte(Round($60 * dAFlash)));
        Canvas.DrawArc(rCenter, rRadius, dACenter - dAMaxSweep / 2, dAMaxSweep, dAOpacity);
    end;
    dSweep := dAMaxSweep * EnsureRange(dALevel, 0, 1);
    if dSweep < 0.5 then
        Exit;
    if dALevel < LOW_LEVEL then
        iColor := rColors.iAccent
    else
        iColor := rColors.iPrimary;
    if dAFlash > 0 then
        iColor := iMixColors(iColor, HIT_COLOR, 0.75 * dAFlash);
    DrawArc3D(rCenter, rRadius, dACenter - dSweep / 2, dSweep, PANEL_THICKNESS + 4 * dAFlash, iColor,
        dAOpacity * (0.6 + 0.4 * EnsureRange(dALevel, 0, 1)));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintPlate
//** Parametri di ingresso: dAY, dALevel, dAFlash: Single; sALabel: string; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la piastra diritta di una faccia sopra o sotto la nave (angoli a sinistra).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: come i pannelli dell'anello ma diritta: traccia lunga
//** PLATE_LENGTH centrata su PLATE_X all'altezza dAY, piastra lunga quanto
//** la carica, nome sopra; colori e lampeggio come in PaintPanel.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintPlate(dAY, dALevel, dAFlash: Single; const sALabel: string;
    dAOpacity: Single);
var
    dHalf: Single;
    iColor: TAlphaColor;
begin
    DrawTextAt(PLATE_X, dAY - 8, sALabel, 9, rColors.iText, TTextAlign.Center, dAOpacity);
    StrokeBox(RectF(PLATE_X - PLATE_LENGTH / 2, dAY - 1, PLATE_X + PLATE_LENGTH / 2, dAY + 7),
        iWithAlpha(rColors.iPrimary, $38), 1, 2, dAOpacity);
    if dAFlash > 0 then
        FillBox(RectF(PLATE_X - PLATE_LENGTH / 2 - 4, dAY - 5, PLATE_X + PLATE_LENGTH / 2 + 4, dAY + 11),
            iWithAlpha(HIT_COLOR, Byte(Round($50 * dAFlash))), 4, dAOpacity);
    dHalf := PLATE_LENGTH / 2 * EnsureRange(dALevel, 0, 1);
    if dHalf < 0.5 then
        Exit;
    if dALevel < LOW_LEVEL then
        iColor := rColors.iAccent
    else
        iColor := rColors.iPrimary;
    if dAFlash > 0 then
        iColor := iMixColors(iColor, HIT_COLOR, 0.75 * dAFlash);
    FillBox(RectF(PLATE_X - dHalf, dAY, PLATE_X + dHalf, dAY + 6), iColor, 2,
        dAOpacity * (0.6 + 0.4 * EnsureRange(dALevel, 0, 1)));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintShields
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare gli scudi attorno alla nave come li mostra il gioco (pannelli fluttuanti).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit.
//**   - senza dati o senza scudi: cerchio tratteggiato;
//**   - una faccia (o nessuna, con il livello complessivo): bolla,
//**     BUBBLE_PANELS pannelli uguali tutto attorno, ognuno nel suo settore
//**     meno PANEL_GAP gradi per lato;
//**   - piu' facce: ogni faccia nel suo settore (bFaceArc), meno PANEL_GAP
//**     gradi per lato; sopra e sotto come piastre (PaintPlate).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintShields(dAOpacity: Single);
var
    iFace, iPanel: Integer;
    dCenter, dSweep, dLevel, dFlash: Single;
begin
    if not (bHasData and rFFrame.rVehicle.bHasShields) then
    begin
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Color := rColors.iDim;
        Canvas.Stroke.Thickness := 2;
        Canvas.Stroke.Dash := TStrokeDash.Dash;
        Canvas.DrawEllipse(RectF(RING_X - RING_R, RING_Y - RING_R, RING_X + RING_R, RING_Y + RING_R),
            dAOpacity);
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Exit;
    end;
    if Length(aFFaces) <= 1 then
    begin
        // bolla: una faccia sola, oppure il livello complessivo se le facce non arrivano
        if Length(aFFaces) = 1 then
        begin
            dLevel := aFFaces[0];
            dFlash := dHitFlash(0);
        end
        else
        begin
            dLevel := aFShown[svShield];
            dFlash := 0;
        end;
        for iPanel := 0 to BUBBLE_PANELS - 1 do
            PaintPanel(-90 + iPanel * 360 / BUBBLE_PANELS, 360 / BUBBLE_PANELS - 2 * PANEL_GAP, dLevel, dFlash,
                dAOpacity);
        Exit;
    end;
    for iFace := 0 to High(aFFaces) do
    begin
        dLevel := aFFaces[iFace];
        dFlash := dHitFlash(iFace);
        if bFaceArc(iFace, dCenter, dSweep) then
            PaintPanel(dCenter, dSweep - 2 * PANEL_GAP, dLevel, dFlash, dAOpacity)
        else if iFace = 4 then
            PaintPlate(PLATE_TOP_Y, dLevel, dFlash, sFaceName(iFace, True), dAOpacity)
        else if iFace = 5 then
            PaintPlate(PLATE_BOTTOM_Y, dLevel, dFlash, sFaceName(iFace, True), dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintShell
//** Parametri di ingresso: bAFront: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il guscio 3D degli scudi attorno alla nave in 3D: la meta' dietro o quella davanti.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: il guscio e' un ellissoide attorno al modello (rFView,
//** la stessa vista della nave, assetto compreso: il guscio si inclina con
//** la nave): quello con le proporzioni del riquadro
//** del modello (altezza almeno SHIP_SHELL_MIN_HEIGHT della meta' piu'
//** lunga, perche' le navi sono piatte) allargato di rFView.dReach, cosi'
//** contiene tutta la nave, piu' SHELL_GROW e SHELL_PAD; diviso in tasselli di
//** SHELL_STEP gradi in longitudine (dal muso, verso destra) e latitudine.
//**   - faccia di un tassello (dal suo centro): una faccia = bolla; due =
//**     davanti / dietro (meta' ciascuna); quattro o piu' = i quadranti
//**     (davanti, destra, dietro, sinistra); con sei facce, sopra e sotto
//**     sono le calotte oltre i 45 gradi di latitudine;
//**   - il pannello di una faccia si restringe verso il centro della faccia
//**     come quello 2D: ogni tassello ha una distanza dal centro della
//**     faccia normalizzata 0..1 (la piu' grande fra longitudine e
//**     latitudine; la distanza dal polo per le calotte) e resta acceso
//**     finche' la carica la supera, rimpicciolendosi sul bordo per un
//**     passaggio morbido. Nella bolla tutti i tasselli si rimpiccioliscono
//**     insieme secondo la carica;
//**   - ogni tassello ha una traccia appena visibile (la forma del guscio),
//**     che nel colpo si arrossa per tutta la zona della faccia, e, se
//**     acceso, il pannello con uno spazio fra i tasselli
//**     (SHELL_TILE); il colore e' quello della faccia (accento sotto
//**     LOW_LEVEL, verso il rosso nel lampeggio del colpo), schiarito dalla
//**     luce come la nave e piu' opaco verso il bordo del guscio (dove lo si
//**     guarda di taglio), con il contorno chiaro sulla meta' davanti;
//**   - bAFront = False: i tasselli rivolti dall'altra parte (dietro la
//**     nave, da disegnare prima della nave), piu' tenui; True: quelli rivolti
//**     verso la camera (davanti, dopo la nave, trasparenti). In ciascuna
//**     meta' si va dal piu' lontano al piu' vicino.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintShell(bAFront: Boolean; dAOpacity: Single);
const
    SHELL_STEP = 15;            // gradi di un tassello
    SHELL_GROW = 1.06;          // guscio rispetto all'ellissoide che contiene la nave
    SHELL_PAD = 0.04;           // margine aggiunto, frazione della meta' piu' lunga
    SHELL_TILE = 0.86;          // lato del pannello rispetto al tassello
    SHELL_EDGE = 0.30;          // ampiezza (normalizzata) del bordo morbido di un pannello
    SHELL_LIGHT_X = -0.55;      // luce, come quella della nave
    SHELL_LIGHT_Y = 0.60;
    SHELL_LIGHT_Z = 0.60;
var
    aOrder: TArray<Integer>;
    aDepth: TArray<Single>;
    aCorners: array[0..3] of TPointF;
    aPoly: TPolygon;
    rCenter: TPointF;
    iColumns, iRows, iTiles, iTile, iColumn, iRow, iFace, iCount, iK, iJ, iTemp: Integer;
    dA, dB, dC, dLong, dPhi, dTheta, dLevel, dFlash, dDist, dScale, dNX, dNY, dNZ, dVX, dVY, dVZ, dLen,
        dLight, dFresnel, dDepth, dTemp: Single;
    aM: TShipMatrix;
    iColor, iBase: TAlphaColor;
    bCaps: Boolean;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Project
    //** Parametri di ingresso: dAPhi, dATheta: Single
    //** Parametri di uscita: rAPoint: TPointF; dADepth: Single
    //** Scopo: Punto del guscio a longitudine dAPhi e latitudine dATheta (gradi) sullo schermo.
    //** Data Ultima Modifica: 20/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Project(dAPhi, dATheta: Single; out rAPoint: TPointF; out dADepth: Single);
    var
        dX, dY, dZ: Single;
    begin
        dX := dA * Cos(DegToRad(dATheta)) * Sin(DegToRad(dAPhi));
        dY := dB * Cos(DegToRad(dATheta)) * Cos(DegToRad(dAPhi));
        dZ := dC * Sin(DegToRad(dATheta));
        rAPoint := PointF(rFView.rOrigin.X + (aM[0] * dX + aM[1] * dY + aM[2] * dZ) * rFView.dUnit,
            rFView.rOrigin.Y - (aM[3] * dX + aM[4] * dY + aM[5] * dZ) * rFView.dUnit);
        dADepth := aM[6] * dX + aM[7] * dY + aM[8] * dZ;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: dWrap
    //** Parametri di ingresso: dAAngle: Single
    //** Parametri di uscita: Result: Single
    //** Scopo: Angolo in gradi riportato fra -180 e 180.
    //** Data Ultima Modifica: 20/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function dWrap(dAAngle: Single): Single;
    begin
        Result := dAAngle;
        while Result > 180 do
            Result := Result - 360;
        while Result < -180 do
            Result := Result + 360;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: iTileFace
    //** Parametri di ingresso: dAPhi, dATheta: Single
    //** Parametri di uscita: Result: Integer; dADist: Single
    //** Scopo: Faccia del tassello con centro (dAPhi, dATheta) e sua distanza normalizzata dal centro faccia.
    //** Data Ultima Modifica: 20/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function iTileFace(dAPhi, dATheta: Single; out dADist: Single): Integer;
    var
        dCenterPhi, dHalf, dVert: Single;
    begin
        dADist := 0;
        if iCount <= 1 then
            Exit(0);
        // calotte sopra e sotto, con sei facce
        if bCaps and (dATheta >= 45) then
        begin
            dADist := (90 - dATheta) / 45;
            Exit(4);
        end;
        if bCaps and (dATheta <= -45) then
        begin
            dADist := (90 + dATheta) / 45;
            Exit(5);
        end;
        if iCount = 2 then
        begin
            dHalf := 90;
            if Abs(dWrap(dAPhi)) < 90 then
            begin
                Result := 0;
                dCenterPhi := 0;
            end
            else
            begin
                Result := 1;
                dCenterPhi := 180;
            end;
        end
        else
        begin
            dHalf := 45;
            dCenterPhi := Round(dAPhi / 90) * 90;
            case Round(dAPhi / 90) mod 4 of
                0:
                    Result := 0;
                1:
                    Result := 3;
                2:
                    Result := 1;
            else
                Result := 2;
            end;
        end;
        if bCaps then
            dVert := Abs(dATheta) / 45
        else
            dVert := Abs(dATheta) / 90;
        dADist := Max(Abs(dWrap(dAPhi - dCenterPhi)) / dHalf, dVert);
    end;

begin
    if not (bFView and bHasData and rFFrame.rVehicle.bHasShields) then
        Exit;
    iCount := Length(aFFaces);
    bCaps := iCount >= 6;
    // assi del guscio (metri): l'ellissoide che contiene la nave (rFView.dReach), un po' piu' grande
    dLong := Max(rFView.aHalf[0], rFView.aHalf[1]);
    dA := rFView.aHalf[0] * rFView.dReach * SHELL_GROW + dLong * SHELL_PAD;
    dB := rFView.aHalf[1] * rFView.dReach * SHELL_GROW + dLong * SHELL_PAD;
    dC := Max(rFView.aHalf[2], SHIP_SHELL_MIN_HEIGHT * dLong) * rFView.dReach * SHELL_GROW + dLong * SHELL_PAD;
    if (dA <= 0) or (dB <= 0) or (dC <= 0) then
        Exit;
    aM := rFView.aMatrix;
    dLen := Sqrt(Sqr(SHELL_LIGHT_X) + Sqr(SHELL_LIGHT_Y) + Sqr(SHELL_LIGHT_Z));
    iColumns := 360 div SHELL_STEP;
    iRows := 180 div SHELL_STEP;
    iTiles := iColumns * iRows;

    // tasselli della meta' richiesta, dal piu' lontano al piu' vicino
    SetLength(aOrder, 0);
    SetLength(aDepth, iTiles);
    for iTile := 0 to iTiles - 1 do
    begin
        iColumn := iTile mod iColumns;
        iRow := iTile div iColumns;
        dPhi := iColumn * SHELL_STEP + SHELL_STEP / 2;
        dTheta := -90 + iRow * SHELL_STEP + SHELL_STEP / 2;
        // normale dell'ellissoide nel centro del tassello, nello spazio della vista
        dNX := Cos(DegToRad(dTheta)) * Sin(DegToRad(dPhi)) / dA;
        dNY := Cos(DegToRad(dTheta)) * Cos(DegToRad(dPhi)) / dB;
        dNZ := Sin(DegToRad(dTheta)) / dC;
        dVZ := aM[6] * dNX + aM[7] * dNY + aM[8] * dNZ;
        if (dVZ > 0) <> bAFront then
            Continue;
        Project(dPhi, dTheta, rCenter, aDepth[iTile]);
        aOrder := aOrder + [iTile];
    end;
    for iK := 1 to High(aOrder) do
    begin
        iTemp := aOrder[iK];
        dTemp := aDepth[iTemp];
        iJ := iK - 1;
        while (iJ >= 0) and (aDepth[aOrder[iJ]] > dTemp) do
        begin
            aOrder[iJ + 1] := aOrder[iJ];
            Dec(iJ);
        end;
        aOrder[iJ + 1] := iTemp;
    end;

    SetLength(aPoly, 4);
    for iTile in aOrder do
    begin
        iColumn := iTile mod iColumns;
        iRow := iTile div iColumns;
        dPhi := iColumn * SHELL_STEP + SHELL_STEP / 2;
        dTheta := -90 + iRow * SHELL_STEP + SHELL_STEP / 2;
        iFace := iTileFace(dPhi, dTheta, dDist);
        // carica e colpo della faccia (bolla senza facce: livello complessivo)
        if iCount = 0 then
        begin
            dLevel := aFShown[svShield];
            dFlash := 0;
        end
        else if iFace <= High(aFFaces) then
        begin
            dLevel := EnsureRange(aFFaces[iFace], 0, 1);
            dFlash := dHitFlash(iFace);
        end
        else
            Continue;
        if iCount <= 1 then
            dScale := dLevel
        else
            dScale := EnsureRange((dLevel - dDist) / SHELL_EDGE + 0.5, 0, 1);
        // luce e bordo del guscio
        dNX := Cos(DegToRad(dTheta)) * Sin(DegToRad(dPhi)) / dA;
        dNY := Cos(DegToRad(dTheta)) * Cos(DegToRad(dPhi)) / dB;
        dNZ := Sin(DegToRad(dTheta)) / dC;
        dVX := aM[0] * dNX + aM[1] * dNY + aM[2] * dNZ;
        dVY := aM[3] * dNX + aM[4] * dNY + aM[5] * dNZ;
        dVZ := aM[6] * dNX + aM[7] * dNY + aM[8] * dNZ;
        dTemp := Sqrt(dVX * dVX + dVY * dVY + dVZ * dVZ);
        if dTemp < 1E-9 then
            Continue;
        dVX := dVX / dTemp;
        dVY := dVY / dTemp;
        dVZ := dVZ / dTemp;
        if dVZ < 0 then
        begin
            dVX := -dVX;
            dVY := -dVY;
            dVZ := -dVZ;
        end;
        dLight := 0.55 + 0.45 * Max(0, (dVX * SHELL_LIGHT_X + dVY * SHELL_LIGHT_Y + dVZ * SHELL_LIGHT_Z) /
            dLen);
        dFresnel := 1 + 1.3 * (1 - dVZ);
        // angoli del tassello sullo schermo e centro
        Project(iColumn * SHELL_STEP, -90 + iRow * SHELL_STEP, aCorners[0], dDepth);
        Project((iColumn + 1) * SHELL_STEP, -90 + iRow * SHELL_STEP, aCorners[1], dDepth);
        Project((iColumn + 1) * SHELL_STEP, -90 + (iRow + 1) * SHELL_STEP, aCorners[2], dDepth);
        Project(iColumn * SHELL_STEP, -90 + (iRow + 1) * SHELL_STEP, aCorners[3], dDepth);
        Project(dPhi, dTheta, rCenter, dDepth);
        // traccia del guscio
        for iK := 0 to 3 do
            aPoly[iK] := rCenter + (aCorners[iK] - rCenter) * SHELL_TILE;
        // (nel colpo tutta la zona della faccia si arrossa, anche dove il pannello non c'e')
        Canvas.Fill.Kind := TBrushKind.Solid;
        iColor := iMixColors(rColors.iPrimary, HIT_COLOR, dFlash);
        if bAFront then
            Canvas.Fill.Color := iWithAlpha(iColor, Byte(Round(Min(255, ($0C + $40 * dFlash) * dFresnel))))
        else
            Canvas.Fill.Color := iWithAlpha(iColor, Byte(Round(Min(255, ($08 + $30 * dFlash) * dFresnel))));
        Canvas.FillPolygon(aPoly, dAOpacity);
        if dScale < 0.03 then
            Continue;
        // pannello acceso
        if dLevel < LOW_LEVEL then
            iBase := rColors.iAccent
        else
            iBase := rColors.iPrimary;
        if dFlash > 0 then
            iBase := iMixColors(iBase, HIT_COLOR, 0.8 * dFlash);
        iColor := iMixColors(iMixColors(iBase, TAlphaColors.Black, 1 - dLight), COLOR_WHITE, 0.15 * dLight);
        for iK := 0 to 3 do
            aPoly[iK] := rCenter + (aCorners[iK] - rCenter) * (SHELL_TILE * dScale);
        if bAFront then
            Canvas.Fill.Color := iWithAlpha(iColor, Byte(Round(Min(255, ($46 + $70 * dFlash) * dFresnel))))
        else
            Canvas.Fill.Color := iWithAlpha(iColor, Byte(Round(Min(255, ($26 + $50 * dFlash) * dFresnel))));
        Canvas.FillPolygon(aPoly, dAOpacity);
        if bAFront then
        begin
            Canvas.Stroke.Kind := TBrushKind.Solid;
            Canvas.Stroke.Dash := TStrokeDash.Solid;
            Canvas.Stroke.Thickness := 0.7;
            Canvas.Stroke.Color := iWithAlpha(iMixColors(iBase, COLOR_WHITE, 0.4),
                Byte(Round(Min(255, ($50 + $80 * dFlash) * dFresnel))));
            Canvas.DrawPolygon(aPoly, dAOpacity);
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipStatusWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare facce dello scudo, sagoma, percentuali, barre delle facce e avvisi.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. Gli scudi li disegna
//** PaintShields (2D) oppure, in 3D con gli scudi, PaintShell dentro
//** PaintRelief. Il riempimento della sagoma e' limitato
//** (IntersectClipRect) alla parte bassa del suo riquadro (GetBounds), alta
//** quanto lo scafo. La linea
//** tratteggiata di mezzeria c'e' solo sulla sagoma generica.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipStatusWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    oPath: TPathData;
    iFace, iRows: Integer;
    dLevel, dPosY: Single;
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
        // facce dello scudo attorno alla nave: pannelli fluttuanti (in 3D, con gli scudi, il guscio di
        // PaintRelief)
        if not (bWidgetContent3D and bData and rVehicle.bHasShields) then
            PaintShields(dAOpacity);

        // sagoma della nave, riempita dal basso secondo lo scafo
        oPath := oShipPath(bReal);
        try
            if bWidgetContent3D then
                PaintRelief(oPath, bReal, dAOpacity)
            else
                PaintFlatShip(oPath, dAOpacity);
        finally
            oPath.Free;
        end;
        if not bReal and not bWidgetContent3D then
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
            if dHitFlash(iFace) > 0 then
                iColor := iMixColors(iColor, HIT_COLOR, 0.75 * dHitFlash(iFace));
            // a destra dell'anello (che arriva a RING_X + RING_R + meta' spessore)
            // nomi brevi a 9 punti; quelli piu' lunghi (BOLLA) a 8, per non toccare la barra
            sValue := sFaceName(iFace, True);
            if Length(sValue) > 3 then
                DrawTextAt(272, dPosY + 4, sValue, 8, rColors.iText, TTextAlign.Leading, dAOpacity)
            else
                DrawTextAt(272, dPosY + 4, sValue, 9, rColors.iText, TTextAlign.Leading, dAOpacity);
            DrawLevelBar(RectF(300, dPosY - 5, 344, dPosY + 2), dLevel, iColor, dAOpacity);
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

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDefenseWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDefenseWidget.sId: string;
begin
    Result := 'nave.difese';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDefenseWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TShipDefenseWidget.sDisplayName: string;
begin
    Result := sTr('widget.nave.difese', 'Scudi e difese');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto, oltre a scudi e scafo, armi e contromisure.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: scudi, scafo, facce colpite e assetto come in "Stato
//** della nave" (inherited). Armi e contromisure arrivano solo da pilota
//** (bHasWeapons): decoy e noise, il massimo visto finora di ciascuno
//** (azzerato quando i dati della nave spariscono, cioe' scendendo), le
//** armi del preset e quante sono pronte, numero e nome del preset.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    iWeapon: Integer;
begin
    inherited;
    if not bHasData then
    begin
        iFMaxDecoys := 0;
        iFMaxNoise := 0;
    end;
    bFWeapons := bHasData and rAFrame.bHasWeapons;
    if not bFWeapons then
        Exit;
    iFDecoys := rAFrame.rWeapons.iDecoys;
    iFNoise := rAFrame.rWeapons.iNoise;
    iFMaxDecoys := Max(iFMaxDecoys, iFDecoys);
    iFMaxNoise := Max(iFMaxNoise, iFNoise);
    iFReady := 0;
    iFInPreset := 0;
    for iWeapon := 0 to High(rAFrame.rWeapons.aWeapons) do
        if rAFrame.rWeapons.aWeapons[iWeapon].bInPreset then
        begin
            Inc(iFInPreset);
            if rAFrame.rWeapons.aWeapons[iWeapon].bReady then
                Inc(iFReady);
        end;
    sFPreset := sTrFmt('armi.preset.stato', 'PRESET %d', [rAFrame.rWeapons.iPresetIndex + 1]);
    if rAFrame.rWeapons.sPresetName <> '' then
        sFPreset := sFPreset + ' ' + #$00B7 + ' ' + UpperCase(rAFrame.rWeapons.sPresetName);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDefenseWidget.dFaceLevel
//** Parametri di ingresso: iAFace: Integer
//** Parametri di uscita: Result: Single
//** Scopo: Livello mostrato (0..1) di una faccia dello scudo; con -1 il livello complessivo.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDefenseWidget.dFaceLevel(iAFace: Integer): Single;
begin
    if (iAFace >= 0) and (iAFace <= High(aFFaces)) then
        Result := EnsureRange(aFFaces[iAFace], 0, 1)
    else
        Result := EnsureRange(aFShown[svShield], 0, 1);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TShipDefenseWidget.iLevelColor
//** Parametri di ingresso: dALevel, dAFlash: Single
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore di una faccia: principale, accento sotto LOW_LEVEL, rosso sotto DEF_CRITICAL.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: il colpo (dAFlash 0..1) lo porta verso il rosso
//** (HIT_COLOR), come in "Stato della nave".
//***********************************************************************************************************
//***********************************************************************************************************
function TShipDefenseWidget.iLevelColor(dALevel, dAFlash: Single): TAlphaColor;
begin
    if dALevel < DEF_CRITICAL then
        Result := COLOR_RED
    else if dALevel < LOW_LEVEL then
        Result := rColors.iAccent
    else
        Result := rColors.iPrimary;
    if dAFlash > 0 then
        Result := iMixColors(Result, HIT_COLOR, 0.75 * dAFlash);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintDomeArc
//** Parametri di ingresso: iAFace: Integer; dACenter, dAMaxSweep, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una faccia dello scudo come arco attorno alla cupola.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: traccia larga dAMaxSweep gradi centrata su dACenter
//** (0 = destra, 90 = sotto), poi l'arco carico, centrato sullo stesso
//** punto e largo dAMaxSweep x livello: si accorcia scaricandosi. Il colpo
//** gli mette attorno un alone rosso e lo ingrossa. Arco a tubo con
//** l'aspetto 3D (DrawArc3D). iAFace = -1: livello complessivo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintDomeArc(iAFace: Integer; dACenter, dAMaxSweep, dAOpacity: Single);
var
    rCenter, rRadius: TPointF;
    dLevel, dFlash, dSweep: Single;
begin
    rCenter := PointF(DOME_X, DOME_Y);
    rRadius := PointF(DOME_ARC_R, DOME_ARC_R);
    dLevel := dFaceLevel(iAFace);
    dFlash := dHitFlash(iAFace);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Flat;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := DOME_ARC_W;
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $1F);
    Canvas.DrawArc(rCenter, rRadius, dACenter - dAMaxSweep / 2, dAMaxSweep, dAOpacity);
    if dFlash > 0 then
    begin
        Canvas.Stroke.Thickness := DOME_ARC_W + 12;
        Canvas.Stroke.Color := iWithAlpha(HIT_COLOR, Byte(Round($60 * dFlash)));
        Canvas.DrawArc(rCenter, rRadius, dACenter - dAMaxSweep / 2, dAMaxSweep, dAOpacity);
    end;
    dSweep := dAMaxSweep * dLevel;
    if dSweep < 0.5 then
        Exit;
    DrawArc3D(rCenter, rRadius, dACenter - dSweep / 2, dSweep, DOME_ARC_W + 4 * dFlash,
        iLevelColor(dLevel, dFlash), dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintPad
//** Parametri di ingresso: dAY: Single; iAFace: Integer; sALabel: string; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la pastiglia di una faccia sopra o sotto la nave (a destra della cupola).
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: riquadro scuro con il bordo del colore della faccia,
//** nome, percentuale e una barretta del livello; il colpo lo tinge di
//** rosso.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintPad(dAY: Single; iAFace: Integer; const sALabel: string;
    dAOpacity: Single);
var
    rBox: TRectF;
    dLevel, dFlash: Single;
    iColor: TAlphaColor;
begin
    rBox := RectF(PAD_X, dAY, PAD_X + PAD_W, dAY + PAD_H);
    dLevel := dFaceLevel(iAFace);
    dFlash := dHitFlash(iAFace);
    iColor := iLevelColor(dLevel, dFlash);
    FillBoxFlat(rBox, iWithAlpha(COLOR_SCREEN, $E6), 4, dAOpacity);
    if dFlash > 0 then
        FillBox(rBox, iWithAlpha(HIT_COLOR, Byte(Round($50 * dFlash))), 4, dAOpacity);
    StrokeBox(rBox, iColor, 1.2, 4, dAOpacity);
    DrawTextAt(rBox.Left + 6, rBox.Top + 9, sALabel, 7, rColors.iText, TTextAlign.Leading, dAOpacity);
    DrawTextAt(rBox.Right - 6, rBox.Top + 18, Format('%.0f%%', [dLevel * 100]), 11, iColor,
        TTextAlign.Trailing, dAOpacity, True);
    DrawLevelBar(RectF(rBox.Left + 6, rBox.Top + 13, rBox.Left + 30, rBox.Top + 17), dLevel, iColor,
        dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintDomeShip
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la nave di "Stato della nave" rimpicciolita al centro della cupola.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: la nave di "Stato della nave" e' disegnata attorno al
//** centro dell'anello (RING_X, RING_Y): qui la si sposta al centro della
//** cupola e la si scala di DOME_SHIP_SCALE con la matrice del canvas, poi
//** si usano gli stessi disegni: sagoma riempita secondo lo scafo
//** (PaintFlatShip) o, con l'aspetto 3D, il modello vero o il rilievo con il
//** guscio degli scudi (PaintRelief).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintDomeShip(dAOpacity: Single);
var
    oSave: TCanvasSaveState;
    oPath: TPathData;
    bReal: Boolean;
begin
    oSave := Canvas.SaveState;
    try
        Canvas.SetMatrix(TMatrix.CreateTranslation(-RING_X, -RING_Y) *
            TMatrix.CreateScaling(DOME_SHIP_SCALE, DOME_SHIP_SCALE) *
            TMatrix.CreateTranslation(DOME_X, DOME_Y) * Canvas.Matrix);
        oPath := oShipPath(bReal);
        try
            if bWidgetContent3D then
                PaintRelief(oPath, bReal, dAOpacity)
            else
                PaintFlatShip(oPath, dAOpacity);
        finally
            oPath.Free;
        end;
    finally
        Canvas.RestoreState(oSave);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintDome
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la cupola con la nave, le facce dello scudo e le loro percentuali.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: cupola con due cerchi interni e le tacche ogni 15 gradi
//** (con l'aspetto 3D una sfera con i paralleli); al centro la nave
//** (PaintDomeShip). Le facce, nell'ordine del gioco (davanti, dietro,
//** sinistra, destra, sopra, sotto):
//**   - quattro o piu': davanti in alto, dietro in basso, sinistra e destra
//**     ai lati, archi di DOME_SIDE_SWEEP gradi con la percentuale dentro la
//**     cupola; sopra e sotto come pastiglie a destra (PaintPad);
//**   - due: davanti e dietro, archi di DOME_PAIR_SWEEP gradi;
//**   - una (bolla) o nessuna con il livello complessivo: un arco unico
//**     tutto attorno;
//**   - senza scudi o senza dati: cerchio tratteggiato.
//** Quando una faccia e' stata colpita da poco la cupola si tinge di rosso
//** per un attimo (il lampeggio piu' forte fra le facce).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintDome(dAOpacity: Single);
var
    iFace, iCount, iTick: Integer;
    dFlash, dAngle, dInner: Single;
    bShields: Boolean;
    rDome: TRectF;
begin
    rDome := RectF(DOME_X - DOME_R, DOME_Y - DOME_R, DOME_X + DOME_R, DOME_Y + DOME_R);
    if b3D then
    begin
        DrawSphere3D(DOME_X, DOME_Y, DOME_R, iWithAlpha(rColors.iPrimary, $26), dAOpacity);
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $1A);
        for iTick := 1 to 3 do
            Canvas.DrawEllipse(RectF(DOME_X - DOME_R, DOME_Y - DOME_R * iTick / 4, DOME_X + DOME_R,
                DOME_Y + DOME_R * iTick / 4), dAOpacity);
    end
    else
        FillEllipseFlat(rDome, iWithAlpha(rColors.iPrimary, $14), dAOpacity);
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Thickness := 1;
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $59);
    Canvas.DrawEllipse(rDome, dAOpacity);
    Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $1A);
    Canvas.DrawEllipse(RectF(DOME_X - 30, DOME_Y - 30, DOME_X + 30, DOME_Y + 30), dAOpacity);
    Canvas.DrawEllipse(RectF(DOME_X - 55, DOME_Y - 55, DOME_X + 55, DOME_Y + 55), dAOpacity);
    for iTick := 0 to 23 do
    begin
        dAngle := DegToRad(iTick * 15);
        if iTick mod 3 = 0 then
            dInner := DOME_R - 10
        else
            dInner := DOME_R - 5;
        DrawSegment(DOME_X + DOME_R * Cos(dAngle), DOME_Y + DOME_R * Sin(dAngle), DOME_X + dInner * Cos(dAngle),
            DOME_Y + dInner * Sin(dAngle), iWithAlpha(rColors.iPrimary, $59), 1, dAOpacity);
    end;

    PaintDomeShip(dAOpacity);

    bShields := bHasData and rFFrame.rVehicle.bHasShields;
    iCount := Length(aFFaces);
    // colpo: la cupola si tinge di rosso
    dFlash := 0;
    for iFace := 0 to iCount - 1 do
        dFlash := Max(dFlash, dHitFlash(iFace));
    if bShields and (dFlash > 0) then
        FillEllipseFlat(rDome, iWithAlpha(HIT_COLOR, Byte(Round($40 * dFlash))), dAOpacity);

    if not bShields then
    begin
        Canvas.Stroke.Dash := TStrokeDash.Dash;
        Canvas.Stroke.Thickness := 1.5;
        Canvas.Stroke.Color := iWithAlpha(rColors.iPrimary, $66);
        Canvas.DrawEllipse(RectF(DOME_X - DOME_ARC_R, DOME_Y - DOME_ARC_R, DOME_X + DOME_ARC_R,
            DOME_Y + DOME_ARC_R), dAOpacity);
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Exit;
    end;
    if iCount >= 4 then
    begin
        PaintDomeArc(0, -90, DOME_SIDE_SWEEP, dAOpacity);
        PaintDomeArc(1, 90, DOME_SIDE_SWEEP, dAOpacity);
        PaintDomeArc(2, 180, DOME_SIDE_SWEEP, dAOpacity);
        PaintDomeArc(3, 0, DOME_SIDE_SWEEP, dAOpacity);
        DrawTextAt(DOME_X, DOME_Y - DOME_R + 24, Format('%.0f%%', [dFaceLevel(0) * 100]), 11,
            iLevelColor(dFaceLevel(0), 0), TTextAlign.Center, dAOpacity, True);
        DrawTextAt(DOME_X, DOME_Y + DOME_R - 16, Format('%.0f%%', [dFaceLevel(1) * 100]), 11,
            iLevelColor(dFaceLevel(1), 0), TTextAlign.Center, dAOpacity, True);
        DrawTextAt(DOME_X - DOME_R + 16, DOME_Y + 4, Format('%.0f%%', [dFaceLevel(2) * 100]), 11,
            iLevelColor(dFaceLevel(2), 0), TTextAlign.Leading, dAOpacity, True);
        DrawTextAt(DOME_X + DOME_R - 16, DOME_Y + 4, Format('%.0f%%', [dFaceLevel(3) * 100]), 11,
            iLevelColor(dFaceLevel(3), 0), TTextAlign.Trailing, dAOpacity, True);
        if iCount >= 5 then
            PaintPad(PAD_TOP_Y, 4, sTr('difese.dorso', 'DORSO'), dAOpacity);
        if iCount >= 6 then
            PaintPad(PAD_BOTTOM_Y, 5, sTr('difese.ventre', 'VENTRE'), dAOpacity);
    end
    else if iCount >= 2 then
    begin
        PaintDomeArc(0, -90, DOME_PAIR_SWEEP, dAOpacity);
        PaintDomeArc(1, 90, DOME_PAIR_SWEEP, dAOpacity);
        DrawTextAt(DOME_X, DOME_Y - DOME_R + 24, Format('%.0f%%', [dFaceLevel(0) * 100]), 11,
            iLevelColor(dFaceLevel(0), 0), TTextAlign.Center, dAOpacity, True);
        DrawTextAt(DOME_X, DOME_Y + DOME_R - 16, Format('%.0f%%', [dFaceLevel(1) * 100]), 11,
            iLevelColor(dFaceLevel(1), 0), TTextAlign.Center, dAOpacity, True);
    end
    else
    begin
        if iCount = 1 then
            iFace := 0
        else
            iFace := -1;
        PaintDomeArc(iFace, -90, DOME_BUBBLE_SWEEP, dAOpacity);
        DrawTextAt(DOME_X, DOME_Y - DOME_R + 24, Format('%.0f%%', [dFaceLevel(iFace) * 100]), 11,
            iLevelColor(dFaceLevel(iFace), 0), TTextAlign.Center, dAOpacity, True);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintLeftColumn
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare a sinistra scafo, scudi complessivi, generatore ed emettitori.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: in alto lo scafo in percentuale; sotto una colonna di
//** HULL_CELLS tacche accese dal basso secondo lo scafo, nel colore dello
//** scafo (verde, giallo, rosso: iShipHullColor). Accanto il livello
//** complessivo degli scudi e lo stato di generatore ed emettitori degli
//** scudi (ON / OFF, dall'alimentazione dei sistemi; trattino se non
//** arriva).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintLeftColumn(dAOpacity: Single);
var
    iCell, iLit: Integer;
    dHull: Single;
    rVehicle: TTlmVehicle;
    sValue: string;
    iColor: TAlphaColor;

    //** Stato acceso / spento di un sistema ********************************************************************
    procedure PaintSystem(dAY: Single; const sALabel: string; eASystem: TPowerSystem);
    begin
        DrawTextAt(34, dAY, sALabel, 9, rColors.iText, TTextAlign.Leading, dAOpacity);
        if not (bHasData and rVehicle.bHasPower) then
            DrawTextAt(34, dAY + 15, NO_VALUE, 12, iMidColor, TTextAlign.Leading, dAOpacity, True)
        else if rVehicle.aPower[eASystem] then
            DrawTextAt(34, dAY + 15, 'ON', 12, COLOR_GREEN, TTextAlign.Leading, dAOpacity, True)
        else
            DrawTextAt(34, dAY + 15, 'OFF', 12, COLOR_RED, TTextAlign.Leading, dAOpacity, True);
    end;

begin
    rVehicle := rFFrame.rVehicle;
    dHull := EnsureRange(aFShown[svHull], 0, 1);
    DrawTextAt(8, 22, sTr('nave.scafo', 'SCAFO'), 10, rColors.iText, TTextAlign.Leading, dAOpacity);
    sValue := NO_VALUE;
    if bHasData then
        sValue := Format('%.0f%%', [dHull * 100]);
    DrawTextAt(70, 22, sValue, 13, COLOR_WHITE, TTextAlign.Trailing, dAOpacity, True);
    iLit := 0;
    if bHasData then
        iLit := Round(dHull * HULL_CELLS);
    for iCell := 0 to HULL_CELLS - 1 do
    begin
        if iCell < iLit then
            FillBoxFlat(RectF(8, 196 - iCell * 11, 28, 204 - iCell * 11), iShipHullColor(dHull), 1.5, dAOpacity)
        else
            FillBoxFlat(RectF(8, 196 - iCell * 11, 28, 204 - iCell * 11), iWithAlpha(rColors.iPrimary, $1F),
                1.5, dAOpacity);
    end;
    // scudi complessivi
    DrawTextAt(34, 60, sTr('nave.scudi', 'SCUDI'), 9, rColors.iText, TTextAlign.Leading, dAOpacity);
    sValue := NO_VALUE;
    iColor := rColors.iPrimary;
    if bHasData and rVehicle.bHasShields then
    begin
        sValue := Format('%.0f%%', [aFShown[svShield] * 100]);
        iColor := iLevelColor(EnsureRange(aFShown[svShield], 0, 1), 0);
    end;
    DrawTextAt(34, 76, sValue, 14, iColor, TTextAlign.Leading, dAOpacity, True);
    PaintSystem(110, sTr('difese.generatore', 'GEN.'), psShieldGen);
    PaintSystem(158, sTr('difese.emettitori', 'EMETT.'), psShieldEmit);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintCounters
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare a destra le contromisure (decoy e noise) con il numero e le tacche.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: per ciascuna il nome, il numero e una fila di tacche
//** accese in proporzione al massimo visto da quando si e' seduti; il
//** numero passa al colore accento quando resta un quarto o meno
//** (LOW_STOCK). Senza armi e contromisure (non da pilota) trattini.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintCounters(dAOpacity: Single);

    //** Una contromisura ***************************************************************************************
    procedure PaintOne(dAY: Single; const sALabel: string; iACount, iAMax, iACells: Integer);
    var
        iLit: Integer;
        iColor: TAlphaColor;
    begin
        DrawTextAt(344, dAY, sALabel, 9, rColors.iText, TTextAlign.Trailing, dAOpacity);
        if not bFWeapons then
        begin
            DrawTextAt(344, dAY + 20, NO_VALUE, 18, iMidColor, TTextAlign.Trailing, dAOpacity, True);
            DrawCells(RectF(344 - iACells * 8, dAY + 26, 344, dAY + 31), iACells, 0, rColors.iPrimary,
                dAOpacity);
            Exit;
        end;
        iColor := COLOR_WHITE;
        if (iAMax > 0) and (iACount <= iAMax * LOW_STOCK) then
            iColor := rColors.iAccent;
        DrawTextAt(344, dAY + 20, IntToStr(iACount), 18, iColor, TTextAlign.Trailing, dAOpacity, True);
        iLit := 0;
        if iAMax > 0 then
            iLit := Round(iACells * iACount / iAMax);
        DrawCells(RectF(344 - iACells * 8, dAY + 26, 344, dAY + 31), iACells, iLit, iColor, dAOpacity);
    end;

begin
    PaintOne(90, sTr('armi.decoy', 'DECOY'), iFDecoys, iFMaxDecoys, COUNTER_CELLS);
    PaintOne(150, sTr('armi.noise', 'NOISE'), iFNoise, iFMaxNoise, COUNTER_CELLS);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintWeaponStrip
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare in basso armi pronte, preset, nome della nave e avviso.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//** Funzionamento: sopra una linea: ARMI e quante armi del preset sono
//** pronte, con una tacca per arma (al massimo WEAPON_CELLS), e a destra
//** numero e nome del preset; senza armi (non da pilota) SOLO DA PILOTA.
//** Sotto il nome della nave al centro e, a destra, l'avviso di "Stato
//** della nave" (faccia colpita, nave colpita o faccia scarica; il rosso
//** lampeggia).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintWeaponStrip(dAOpacity: Single);
var
    sAlert, sName: string;
    iColor: TAlphaColor;
    iCells: Integer;
begin
    DrawSegment(8, 252, 344, 252, iWithAlpha(rColors.iPrimary, $40), 1, dAOpacity);
    DrawTextAt(8, 270, sTr('difese.armi', 'ARMI'), 9, rColors.iText, TTextAlign.Leading, dAOpacity);
    if bFWeapons then
    begin
        DrawTextAt(36, 271, sTrFmt('difese.pronte', '%d / %d PRONTE', [iFReady, iFInPreset]), 12, COLOR_WHITE,
            TTextAlign.Leading, dAOpacity, True);
        iCells := Min(iFInPreset, WEAPON_CELLS);
        if iCells > 0 then
            DrawCells(RectF(8, 278, 8 + iCells * 16, 284), iCells, Min(iFReady, iCells), COLOR_GREEN,
                dAOpacity);
        DrawText(RectF(190, 258, 344, 274), sFPreset, 11, rColors.iPrimary, TTextAlign.Trailing, dAOpacity,
            True);
    end
    else
        DrawTextAt(344, 270, sTr('armi.solopilota', 'SOLO DA PILOTA'), 10, iMidColor, TTextAlign.Trailing,
            dAOpacity);
    sName := '';
    if bHasData then
        sName := sFitText(UpperCase(rFFrame.rVehicle.sName), 10, False, 120);
    DrawTextAt(176, 287, sName, 10, rColors.iText, TTextAlign.Center, dAOpacity);
    sAlert := sAlertText(iColor);
    if (sAlert <> '') and not ((iColor = COLOR_RED) and not bBlinkOn) then
        DrawTextAt(344, 287, sFitText(sAlert, 10, True, 100), 10, iColor, TTextAlign.Trailing, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipDefenseWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare cupola, colonna dello scafo, contromisure e striscia delle armi.
//** Data Ultima Modifica: 28/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipDefenseWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
begin
    oState := oBeginDesign(rARect);
    try
        PaintDome(dAOpacity);
        PaintLeftColumn(dAOpacity);
        PaintCounters(dAOpacity);
        PaintWeaponStrip(dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TShipStatusWidget);
    RegisterWidget(TShipDefenseWidget);

end.
