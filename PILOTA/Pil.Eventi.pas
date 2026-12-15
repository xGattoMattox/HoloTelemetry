//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Eventi
//** Scopo: Widget "Registro eventi": saldo aUEC e ultimi eventi del personaggio con l'ora.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: il gioco invia gli eventi (spawn, morte, salito o sceso
//** dal sedile, a terra ferito, respawn) dentro i pacchetti; il widget li
//** registra con l'ora del PC in cui arrivano e ne tiene gli ultimi
//** MAX_ENTRIES (il piu' recente in alto). Per "salito a bordo" annota il
//** ruolo e la nave del pacchetto. Dalla 5.0.204 il widget ricava altri
//** eventi confrontando un pacchetto con i precedenti: contratto tracciato,
//** obiettivo completato, entrata e uscita dalla zona di armistizio, crime
//** stat cambiato (il primo pacchetto serve solo a conoscere lo stato di
//** partenza). Il registro vive finche' vive il widget:
//** salvando il Setup gli MFD vengono ricreati e il registro riparte vuoto.
//** Disegno "2D futuristico" (anteprima approvata), nel riquadro di
//** riferimento di Holo.Widget:
//**   - in alto il saldo aUEC con l'occhio: con l'opzione del Setup "Mostra
//**     il saldo aUEC" spenta (per chi registra video) il saldo e' coperto e
//**     l'occhio e' barrato;
//**   - gli eventi, ognuno con una barretta colorata (verde spawn e respawn,
//**     rosso morte, accento a terra ferito, primario salito a bordo e
//**     contratto, attenuato sceso dal sedile, verde obiettivo e entrata
//**     nell'armistizio, accento uscita, rosso crime stat in aumento e verde in
//**     calo), l'ora, il nome e il dettaglio; i piu' vecchi sfumano;
//**   - in fondo quanti eventi ci sono e da quanto dura la sessione (dal primo
//**     pacchetto con il personaggio).
//***********************************************************************************************************
//***********************************************************************************************************
unit Pil.Eventi;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math, System.DateUtils,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// eventi tenuti e mostrati
    MAX_ENTRIES = 6;
    /// altezza di una riga del registro
    ROW_H = 34;
    /// larghezza disponibile per titolo e dettaglio di una riga
    TEXT_W = 248;

type
    /// Tipo di riga del registro: evento inviato dal gioco o ricavato dai cambiamenti di stato.
    TLogKind = (lkGame, lkContract, lkObjective, lkArmisticeIn, lkArmisticeOut, lkCrimeUp, lkCrimeDown);

    /// Un evento registrato.
    TEventEntry = record
        dTime: TDateTime;           // ora del PC in cui e' arrivato
        eKind: TLogKind;
        eType: TGameEventType;      // solo per lkGame
        sTitle: string;             // titolo degli eventi ricavati (per lkGame si usa sEventText)
        sDetail: string;            // dettaglio (es. ruolo e nave per "salito a bordo")
    end;

    /// Stato precedente usato per ricavare gli eventi (5.0.204).
    TLogState = record
        bKnown: Boolean;            // ricevuto almeno un pacchetto con lo stato del personaggio
        sContractKey: string;       // id (o titolo) del contratto tracciato, '' = nessuno
        iObjectivesDone: Integer;
        bArmisticeKnown: Boolean;
        bArmistice: Boolean;
        iCrimeStat: Integer;
    end;

    TPilotEventsWidget = class(TTelemetryWidget)
    private
        aFEntries: TArray<TEventEntry>;     // il piu' recente per primo
        dFSessionStart: TDateTime;          // primo pacchetto con il personaggio (0 = non ancora)
        rFLast: TLogState;
        procedure AddEvent(eAType: TGameEventType; const sADetail: string);
        procedure AddDerived(eAKind: TLogKind; const sATitle, sADetail: string);
        procedure CheckStateChanges(const rAActor: TTlmActor);
        function sEventText(const rAEntry: TEventEntry): string;
        function iEventColor(const rAEntry: TEventEntry): TAlphaColor;
        function sSeatDetail(const rAFrame: TTelemetryFrame): string;
        procedure PaintEye(dAX, dAY: Single; bAOpen: Boolean; dAOpacity: Single);
    protected
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
    public
        class function sId: string; override;
        class function sDisplayName: string; override;
        class function iDefaultWidth: Integer; override;
        class function iDefaultHeight: Integer; override;
        class function bHasDataIn(const rAFrame: TTelemetryFrame): Boolean; override;
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
    end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sGroupThousands
