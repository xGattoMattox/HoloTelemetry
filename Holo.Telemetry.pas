//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Telemetry
//** Scopo: Dati della telemetria di Star Citizen: modello, decodifica dei messaggi e deposito
//**        condiviso tra il thread di rete e l'interfaccia.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: il gioco (dalla versione 5.0) trasmette circa 20 volte al
//** secondo un messaggio TelemetryStreamResponse (pacchetto
//** sc.game.telemetry.v1) con lo stato del giocatore locale:
//**   actor    parametri vitali, stato (a piedi / EVA / seduto) e ambiente;
//**   vehicle  nave o veicolo su cui si e' seduti: nome, costruttore, scafo,
//**            scudi, alimentazione, spie, master mode, volo (strumenti,
//**            IFCS, carrello);
//**   weapons  preset, armi e contromisure (solo da pilota);
//**   events   eventi del momento (morte, entrata nel sedile, ...);
//**   e, dalla 5.0.204: header (numero progressivo), turret (luce
//**   amplificata), game (stato, menu aperto, prestazioni), viaggio quantico
//**   nella nave, posizione, contratto tracciato, crime stat, nome e
//**   modalita' operativa nello stato del personaggio.
//** Un sotto-messaggio assente significa "dato non disponibile" (es. a piedi
//** non c'e' vehicle): per questo ogni blocco ha il suo flag bHas...
//**
//** Numeri dei campi: lo schema non e' documentato da CIG ed e' stato
//** ricostruito dai descrittori contenuti in StarCitizen.exe (PTU
//** 5.0.202.205, campi nuovi dalla 5.0.204.47090). I numeri sono nella tabella DEFAULT_FIELD_TAGS e si possono
//** correggere senza ricompilare con il file HoloTelemetry.campi.ini accanto
//** all'exe (LoadFieldTags), sezione [Campi], una riga per campo con il nome
//** dell'enumerato senza "tf" (es. "InSpeed=1").
//**
//** TTelemetryStore e' il deposito condiviso: il thread di rete (Holo.Grpc)
//** scrive l'ultimo pacchetto e lo stato della connessione, l'interfaccia li
//** legge a ogni tick. Gli eventi si accumulano finche' l'interfaccia non li
//** preleva, cosi' non se ne perde nessuno anche se legge piu' lentamente.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Telemetry;

interface

uses
    System.SysUtils, System.Classes, System.SyncObjs;

