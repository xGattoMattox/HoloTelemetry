//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.TestData
//** Scopo: Sorgente di dati simulati per provare i widget senza il gioco (opzione TestApp).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: con l'opzione da riga di comando "TestApp" la finestra
//** principale avvia TTestTelemetrySource al posto del thread di rete
//** (Holo.Grpc). Il thread scrive nello stesso TTelemetryStore, circa 20 volte
//** al secondo come il gioco, pacchetti costruiti da rMakeTestFrame, quindi i
//** widget seguono esattamente lo stesso percorso dei dati reali.
//** I valori cambiano nel tempo con andamenti regolari (seni e rampe), cosi'
//** barre, bussola e spie si muovono. Il ciclo dura TEST_CYCLE secondi:
//**   0 - 45 s  seduti da pilota in una nave: tutti i widget hanno dati; la
//**             nave cambia ogni TEST_SHIP_SECONDS secondi (costruttori
//**             diversi e classi presenti in sagome.txt, per provare le
//**             sagome; la finestra principale cambia anche la skin);
//**             all'inizio la nave e'
//**             atterrata con il carrello giu', poi lo ritrae e decolla;
//**   45 - 60 s a piedi: solo i parametri vitali; i widget "visibili se ci sono
//**             dati" scompaiono, per provare la dissolvenza.
//** Al cambio di fase vengono generati gli eventi "entrata nel sedile" e
//** "uscita dal sedile".
//** I dati della 5.0.204 (FillTest5204): numero progressivo dei pacchetti
//** (con 2 pacchetti persi ogni TEST_LOST_EVERY), viaggio quantico durante
//** la fase in nave, posizione con l'armistizio a piedi, contratto con gli
//** obiettivi che avanzano, crime stat che sale da 0 a 5, modalita'
//** operativa, luce amplificata, prestazioni e menu di gioco aperto per
//** qualche secondo nella fase a piedi. Il gioco non serve e user.cfg non viene toccato.
//** I comandi chiesti dagli MFD ricevono subito l'esito "eseguito" (i dati
//** simulati non cambiano): servono a provare evidenziazione e attesa.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.TestData;

interface

uses
    System.SysUtils, System.Classes,
    Holo.Telemetry;

type
    /// Thread che pubblica pacchetti simulati nel deposito della telemetria.
    TTestTelemetrySource = class(TThread)
    private
        oFStore: TTelemetryStore;
    protected
        procedure Execute; override;
    public
        /// Crea il thread (gia' avviato) che scrive in oAStore.
        constructor Create(oAStore: TTelemetryStore);
    end;

/// Pacchetto simulato all'istante dATime (secondi dall'avvio della simulazione).
function rMakeTestFrame(dATime: Double): TTelemetryFrame;

implementation

uses
    System.Math, System.Diagnostics, System.DateUtils;

const
    /// durata del ciclo completo della simulazione (secondi)
    TEST_CYCLE = 60;
    /// fine della fase "seduti in una nave" (secondi dall'inizio del ciclo)
    TEST_SEATED_END = 45;
    /// ogni quanti secondi cambia la nave
    TEST_SHIP_SECONDS = 9;
    /// intervallo tra due pacchetti (ms), come il gioco (~20 al secondo)
    TEST_INTERVAL_MS = 50;
    /// ogni quanti pacchetti se ne saltano 2 (per provare "telemetria persa")
    TEST_LOST_EVERY = 600;
    /// menu di gioco aperto nella fase a piedi (secondi dall'inizio del ciclo)
    TEST_MENU_START = 52;
    TEST_MENU_END = 55;
    /// viaggio quantico nella fase in nave (secondi dall'inizio del ciclo): allineamento, viaggio,
    /// raffreddamento; distanza iniziale (m) e scadenza del contratto dall'avvio (s)
    TEST_QT_ALIGN = 8;
    TEST_QT_TRAVEL = 12;
    TEST_QT_COOLDOWN = 36;
    TEST_QT_DISTANCE = 8.34E9;
    TEST_CONTRACT_SECONDS = 4472;
    /// navi e veicoli di terra simulati: nome, classe, costruttore
    TEST_SHIPS: array[0..9, 0..2] of string = (
        ('Cutlass Black', 'DRAK_Cutlass_Black', 'Drake Interplanetary'),
        ('Gladius', 'AEGS_Gladius', 'Aegis Dynamics'),
        ('300i', 'ORIG_300i', 'Origin Jumpworks'),
        ('Constellation Andromeda', 'RSI_Constellation_Andromeda', 'Roberts Space Industries'),
        ('Hornet F7C Mk II', 'ANVL_Hornet_F7C_Mk2', 'Anvil Aerospace'),
        ('Freelancer', 'MISC_Freelancer', 'Musashi Industrial'),
        ('P-52 Merlin', 'KRIG_P52_Merlin', 'Kruger Intergalactic'),
        ('Cyclone', 'TMBL_Cyclone', 'Tumbril Land Systems'),
        ('Ursa Rover', 'RSI_Ursa_Rover', 'Roberts Space Industries'),
        ('Raptor', 'MISC_Raptor', 'Musashi Industrial'));
    /// facce dello scudo di ogni nave simulata: 1 = bolla, 2 = davanti / dietro, 4 = quadranti, 6 = con sopra
    /// e sotto
    TEST_SHIELD_FACES: array[0..9] of Integer = (4, 1, 1, 6, 1, 2, 1, 1, 1, 4);
    /// secondi in cui una faccia simulata si ricarica prima del colpo successivo
    TEST_SHIELD_RECHARGE = 7;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: dWave