//** Parametri di ingresso: iAValue: Int64
//** Parametri di uscita: Result: string
//** Scopo: Scrivere un numero intero con il punto come separatore delle migliaia (1.284.550).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sGroupThousands(iAValue: Int64): string;
var
    sDigits: string;
    iPos: Integer;
begin
    sDigits := IntToStr(Abs(iAValue));
    Result := '';
    for iPos := 1 to Length(sDigits) do
    begin
        if (iPos > 1) and ((Length(sDigits) - iPos + 1) mod 3 = 0) then
            Result := Result + '.';
        Result := Result + sDigits[iPos];
    end;
    if iAValue < 0 then
        Result := '-' + Result;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEventsWidget.sId: string;
begin
    Result := 'pil.eventi';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEventsWidget.sDisplayName: string;
begin
    Result := sTr('widget.pil.eventi', 'Registro eventi');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEventsWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEventsWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene il personaggio del giocatore.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotEventsWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasActor;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.sSeatDetail
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: string
//** Scopo: Dettaglio di "salito a bordo": ruolo e nome della nave, se il pacchetto li contiene.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotEventsWidget.sSeatDetail(const rAFrame: TTelemetryFrame): string;
begin
    Result := '';
    if rAFrame.bHasActor and rAFrame.rActor.bHasState then
        case rAFrame.rActor.eCrewRole of
            crPilot:
                Result := sTr('vitali.pilota', 'PILOTA');
            crGunner:
                Result := sTr('vitali.artigliere', 'ARTIGLIERE');
            crCrew:
                Result := sTr('vitali.equipaggio', 'EQUIPAGGIO');
        end;
    if rAFrame.bHasVehicle and (rAFrame.rVehicle.sName <> '') then
    begin
        if Result <> '' then
            Result := Result + ' ' + #$00B7 + ' ';
        Result := Result + UpperCase(rAFrame.rVehicle.sName);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEventsWidget.AddEvent
//** Parametri di ingresso: eAType: TGameEventType; sADetail: string
//** Parametri di uscita: nessuno
//** Scopo: Registrare un evento in cima al registro (si tengono gli ultimi MAX_ENTRIES).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEventsWidget.AddEvent(eAType: TGameEventType; const sADetail: string);
var
    rEntry: TEventEntry;
begin
    rEntry := Default(TEventEntry);
    rEntry.dTime := Now;
    rEntry.eKind := lkGame;
    rEntry.eType := eAType;
    rEntry.sDetail := sADetail;
    aFEntries := [rEntry] + aFEntries;
    if Length(aFEntries) > MAX_ENTRIES then
        SetLength(aFEntries, MAX_ENTRIES);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEventsWidget.AddDerived
//** Parametri di ingresso: eAKind: TLogKind; sATitle, sADetail: string
//** Parametri di uscita: nessuno
//** Scopo: Registrare in cima al registro un evento ricavato dai cambiamenti di stato.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEventsWidget.AddDerived(eAKind: TLogKind; const sATitle, sADetail: string);
var
    rEntry: TEventEntry;
begin
    rEntry := Default(TEventEntry);
    rEntry.dTime := Now;
    rEntry.eKind := eAKind;
    rEntry.eType := geUnknown;
    rEntry.sTitle := sATitle;
    rEntry.sDetail := sADetail;
    aFEntries := [rEntry] + aFEntries;
    if Length(aFEntries) > MAX_ENTRIES then
        SetLength(aFEntries, MAX_ENTRIES);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEventsWidget.CheckStateChanges