type
    /// Campi dei messaggi letti dall'applicazione. Il numero di ciascuno nello
    /// schema del gioco e' in DEFAULT_FIELD_TAGS (stesso ordine).
    TTlmField = (tfRespVehicle, tfRespWeapons, tfRespEvents, tfRespActor, tfVehicleState, tfVsName,
        tfVsClassName, tfVsManufacturer, tfVsType, tfVsLights, tfVsDoors, tfVsAnnunciators, tfVsFlight,
        tfVsPower, tfVsShields, tfVsHealth, tfVsMasterMode, tfVfState, tfVfSettings, tfVfInstruments,
        tfFsLanded, tfFsGear, tfFsVtol, tfFsTransform, tfInSpeed, tfInHydrogen, tfInQuantum, tfInGMeter,
        tfInBoost, tfInAltitude, tfInRadarAltitude, tfInVerticalSpeed, tfInAtmDensity, tfInHeading,
        tfBoEngaged, tfBoOutput, tfBoReserves, tfBoCritical, tfSetCoupled, tfSetEsp, tfSetGravityComp,
        tfSetGSafe, tfSetCruise, tfSetSpaceBrakeBoost, tfSetSpeedLimiter, tfSetProximity, tfSetProxLanding,
        tfSetStability, tfSetCore, tfSetAdvHudScm, tfSetAdvHudNav, tfSetAdvHudLabels,
        tfSetCoursePrediction, tfSetWindComp, tfSetGSafeOffByBoost, tfSetCommand, tfSetLightAmp,
        tfAbEnabled, tfAbActive, tfGaCurrent, tfGaMax, tfPwPowerplants, tfPwEngines, tfPwWeapons,
        tfPwCoolers, tfPwLifeSupport, tfPwGravity, tfPwSensors, tfPwShieldGen, tfPwShieldEmit, tfDoOpen,
        tfDoLock, tfAnPwr, tfAnWpn, tfAnThr, tfAnShld, tfAnCool, tfAnQdrv, tfAnRadr, tfAnProx, tfAnHit,
        tfAnMisl, tfShLevel, tfShFaces, tfMmMode, tfMmSpooled, tfWfSettings, tfWfPresetIndex,
        tfWfPresetName, tfWfWeapons, tfWfCountermeasures, tfWoFallbackConvergence, tfWoMagnifiedUi,
        tfWoPrecisionLines, tfWoStaggeredFire, tfWoLagPips, tfWoSinglePips, tfWoFadingPips,
        tfWoGimbalsLocked, tfWsName, tfWsPowered, tfWsReady, tfWsInPreset, tfCmType, tfCmAmount,
        tfEvEvents, tfEvType, tfAfVitals, tfAfState, tfAfEnvironment, tfAvHealth, tfAvOxygen, tfAvHunger,
        tfAvThirst, tfAvBodyTemp, tfAvHeartRate, tfAvGravity, tfAvPressure, tfAvIntoxication,
        tfAsLocomotion, tfAsCrewRole, tfAsSeatName, tfAsUecBalance, tfAeExternalTemp, tfAeRadiation,
        tfAeBreathable,
        // aggiunti con la 5.0.204
        tfRespHeader, tfRespTurret, tfRespGame, tfHdSequence, tfHdGameTime, tfVsQuantum, tfQtState,
        tfQtSpool, tfQtCalibration, tfQtDestination, tfQtEta, tfQtDistance, tfLnId, tfLnName,
        tfAsOperatorMode, tfAsLocation, tfAsContract, tfAsCrimeStat, tfAsPlayerName, tfAlHierarchy,
        tfAlJurisdiction, tfAlArmistice, tfAcRevision, tfAcDetails, tfCdId, tfCdTitle, tfCdGiver,
        tfCdObjective, tfCdDone, tfCdTotal, tfCdEndsAt, tfCoText, tfTuLightAmp, tfGfState, tfGfMenuOpen,
        tfGfGameMode, tfGfDebug, tfDbFps, tfDbFrameMs, tfDbMainMs, tfDbRenderMs, tfDbGpuMs, tfDbVram,
        tfDbNetwork, tfDbServer, tfDbUniverseTime, tfDbShardId, tfDbShardName, tfVmUsed, tfVmBudget,
        tfNsPing, tfNsLoss, tfNsBitsIn, tfNsBitsOut, tfSpFps, tfSpMinMs, tfSpMaxMs, tfSpHitches);

    /// Valore con il suo massimo (es. salute 80 su 100).
    TTlmGauge = record
        dCurrent: Single;
        dMax: Single;
        /// Rapporto current / max tra 0 e 1 (0 se il massimo non e' noto).
        function dRatio: Single;
    end;

    /// Impostazione IFCS: disponibile sulla nave (bEnabled) e attiva (bActive).
    TTlmAvailability = record
        bEnabled: Boolean;
        bActive: Boolean;
    end;

    /// Enumerati del gioco: l'ordine e' quello dei valori nello schema (0 = non specificato).
    TDeploymentState = (dsUnknown, dsRetracted, dsDeploying, dsDeployed, dsRetracting);
    TVehicleType = (vtUnknown, vtSpaceship, vtGround, vtGravlev, vtBoat);
    TDoorOpenState = (doUnknown, doOpened, doClosed);
    TDoorLockState = (dlUnknown, dlUnlocked, dlLocked);
    TAnnunciatorState = (asUnknown, asNominal, asOff, asMinorFlashing, asMinorOn, asMajorFlashing, asMajorOn);
    TMasterMode = (mmUnknown, mmNavigation, mmScm, mmStealth);
    TCountermeasureType = (ctUnknown, ctDecoy, ctNoise);
    TGameEventType = (geUnknown, geActorSpawn, geActorDead, geEnterSeat, geLeaveSeat, geRespawn, geDowned);
    TLocomotion = (loUnknown, loOnFoot, loEva, loSeated);
    TCrewRole = (crUnknown, crPilot, crGunner, crCrew);
    TOperatorMode = (omUnknown, omInactive, omFlight, omCombat, omTurret, omMissile, omScanning, omMining,
        omQuantumNav, omRefuel, omSalvage);
    TQuantumState = (qsUnknown, qsOff, qsIdle, qsAligning, qsTraveling, qsCooldown);
    TGameState = (gsUnknown, gsFrontEnd, gsLoading, gsInGame);

    /// Spie del pannello (annunciator) della nave.
    TAnnunciator = (anPwr, anWpn, anThr, anShld, anCool, anQdrv, anRadr, anProx, anHit, anMisl);
    /// Sistemi alimentati della nave.
    TPowerSystem = (psPowerplants, psEngines, psWeapons, psCoolers, psLifeSupport, psGravity, psSensors,
        psShieldGen, psShieldEmit);
    /// Impostazioni IFCS con disponibilita' / stato.
    TIfcsSetting = (ifCoupled, ifEsp, ifGravityComp, ifGSafe, ifCruise, ifSpeedLimiter, ifProximity,
        ifProxLanding, ifStability, ifCore, ifWindComp, ifCommand);
    /// Opzioni di volo semplici (vero / falso).
    TFlightOption = (foSpaceBrakeBoost, foAdvHudScm, foAdvHudNav, foAdvHudLabels, foCoursePrediction,
        foGSafeOffByBoost, foLightAmp);
    /// Opzioni delle armi (vero / falso).
    TWeaponOption = (woFallbackConvergence, woMagnifiedUi, woPrecisionLines, woStaggeredFire, woLagPips,
        woSinglePips, woFadingPips, woGimbalsLocked);

    /// Stato di volo: carrello, strumenti e impostazioni IFCS.
    TTlmFlight = record
        bLanded: Boolean;
        eGear: TDeploymentState;
        eVtol: TDeploymentState;
        eTransform: TDeploymentState;
        bHasInstruments: Boolean;
        dSpeed: Single;
        dHydrogen: Single;
        dQuantum: Single;
        bHasGMeter: Boolean;
        rGMeter: TTlmGauge;
        bBoostEngaged: Boolean;
        dBoostOutput: Single;
        dBoostReserves: Single;
        bBoostCritical: Boolean;
        dAltitude: Single;
        dRadarAltitude: Single;
        dVerticalSpeed: Single;
        dAtmDensity: Single;
        dHeading: Single;
        bHasSettings: Boolean;
        aIfcs: array[TIfcsSetting] of TTlmAvailability;
        aOptions: array[TFlightOption] of Boolean;
    end;

    /// Nave o veicolo su cui e' seduto il giocatore.
    TTlmVehicle = record
        sName: string;
        sClassName: string;
        sManufacturer: string;
        eType: TVehicleType;
        bLights: Boolean;
        dHealth: Single;
        bHasDoors: Boolean;
        eDoorOpen: TDoorOpenState;
        eDoorLock: TDoorLockState;
        bHasAnnunciators: Boolean;
        aAnnunciators: array[TAnnunciator] of TAnnunciatorState;
        bHasFlight: Boolean;
        rFlight: TTlmFlight;
        bHasPower: Boolean;
        aPower: array[TPowerSystem] of Boolean;
        bHasShields: Boolean;
        dShieldLevel: Single;
        aShieldFaces: TArray<Single>;
        bHasMasterMode: Boolean;
        eMasterMode: TMasterMode;
        bSpooled: Boolean;
        bHasQuantum: Boolean;               // viaggio quantico (5.0.204)
        eQuantumState: TQuantumState;
        dQtSpool: Single;                   // carica del motore 0..1
        dQtCalibration: Single;             // calibrazione 0..1
        sQtDestination: string;
        dQtEta: Single;                     // secondi all'arrivo
        dQtDistance: Double;                // metri rimanenti
    end;

    /// Una delle armi del preset.
    TTlmWeapon = record
        sName: string;
        bPowered: Boolean;
        bReady: Boolean;
        bInPreset: Boolean;
    end;

    /// Armi e contromisure (presenti solo da pilota).
    TTlmWeapons = record
        iPresetIndex: Integer;
        sPresetName: string;
        aWeapons: TArray<TTlmWeapon>;
        iDecoys: Integer;
        iNoise: Integer;
        aOptions: array[TWeaponOption] of Boolean;
    end;

    /// Il personaggio del giocatore.
    TTlmActor = record
        bHasVitals: Boolean;
        rHealth: TTlmGauge;
        rOxygen: TTlmGauge;
        rHunger: TTlmGauge;
        rThirst: TTlmGauge;
        rBodyTemp: TTlmGauge;
        dHeartRate: Single;
        dGravity: Single;
        dPressure: Single;
        iIntoxication: Integer;
        bHasState: Boolean;
        eLocomotion: TLocomotion;
        eCrewRole: TCrewRole;
        sSeatName: string;
        iUecBalance: Int64;
        bHasEnvironment: Boolean;
        dExternalTemp: Single;
        dRadiation: Single;
        bBreathable: Boolean;
        // aggiunti con la 5.0.204 (in ActorState)
        eOperatorMode: TOperatorMode;
        iCrimeStat: Integer;
        sPlayerName: string;
        bHasLocation: Boolean;
        aLocation: TArray<string>;          // dal piu' generale (sistema) al piu' preciso
        sJurisdiction: string;
        bArmistice: Boolean;
        bHasContract: Boolean;
        sContractId: string;
        sContractTitle: string;
        sContractGiver: string;
        sContractObjective: string;
        iObjectivesDone: Integer;
        iObjectivesTotal: Integer;
        iContractEndsMs: Int64;             // ora Unix (ms) della scadenza, 0 = nessuna
    end;

    /// Stato della partita e prestazioni (GameFrame, 5.0.204; le prestazioni solo con l'opzione
    /// "Info debug telemetria di gioco" attiva).
    TTlmGame = record
        eState: TGameState;
        bMenuOpen: Boolean;
        sGameMode: string;
        bHasDebug: Boolean;
        dFps: Single;
        dFrameMs: Single;
        dMainThreadMs: Single;
        dRenderThreadMs: Single;
        dGpuMs: Single;
        iVramUsedMb: Integer;
        iVramBudgetMb: Integer;
        dPingMs: Single;
        dPacketLoss: Single;                // percentuale
        iBitsIn: Int64;
        iBitsOut: Int64;
        dServerFps: Single;
        dServerMinMs: Single;
        dServerMaxMs: Single;
        iServerHitches: Integer;
        iUniverseTimeMs: Int64;
        sShardId: string;
        sShardName: string;
    end;

    /// Un pacchetto completo della telemetria.
    TTelemetryFrame = record
        bHasActor: Boolean;
        rActor: TTlmActor;
        bHasVehicle: Boolean;
        rVehicle: TTlmVehicle;
        bHasWeapons: Boolean;
        rWeapons: TTlmWeapons;
        aEvents: TArray<TGameEventType>;
        // aggiunti con la 5.0.204
        bHasHeader: Boolean;
        iSequence: Int64;                   // numero progressivo del pacchetto
        iGameTimeMs: Int64;
        bHasTurret: Boolean;
        bTurretLightAmp: Boolean;           // luce amplificata della torretta
        bHasGame: Boolean;
        rGame: TTlmGame;
        /// Non decodificato: pacchetti persi dall'avvio, contati da TTelemetryStore con iSequence.
        iLostFrames: Int64;
    end;

    /// Stato della connessione con il gioco:
    ///   csConnecting  il gioco non risponde (non avviato o telemetria non attiva), nuovo tentativo a breve;
    ///   csConnected   collegati, in attesa del primo pacchetto;
    ///   csStreaming   i pacchetti arrivano;
    ///   csAuthFailed  il gioco ha rifiutato la passphrase (mancante o errata), nuovo tentativo a breve.
    TConnectionState = (csConnecting, csConnected, csStreaming, csAuthFailed);

    /// Esito di un comando inviato al gioco (TriggerGameAction, dalla PTU 5.0.205):
    ///   asOk             eseguito;
    ///   asUnknownAction  azione sconosciuta o non ammessa;
    ///   asMapInactive    la mappa dei comandi dell'azione non e' attiva (es. non seduti ai comandi);
    ///   asRateLimited    stessa azione ripetuta troppo presto;
    ///   asFailed         il gioco non e' riuscito a eseguirla;
    ///   asHoldNotAllowed l'azione non si puo' tenere premuta;
    ///   asFiltered       comandi esterni disattivati nel gioco (o azione filtrata);
    ///   asUnsupported    la versione del gioco non ha il comando (gRPC UNIMPLEMENTED);
    ///   asRejected       altro rifiuto gRPC (es. passphrase);
    ///   asNoResponse     nessuna risposta (connessione caduta o richiesta scaduta).
    TActionStatus = (asOk, asUnknownAction, asMapInactive, asRateLimited, asFailed, asHoldNotAllowed,
        asFiltered, asUnsupported, asRejected, asNoResponse);

    /// Comando da inviare al gioco (letto dal thread di rete).
    TActionRequest = record
        iId: Integer;           // numero della richiesta (per ritrovarne l'esito)
        sName: string;          // nome dell'azione (es. v_ifcs_gsafe_on)
        iHoldMs: Cardinal;      // durata della pressione (0 = pressione semplice)
        iTick: UInt64;          // momento della richiesta (TThread.GetTickCount64)
    end;

    /// Esito di un comando, in attesa che l'interfaccia lo legga.
    TActionResult = record
        iId: Integer;
        eStatus: TActionStatus;
        sMessage: string;
    end;

    /// Deposito condiviso tra il thread di rete e l'interfaccia (protetto da una sezione critica).
    TTelemetryStore = class
    private
        oFLock: TCriticalSection;
        rFFrame: TTelemetryFrame;
        aFEvents: TArray<TGameEventType>;
        iFSequence: Int64;
        iFFrameTick: UInt64;
        eFState: TConnectionState;
        sFMessage: string;
        iFLastGameSeq: Int64;       // numero progressivo dell'ultimo pacchetto (0 = nessuno)
        iFLostFrames: Int64;        // pacchetti persi dall'avvio (salti nel numero progressivo)
        aFRequests: TArray<TActionRequest>; // comandi da inviare (il piu' vecchio per primo)
        aFResults: TArray<TActionResult>;   // esiti non ancora letti
        iFLastActionId: Integer;    // ultimo numero di richiesta assegnato
    public
        constructor Create;
        destructor Destroy; override;
        /// Thread di rete: nuovo pacchetto ricevuto.
        procedure PublishFrame(const rAFrame: TTelemetryFrame);
        /// Thread di rete: nuovo stato della connessione con un eventuale messaggio (es. l'errore).
        procedure SetState(eAState: TConnectionState; const sAMessage: string = '');
        /// Interfaccia: copia l'ultimo pacchetto se e' piu' recente di iASequence (con gli eventi
        /// accumulati dall'ultima lettura) e aggiorna iASequence.
        function bTakeFrame(var rAFrame: TTelemetryFrame; var iASequence: Int64): Boolean;
        function eState: TConnectionState;
        function sMessage: string;
        /// Millisecondi dall'ultimo pacchetto (High(Int64) se non ne e' mai arrivato uno).
        function iMsSinceFrame: Int64;
        /// Interfaccia: accoda il comando sAName da inviare al gioco; restituisce il numero della richiesta.
        function iRequestAction(const sAName: string; iAHoldMs: Cardinal = 0): Integer;
        /// Thread di rete: preleva il comando successivo da inviare; False se non ce ne sono. Le richieste
        /// piu' vecchie di ACTION_MAX_AGE_MS non vengono inviate: ricevono l'esito asNoResponse.
        function bTakeActionRequest(out rARequest: TActionRequest): Boolean;
        /// Thread di rete: esito del comando iAId.
        procedure PublishActionResult(iAId: Integer; eAStatus: TActionStatus; const sAMessage: string = '');
        /// Interfaccia: esito del comando iAId se e' arrivato (lo toglie dalla coda).
        function bTakeActionResult(iAId: Integer; out eAStatus: TActionStatus; out sAMessage: string): Boolean;
    end;

