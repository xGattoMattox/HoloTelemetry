//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome programma: HoloTelemetry
//** Scopo: Overlay olografico a widget con i dati della telemetria di Star Citizen (programma
//**        principale).
//** Data Ultima Modifica: 29/12/2026
//***********************************************************************************************************
//** Funzionamento: Delphi 13 CE - FireMonkey - Windows (Win64).
//** Pensato per Star Citizen 5.0 e successivi (telemetria gRPC locale).
//**
//** Struttura:
//**   root          core dell'app (schermo, configurazione, telemetria, widget)
//**   PILOTA\       widget sul personaggio (parametri vitali, ambiente, registro eventi,
//**                 contratto, prestazioni del gioco)
//**   VOLO\         widget sul volo (HUD, assistenze di volo, atterraggio, viaggio quantico)
//**   NAVE\         widget sulla nave (scudi, alimentazione, spie, armi, diagnostica)
//**   SKINS\        skin colore ispirate ai produttori di Star Citizen (come HoloInput)
//**
//** Opzione "TestApp" (es. HoloTelemetry.exe -o TestApp): widget con dati
//** simulati, senza il gioco ne' il server della telemetria (Holo.TestData).
//** Opzione "FirstBoot" (es. HoloTelemetry.exe -o FirstBoot): esegue la
//** procedura del primo avvio anche se il .ini esiste gia' (Holo.Main).
//**
//** Lingue: italiano e inglese (LANG\*.ini) sono incorporati nell'exe con
//** HoloObj.res (vedi HoloObj.rc), insieme all'avatar della pagina Info;
//** TOOLS\lang_extract.py rigenera LANG\italiano.ini dalle scritte del
//** codice e controlla le traduzioni.
//**
//** Aggiornamenti: Holo.Updater controlla le release su GitHub; dopo
//** l'installazione il nuovo exe viene avviato con "--after-update <pid>" e
//** FinishPendingUpdate (qui sotto) aspetta la chiusura del vecchio processo.
//**
//** Al primo avvio (e quando cambia DISCLAIMER_VERSION) compare l'avviso
//** legale di Holo.Disclaimer; la pagina Info del Setup (Holo.About) mostra
//** l'autore, le informazioni sul software e l'avviso per i fan.
//**
//** Holo.SafeDll e' la prima unit: la sua initialization limita la ricerca
//** delle DLL alla cartella di sistema prima di tutto il resto.
//**
//** Per aggiungere un widget o una skin basta aggiungere la unit qui sotto:
//** si registra da sola nella propria sezione initialization.
//***********************************************************************************************************
//***********************************************************************************************************
program HoloTelemetry;

uses
    // per prima: limita la ricerca delle DLL a System32 prima che le altre unit ne carichino
    Holo.SafeDll in 'Holo.SafeDll.pas',
    System.StartUpCopy,
    FMX.Forms,
    Holo.Main in 'Holo.Main.pas' {frmMain},
    Holo.Config in 'Holo.Config.pas',
    Holo.Skins in 'Holo.Skins.pas',
    Holo.UI in 'Holo.UI.pas',
    Holo.Dialog in 'Holo.Dialog.pas',
    Holo.Lang in 'Holo.Lang.pas',
    Holo.Proto in 'Holo.Proto.pas',
    Holo.Telemetry in 'Holo.Telemetry.pas',
    Holo.Grpc in 'Holo.Grpc.pas',
    Holo.GameSetup in 'Holo.GameSetup.pas',
    Holo.TestData in 'Holo.TestData.pas',
    Holo.Setup in 'Holo.Setup.pas' {frmSetup},
    Holo.About in 'Holo.About.pas',
    Holo.Disclaimer in 'Holo.Disclaimer.pas',
    Holo.Updater in 'Holo.Updater.pas',
    Holo.Widget in 'Holo.Widget.pas',
    Holo.Ships in 'Holo.Ships.pas',
    Holo.Presets in 'Holo.Presets.pas',
    //** skin (l'ordine e' quello del menu nel setup) *******************************************************
    Skin.RSI in 'SKINS\Skin.RSI.pas',
    Skin.Origin in 'SKINS\Skin.Origin.pas',
    Skin.Drake in 'SKINS\Skin.Drake.pas',
    Skin.Anvil in 'SKINS\Skin.Anvil.pas',
    Skin.Aegis in 'SKINS\Skin.Aegis.pas',
    Skin.MISC in 'SKINS\Skin.MISC.pas',
    Skin.Crusader in 'SKINS\Skin.Crusader.pas',
    Skin.Argo in 'SKINS\Skin.Argo.pas',
    Skin.CNOU in 'SKINS\Skin.CNOU.pas',
    Skin.Tumbril in 'SKINS\Skin.Tumbril.pas',
    //** widget (l'ordine e' quello del primo avvio e dei menu del setup) ***********************************
    Pil.Vitali in 'PILOTA\Pil.Vitali.pas',
    Pil.Mascotte in 'PILOTA\Pil.Mascotte.pas',
    Volo.Strumenti in 'VOLO\Volo.Strumenti.pas',
    Nave.Stato in 'NAVE\Nave.Stato.pas',
    Nave.Energia in 'NAVE\Nave.Energia.pas',
    Nave.Spie in 'NAVE\Nave.Spie.pas',
    Nave.Armi in 'NAVE\Nave.Armi.pas',
    Volo.Assist in 'VOLO\Volo.Assist.pas',
    Volo.Atterr in 'VOLO\Volo.Atterr.pas',
    Pil.Ambiente in 'PILOTA\Pil.Ambiente.pas',
    Nave.Diagn in 'NAVE\Nave.Diagn.pas',
    Pil.Eventi in 'PILOTA\Pil.Eventi.pas',
    // dalla 5.0.204
    Volo.Quantico in 'VOLO\Volo.Quantico.pas',
    Pil.Contratto in 'PILOTA\Pil.Contratto.pas',
    Pil.Prestazioni in 'PILOTA\Pil.Prestazioni.pas';

{$R *.res}
{$R HoloObj.res}      // lingue (LANG) e avatar (ARTWORK)   - rigenerare con TOOLS\build_res.bat o .py

begin
    // dopo un aggiornamento: aspetta la chiusura della versione precedente e la ripulisce
    FinishPendingUpdate;
{$IFDEF DEBUG}
    // in Debug, solo con "-o Leaks", alla chiusura FastMM elenca la memoria non liberata (nessun messaggio =
    // nessuna perdita). Non e' piu' sempre attivo: il messaggio arriva dopo che le finestre sono sparite
    // (anche dalla barra delle applicazioni) e finche' non lo si chiude il processo resta aperto e tiene
    // bloccato HoloTelemetry.exe ("F2039 Could not create output file" alla compilazione successiva)
    ReportMemoryLeaksOnShutdown := bCmdLineOption(OPT_LEAKS);
{$ENDIF}
    Application.Initialize;
    Application.CreateForm(TfrmMain, frmMain);
    Application.Run;
end.