//** Parametri di ingresso: rAActor: TTlmActor
//** Parametri di uscita: nessuno
//** Scopo: Ricavare gli eventi dai cambiamenti di contratto, armistizio e crime stat.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: confronta lo stato del personaggio con quello del
//** pacchetto precedente (rFLast):
//**   - nuovo contratto tracciato (cambia l'id, o il titolo se manca l'id);
//**   - stesso contratto con piu' obiettivi completati;
//**   - zona di armistizio cambiata (solo nei pacchetti con la posizione:
//**     senza si tiene l'ultima nota); il dettaglio sono gli ultimi due luoghi;
//**   - crime stat cambiato, in aumento o in calo.
//** Al primo pacchetto lo stato viene solo memorizzato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEventsWidget.CheckStateChanges(const rAActor: TTlmActor);
const
    SEP = ' ' + #$00B7 + ' ';
var
    rNow: TLogState;
    sDetail: string;
    iCount: Integer;
begin
    rNow := Default(TLogState);
    rNow.bKnown := True;
    if rAActor.bHasContract then
    begin
        rNow.sContractKey := rAActor.sContractId;
        if rNow.sContractKey = '' then
            rNow.sContractKey := rAActor.sContractTitle;
        rNow.iObjectivesDone := rAActor.iObjectivesDone;
    end;
    rNow.bArmisticeKnown := rFLast.bArmisticeKnown;
    rNow.bArmistice := rFLast.bArmistice;
    if rAActor.bHasLocation then
    begin
        rNow.bArmisticeKnown := True;
        rNow.bArmistice := rAActor.bArmistice;
    end;
    rNow.iCrimeStat := rAActor.iCrimeStat;

    if rFLast.bKnown then
    begin
        // contratto e obiettivi
        if (rNow.sContractKey <> '') and (rNow.sContractKey <> rFLast.sContractKey) then
        begin
            sDetail := UpperCase(rAActor.sContractTitle);
            if rAActor.sContractGiver <> '' then
                sDetail := sDetail + SEP + UpperCase(rAActor.sContractGiver);
            AddDerived(lkContract, sTr('eventi.contratto', 'CONTRATTO TRACCIATO'), sDetail);
        end
        else if (rNow.sContractKey <> '') and (rNow.iObjectivesDone > rFLast.iObjectivesDone) then
            AddDerived(lkObjective, sTr('eventi.obiettivo', 'OBIETTIVO COMPLETATO'),
                Format('%d/%d', [rAActor.iObjectivesDone, rAActor.iObjectivesTotal]) + SEP +
                UpperCase(rAActor.sContractTitle));

        // zona di armistizio
        if rAActor.bHasLocation and rFLast.bArmisticeKnown and (rNow.bArmistice <> rFLast.bArmistice) then
        begin
            sDetail := '';
            iCount := Length(rAActor.aLocation);
            if iCount >= 2 then
                sDetail := UpperCase(rAActor.aLocation[iCount - 2]) + ' ' + #$203A + ' ';
            if iCount >= 1 then
                sDetail := sDetail + UpperCase(rAActor.aLocation[iCount - 1]);
            if rNow.bArmistice then
                AddDerived(lkArmisticeIn, sTr('eventi.armistizioin', 'ENTRATO NELL''ARMISTIZIO'), sDetail)
            else
                AddDerived(lkArmisticeOut, sTr('eventi.armistizioout', 'USCITO DALL''ARMISTIZIO'), sDetail);
        end;

        // crime stat
        if rNow.iCrimeStat <> rFLast.iCrimeStat then
        begin
            sDetail := sTrFmt('eventi.crimeda', 'DA %d A %d', [rFLast.iCrimeStat, rNow.iCrimeStat]);
            if rNow.iCrimeStat > rFLast.iCrimeStat then
                AddDerived(lkCrimeUp, Format('CRIME STAT %d', [rNow.iCrimeStat]), sDetail)
            else
                AddDerived(lkCrimeDown, Format('CRIME STAT %d', [rNow.iCrimeStat]), sDetail);
        end;
    end;
    rFLast := rNow;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEventsWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Registrare gli eventi del pacchetto e l'inizio della sessione.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: gli eventi sconosciuti vengono ignorati; la finestra