const
    /// Numero di ciascun campo nello schema del gioco (PTU 5.0.202.205).
    DEFAULT_FIELD_TAGS: array[TTlmField] of Integer = (3, 4, 5, 6, 2, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11,
        12, 1, 2, 3, 1, 2, 3, 4, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 1, 2, 3, 4, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
        11, 12, 13, 14, 15, 16, 17, 18, 19, 1, 2, 1, 2, 1, 2, 3, 4, 5, 6, 7, 8, 9, 1, 2, 1, 2, 3, 4, 5, 6,
        7, 8, 9, 10, 1, 2, 1, 2, 1, 2, 3, 4, 5, 1, 2, 3, 4, 5, 6, 7, 8, 1, 2, 3, 4, 1, 2, 1, 1, 1, 2, 3, 1,
        2, 3, 4, 5, 7, 8, 9, 10, 1, 2, 3, 4, 1, 2, 3,
        // aggiunti con la 5.0.204
        1, 8, 9, 1, 2, 13, 1, 2, 3, 4, 5, 6, 1, 2, 5, 6, 7, 8, 9, 1, 2, 3, 1, 2, 1, 2, 3, 4, 5, 6, 7, 1, 1,
        1, 2, 3, 5, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2, 1, 2, 3, 4, 1, 2, 3, 4);

    /// porta predefinita del server della telemetria del gioco (grpc.client.server.port)
    TLM_DEFAULT_PORT = 2942;
    /// file con le correzioni dei numeri dei campi (accanto all'exe)
    FIELD_TAGS_FILE = 'HoloTelemetry.campi.ini';
    /// eta' massima di un comando non ancora inviato: piu' vecchio non parte piu' (es. dopo una
    /// riconnessione), perche' eseguirlo in ritardo sorprenderebbe il giocatore
    ACTION_MAX_AGE_MS = 2000;

/// Decodifica un messaggio TelemetryStreamResponse in rAFrame (che deve arrivare azzerato).
procedure DecodeTelemetry(pAData: PByte; iASize: Integer; var rAFrame: TTelemetryFrame);
/// Legge dal file le correzioni dei numeri dei campi; restituisce quante ne ha applicate.
function iLoadFieldTags(const sAFileName: string): Integer;
/// Numero del campo nello schema in uso.
function iFieldTag(eAField: TTlmField): Integer;
/// Porta un valore espresso come frazione (0..1) o come percentuale (0..100) nell'intervallo 0..1.
function dNormalizeRatio(dAValue: Single): Single;
/// Esito di TriggerGameActionResponse.status (enum TriggerGameActionStatus del gioco).
function eActionStatusOf(iAStatus: Integer): TActionStatus;

implementation

uses
    System.Math, System.IniFiles, System.TypInfo, Holo.Proto;

const
    /// campi delle spie, dei sistemi alimentati e delle opzioni, nello stesso ordine degli enumerati
    ANNUNCIATOR_FIELDS: array[TAnnunciator] of TTlmField = (tfAnPwr, tfAnWpn, tfAnThr, tfAnShld, tfAnCool,
        tfAnQdrv, tfAnRadr, tfAnProx, tfAnHit, tfAnMisl);
    POWER_FIELDS: array[TPowerSystem] of TTlmField = (tfPwPowerplants, tfPwEngines, tfPwWeapons,
        tfPwCoolers, tfPwLifeSupport, tfPwGravity, tfPwSensors, tfPwShieldGen, tfPwShieldEmit);
    IFCS_FIELDS: array[TIfcsSetting] of TTlmField = (tfSetCoupled, tfSetEsp, tfSetGravityComp, tfSetGSafe,
        tfSetCruise, tfSetSpeedLimiter, tfSetProximity, tfSetProxLanding, tfSetStability, tfSetCore,
        tfSetWindComp, tfSetCommand);
    FLIGHT_OPTION_FIELDS: array[TFlightOption] of TTlmField = (tfSetSpaceBrakeBoost, tfSetAdvHudScm,
        tfSetAdvHudNav, tfSetAdvHudLabels, tfSetCoursePrediction, tfSetGSafeOffByBoost, tfSetLightAmp);
    WEAPON_OPTION_FIELDS: array[TWeaponOption] of TTlmField = (tfWoFallbackConvergence, tfWoMagnifiedUi,
        tfWoPrecisionLines, tfWoStaggeredFire, tfWoLagPips, tfWoSinglePips, tfWoFadingPips,
        tfWoGimbalsLocked);

    /// eventi conservati al massimo tra due letture dell'interfaccia
    MAX_PENDING_EVENTS = 256;
    /// comandi in coda e esiti non letti al massimo (i piu' vecchi vengono scartati)
    MAX_PENDING_ACTIONS = 16;

var
    aGFieldTags: array[TTlmField] of Integer;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iFieldTag
//** Parametri di ingresso: eAField: TTlmField
//** Parametri di uscita: Result: Integer
//** Scopo: Numero del campo nello schema in uso (predefinito o corretto da HoloTelemetry.campi.ini).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iFieldTag(eAField: TTlmField): Integer;
begin
    Result := aGFieldTags[eAField];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iLoadFieldTags
//** Parametri di ingresso: sAFileName: string
//** Parametri di uscita: Result: Integer
//** Scopo: Applicare le correzioni dei numeri dei campi lette dal file.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: per ogni campo cerca nella sezione [Campi] la chiave con il
//** nome dell'enumerato senza "tf" (es. tfInSpeed -> InSpeed); un valore tra
//** 1 e 536870911 (massimo di protobuf) sostituisce il numero predefinito.
//** Restituisce quante correzioni ha applicato (0 se il file non esiste).
//***********************************************************************************************************
//***********************************************************************************************************
function iLoadFieldTags(const sAFileName: string): Integer;
var
    oIni: TMemIniFile;
    eField: TTlmField;
    sKey: string;
    iTag: Integer;
