//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Contratto
//** Scopo: Widget "Contratto": contratto tracciato con committente, obiettivo corrente, obiettivi
//**        completati e scadenza.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il contratto tracciato dallo stato del personaggio
//** (dalla 5.0.204: ActorContract). Disegno "2D futuristico" (anteprima
//** approvata), nel riquadro di riferimento di Holo.Widget:
//**   - in alto il titolo del contratto e il committente;
//**   - un riquadro con l'obiettivo corrente, su due righe al massimo (la
//**     seconda accorciata con i puntini se serve);
//**   - gli obiettivi completati sul totale, a celle (verdi quelle fatte); con
//**     piu' di MAX_CELLS obiettivi una barra al posto delle celle;
//**   - la scadenza: tempo che manca, ora locale e una scritta verde (TEMPO
//**     SUFFICIENTE), d'accento sotto WARN_SECONDS (SCADE A BREVE) o rossa
//**     (SCADUTO);
//**   - in fondo l'id del contratto e l'ora dell'ultimo cambiamento
//**     (obiettivo o avanzamento), annotata dal widget.
//** Senza contratto tracciato l'MFD si attenua con NESSUN CONTRATTO.
//***********************************************************************************************************
//***********************************************************************************************************
unit Pil.Contratto;

interface

implementation

uses
    System.SysUtils, System.Types, System.UITypes, System.Math, System.DateUtils,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// oltre questo numero di obiettivi le celle diventano una barra
    MAX_CELLS = 12;
    /// spazio fra due celle degli obiettivi
    CELL_GAP = 5;
    /// sotto questi secondi alla scadenza la scritta passa in avviso
    WARN_SECONDS = 15 * 60;
    /// larghezza del testo dell'obiettivo nel riquadro
    OBJECTIVE_W = 316;

type
    TPilotContractWidget = class(TTelemetryWidget)
    private
        sFLastKey: string;          // contratto, obiettivo e avanzamento dell'ultimo cambiamento
        dFChanged: TDateTime;       // ora dell'ultimo cambiamento (0 = nessuno)
        procedure SplitObjective(const sAText: string; out sALine1, sALine2: string);
    protected
        procedure PaintContent(const rARect: TRectF; dAOpacity: Single); override;
        function sStatusText: string; override;
    public
        class function sId: string; override;
        class function sDisplayName: string; override;
        class function iDefaultWidth: Integer; override;
        class function iDefaultHeight: Integer; override;
        class function bHasDataIn(const rAFrame: TTelemetryFrame): Boolean; override;
        function sNoDataTitle: string; override;
        function sNoDataHint: string; override;
        procedure UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean); override;
    end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotContractWidget.sId: string;
begin
    Result := 'pil.contratto';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotContractWidget.sDisplayName: string;
begin
    Result := sTr('widget.pil.contratto', 'Contratto');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotContractWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotContractWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene un contratto tracciato (dalla 5.0.204).
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotContractWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasActor and rAFrame.rActor.bHasState and rAFrame.rActor.bHasContract;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.sNoDataTitle
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Scritta dell'MFD attenuato: NESSUN CONTRATTO quando il personaggio c'e' ma non ne traccia.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotContractWidget.sNoDataTitle: string;
begin
    if bConnected and rFFrame.bHasActor and rFFrame.rActor.bHasState then
        Result := sTr('contratto.nessuno', 'NESSUN CONTRATTO')
    else
        Result := inherited sNoDataTitle;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.sNoDataHint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Spiegazione sotto NESSUN CONTRATTO: come tracciarne uno.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotContractWidget.sNoDataHint: string;
begin
    if bConnected and rFFrame.bHasActor and rFFrame.rActor.bHasState then
        Result := sTr('contratto.nessuno.hint', 'TRACCIA UN CONTRATTO DAL MOBIGLAS')
    else
        Result := inherited sNoDataHint;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotContractWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Annotare l'ora in cui cambiano contratto, obiettivo corrente o avanzamento.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotContractWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    sKey: string;
begin
    inherited;
    if not bHasData then
        Exit;
    sKey := rAFrame.rActor.sContractId + '|' + rAFrame.rActor.sContractTitle + '|' +
        rAFrame.rActor.sContractObjective + '|' + IntToStr(rAFrame.rActor.iObjectivesDone);
    if sKey <> sFLastKey then
    begin
        sFLastKey := sKey;
        dFChanged := Now;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotContractWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: obiettivi completati sul totale.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotContractWidget.sStatusText: string;