//** principale passa ogni evento una sola volta (vedi Holo.Main). Con lo
//** stato del personaggio si cercano anche gli eventi ricavati
//** (CheckStateChanges).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEventsWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    eEvent: TGameEventType;
begin
    inherited;
    if bHasData and (dFSessionStart = 0) then
        dFSessionStart := Now;
    for eEvent in rAFrame.aEvents do
        if eEvent = geEnterSeat then
            AddEvent(eEvent, sSeatDetail(rAFrame))
        else if eEvent <> geUnknown then
            AddEvent(eEvent, '');
    if rAFrame.bHasActor and rAFrame.rActor.bHasState then
        CheckStateChanges(rAFrame.rActor);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.sEventText
//** Parametri di ingresso: rAEntry: TEventEntry
//** Parametri di uscita: Result: string
//** Scopo: Nome di un evento nella lingua corrente.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotEventsWidget.sEventText(const rAEntry: TEventEntry): string;
begin
    if rAEntry.eKind <> lkGame then
        Exit(rAEntry.sTitle);
    case rAEntry.eType of
        geActorSpawn:
            Result := sTr('eventi.spawn', 'SPAWN');
        geActorDead:
            Result := sTr('eventi.morte', 'MORTE');
        geEnterSeat:
            Result := sTr('eventi.salito', 'SALITO A BORDO');
        geLeaveSeat:
            Result := sTr('eventi.sceso', 'SCESO DAL SEDILE');
        geRespawn:
            Result := sTr('eventi.respawn', 'RESPAWN');
        geDowned:
            Result := sTr('eventi.aterra', 'A TERRA (FERITO)');
    else
        Result := NO_VALUE;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotEventsWidget.iEventColor
//** Parametri di ingresso: rAEntry: TEventEntry
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore della barretta di un evento.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotEventsWidget.iEventColor(const rAEntry: TEventEntry): TAlphaColor;
begin
    case rAEntry.eKind of
        lkContract:
            Exit(rColors.iPrimary);
        lkObjective, lkArmisticeIn, lkCrimeDown:
            Exit(COLOR_LED);
        lkArmisticeOut:
            Exit(rColors.iAccent);
        lkCrimeUp:
            Exit(COLOR_RED);
    end;
    case rAEntry.eType of
        geActorSpawn, geRespawn:
            Result := COLOR_LED;
        geActorDead:
            Result := COLOR_RED;
        geDowned:
            Result := rColors.iAccent;
        geEnterSeat:
            Result := rColors.iPrimary;
    else
        Result := iMidColor;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEventsWidget.PaintEye
//** Parametri di ingresso: dAX, dAY: Single; bAOpen: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare l'occhio del saldo (centro in dAX, dAY): aperto o barrato.
//** Data Ultima Modifica: 29/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEventsWidget.PaintEye(dAX, dAY: Single; bAOpen: Boolean; dAOpacity: Single);
var
    oPath: TPathData;