begin
    Result := 0;
    if not FileExists(sAFileName) then
        Exit;
    oIni := TMemIniFile.Create(sAFileName, TEncoding.UTF8);
    try
        for eField := Low(TTlmField) to High(TTlmField) do
        begin
            sKey := Copy(GetEnumName(TypeInfo(TTlmField), Ord(eField)), 3, MaxInt);
            iTag := oIni.ReadInteger('Campi', sKey, 0);
            if (iTag >= 1) and (iTag <= 536870911) then
            begin
                aGFieldTags[eField] := iTag;
                Inc(Result);
            end;
        end;
    finally
        oIni.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: dNormalizeRatio
//** Parametri di ingresso: dAValue: Single
//** Parametri di uscita: Result: Single
//** Scopo: Portare nell'intervallo 0..1 un valore che il gioco puo' esprimere come frazione o come
//**        percentuale.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: lo schema non indica le unita' di misura: un valore oltre
//** 1 viene considerato una percentuale (diviso per 100); il risultato e'
//** limitato tra 0 e 1.
//***********************************************************************************************************
//***********************************************************************************************************
function dNormalizeRatio(dAValue: Single): Single;
begin
    if dAValue > 1.0001 then
        dAValue := dAValue / 100;
    Result := EnsureRange(dAValue, 0, 1);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iEnumValue
//** Parametri di ingresso: iAValue: Int64; iAHigh: Integer
//** Parametri di uscita: Result: Integer
//** Scopo: Controllare il valore di un enumerato letto dal messaggio.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: un valore fuori dall'intervallo 0..iAHigh (aggiunto da CIG
//** in una versione successiva) diventa 0, cioe' "non specificato".
//***********************************************************************************************************
//***********************************************************************************************************
function iEnumValue(iAValue: Int64; iAHigh: Integer): Integer;
begin
    if (iAValue < 0) or (iAValue > iAHigh) then
        Result := 0
    else
        Result := Integer(iAValue);
end;

//** Decodifica dei messaggi ********************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeGauge
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAGauge: TTlmGauge
//** Scopo: Leggere un messaggio Gauge (valore attuale e massimo).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeGauge(rAReader: TProtoReader; var rAGauge: TTlmGauge);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfGaCurrent) then
            rAGauge.dCurrent := rAReader.dReadFloat
        else if iField = iFieldTag(tfGaMax) then
            rAGauge.dMax := rAReader.dReadFloat
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeAvailability
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAValue: TTlmAvailability
//** Scopo: Leggere un messaggio Availability (impostazione disponibile / attiva).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeAvailability(rAReader: TProtoReader; var rAValue: TTlmAvailability);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAbEnabled) then
            rAValue.bEnabled := rAReader.bReadBool
        else if iField = iFieldTag(tfAbActive) then
            rAValue.bActive := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeFlightState
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAFlight: TTlmFlight
//** Scopo: Leggere VehicleFlightState (atterrato, carrello, VTOL, trasformazione).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeFlightState(rAReader: TProtoReader; var rAFlight: TTlmFlight);
var
    iField, iHigh: Integer;
begin
    iHigh := Ord(High(TDeploymentState));
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfFsLanded) then
            rAFlight.bLanded := rAReader.bReadBool
        else if iField = iFieldTag(tfFsGear) then
            rAFlight.eGear := TDeploymentState(iEnumValue(rAReader.iReadInt, iHigh))
        else if iField = iFieldTag(tfFsVtol) then
            rAFlight.eVtol := TDeploymentState(iEnumValue(rAReader.iReadInt, iHigh))
        else if iField = iFieldTag(tfFsTransform) then
            rAFlight.eTransform := TDeploymentState(iEnumValue(rAReader.iReadInt, iHigh))
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeBoost
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAFlight: TTlmFlight
//** Scopo: Leggere VehicleThrusterBoost (boost inserito, potenza, riserva, critico).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeBoost(rAReader: TProtoReader; var rAFlight: TTlmFlight);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfBoEngaged) then
            rAFlight.bBoostEngaged := rAReader.bReadBool
        else if iField = iFieldTag(tfBoOutput) then
            rAFlight.dBoostOutput := rAReader.dReadFloat
        else if iField = iFieldTag(tfBoReserves) then
            rAFlight.dBoostReserves := rAReader.dReadFloat
        else if iField = iFieldTag(tfBoCritical) then
            rAFlight.bBoostCritical := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeInstruments
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAFlight: TTlmFlight
//** Scopo: Leggere VehicleFlightInstruments (velocita', carburanti, G, boost, quote, rotta).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeInstruments(rAReader: TProtoReader; var rAFlight: TTlmFlight);
var
    iField: Integer;
begin
    rAFlight.bHasInstruments := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfInSpeed) then
            rAFlight.dSpeed := rAReader.dReadFloat
        else if iField = iFieldTag(tfInHydrogen) then
            rAFlight.dHydrogen := rAReader.dReadFloat
        else if iField = iFieldTag(tfInQuantum) then
            rAFlight.dQuantum := rAReader.dReadFloat
        else if iField = iFieldTag(tfInGMeter) then
        begin
            rAFlight.bHasGMeter := True;
            DecodeGauge(rAReader.rReadMessage, rAFlight.rGMeter);
        end
        else if iField = iFieldTag(tfInBoost) then
            DecodeBoost(rAReader.rReadMessage, rAFlight)
        else if iField = iFieldTag(tfInAltitude) then
            rAFlight.dAltitude := rAReader.dReadFloat
        else if iField = iFieldTag(tfInRadarAltitude) then
            rAFlight.dRadarAltitude := rAReader.dReadFloat
        else if iField = iFieldTag(tfInVerticalSpeed) then
            rAFlight.dVerticalSpeed := rAReader.dReadFloat
        else if iField = iFieldTag(tfInAtmDensity) then
            rAFlight.dAtmDensity := rAReader.dReadFloat
        else if iField = iFieldTag(tfInHeading) then
            rAFlight.dHeading := rAReader.dReadFloat
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeFlightSettings
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAFlight: TTlmFlight
//** Scopo: Leggere VehicleFlightSettings (impostazioni IFCS e opzioni dell'HUD).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: i campi sono cercati nelle tabelle IFCS_FIELDS (messaggi
//** Availability) e FLIGHT_OPTION_FIELDS (booleani).
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeFlightSettings(rAReader: TProtoReader; var rAFlight: TTlmFlight);
var
    iField: Integer;
    eSetting: TIfcsSetting;
    eOption: TFlightOption;
    bFound: Boolean;