begin
    if rFFrame.rActor.iObjectivesTotal > 0 then
        Result := Format('%d/%d', [rFFrame.rActor.iObjectivesDone, rFFrame.rActor.iObjectivesTotal])
    else
        Result := inherited sStatusText;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotContractWidget.SplitObjective
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: sALine1, sALine2: string
//** Scopo: Dividere il testo dell'obiettivo in due righe della larghezza del riquadro.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: aggiunge alla prima riga una parola alla volta finche'
//** ci sta (OBJECTIVE_W, corpo 13 grassetto); il resto va nella seconda,
//** accorciata con i puntini se ancora troppo lunga. Una sola parola piu'
//** lunga della riga viene accorciata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotContractWidget.SplitObjective(const sAText: string; out sALine1, sALine2: string);
var
    aWords: TArray<string>;
    iWord: Integer;
    sTry: string;
begin
    sALine1 := '';
    sALine2 := '';
    aWords := Trim(sAText).Split([' '], TStringSplitOptions.ExcludeEmpty);
    iWord := 0;
    while iWord <= High(aWords) do
    begin
        if sALine1 = '' then
            sTry := aWords[iWord]
        else
            sTry := sALine1 + ' ' + aWords[iWord];
        if (sALine1 <> '') and (sFitText(sTry, 13, True, OBJECTIVE_W) <> sTry) then
            Break;
        sALine1 := sTry;
        Inc(iWord);
    end;
    sALine1 := sFitText(sALine1, 13, True, OBJECTIVE_W);
    while iWord <= High(aWords) do
    begin
        if sALine2 <> '' then
            sALine2 := sALine2 + ' ';
        sALine2 := sALine2 + aWords[iWord];
        Inc(iWord);
    end;
    sALine2 := sFitText(sALine2, 13, True, OBJECTIVE_W);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotContractWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare titolo, committente, obiettivo corrente, obiettivi, scadenza e riepilogo.
//** Data Ultima Modifica: 14/12/2026
//***********************************************************************************************************
//** Funzionamento: la scadenza arriva come ora Unix in millisecondi (UTC):
//** il tempo che manca e' la differenza con l'ora attuale del PC, l'ora
//** mostrata e' quella locale.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotContractWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    rActor: TTlmActor;
    iCell, iTotal, iDone: Integer;
    iNowMs, iLeftMs: Int64;
    dCellW, dLeft: Single;
    iColor: TAlphaColor;
    sValue, sLine1, sLine2: string;
    bData: Boolean;