begin
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(dAX - 14, dAY));
        oPath.QuadCurveTo(PointF(dAX, dAY - 11), PointF(dAX + 14, dAY));
        oPath.QuadCurveTo(PointF(dAX, dAY + 11), PointF(dAX - 14, dAY));
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Thickness := 1.5;
        Canvas.Stroke.Color := rColors.iText;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    FillBox(RectF(dAX - 3.5, dAY - 3.5, dAX + 3.5, dAY + 3.5), rColors.iText, 3.5, dAOpacity);
    if not bAOpen then
        DrawSegment(dAX - 13, dAY + 9, dAX + 13, dAY - 9, rColors.iAccent, 2, dAOpacity);
    if bAOpen then
        DrawTextAt(dAX, dAY + 19, sTr('eventi.visibile', 'VISIBILE'), 7, iMidColor, TTextAlign.Center,
            dAOpacity,
            True)
    else
        DrawTextAt(dAX, dAY + 19, sTr('eventi.nascosto', 'NASCOSTO'), 7, rColors.iAccent, TTextAlign.Center,
            dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotEventsWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare saldo, eventi e riepilogo della sessione.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotEventsWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    iEntry: Integer;
    iSeconds: Int64;
    dPosY, dRowOpacity: Single;
    rEntry: TEventEntry;
    sValue: string;
    bShow: Boolean;
begin
    bShow := bWidgetShowBalance;
    oState := oBeginDesign(rARect);
    try
        // saldo aUEC
        FillBox(RectF(8, 10, 344, 56), iWithAlpha(rColors.iPrimary, $14), 4, dAOpacity);
        StrokeBox(RectF(8, 10, 344, 56), iWithAlpha(rColors.iPrimary, $66), 1, 4, dAOpacity);
        DrawTextAt(18, 28, sTr('eventi.saldo', 'SALDO'), 10, rColors.iText, TTextAlign.Leading, dAOpacity);
        if not bHasData then
            sValue := NO_VALUE
        else if bShow then
            sValue := sGroupThousands(rFFrame.rActor.iUecBalance)
        else
            sValue := '* * * * * *';
        DrawTextAt(18, 49, sValue, 22, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        DrawTextAt(200, 49, 'aUEC', 12, rColors.iPrimary, TTextAlign.Leading, dAOpacity, True);
        PaintEye(314, 30, bShow, dAOpacity);

        // eventi, il piu' recente in alto
        for iEntry := 0 to High(aFEntries) do
        begin
            rEntry := aFEntries[iEntry];
            dPosY := 74 + iEntry * ROW_H;
            dRowOpacity := dAOpacity * (1 - iEntry * 0.12);
            FillBox(RectF(8, dPosY, 12, dPosY + 26), iEventColor(rEntry), 0, dRowOpacity);
            DrawTextAt(20, dPosY + 17, FormatDateTime('hh:nn:ss', rEntry.dTime), 12, rColors.iText,
                TTextAlign.Leading, dRowOpacity);
            if rEntry.sDetail <> '' then
            begin
                DrawTextAt(96, dPosY + 12, sFitText(sEventText(rEntry), 12, True, TEXT_W), 12, COLOR_WHITE,
                    TTextAlign.Leading, dRowOpacity, True);
                DrawTextAt(96, dPosY + 25, sFitText(rEntry.sDetail, 9, False, TEXT_W), 9, rColors.iText,
                    TTextAlign.Leading, dRowOpacity);
            end
            else
                DrawTextAt(96, dPosY + 17, sFitText(sEventText(rEntry), 12, True, TEXT_W), 12, COLOR_WHITE,
                    TTextAlign.Leading, dRowOpacity, True);
            DrawSegment(20, dPosY + 31, 344, dPosY + 31, iWithAlpha(rColors.iPrimary, $26), 1, dRowOpacity);
        end;
        if Length(aFEntries) = 0 then
            DrawTextAt(176, 170, sTr('eventi.nessuno', 'NESSUN EVENTO'), 12, iMidColor, TTextAlign.Center,
                dAOpacity, True);

        // riepilogo della sessione
        if Length(aFEntries) > 0 then
            DrawTextAt(8, 290, sTrFmt('eventi.ultimi', 'ULTIMI %d EVENTI', [Length(aFEntries)]), 10,
                iMidColor, TTextAlign.Leading, dAOpacity, True);
        if dFSessionStart > 0 then
        begin
            iSeconds := SecondsBetween(Now, dFSessionStart);
            DrawTextAt(344, 290, sTrFmt('eventi.sessione', 'SESSIONE %d:%.2d:%.2d', [iSeconds div 3600,
                iSeconds div 60 mod 60, iSeconds mod 60]), 10, rColors.iText, TTextAlign.Trailing, dAOpacity);
        end;
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TPilotEventsWidget);

end.