begin
    rAFlight.bHasSettings := True;
    while rAReader.bNextField(iField) do
    begin
        bFound := False;
        for eSetting := Low(TIfcsSetting) to High(TIfcsSetting) do
            if iField = iFieldTag(IFCS_FIELDS[eSetting]) then
            begin
                DecodeAvailability(rAReader.rReadMessage, rAFlight.aIfcs[eSetting]);
                bFound := True;
                Break;
            end;
        if not bFound then
            for eOption := Low(TFlightOption) to High(TFlightOption) do
                if iField = iFieldTag(FLIGHT_OPTION_FIELDS[eOption]) then
                begin
                    rAFlight.aOptions[eOption] := rAReader.bReadBool;
                    bFound := True;
                    Break;
                end;
        if not bFound then
            rAReader.SkipField;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeFlight
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAFlight: TTlmFlight
//** Scopo: Leggere VehicleFlight (stato, impostazioni e strumenti).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeFlight(rAReader: TProtoReader; var rAFlight: TTlmFlight);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfVfState) then
            DecodeFlightState(rAReader.rReadMessage, rAFlight)
        else if iField = iFieldTag(tfVfSettings) then
            DecodeFlightSettings(rAReader.rReadMessage, rAFlight)
        else if iField = iFieldTag(tfVfInstruments) then
            DecodeInstruments(rAReader.rReadMessage, rAFlight)
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeDoors
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleDoorState (porte aperte / chiuse, bloccate / sbloccate).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeDoors(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
begin
    rAVehicle.bHasDoors := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfDoOpen) then
            rAVehicle.eDoorOpen := TDoorOpenState(iEnumValue(rAReader.iReadInt, Ord(High(TDoorOpenState))))
        else if iField = iFieldTag(tfDoLock) then
            rAVehicle.eDoorLock := TDoorLockState(iEnumValue(rAReader.iReadInt, Ord(High(TDoorLockState))))
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeAnnunciators
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleAnnunciator (stato delle dieci spie del pannello).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeAnnunciators(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
    eLamp: TAnnunciator;
    bFound: Boolean;
begin
    rAVehicle.bHasAnnunciators := True;
    while rAReader.bNextField(iField) do
    begin
        bFound := False;
        for eLamp := Low(TAnnunciator) to High(TAnnunciator) do
            if iField = iFieldTag(ANNUNCIATOR_FIELDS[eLamp]) then
            begin
                rAVehicle.aAnnunciators[eLamp] := TAnnunciatorState(iEnumValue(rAReader.iReadInt,
                    Ord(High(TAnnunciatorState))));
                bFound := True;
                Break;
            end;
        if not bFound then
            rAReader.SkipField;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodePower
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehiclePowerState (sistemi alimentati, uno per campo booleano).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodePower(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
    eSystem: TPowerSystem;
    bFound: Boolean;
begin
    rAVehicle.bHasPower := True;
    while rAReader.bNextField(iField) do
    begin
        bFound := False;
        for eSystem := Low(TPowerSystem) to High(TPowerSystem) do
            if iField = iFieldTag(POWER_FIELDS[eSystem]) then
            begin
                rAVehicle.aPower[eSystem] := rAReader.bReadBool;
                bFound := True;
                Break;
            end;
        if not bFound then
            rAReader.SkipField;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeShields
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleShields (livello complessivo e livello di ogni faccia).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeShields(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
begin
    rAVehicle.bHasShields := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfShLevel) then
            rAVehicle.dShieldLevel := rAReader.dReadFloat
        else if iField = iFieldTag(tfShFaces) then
            rAVehicle.aShieldFaces := rAVehicle.aShieldFaces + rAReader.aReadFloats
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeMasterMode
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleMasterModeState (NAV / SCM / STEALTH e spool).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeMasterMode(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
begin
    rAVehicle.bHasMasterMode := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfMmMode) then
            rAVehicle.eMasterMode := TMasterMode(iEnumValue(rAReader.iReadInt, Ord(High(TMasterMode))))
        else if iField = iFieldTag(tfMmSpooled) then
            rAVehicle.bSpooled := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sDecodeLocationName
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: Result: string
//** Scopo: Leggere un LocationName e restituirne il nome da mostrare.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: il nome visualizzato (display_name); se manca, l'id.
//***********************************************************************************************************
//***********************************************************************************************************
function sDecodeLocationName(rAReader: TProtoReader): string;
var
    iField: Integer;
    sId: string;
begin
    Result := '';
    sId := '';
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfLnName) then
            Result := rAReader.sReadString
        else if iField = iFieldTag(tfLnId) then
            sId := rAReader.sReadString
        else
            rAReader.SkipField;
    if Result = '' then
        Result := sId;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeQuantum
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleQuantumTravel (stato, carica, calibrazione, destinazione, arrivo, distanza).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: carica e calibrazione passano da dNormalizeRatio, cosi'
//** vanno bene sia come frazione sia come percentuale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeQuantum(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
begin
    rAVehicle.bHasQuantum := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfQtState) then
            rAVehicle.eQuantumState := TQuantumState(iEnumValue(rAReader.iReadInt, Ord(High(TQuantumState))))
        else if iField = iFieldTag(tfQtSpool) then
            rAVehicle.dQtSpool := dNormalizeRatio(rAReader.dReadFloat)
        else if iField = iFieldTag(tfQtCalibration) then
            rAVehicle.dQtCalibration := dNormalizeRatio(rAReader.dReadFloat)
        else if iField = iFieldTag(tfQtDestination) then
            rAVehicle.sQtDestination := sDecodeLocationName(rAReader.rReadMessage)
        else if iField = iFieldTag(tfQtEta) then
            rAVehicle.dQtEta := rAReader.dReadFloat
        else if iField = iFieldTag(tfQtDistance) then
            rAVehicle.dQtDistance := rAReader.dReadDouble
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeVehicleState
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleState (dati della nave e dei suoi sistemi, viaggio quantico compreso).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeVehicleState(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfVsName) then
            rAVehicle.sName := rAReader.sReadString
        else if iField = iFieldTag(tfVsClassName) then
            rAVehicle.sClassName := rAReader.sReadString
        else if iField = iFieldTag(tfVsManufacturer) then
            rAVehicle.sManufacturer := rAReader.sReadString
        else if iField = iFieldTag(tfVsType) then
            rAVehicle.eType := TVehicleType(iEnumValue(rAReader.iReadInt, Ord(High(TVehicleType))))
        else if iField = iFieldTag(tfVsLights) then
            rAVehicle.bLights := rAReader.bReadBool
        else if iField = iFieldTag(tfVsDoors) then
            DecodeDoors(rAReader.rReadMessage, rAVehicle)
        else if iField = iFieldTag(tfVsAnnunciators) then
            DecodeAnnunciators(rAReader.rReadMessage, rAVehicle)
        else if iField = iFieldTag(tfVsFlight) then
        begin
            rAVehicle.bHasFlight := True;
            DecodeFlight(rAReader.rReadMessage, rAVehicle.rFlight);
        end
        else if iField = iFieldTag(tfVsPower) then
            DecodePower(rAReader.rReadMessage, rAVehicle)
        else if iField = iFieldTag(tfVsShields) then
            DecodeShields(rAReader.rReadMessage, rAVehicle)
        else if iField = iFieldTag(tfVsHealth) then
            rAVehicle.dHealth := rAReader.dReadFloat
        else if iField = iFieldTag(tfVsMasterMode) then
            DecodeMasterMode(rAReader.rReadMessage, rAVehicle)
        else if iField = iFieldTag(tfVsQuantum) then
            DecodeQuantum(rAReader.rReadMessage, rAVehicle)
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeVehicleFrame
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAVehicle: TTlmVehicle
//** Scopo: Leggere VehicleFrame (contiene lo stato della nave).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeVehicleFrame(rAReader: TProtoReader; var rAVehicle: TTlmVehicle);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfVehicleState) then
            DecodeVehicleState(rAReader.rReadMessage, rAVehicle)
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeWeapon
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAWeapon: TTlmWeapon
//** Scopo: Leggere WeaponState (nome, alimentata, pronta, nel preset).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeWeapon(rAReader: TProtoReader; var rAWeapon: TTlmWeapon);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfWsName) then
            rAWeapon.sName := rAReader.sReadString
        else if iField = iFieldTag(tfWsPowered) then
            rAWeapon.bPowered := rAReader.bReadBool
        else if iField = iFieldTag(tfWsReady) then
            rAWeapon.bReady := rAReader.bReadBool
        else if iField = iFieldTag(tfWsInPreset) then
            rAWeapon.bInPreset := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeCountermeasures
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAWeapons: TTlmWeapons
//** Scopo: Leggere un elemento Countermeasures e sommarlo al totale del suo tipo.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeCountermeasures(rAReader: TProtoReader; var rAWeapons: TTlmWeapons);
var
    iField, iAmount: Integer;
    eType: TCountermeasureType;
begin
    eType := ctUnknown;
    iAmount := 0;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfCmType) then
            eType := TCountermeasureType(iEnumValue(rAReader.iReadInt, Ord(High(TCountermeasureType))))
        else if iField = iFieldTag(tfCmAmount) then
            iAmount := Integer(EnsureRange(rAReader.iReadInt, 0, MaxInt))
        else
            rAReader.SkipField;
    case eType of
        ctDecoy:
            Inc(rAWeapons.iDecoys, iAmount);
        ctNoise:
            Inc(rAWeapons.iNoise, iAmount);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeWeaponSettings
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAWeapons: TTlmWeapons
//** Scopo: Leggere WeaponsSettings (opzioni booleane, es. gimbal bloccati).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeWeaponSettings(rAReader: TProtoReader; var rAWeapons: TTlmWeapons);
var
    iField: Integer;
    eOption: TWeaponOption;
    bFound: Boolean;