begin
    bData := bHasData;
    rActor := rFFrame.rActor;
    oState := oBeginDesign(rARect);
    try
        // titolo e committente
        DrawTextAt(8, 24, sTr('contratto.tracciato', 'CONTRATTO TRACCIATO'), 10, rColors.iText,
            TTextAlign.Leading, dAOpacity);
        sValue := NO_VALUE;
        if bData and (rActor.sContractTitle <> '') then
            sValue := sFitText(UpperCase(rActor.sContractTitle), 18, True, 336);
        DrawTextAt(8, 48, sValue, 18, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        if bData and (rActor.sContractGiver <> '') then
            DrawTextAt(8, 66, sFitText(sTr('contratto.da', 'DA') + ': ' + UpperCase(rActor.sContractGiver), 10,
                False, 336), 10, rColors.iText, TTextAlign.Leading, dAOpacity);

        // obiettivo corrente
        FillBox(RectF(8, 80, 344, 144), iWithAlpha(rColors.iPrimary, $14), 4, dAOpacity);
        StrokeBox(RectF(8, 80, 344, 144), iWithAlpha(rColors.iPrimary, $73), 1, 4, dAOpacity);
        DrawTextAt(18, 98, sTr('contratto.obiettivo', 'OBIETTIVO CORRENTE'), 10, rColors.iPrimary,
            TTextAlign.Leading, dAOpacity, True);
        sLine1 := NO_VALUE;
        sLine2 := '';
        if bData and (rActor.sContractObjective <> '') then
            SplitObjective(rActor.sContractObjective, sLine1, sLine2);
        DrawTextAt(18, 118, sLine1, 13, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
        DrawTextAt(18, 135, sLine2, 13, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);

        // obiettivi completati
        iTotal := 0;
        iDone := 0;
        if bData then
        begin
            iTotal := rActor.iObjectivesTotal;
            iDone := Min(rActor.iObjectivesDone, iTotal);
        end;
        DrawTextAt(8, 170, sTr('contratto.obiettivi', 'OBIETTIVI'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        sValue := NO_VALUE;
        if iTotal > 0 then
            sValue := Format('%d / %d', [iDone, iTotal]);
        DrawTextAt(344, 170, sValue, 14, rColors.iPrimary, TTextAlign.Trailing, dAOpacity, True);
        if (iTotal > 0) and (iTotal <= MAX_CELLS) then
        begin
            dCellW := (336 - (iTotal - 1) * CELL_GAP) / iTotal;
            for iCell := 0 to iTotal - 1 do
            begin
                dLeft := 8 + iCell * (dCellW + CELL_GAP);
                if iCell < iDone then
                    FillBox(RectF(dLeft, 178, dLeft + dCellW, 188), COLOR_LED, 2, dAOpacity)
                else
                    FillBox(RectF(dLeft, 178, dLeft + dCellW, 188), iWithAlpha(rColors.iDim, $80), 2,
                        dAOpacity);
            end;
        end
        else if iTotal > MAX_CELLS then
        begin
            FillBox(RectF(8, 178, 344, 188), iWithAlpha(rColors.iDim, $80), 2, dAOpacity);
            FillBox(RectF(8, 178, 8 + 336 * iDone / iTotal, 188), COLOR_LED, 2, dAOpacity);
        end;
        DrawSegment(8, 204, 344, 204, iWithAlpha(rColors.iPrimary, $4C), 1, dAOpacity);

        // scadenza
        DrawTextAt(8, 226, sTr('contratto.scadenza', 'SCADENZA'), 10, rColors.iText, TTextAlign.Leading,
            dAOpacity);
        if bData and (rActor.iContractEndsMs > 0) then
        begin
            iNowMs := DateTimeToUnix(Now, False) * 1000 + MilliSecondOf(Now);
            iLeftMs := rActor.iContractEndsMs - iNowMs;
            if iLeftMs > 0 then
                sValue := Format('%d:%.2d:%.2d', [iLeftMs div 3600000, iLeftMs div 60000 mod 60,
                    iLeftMs div 1000 mod 60])
            else
                sValue := '0:00:00';
            DrawTextAt(8, 256, sValue, 28, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
            DrawTextAt(344, 226, sTr('contratto.ore', 'ORE') + ' ' +
                FormatDateTime('hh:nn', UnixToDateTime(rActor.iContractEndsMs div 1000, False)), 10,
                rColors.iText, TTextAlign.Trailing, dAOpacity);
            if iLeftMs <= 0 then
            begin
                iColor := COLOR_RED;
                sValue := sTr('contratto.scaduto', 'SCADUTO');
            end
            else if iLeftMs <= Int64(WARN_SECONDS) * 1000 then
            begin
                iColor := rColors.iAccent;
                sValue := sTr('contratto.scadeabreve', 'SCADE A BREVE');
            end
            else
            begin
                iColor := COLOR_LED;
                sValue := sTr('contratto.intempo', 'TEMPO SUFFICIENTE');
            end;
            DrawTextAt(344, 256, sValue, 13, iColor, TTextAlign.Trailing, dAOpacity, True);
        end
        else
        begin
            DrawTextAt(8, 256, NO_VALUE, 28, COLOR_WHITE, TTextAlign.Leading, dAOpacity, True);
            if bData then
                DrawTextAt(344, 256, sTr('contratto.senzascadenza', 'SENZA SCADENZA'), 13, iMidColor,
                    TTextAlign.Trailing, dAOpacity, True);
        end;

        // id e ultimo aggiornamento
        if bData and (rActor.sContractId <> '') then
            DrawTextAt(8, 284, sFitText('ID ' + UpperCase(rActor.sContractId), 10, False, 160), 10, iMidColor,
                TTextAlign.Leading, dAOpacity);
        if bData and (dFChanged > 0) then
            DrawTextAt(344, 284, sTr('contratto.aggiornato', 'AGGIORNATO') + ' ' +
                FormatDateTime('hh:nn:ss', dFChanged), 10, iMidColor, TTextAlign.Trailing, dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TPilotContractWidget);

end.