//** Parametri di ingresso: dATime, dAPeriod, dAPhase: Single
//** Parametri di uscita: Result: Single
//** Scopo: Onda tra 0 e 1 con il periodo indicato (secondi), per far variare i valori.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function dWave(dATime, dAPeriod, dAPhase: Single): Single;
begin
    Result := 0.5 + 0.5 * Sin(2 * Pi * dATime / dAPeriod + dAPhase);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: rGauge
//** Parametri di ingresso: dACurrent, dAMax: Single
//** Parametri di uscita: Result: TTlmGauge
//** Scopo: Costruire un indicatore (valore attuale e massimo).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function rGauge(dACurrent, dAMax: Single): TTlmGauge;
begin
    Result.dCurrent := dACurrent;
    Result.dMax := dAMax;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FillTestActor
//** Parametri di ingresso: dATime: Single; bASeated: Boolean
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Simulare parametri vitali, stato e ambiente del personaggio.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: la salute scende lentamente fino a sotto il 25% (per
//** vedere l'avviso) e risale, con un calo improvviso del 10% ogni 17
//** secondi (un colpo); il battito cresce con l'accelerazione; la gravita'
//** e' 1 g a piedi e segue il G-meter da seduti. Ossigeno, fame, sete,
//** temperatura e battito scendono e salgono abbastanza da far passare la
//** mascotte (Pil.Mascotte) per i suoi stati: freddo, caldo, sete, fame,
//** ossigeno basso, stress.
//***********************************************************************************************************
//***********************************************************************************************************
procedure FillTestActor(dATime: Single; bASeated: Boolean; var rAActor: TTlmActor);
begin
    rAActor.bHasVitals := True;
    rAActor.rHealth := rGauge(25 + 75 * dWave(dATime, 40, 0) - 10 * Ord(Frac(dATime / 17) > 0.5), 100);
    rAActor.rOxygen := rGauge(18 + 82 * dWave(dATime, 23, 1), 100);
    rAActor.rHunger := rGauge(12 + 78 * dWave(dATime, 57, 2), 100);
    rAActor.rThirst := rGauge(10 + 70 * dWave(dATime, 47, 3), 100);
    rAActor.rBodyTemp := rGauge(35.0 + 3.8 * dWave(dATime, 31, 0), 42);
    rAActor.dHeartRate := 68 + 90 * dWave(dATime, 13, 0);
    rAActor.dPressure := 1;
    rAActor.iIntoxication := Trunc(4 * dWave(dATime, 41, 0));
    if bASeated then
        rAActor.dGravity := 1 + 3 * Abs(Sin(dATime / 4))
    else
        rAActor.dGravity := 1;

    rAActor.bHasState := True;
    if bASeated then
    begin
        rAActor.eLocomotion := loSeated;
        rAActor.eCrewRole := crPilot;
        rAActor.sSeatName := 'Pilot Seat';
    end
    else
    begin
        rAActor.eLocomotion := loOnFoot;
        rAActor.eCrewRole := crUnknown;
        rAActor.sSeatName := '';
    end;
    rAActor.iUecBalance := 125000;

    rAActor.bHasEnvironment := True;
    rAActor.dExternalTemp := 18 + 6 * dWave(dATime, 29, 0);
    rAActor.dRadiation := 9 * dWave(dATime, 15, 0);
    rAActor.bBreathable := not bASeated;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FillTestFlight
//** Parametri di ingresso: dATime, dASeatedTime: Single
//** Parametri di uscita: rAFlight: TTlmFlight
//** Scopo: Simulare strumenti, carrello e impostazioni IFCS della nave.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: nei primi 4 secondi da seduti la nave e' atterrata con il
//** carrello giu', poi lo ritrae (2 secondi, la spia lampeggia) e vola:
//** velocita' e quota oscillano, la velocita' verticale sale e scende fino
//** al 45% della velocita', la rotta gira di 12 gradi al secondo con virate a
//** S sopra, il boost si inserisce a tratti consumando la riserva fino al
//** livello critico.
//***********************************************************************************************************
//***********************************************************************************************************
procedure FillTestFlight(dATime, dASeatedTime: Single; var rAFlight: TTlmFlight);
var
    dFlightTime: Single;
    eSetting: TIfcsSetting;
begin
    rAFlight.bLanded := dASeatedTime < 4;
    if dASeatedTime < 4 then
        rAFlight.eGear := dsDeployed
    else if dASeatedTime < 6 then
        rAFlight.eGear := dsRetracting
    else
        rAFlight.eGear := dsRetracted;
    // VTOL: stesse fasi del carrello, un po' piu' tardi
    if dASeatedTime < 5 then
        rAFlight.eVtol := dsDeployed
    else if dASeatedTime < 8 then
        rAFlight.eVtol := dsRetracting
    else
        rAFlight.eVtol := dsRetracted;
    rAFlight.eTransform := dsUnknown;

    rAFlight.bHasInstruments := True;
    dFlightTime := Max(0, dASeatedTime - 4);
    if rAFlight.bLanded then
    begin
        rAFlight.dSpeed := 0;
        rAFlight.dAltitude := 120;
        rAFlight.dRadarAltitude := 0;
        rAFlight.dVerticalSpeed := 0;
    end
    else
    begin
        rAFlight.dSpeed := Min(dFlightTime * 40, 80 + 220 * dWave(dATime, 17, 0));
        rAFlight.dAltitude := 120 + Min(dFlightTime * 150, 1500 + 14000 * dWave(dATime, 37, 4.7));
        rAFlight.dRadarAltitude := rAFlight.dAltitude - 120;
        // salite e discese fino a circa 27 gradi di traiettoria (assetto ricavato dello Stato della nave)
        rAFlight.dVerticalSpeed := rAFlight.dSpeed * 0.45 * Sin(2 * Pi * dATime / 23);
    end;
    // un giro ogni 30 secondi con virate a S sopra: da circa -8 a 32 gradi al secondo
    rAFlight.dHeading := Frac((dATime * 12 + 50 * Sin(2 * Pi * dATime / 16)) / 360) * 360;
    rAFlight.bHasGMeter := True;
    rAFlight.rGMeter := rGauge(1 + 5 * Abs(Sin(dATime / 4)), 7);
    rAFlight.dHydrogen := 1 - 0.85 * Frac(dATime / 90);
    rAFlight.dQuantum := 0.65;
    rAFlight.dBoostReserves := dWave(dATime, 12, 0);
    rAFlight.bBoostEngaged := (not rAFlight.bLanded) and (Sin(2 * Pi * dATime / 12) < -0.3);
    if rAFlight.bBoostEngaged then
        rAFlight.dBoostOutput := 1
    else
        rAFlight.dBoostOutput := 0;
    rAFlight.bBoostCritical := rAFlight.dBoostReserves < 0.08;
    rAFlight.dAtmDensity := 1;

    rAFlight.bHasSettings := True;
    for eSetting := Low(TIfcsSetting) to High(TIfcsSetting) do
    begin
        rAFlight.aIfcs[eSetting].bEnabled := True;
        rAFlight.aIfcs[eSetting].bActive := True;
    end;
    rAFlight.aIfcs[ifCruise].bActive := False;
    rAFlight.aIfcs[ifGSafe].bActive := False;
    rAFlight.aIfcs[ifWindComp].bEnabled := False;
    rAFlight.aIfcs[ifWindComp].bActive := False;
    rAFlight.aIfcs[ifCommand].bEnabled := False;
    rAFlight.aIfcs[ifCommand].bActive := False;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FillTestVehicle
//** Parametri di ingresso: dATime, dASeatedTime: Single
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Simulare nave, scafo, scudi, alimentazione, spie e master mode.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: la nave cambia ogni TEST_SHIP_SECONDS secondi (TEST_SHIPS);
//** le facce dello scudo (TEST_SHIELD_FACES) si ricaricano in
//** TEST_SHIELD_RECHARGE secondi e poi calano di colpo all'80% in meno, come
//** colpite, sfasate fra loro; le armi si spengono e
//** riaccendono ogni 10 secondi; ogni 4 secondi una spia diversa passa in
//** allarme lampeggiante e un'altra in avviso; il master mode alterna NAV e
//** SCM ogni 15 secondi.
//***********************************************************************************************************
//***********************************************************************************************************
procedure FillTestVehicle(dATime, dASeatedTime: Single; var rAVehicle: TTlmVehicle);
var
    iShip, iFace, iAlarm: Integer;
    eSystem: TPowerSystem;
    eLamp: TAnnunciator;
begin
    iShip := Trunc(dATime / TEST_SHIP_SECONDS) mod Length(TEST_SHIPS);
    rAVehicle.sName := TEST_SHIPS[iShip, 0];
    rAVehicle.sClassName := TEST_SHIPS[iShip, 1];
    rAVehicle.sManufacturer := TEST_SHIPS[iShip, 2];
    rAVehicle.eType := vtSpaceship;
    rAVehicle.bLights := True;
    rAVehicle.dHealth := 0.35 + 0.65 * dWave(dATime, 33, 0);

    rAVehicle.bHasDoors := True;
    rAVehicle.eDoorOpen := doClosed;
    rAVehicle.eDoorLock := dlLocked;

    rAVehicle.bHasShields := True;
    rAVehicle.dShieldLevel := 0.2 + 0.8 * dWave(dATime, 19, 0);
    SetLength(rAVehicle.aShieldFaces, TEST_SHIELD_FACES[iShip]);
    for iFace := 0 to High(rAVehicle.aShieldFaces) do
        rAVehicle.aShieldFaces[iFace] := 0.2 + 0.8 * Frac((dATime + iFace * 2.3) / TEST_SHIELD_RECHARGE);

    rAVehicle.bHasPower := True;
    for eSystem := Low(TPowerSystem) to High(TPowerSystem) do
        rAVehicle.aPower[eSystem] := True;
    rAVehicle.aPower[psWeapons] := Trunc(dATime / 10) mod 2 = 0;

    rAVehicle.bHasAnnunciators := True;
    iAlarm := Trunc(dATime / 4) mod (Ord(High(TAnnunciator)) + 1);
    for eLamp := Low(TAnnunciator) to High(TAnnunciator) do
        rAVehicle.aAnnunciators[eLamp] := asNominal;
    rAVehicle.aAnnunciators[anQdrv] := asOff;
    rAVehicle.aAnnunciators[TAnnunciator(iAlarm)] := asMajorFlashing;
    rAVehicle.aAnnunciators[TAnnunciator((iAlarm + 3) mod (Ord(High(TAnnunciator)) + 1))] := asMinorOn;

    rAVehicle.bHasMasterMode := True;
    if Trunc(dATime / 15) mod 2 = 0 then
        rAVehicle.eMasterMode := mmScm
    else
        rAVehicle.eMasterMode := mmNavigation;
    rAVehicle.bSpooled := dASeatedTime > 6;

    rAVehicle.bHasFlight := True;
    FillTestFlight(dATime, dASeatedTime, rAVehicle.rFlight);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FillTestWeapons
//** Parametri di ingresso: dATime: Single
//** Parametri di uscita: rAWeapons: TTlmWeapons
//** Scopo: Simulare preset, armi e contromisure.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure FillTestWeapons(dATime: Single; var rAWeapons: TTlmWeapons);
var
    iWeapon: Integer;
begin
    rAWeapons.iPresetIndex := 0;
    rAWeapons.sPresetName := 'Preset 1';
    SetLength(rAWeapons.aWeapons, 4);
    for iWeapon := 0 to High(rAWeapons.aWeapons) do
    begin
        rAWeapons.aWeapons[iWeapon].sName := 'Weapon ' + IntToStr(iWeapon + 1);
        rAWeapons.aWeapons[iWeapon].bPowered := Trunc(dATime / 10) mod 2 = 0;
        rAWeapons.aWeapons[iWeapon].bReady := rAWeapons.aWeapons[iWeapon].bPowered and (Frac(dATime) > 0.3);
        rAWeapons.aWeapons[iWeapon].bInPreset := True;
    end;
    rAWeapons.iDecoys := 24 - Trunc(dATime / 5) mod 25;
    rAWeapons.iNoise := 8 - Trunc(dATime / 7) mod 9;
    rAWeapons.aOptions[woStaggeredFire] := True;
    rAWeapons.aOptions[woGimbalsLocked] := Trunc(dATime / 20) mod 2 = 1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FillTest5204
//** Parametri di ingresso: dATime, dACycleTime: Single; bASeated: Boolean
//** Parametri di uscita: rAFrame: TTelemetryFrame
//** Scopo: Simulare i dati arrivati con la 5.0.204 (partita, viaggio quantico, posizione, contratto, ...).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   - partita in gioco con le prestazioni che oscillano; menu aperto fra
//**     TEST_MENU_START e TEST_MENU_END secondi del ciclo;
//**   - posizione su Daymar fuori dall'armistizio da seduti, a Orison
//**     nell'armistizio a piedi (cosi' il registro mostra entrata e uscita);
//**   - contratto con 4 obiettivi, uno in piu' ogni 20 secondi, e la
//**     scadenza che scorre;
//**   - crime stat da 0 a 5, un livello ogni 15 secondi;
//**   - da seduti modalita' operativa (combattimento in SCM, volo in NAV),
//**     luce amplificata a tratti e viaggio quantico: spento fino a
//**     TEST_QT_ALIGN, allineamento con carica e calibrazione che salgono,
//**     viaggio fino a TEST_QT_COOLDOWN con la distanza che cala da
//**     TEST_QT_DISTANCE, poi raffreddamento.
//** Il numero progressivo dei pacchetti lo mette il thread (Execute).
//***********************************************************************************************************
//***********************************************************************************************************
procedure FillTest5204(dATime, dACycleTime: Single; bASeated: Boolean; var rAFrame: TTelemetryFrame);
const
    OBJECTIVES: array[0..4] of string = ('Raggiungi il punto di raccolta su Daymar',
        'Recupera le forniture mediche dal deposito', 'Consegna il carico a Port Tressler, baia 04',
        'Torna da Covalex per il pagamento', 'Contratto completato');
var
    dTravel: Single;
    iDone: Integer;
begin
    // partita e prestazioni
    rAFrame.bHasGame := True;
    rAFrame.rGame.eState := gsInGame;
    rAFrame.rGame.sGameMode := 'SC_Default';
    rAFrame.rGame.bMenuOpen := not bASeated and (dACycleTime >= TEST_MENU_START) and
        (dACycleTime < TEST_MENU_END);
    rAFrame.rGame.bHasDebug := True;
    rAFrame.rGame.dFps := 62 + 14 * dWave(dATime, 9, 0);
    rAFrame.rGame.dFrameMs := 1000 / rAFrame.rGame.dFps;
    rAFrame.rGame.dMainThreadMs := rAFrame.rGame.dFrameMs * 0.8;
    rAFrame.rGame.dRenderThreadMs := rAFrame.rGame.dFrameMs * 0.7;
    rAFrame.rGame.dGpuMs := rAFrame.rGame.dFrameMs * 0.9;
    rAFrame.rGame.iVramUsedMb := 9600 + Round(600 * dWave(dATime, 37, 0));
    rAFrame.rGame.iVramBudgetMb := 16384;
    rAFrame.rGame.dPingMs := 42 + 12 * dWave(dATime, 17, 1);
    rAFrame.rGame.dPacketLoss := 0.4 * dWave(dATime, 23, 2);
    rAFrame.rGame.iBitsIn := 412000;
    rAFrame.rGame.iBitsOut := 38000;
    rAFrame.rGame.dServerFps := 18 + 14 * dWave(dATime, 21, 0);
    rAFrame.rGame.dServerMinMs := 25;
    rAFrame.rGame.dServerMaxMs := 80;
    rAFrame.rGame.iServerHitches := Trunc(dATime / 20);
    rAFrame.rGame.iUniverseTimeMs := DateTimeToUnix(IncYear(Now, 930), False) * 1000;
    rAFrame.rGame.sShardName := 'PTU_USE1B_13416434_010';

    // personaggio: nome, crime stat, posizione, contratto
    rAFrame.rActor.sPlayerName := 'GattoMatto';
    rAFrame.rActor.iCrimeStat := Trunc(dATime / 15) mod 6;
    rAFrame.rActor.bHasLocation := True;
    if bASeated then
    begin
        rAFrame.rActor.aLocation := ['Stanton', 'Crusader', 'Daymar'];
        rAFrame.rActor.bArmistice := False;
        if rAFrame.rVehicle.eMasterMode = mmScm then
            rAFrame.rActor.eOperatorMode := omCombat
        else
            rAFrame.rActor.eOperatorMode := omFlight;
    end
    else
    begin
        rAFrame.rActor.aLocation := ['Stanton', 'Crusader', 'Orison'];
        rAFrame.rActor.bArmistice := True;
        rAFrame.rActor.eOperatorMode := omInactive;
    end;
    rAFrame.rActor.sJurisdiction := 'Crusader Industries';
    iDone := Trunc(dATime / 20) mod 5;
    rAFrame.rActor.bHasContract := True;
    rAFrame.rActor.sContractId := '7f3a-91c2';
    rAFrame.rActor.sContractTitle := 'Consegna urgente: forniture mediche';
    rAFrame.rActor.sContractGiver := 'Covalex Shipping';
    rAFrame.rActor.sContractObjective := OBJECTIVES[iDone];
    rAFrame.rActor.iObjectivesDone := iDone;
    rAFrame.rActor.iObjectivesTotal := 4;
    rAFrame.rActor.iContractEndsMs := DateTimeToUnix(Now, False) * 1000 +
        Round(Max(0, TEST_CONTRACT_SECONDS - dATime) * 1000);

    // da seduti: luce amplificata e viaggio quantico
    if not bASeated then
        Exit;
    rAFrame.bHasTurret := True;
    rAFrame.bTurretLightAmp := Trunc(dATime / 12) mod 2 = 1;
    rAFrame.rVehicle.bHasQuantum := True;
    rAFrame.rVehicle.sQtDestination := 'ARC-L1 Wide Forest Station';
    if dACycleTime < TEST_QT_ALIGN then
    begin
        rAFrame.rVehicle.eQuantumState := qsIdle;
        rAFrame.rVehicle.dQtDistance := TEST_QT_DISTANCE;
    end
    else if dACycleTime < TEST_QT_TRAVEL then
    begin
        rAFrame.rVehicle.eQuantumState := qsAligning;
        rAFrame.rVehicle.dQtSpool := (dACycleTime - TEST_QT_ALIGN) / (TEST_QT_TRAVEL - TEST_QT_ALIGN);
        rAFrame.rVehicle.dQtCalibration := Min(1, rAFrame.rVehicle.dQtSpool * 1.3);
        rAFrame.rVehicle.dQtDistance := TEST_QT_DISTANCE;
    end
    else if dACycleTime < TEST_QT_COOLDOWN then
    begin
        dTravel := (dACycleTime - TEST_QT_TRAVEL) / (TEST_QT_COOLDOWN - TEST_QT_TRAVEL);
        rAFrame.rVehicle.eQuantumState := qsTraveling;
        rAFrame.rVehicle.dQtSpool := 1;
        rAFrame.rVehicle.dQtCalibration := 1;
        rAFrame.rVehicle.dQtDistance := TEST_QT_DISTANCE * (1 - dTravel);
        rAFrame.rVehicle.dQtEta := TEST_QT_COOLDOWN - dACycleTime;
    end
    else
        rAFrame.rVehicle.eQuantumState := qsCooldown;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: rMakeTestFrame
//** Parametri di ingresso: dATime: Double
//** Parametri di uscita: Result: TTelemetryFrame
//** Scopo: Costruire il pacchetto simulato di un istante.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: la posizione nel ciclo (dATime modulo TEST_CYCLE) decide
//** se si e' seduti in una nave (vehicle e weapons presenti) o a piedi (solo
//** actor); poi i dati della 5.0.204 (FillTest5204). Gli eventi e il numero
//** progressivo non sono qui: li aggiunge il thread.
//***********************************************************************************************************
//***********************************************************************************************************
function rMakeTestFrame(dATime: Double): TTelemetryFrame;
var
    dCycleTime: Single;
    bSeated: Boolean;
begin
    Result := Default(TTelemetryFrame);
    dCycleTime := dATime - Floor(dATime / TEST_CYCLE) * TEST_CYCLE;
    bSeated := dCycleTime < TEST_SEATED_END;
    Result.bHasActor := True;
    FillTestActor(dATime, bSeated, Result.rActor);
    if bSeated then
    begin
        Result.bHasVehicle := True;
        FillTestVehicle(dATime, dCycleTime, Result.rVehicle);
        Result.bHasWeapons := True;
        FillTestWeapons(dATime, Result.rWeapons);
    end;
    FillTest5204(dATime, dCycleTime, bSeated, Result);
end;

//** TTestTelemetrySource ***********************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTestTelemetrySource.Create
//** Parametri di ingresso: oAStore: TTelemetryStore
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare e avviare il thread dei dati simulati.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: come TTelemetryClient non libera se stesso: lo ferma e lo
//** libera la finestra principale, prima del deposito.
//***********************************************************************************************************
//***********************************************************************************************************
constructor TTestTelemetrySource.Create(oAStore: TTelemetryStore);
begin
    oFStore := oAStore;
    inherited Create(False);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTestTelemetrySource.Execute
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Pubblicare un pacchetto simulato ogni TEST_INTERVAL_MS millisecondi.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: segna la connessione come aperta, poi a ogni giro
//** costruisce il pacchetto dell'istante attuale; quando si passa da a piedi
//** a seduti (o viceversa) aggiunge l'evento corrispondente; nella fase a
//** piedi aggiunge, a 5, 8 e 11 secondi dall'inizio, "a terra ferito",
//** "morte" e "respawn" (bCrossed confronta il tempo del ciclo con quello del
//** pacchetto precedente), per provare il registro eventi. Ogni pacchetto ha
//** il suo numero progressivo; ogni TEST_LOST_EVERY se ne saltano 2.
//** I comandi chiesti dall'interfaccia ricevono l'esito asOk.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTestTelemetrySource.Execute;
var
    rClock: TStopwatch;
    rRequest: TActionRequest;
    rFrame: TTelemetryFrame;
    bWasSeated: Boolean;
    dTime, dCycle, dPrevCycle: Double;
    iSequence: Int64;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: bCrossed
    //** Parametri di ingresso: dAMark: Double
    //** Parametri di uscita: Result: Boolean
    //** Scopo: True se fra il pacchetto precedente e questo il ciclo ha superato dAMark secondi.
    //** Data Ultima Modifica: 29/11/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function bCrossed(dAMark: Double): Boolean;
    begin
        Result := (dPrevCycle < dAMark) and (dCycle >= dAMark);
    end;

begin
    NameThreadForDebugging('HoloTelemetry.TestData');
    oFStore.SetState(csConnected, 'TestApp');
    rClock := TStopwatch.StartNew;
    bWasSeated := False;
    dPrevCycle := 0;
    iSequence := 0;
    while not Terminated do
    begin
        dTime := rClock.Elapsed.TotalSeconds;
        dCycle := dTime - Floor(dTime / TEST_CYCLE) * TEST_CYCLE;
        rFrame := rMakeTestFrame(dTime);
        if rFrame.bHasVehicle <> bWasSeated then
        begin
            SetLength(rFrame.aEvents, 1);
            if rFrame.bHasVehicle then
                rFrame.aEvents[0] := geEnterSeat
            else
                rFrame.aEvents[0] := geLeaveSeat;
            bWasSeated := rFrame.bHasVehicle;
        end;
        // nella fase a piedi: a terra ferito, morte e respawn
        if bCrossed(TEST_SEATED_END + 5) then
            rFrame.aEvents := rFrame.aEvents + [geDowned];
        if bCrossed(TEST_SEATED_END + 8) then
            rFrame.aEvents := rFrame.aEvents + [geActorDead];
        if bCrossed(TEST_SEATED_END + 11) then
            rFrame.aEvents := rFrame.aEvents + [geRespawn];
        dPrevCycle := dCycle;
        Inc(iSequence);
        if iSequence mod TEST_LOST_EVERY = 0 then
            Inc(iSequence, 2);
        rFrame.bHasHeader := True;
        rFrame.iSequence := iSequence;
        rFrame.iGameTimeMs := DateTimeToUnix(Now, False) * 1000;
        oFStore.PublishFrame(rFrame);
        while oFStore.bTakeActionRequest(rRequest) do
            oFStore.PublishActionResult(rRequest.iId, asOk, 'TestApp');
        Sleep(TEST_INTERVAL_MS);
    end;
end;

end.