begin
    while rAReader.bNextField(iField) do
    begin
        bFound := False;
        for eOption := Low(TWeaponOption) to High(TWeaponOption) do
            if iField = iFieldTag(WEAPON_OPTION_FIELDS[eOption]) then
            begin
                rAWeapons.aOptions[eOption] := rAReader.bReadBool;
                bFound := True;
                Break;
            end;
        if not bFound then
            rAReader.SkipField;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeWeapons
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAWeapons: TTlmWeapons
//** Scopo: Leggere WeaponsFrame (preset, armi, contromisure e opzioni).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeWeapons(rAReader: TProtoReader; var rAWeapons: TTlmWeapons);
var
    iField: Integer;
    rWeapon: TTlmWeapon;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfWfSettings) then
            DecodeWeaponSettings(rAReader.rReadMessage, rAWeapons)
        else if iField = iFieldTag(tfWfPresetIndex) then
            rAWeapons.iPresetIndex := Integer(EnsureRange(rAReader.iReadInt, 0, MaxInt))
        else if iField = iFieldTag(tfWfPresetName) then
            rAWeapons.sPresetName := rAReader.sReadString
        else if iField = iFieldTag(tfWfWeapons) then
        begin
            rWeapon := Default(TTlmWeapon);
            DecodeWeapon(rAReader.rReadMessage, rWeapon);
            SetLength(rAWeapons.aWeapons, Length(rAWeapons.aWeapons) + 1);
            rAWeapons.aWeapons[High(rAWeapons.aWeapons)] := rWeapon;
        end
        else if iField = iFieldTag(tfWfCountermeasures) then
            DecodeCountermeasures(rAReader.rReadMessage, rAWeapons)
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeEvents
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: aAEvents: TArray<TGameEventType>
//** Scopo: Leggere EventsFrame (lista degli eventi GameEvent del pacchetto).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeEvents(rAReader: TProtoReader; var aAEvents: TArray<TGameEventType>);
var
    iField, iEventField: Integer;
    rEvent: TProtoReader;
    eEvent: TGameEventType;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfEvEvents) then
        begin
            eEvent := geUnknown;
            rEvent := rAReader.rReadMessage;
            while rEvent.bNextField(iEventField) do
                if iEventField = iFieldTag(tfEvType) then
                    eEvent := TGameEventType(iEnumValue(rEvent.iReadInt, Ord(High(TGameEventType))))
                else
                    rEvent.SkipField;
            SetLength(aAEvents, Length(aAEvents) + 1);
            aAEvents[High(aAEvents)] := eEvent;
        end
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeVitals
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ActorVitals (salute, ossigeno, fame, sete, temperatura, battito, ...).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeVitals(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField: Integer;
begin
    rAActor.bHasVitals := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAvHealth) then
            DecodeGauge(rAReader.rReadMessage, rAActor.rHealth)
        else if iField = iFieldTag(tfAvOxygen) then
            DecodeGauge(rAReader.rReadMessage, rAActor.rOxygen)
        else if iField = iFieldTag(tfAvHunger) then
            DecodeGauge(rAReader.rReadMessage, rAActor.rHunger)
        else if iField = iFieldTag(tfAvThirst) then
            DecodeGauge(rAReader.rReadMessage, rAActor.rThirst)
        else if iField = iFieldTag(tfAvBodyTemp) then
            DecodeGauge(rAReader.rReadMessage, rAActor.rBodyTemp)
        else if iField = iFieldTag(tfAvHeartRate) then
            rAActor.dHeartRate := rAReader.dReadFloat
        else if iField = iFieldTag(tfAvGravity) then
            rAActor.dGravity := rAReader.dReadFloat
        else if iField = iFieldTag(tfAvPressure) then
            rAActor.dPressure := rAReader.dReadFloat
        else if iField = iFieldTag(tfAvIntoxication) then
            rAActor.iIntoxication := Integer(EnsureRange(rAReader.iReadInt, -MaxInt, MaxInt))
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeLocation
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ActorLocation (luoghi dal piu' generale al piu' preciso, giurisdizione, armistizio).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeLocation(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField: Integer;
begin
    rAActor.bHasLocation := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAlHierarchy) then
            rAActor.aLocation := rAActor.aLocation + [sDecodeLocationName(rAReader.rReadMessage)]
        else if iField = iFieldTag(tfAlJurisdiction) then
            rAActor.sJurisdiction := sDecodeLocationName(rAReader.rReadMessage)
        else if iField = iFieldTag(tfAlArmistice) then
            rAActor.bArmistice := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeContractDetails
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ContractDetails (titolo, committente, obiettivo corrente, avanzamento, scadenza).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: l'obiettivo corrente e' un ContractObjective con il solo
//** testo, letto qui con un ciclo interno.
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeContractDetails(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField, iSub: Integer;
    rObjective: TProtoReader;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfCdId) then
            rAActor.sContractId := rAReader.sReadString
        else if iField = iFieldTag(tfCdTitle) then
            rAActor.sContractTitle := rAReader.sReadString
        else if iField = iFieldTag(tfCdGiver) then
            rAActor.sContractGiver := rAReader.sReadString
        else if iField = iFieldTag(tfCdObjective) then
        begin
            rObjective := rAReader.rReadMessage;
            while rObjective.bNextField(iSub) do
                if iSub = iFieldTag(tfCoText) then
                    rAActor.sContractObjective := rObjective.sReadString
                else
                    rObjective.SkipField;
        end
        else if iField = iFieldTag(tfCdDone) then
            rAActor.iObjectivesDone := Integer(EnsureRange(rAReader.iReadInt, 0, MaxInt))
        else if iField = iFieldTag(tfCdTotal) then
            rAActor.iObjectivesTotal := Integer(EnsureRange(rAReader.iReadInt, 0, MaxInt))
        else if iField = iFieldTag(tfCdEndsAt) then
            rAActor.iContractEndsMs := rAReader.iReadInt
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeContract
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ActorContract (contratto tracciato).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: il contratto c'e' solo se il messaggio contiene i
//** dettagli; la revisione non serve ai widget.
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeContract(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAcDetails) then
        begin
            rAActor.bHasContract := True;
            DecodeContractDetails(rAReader.rReadMessage, rAActor);
        end
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeActorState
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ActorState (a piedi / EVA / seduto, ruolo, sedile, saldo aUEC e, dalla 5.0.204,
//**        modalita' operativa, posizione, contratto, crime stat, nome).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeActorState(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField: Integer;
begin
    rAActor.bHasState := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAsLocomotion) then
            rAActor.eLocomotion := TLocomotion(iEnumValue(rAReader.iReadInt, Ord(High(TLocomotion))))
        else if iField = iFieldTag(tfAsCrewRole) then
            rAActor.eCrewRole := TCrewRole(iEnumValue(rAReader.iReadInt, Ord(High(TCrewRole))))
        else if iField = iFieldTag(tfAsSeatName) then
            rAActor.sSeatName := rAReader.sReadString
        else if iField = iFieldTag(tfAsUecBalance) then
            rAActor.iUecBalance := rAReader.iReadInt
        else if iField = iFieldTag(tfAsOperatorMode) then
            rAActor.eOperatorMode := TOperatorMode(iEnumValue(rAReader.iReadInt, Ord(High(TOperatorMode))))
        else if iField = iFieldTag(tfAsLocation) then
            DecodeLocation(rAReader.rReadMessage, rAActor)
        else if iField = iFieldTag(tfAsContract) then
            DecodeContract(rAReader.rReadMessage, rAActor)
        else if iField = iFieldTag(tfAsCrimeStat) then
            rAActor.iCrimeStat := Integer(EnsureRange(rAReader.iReadInt, 0, 99))
        else if iField = iFieldTag(tfAsPlayerName) then
            rAActor.sPlayerName := rAReader.sReadString
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeEnvironment
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ActorEnvironment (temperatura esterna, radiazioni, aria respirabile).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeEnvironment(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField: Integer;
begin
    rAActor.bHasEnvironment := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAeExternalTemp) then
            rAActor.dExternalTemp := rAReader.dReadFloat
        else if iField = iFieldTag(tfAeRadiation) then
            rAActor.dRadiation := rAReader.dReadFloat
        else if iField = iFieldTag(tfAeBreathable) then
            rAActor.bBreathable := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeActor
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAActor: TTlmActor
//** Scopo: Leggere ActorFrame (parametri vitali, stato e ambiente del personaggio).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeActor(rAReader: TProtoReader; var rAActor: TTlmActor);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfAfVitals) then
            DecodeVitals(rAReader.rReadMessage, rAActor)
        else if iField = iFieldTag(tfAfState) then
            DecodeActorState(rAReader.rReadMessage, rAActor)
        else if iField = iFieldTag(tfAfEnvironment) then
            DecodeEnvironment(rAReader.rReadMessage, rAActor)
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeDebugInfo
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAGame: TTlmGame
//** Scopo: Leggere GameDebugInfo (prestazioni del client, memoria video, rete, server, shard).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: memoria video, rete e server sono sotto-messaggi letti
//** qui con un ciclo interno ciascuno.
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeDebugInfo(rAReader: TProtoReader; var rAGame: TTlmGame);
var
    iField, iSub: Integer;
    rSub: TProtoReader;
begin
    rAGame.bHasDebug := True;
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfDbFps) then
            rAGame.dFps := rAReader.dReadFloat
        else if iField = iFieldTag(tfDbFrameMs) then
            rAGame.dFrameMs := rAReader.dReadFloat
        else if iField = iFieldTag(tfDbMainMs) then
            rAGame.dMainThreadMs := rAReader.dReadFloat
        else if iField = iFieldTag(tfDbRenderMs) then
            rAGame.dRenderThreadMs := rAReader.dReadFloat
        else if iField = iFieldTag(tfDbGpuMs) then
            rAGame.dGpuMs := rAReader.dReadFloat
        else if iField = iFieldTag(tfDbVram) then
        begin
            rSub := rAReader.rReadMessage;
            while rSub.bNextField(iSub) do
                if iSub = iFieldTag(tfVmUsed) then
                    rAGame.iVramUsedMb := Integer(EnsureRange(rSub.iReadInt, 0, MaxInt))
                else if iSub = iFieldTag(tfVmBudget) then
                    rAGame.iVramBudgetMb := Integer(EnsureRange(rSub.iReadInt, 0, MaxInt))
                else
                    rSub.SkipField;
        end
        else if iField = iFieldTag(tfDbNetwork) then
        begin
            rSub := rAReader.rReadMessage;
            while rSub.bNextField(iSub) do
                if iSub = iFieldTag(tfNsPing) then
                    rAGame.dPingMs := rSub.dReadFloat
                else if iSub = iFieldTag(tfNsLoss) then
                    rAGame.dPacketLoss := rSub.dReadFloat
                else if iSub = iFieldTag(tfNsBitsIn) then
                    rAGame.iBitsIn := rSub.iReadInt
                else if iSub = iFieldTag(tfNsBitsOut) then
                    rAGame.iBitsOut := rSub.iReadInt
                else
                    rSub.SkipField;
        end
        else if iField = iFieldTag(tfDbServer) then
        begin
            rSub := rAReader.rReadMessage;
            while rSub.bNextField(iSub) do
                if iSub = iFieldTag(tfSpFps) then
                    rAGame.dServerFps := rSub.dReadFloat
                else if iSub = iFieldTag(tfSpMinMs) then
                    rAGame.dServerMinMs := rSub.dReadFloat
                else if iSub = iFieldTag(tfSpMaxMs) then
                    rAGame.dServerMaxMs := rSub.dReadFloat
                else if iSub = iFieldTag(tfSpHitches) then
                    rAGame.iServerHitches := Integer(EnsureRange(rSub.iReadInt, 0, MaxInt))
                else
                    rSub.SkipField;
        end
        else if iField = iFieldTag(tfDbUniverseTime) then
            rAGame.iUniverseTimeMs := rAReader.iReadInt
        else if iField = iFieldTag(tfDbShardId) then
            rAGame.sShardId := rAReader.sReadString
        else if iField = iFieldTag(tfDbShardName) then
            rAGame.sShardName := rAReader.sReadString
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeGame
//** Parametri di ingresso: rAReader: TProtoReader
//** Parametri di uscita: rAGame: TTlmGame
//** Scopo: Leggere GameFrame (stato della partita, menu aperto, modalita' di gioco, prestazioni).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeGame(rAReader: TProtoReader; var rAGame: TTlmGame);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if iField = iFieldTag(tfGfState) then
            rAGame.eState := TGameState(iEnumValue(rAReader.iReadInt, Ord(High(TGameState))))
        else if iField = iFieldTag(tfGfMenuOpen) then
            rAGame.bMenuOpen := rAReader.bReadBool
        else if iField = iFieldTag(tfGfGameMode) then
            rAGame.sGameMode := rAReader.sReadString
        else if iField = iFieldTag(tfGfDebug) then
            DecodeDebugInfo(rAReader.rReadMessage, rAGame)
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeHeaderAndTurret
//** Parametri di ingresso: rAReader: TProtoReader; iAKind: Integer
//** Parametri di uscita: rAFrame: TTelemetryFrame
//** Scopo: Leggere FrameHeader (iAKind = 0: numero progressivo e ora di gioco) o TurretFrame
//**        (iAKind = 1: luce amplificata).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeHeaderAndTurret(rAReader: TProtoReader; iAKind: Integer; var rAFrame: TTelemetryFrame);
var
    iField: Integer;
begin
    while rAReader.bNextField(iField) do
        if (iAKind = 0) and (iField = iFieldTag(tfHdSequence)) then
            rAFrame.iSequence := rAReader.iReadInt
        else if (iAKind = 0) and (iField = iFieldTag(tfHdGameTime)) then
            rAFrame.iGameTimeMs := rAReader.iReadInt
        else if (iAKind = 1) and (iField = iFieldTag(tfTuLightAmp)) then
            rAFrame.bTurretLightAmp := rAReader.bReadBool
        else
            rAReader.SkipField;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: DecodeTelemetry
//** Parametri di ingresso: pAData: PByte; iASize: Integer
//** Parametri di uscita: rAFrame: TTelemetryFrame
//** Scopo: Decodificare un messaggio TelemetryStreamResponse.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: rAFrame deve arrivare azzerato (Default): i blocchi
//** presenti nel messaggio accendono il loro flag bHas...; il ritorno di
//** forza, non usato dai widget, viene saltato. Un messaggio non valido
//** solleva EProtoError (Holo.Proto).
//***********************************************************************************************************
//***********************************************************************************************************
procedure DecodeTelemetry(pAData: PByte; iASize: Integer; var rAFrame: TTelemetryFrame);
var
    rReader: TProtoReader;
    iField: Integer;
begin
    rReader := TProtoReader.rCreate(pAData, iASize);
    while rReader.bNextField(iField) do
        if iField = iFieldTag(tfRespVehicle) then
        begin
            rAFrame.bHasVehicle := True;
            DecodeVehicleFrame(rReader.rReadMessage, rAFrame.rVehicle);
        end
        else if iField = iFieldTag(tfRespWeapons) then
        begin
            rAFrame.bHasWeapons := True;
            DecodeWeapons(rReader.rReadMessage, rAFrame.rWeapons);
        end
        else if iField = iFieldTag(tfRespEvents) then
            DecodeEvents(rReader.rReadMessage, rAFrame.aEvents)
        else if iField = iFieldTag(tfRespActor) then
        begin
            rAFrame.bHasActor := True;
            DecodeActor(rReader.rReadMessage, rAFrame.rActor);
        end
        else if iField = iFieldTag(tfRespHeader) then
        begin
            rAFrame.bHasHeader := True;
            DecodeHeaderAndTurret(rReader.rReadMessage, 0, rAFrame);
        end
        else if iField = iFieldTag(tfRespTurret) then
        begin
            rAFrame.bHasTurret := True;
            DecodeHeaderAndTurret(rReader.rReadMessage, 1, rAFrame);
        end
        else if iField = iFieldTag(tfRespGame) then
        begin
            rAFrame.bHasGame := True;
            DecodeGame(rReader.rReadMessage, rAFrame.rGame);
        end
        else
            rReader.SkipField;
end;

//** TTlmGauge **********************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTlmGauge.dRatio
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Rapporto tra valore attuale e massimo, limitato tra 0 e 1.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: senza un massimo valido (0 o negativo) il valore attuale
//** viene interpretato come frazione o percentuale (dNormalizeRatio).
//***********************************************************************************************************
//***********************************************************************************************************
function TTlmGauge.dRatio: Single;
begin
    if dMax > 0 then
        Result := EnsureRange(dCurrent / dMax, 0, 1)
    else
        Result := dNormalizeRatio(dCurrent);
end;

//** TTelemetryStore ****************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryStore.Create
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare il deposito vuoto (nessun pacchetto, in attesa del gioco).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
constructor TTelemetryStore.Create;
begin
    inherited Create;
    oFLock := TCriticalSection.Create;
    eFState := csConnecting;
    iFSequence := 0;
    iFFrameTick := 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryStore.Destroy
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare la sezione critica.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
destructor TTelemetryStore.Destroy;
begin
    FreeAndNil(oFLock);
    inherited;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryStore.PublishFrame
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: nessuno
//** Scopo: Memorizzare il pacchetto appena ricevuto (chiamata dal thread di rete).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: il pacchetto sostituisce il precedente; i suoi eventi si
//** aggiungono a quelli non ancora letti (al massimo MAX_PENDING_EVENTS, i
//** piu' vecchi vengono scartati). Lo stato passa a csStreaming.
//** Dalla 5.0.204 ogni pacchetto ha un numero progressivo: un salto conta i
//** pacchetti persi (iLostFrames del pacchetto). Il conto e' fatto qui e non
//** nei widget perche' l'interfaccia legge solo l'ultimo pacchetto e
//** saltarne qualcuno non e' una perdita. Un numero che torna indietro (il
//** gioco ha ricominciato) riparte senza contare.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryStore.PublishFrame(const rAFrame: TTelemetryFrame);
begin
    oFLock.Enter;
    try
        rFFrame := rAFrame;
        rFFrame.aEvents := nil;
        if Length(rAFrame.aEvents) > 0 then
        begin
            aFEvents := aFEvents + rAFrame.aEvents;
            if Length(aFEvents) > MAX_PENDING_EVENTS then
                Delete(aFEvents, 0, Length(aFEvents) - MAX_PENDING_EVENTS);
        end;
        if rAFrame.bHasHeader then
        begin
            if (iFLastGameSeq > 0) and (rAFrame.iSequence > iFLastGameSeq + 1) then
                Inc(iFLostFrames, rAFrame.iSequence - iFLastGameSeq - 1);
            iFLastGameSeq := rAFrame.iSequence;
        end;
        rFFrame.iLostFrames := iFLostFrames;
        Inc(iFSequence);
        iFFrameTick := TThread.GetTickCount64;
        eFState := csStreaming;
        sFMessage := '';
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryStore.SetState
//** Parametri di ingresso: eAState: TConnectionState; sAMessage: string
//** Parametri di uscita: nessuno
//** Scopo: Aggiornare lo stato della connessione (chiamata dal thread di rete).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: quando la connessione cade (csConnecting o csAuthFailed)
//** l'ultimo pacchetto viene azzerato, cosi' i widget "visibili se ci sono
//** dati" si nascondono e gli altri mostrano i valori vuoti.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryStore.SetState(eAState: TConnectionState; const sAMessage: string);
begin
    oFLock.Enter;
    try
        if (eAState in [csConnecting, csAuthFailed]) and not (eFState in [csConnecting, csAuthFailed]) then
        begin
            rFFrame := Default(TTelemetryFrame);
            Inc(iFSequence);
            // dopo una riconnessione il numero progressivo non e' confrontabile con il precedente
            iFLastGameSeq := 0;
        end;
        eFState := eAState;
        sFMessage := sAMessage;
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.bTakeFrame
//** Parametri di ingresso: rAFrame: TTelemetryFrame; iASequence: Int64
//** Parametri di uscita: rAFrame: TTelemetryFrame; iASequence: Int64; Result: Boolean
//** Scopo: Copiare l'ultimo pacchetto se e' cambiato dall'ultima lettura (chiamata dall'interfaccia).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: confronta il numero progressivo del deposito con quello
//** dell'ultima lettura (iASequence); se e' diverso copia il pacchetto,
//** consegna gli eventi accumulati (svuotando la coda) e restituisce True.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.bTakeFrame(var rAFrame: TTelemetryFrame; var iASequence: Int64): Boolean;
begin
    oFLock.Enter;
    try
        Result := iFSequence <> iASequence;
        if Result then
        begin
            rAFrame := rFFrame;
            rAFrame.aEvents := aFEvents;
            aFEvents := nil;
            iASequence := iFSequence;
        end;
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.eState
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TConnectionState
//** Scopo: Stato attuale della connessione con il gioco.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.eState: TConnectionState;
begin
    oFLock.Enter;
    try
        Result := eFState;
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.sMessage
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Ultimo messaggio del thread di rete (es. motivo dell'ultimo errore di connessione).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.sMessage: string;
begin
    oFLock.Enter;
    try
        Result := sFMessage;
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.iMsSinceFrame
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Int64
//** Scopo: Millisecondi trascorsi dall'ultimo pacchetto ricevuto.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.iMsSinceFrame: Int64;
begin
    oFLock.Enter;
    try
        if iFFrameTick = 0 then
            Result := High(Int64)
        else
            Result := Int64(TThread.GetTickCount64 - iFFrameTick);
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.iRequestAction
//** Parametri di ingresso: sAName: string; iAHoldMs: Cardinal
//** Parametri di uscita: Result: Integer
//** Scopo: Accodare un comando da inviare al gioco (chiamata dall'interfaccia).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: assegna il numero della richiesta (sempre crescente) e la
//** aggiunge in fondo alla coda; con la coda piena la richiesta piu' vecchia
//** riceve subito l'esito asNoResponse e viene tolta.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.iRequestAction(const sAName: string; iAHoldMs: Cardinal): Integer;
var
    rRequest: TActionRequest;
begin
    oFLock.Enter;
    try
        Inc(iFLastActionId);
        rRequest.iId := iFLastActionId;
        rRequest.sName := sAName;
        rRequest.iHoldMs := iAHoldMs;
        rRequest.iTick := TThread.GetTickCount64;
        if Length(aFRequests) >= MAX_PENDING_ACTIONS then
        begin
            aFResults := aFResults + [Default(TActionResult)];
            aFResults[High(aFResults)].iId := aFRequests[0].iId;
            aFResults[High(aFResults)].eStatus := asNoResponse;
            Delete(aFRequests, 0, 1);
        end;
        aFRequests := aFRequests + [rRequest];
        Result := rRequest.iId;
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.bTakeActionRequest
//** Parametri di ingresso: nessuno
//** Parametri di uscita: rARequest: TActionRequest; Result: Boolean
//** Scopo: Prelevare il comando successivo da inviare al gioco (chiamata dal thread di rete).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: scorre la coda dal piu' vecchio; le richieste scadute
//** (piu' di ACTION_MAX_AGE_MS) ricevono l'esito asNoResponse e vengono
//** scartate, la prima ancora valida viene tolta dalla coda e restituita.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.bTakeActionRequest(out rARequest: TActionRequest): Boolean;
var
    iNow: UInt64;
begin
    Result := False;
    rARequest := Default(TActionRequest);
    oFLock.Enter;
    try
        iNow := TThread.GetTickCount64;
        while Length(aFRequests) > 0 do
        begin
            rARequest := aFRequests[0];
            Delete(aFRequests, 0, 1);
            if iNow - rARequest.iTick <= ACTION_MAX_AGE_MS then
                Exit(True);
            aFResults := aFResults + [Default(TActionResult)];
            aFResults[High(aFResults)].iId := rARequest.iId;
            aFResults[High(aFResults)].eStatus := asNoResponse;
        end;
        rARequest := Default(TActionRequest);
    finally
        if Length(aFResults) > MAX_PENDING_ACTIONS then
            Delete(aFResults, 0, Length(aFResults) - MAX_PENDING_ACTIONS);
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryStore.PublishActionResult
//** Parametri di ingresso: iAId: Integer; eAStatus: TActionStatus; sAMessage: string
//** Parametri di uscita: nessuno
//** Scopo: Memorizzare l'esito di un comando (chiamata dal thread di rete).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryStore.PublishActionResult(iAId: Integer; eAStatus: TActionStatus; const sAMessage: string);
var
    rResult: TActionResult;
begin
    rResult.iId := iAId;
    rResult.eStatus := eAStatus;
    rResult.sMessage := sAMessage;
    oFLock.Enter;
    try
        aFResults := aFResults + [rResult];
        if Length(aFResults) > MAX_PENDING_ACTIONS then
            Delete(aFResults, 0, Length(aFResults) - MAX_PENDING_ACTIONS);
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryStore.bTakeActionResult
//** Parametri di ingresso: iAId: Integer
//** Parametri di uscita: eAStatus: TActionStatus; sAMessage: string; Result: Boolean
//** Scopo: Leggere l'esito del comando iAId se e' arrivato (chiamata dall'interfaccia).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryStore.bTakeActionResult(iAId: Integer; out eAStatus: TActionStatus;
    out sAMessage: string): Boolean;
var
    iItem: Integer;
begin
    Result := False;
    eAStatus := asNoResponse;
    sAMessage := '';
    oFLock.Enter;
    try
        for iItem := 0 to High(aFResults) do
            if aFResults[iItem].iId = iAId then
            begin
                eAStatus := aFResults[iItem].eStatus;
                sAMessage := aFResults[iItem].sMessage;
                Delete(aFResults, iItem, 1);
                Exit(True);
            end;
    finally
        oFLock.Leave;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: eActionStatusOf
//** Parametri di ingresso: iAStatus: Integer
//** Parametri di uscita: Result: TActionStatus
//** Scopo: Tradurre lo stato di TriggerGameActionResponse nell'esito del comando.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: valori dell'enum TriggerGameActionStatus del gioco
//** (PTU 5.0.205): 1 OK, 2 UNKNOWN_ACTION, 3 MAP_INACTIVE, 4 RATE_LIMITED,
//** 5 FAILED, 6 HOLD_NOT_ALLOWED, 7 FILTERED; 0 (non specificato) e valori
//** sconosciuti valgono come comando fallito.
//***********************************************************************************************************
//***********************************************************************************************************
function eActionStatusOf(iAStatus: Integer): TActionStatus;
begin
    case iAStatus of
        1:
            Result := asOk;
        2:
            Result := asUnknownAction;
        3:
            Result := asMapInactive;
        4:
            Result := asRateLimited;
        6:
            Result := asHoldNotAllowed;
        7:
            Result := asFiltered;
    else
        Result := asFailed;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: ResetFieldTags
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Caricare nella tabella in uso i numeri predefiniti dei campi.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure ResetFieldTags;
var
    eField: TTlmField;
begin
    for eField := Low(TTlmField) to High(TTlmField) do
        aGFieldTags[eField] := DEFAULT_FIELD_TAGS[eField];
end;

initialization
    ResetFieldTags;

end.
