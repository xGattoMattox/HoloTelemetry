//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Pil.Mascotte
//** Scopo: Widget "Parametri Vitali (Mascotte)": gli stessi parametri vitali raccontati da una
//**        mascotte, un piccolo astronauta con il casco a bolla che cambia posa ed espressione.
//** Data Ultima Modifica: 29/12/2026
//***********************************************************************************************************
//** Funzionamento: legge il blocco actor della telemetria (come Pil.Vitali)
//** e ne ricava uno stato della mascotte (eChooseMood); con piu' condizioni
//** insieme vince la piu' grave:
//**   pausa (menu di gioco o nessun dato), incosciente (salute a zero),
//**   ossigeno basso, colpito (calo improvviso della salute, per qualche
//**   secondo), salute critica (zombie), G elevati, freddo, caldo, sotto
//**   stress (battito alto), sete, fame, ricercato (crime stat), poi la
//**   posizione: ai comandi (seduto), EVA, gravita' zero; altrimenti
//**   contento.
//** A sinistra la mascotte: un'immagine per stato (16 stati, versione 2D
//** e 3D, risorse MASC_nn_2D / MASC_nn_3D create dall'autore), colorata
//** come un ologramma nel colore della skin con linee di scansione, bordo
//** luminoso e alone (oTintedSprite, PaintSprite); grigia e attenuata in
//** pausa. Sopra l'immagine il programma disegna il cuore che pulsa sulla
//** luce del petto e gli effetti dello stato (fiamme, ghiaccio, sudore,
//** "Z z z", frecce dei G). Se le immagini mancano disegna la mascotte con
//** le forme (PaintMascot). A ogni cambio di stato la mascotte, Major
//** G.Litch, dice una frase breve in un fumetto in alto, scritta a
//** macchina e poi dissolta dopo qualche secondo (SetMood, PaintPhrase);
//** la stessa frase non si ripete prima di 20 secondi. Mascotte con
//** le forme: casco con visiera-schermo, dove
//** l'espressione e' disegnata a LED (PaintFace), corpo con il pannello sul
//** petto e il cuore che batte al ritmo vero, antenna che lampeggia nel
//** colore della zona del battito. Posa per stato (in piedi, seduta,
//** fluttuante, sdraiata, schiacciata dai G, inclinata); col caldo va a
//** fuoco (fiamme stilizzate), col freddo e' chiusa in un blocco di
//** ghiaccio. A destra temperatura corporea con la fascia normale,
//** ossigeno, fame e sete con il tempo che resta prima che finiscano
//** (UpdateEta) e la salute; in basso la traccia ECG, il battito con la
//** zona (riposo, sforzo, stress), la posizione e lo scudo del crime stat.
//** La telemetria non manda le ferite per parte del corpo: la mascotte
//** mostra un colpo (calo della salute) e la salute critica, non dove.
//** Con l'aspetto "Contenuto: 3D" le parti sono volumi illuminati con una
//** sfumatura radiale, la mascotte sta su una base luminosa e le barre sono
//** tubi. Disegno nel riquadro di riferimento DESIGN_W x DESIGN_H
//** (oBeginDesign), le stesse coordinate delle anteprime approvate.
//** Le soglie degli stati (temperatura, battito, G) sono un punto di
//** partenza da tarare sui valori veri del gioco.
//***********************************************************************************************************
//***********************************************************************************************************
unit Pil.Mascotte;

interface

implementation

uses
    Winapi.Windows,
    System.SysUtils, System.Types, System.UITypes, System.Classes, System.Math, System.Math.Vectors,
    FMX.Types, FMX.Graphics,
    Holo.Widget, Holo.Telemetry, Holo.Skins, Holo.Lang;

const
    /// soglie degli stati (temperatura in gradi, frazioni 0..1, battito al minuto, G)
    TEMP_COLD = 35.5;
    TEMP_HOT = 38.0;
    OXYGEN_LOW = 0.25;
    FOOD_LOW = 0.20;
    HEALTH_CRITICAL = 0.25;
    HEALTH_DOWN = 0.01;
    STRESS_BPM = 140;
    EFFORT_BPM = 100;
    HIGH_G = 5;
    ZERO_G = 0.1;
    WANTED_LEVEL = 3;
    /// colpo: calo della salute fra due pacchetti che lo segnala, e per quanti secondi
    HIT_DROP = 0.03;
    HIT_SECONDS = 4;
    /// frase di Major G.Litch a ogni cambio di stato: caratteri scritti al secondo, comparsa, durata
    /// (dall'inizio), dissolvenza, tempo prima di ripetere la frase dello stesso stato (secondi);
    /// fumetto: dimensione del testo, centro, alto, altezza, larghezza massima del testo, margine
    PHRASE_CPS = 30;
    PHRASE_IN = 0.15;
    PHRASE_SECONDS = 4.5;
    PHRASE_FADE = 0.6;
    PHRASE_REPEAT = 20;
    PHRASE_SIZE = 10;
    PHRASE_CX = 104;
    PHRASE_TOP = 3;
    PHRASE_H = 19;
    PHRASE_MAX_W = 180;
    PHRASE_PAD = 7;
    /// scala della fascia della temperatura (gradi) e sua posizione nel riquadro di riferimento
    TEMP_SCALE_MIN = 34;
    TEMP_SCALE_MAX = 40;
    COL_LEFT = 212;
    COL_RIGHT = 344;
    /// colonna dei valori: alto e basso dello spazio dei cinque blocchi, altezza del blocco della
    /// temperatura, delle barre di ossigeno, fame e sete, dello spazio per il tempo che resta sotto di
    /// esse e della barra della salute
    COL_TOP = 10;
    COL_BOTTOM = 232;
    COL_TEMP_H = 38;
    COL_BAR_H = 17;
    COL_ETA_H = 12;
    COL_HEALTH_H = 24;
    /// tempo che resta: durata di un campione (secondi), filtro della velocita' e velocita' minima
    /// (frazione al secondo) sotto la quale il valore e' stabile
    ETA_SAMPLE_SECONDS = 20;
    ETA_FILTER = 0.5;
    ETA_MIN_RATE = 0.000002;
    /// colori fissi (sono un codice, non seguono la skin)
    COLOR_HEALTH = $FFFF4F5E;
    COLOR_OXYGEN = $FF3D8EFF;
    COLOR_HUNGER = $FF3EE07F;
    COLOR_THIRST = $FFFFD23A;
    COLOR_ECG = $FF55FF9A;
    COLOR_FIRE = $FFFFA23A;
    COLOR_FLAME_CORE = $FFFFE27F;
    COLOR_ICE = $FFBFEFFF;
    COLOR_ICE_EDGE = $FFE6FBFF;
    COLOR_ZOMBIE = $FFA6E36B;
    COLOR_TONGUE = $FFFF8FB0;
    COLOR_VISOR = $FF071017;
    COLOR_BANDAGE = $D9E9FBFF;
    /// colori del crime stat dal livello 0 al 5 (oltre vale il 5) e opacita' del riempimento dello scudo
    /// (gli stessi del widget Parametri vitali)
    CRIME_COLORS: array[0..5] of TAlphaColor = ($FF3EE07F, $FFFFD23A, $FFFFB02E, $FFFF7A3A, $FFFF4F5E,
        $FFE0213A);
    CRIME_FILL = 0.5;
    /// immagini della mascotte (risorse MASC_nn_2D / MASC_nn_3D, nn = stato + 1): unita' del riquadro di
    /// riferimento per pixel dell'immagine (la figura in piedi alta 514 pixel diventa alta 228), area
    /// massima, centro e base; bordo trasparente attorno alla figura (alone), in pixel dell'immagine
    SPRITE_UNIT: Single = 0.4436;
    SPRITE_MAX_W = 204;
    SPRITE_MAX_H = 252;
    SPRITE_CX = 104;
    SPRITE_BOTTOM = 244;
    SPRITE_PAD = 26;
    /// colore della mascotte in pausa
    COLOR_PAUSE = $FF9AA4AA;
    /// posizione della luce sul petto (frazioni dell'immagine, x e y) per stato, 2D e 3D; -1 = coperta
    SPRITE_CHEST: array[0..15, Boolean, 0..1] of Single = (
        ((0.323, 0.473), (0.308, 0.470)), ((0.365, 0.475), (0.362, 0.474)), ((0.384, 0.471), (0.376, 0.469)),
        ((0.409, 0.468), (0.409, 0.464)), ((-1, -1), (-1, -1)), ((0.356, 0.473), (0.342, 0.469)),
        ((0.347, 0.493), (0.342, 0.489)), ((0.392, 0.472), (0.380, 0.470)), ((0.366, 0.473), (0.358, 0.469)),
        ((0.399, 0.474), (0.397, 0.469)), ((0.362, 0.488), (0.363, 0.486)), ((0.343, 0.473), (0.337, 0.469)),
        ((0.386, 0.475), (0.382, 0.475)), ((-1, -1), (-1, -1)), ((0.444, 0.441), (-1, -1)),
        ((0.368, 0.473), (0.355, 0.471)));
    /// traccia ECG: passo fra due campioni e forma di un battito
    ECG_STEP = 4;
    ECG_BEAT: array[0..17] of Single = (0, 0, -3, 0, 0, 4, -34, 18, 0, 0, -6, 0, 0, 0, 0, 0, 0, 0);

type
    /// Riga di pixel di una bitmap mappata (TBitmapData.GetScanline), letta come serie di TAlphaColor.
    TSpritePixels = array[0..MaxInt div SizeOf(TAlphaColor) - 1] of TAlphaColor;
    PSpritePixels = ^TSpritePixels;
    /// Stato della mascotte, dal piu' tranquillo al piu' grave per le condizioni (la priorita' e' in
    /// eChooseMood).
    TMascotMood = (mmOk, mmSeat, mmZeroG, mmEva, mmCold, mmHot, mmHungry, mmThirsty, mmOxygen, mmStress,
        mmHighG, mmHurt, mmZombie, mmWanted, mmDown, mmPause);
    /// Posa del corpo.
    TMascotPose = (mpStand, mpSeat, mpFloat, mpZeroG, mpLie, mpSquat, mpLean);
    /// Valori mostrati a destra.
    TMascotBar = (mbHealth, mbOxygen, mbHunger, mbThirst);

    TPilotMascotWidget = class(TTelemetryWidget)
    private
        eFMood: TMascotMood;                        // stato attuale
        aFShown: array[TMascotBar] of Single;       // frazioni mostrate (animate)
        aFTarget: array[TMascotBar] of Single;      // frazioni ricevute
        aFEtaStarted: array[TMascotBar] of Boolean; // campione del tempo che resta iniziato
        aFEtaKnown: array[TMascotBar] of Boolean;   // velocita' misurata almeno una volta
        aFEtaRef: array[TMascotBar] of Single;      // valore all'inizio del campione
        aFEtaRefTime: array[TMascotBar] of Single;  // dFTime all'inizio del campione
        aFEtaRate: array[TMascotBar] of Single;     // frazione persa al secondo (filtrata)
        dFTime: Single;                             // secondi dall'avvio (orologio del widget)
        bFHasHealth: Boolean;                       // dFLastHealth valido
        dFLastHealth: Single;                       // salute del pacchetto precedente
        bFHit: Boolean;                             // c'e' stato un colpo
        dFHitTime: Single;                          // dFTime dell'ultimo colpo
        dFBeat: Single;                             // fase del battito del cuore (0..1)
        dFEcgPhase: Single;                         // battiti trascorsi (scorrimento della traccia ECG)
        bFMoodKnown: Boolean;                       // eFMood calcolato almeno una volta
        bFPhraseOn: Boolean;                        // c'e' una frase da mostrare
        eFPhraseMood: TMascotMood;                  // stato della frase mostrata
        dFPhraseStart: Single;                      // dFTime d'inizio della frase
        aFPhraseSaid: array[TMascotMood] of Boolean; // frase dello stato gia' mostrata
        aFPhraseTime: array[TMascotMood] of Single; // dFTime dell'ultima volta che e' stata mostrata
        function eChooseMood: TMascotMood;
        procedure SetMood(eAMood: TMascotMood);
        function sPhrase(eAMood: TMascotMood): string;
        function dPhraseLevel: Single;
        procedure PaintPhrase(dAOpacity: Single);
        function ePose: TMascotPose;
        function dGForce: Single;
        procedure UpdateEta;
        function sEtaText(eABar: TMascotBar): string;
        function sMoodText: string;
        function iZoneColor: TAlphaColor;
        function sZoneText: string;
        function sPlaceText: string;
        function iBodyColor: TAlphaColor;
        function iLedColor: TAlphaColor;
        procedure PushMatrix(const mAMatrix: TMatrix);
        procedure FillVolume(const rARect: TRectF; dARadius: Single; bAEllipse: Boolean; iAColor: TAlphaColor;
            dAOpacity: Single);
        procedure LedPath(oAPath: TPathData; iAColor: TAlphaColor; dAWidth, dAOpacity: Single);
        procedure FillPathColor(oAPath: TPathData; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawDrop(dAX, dAY, dAHeight: Single; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawFlame(dAX, dABase, dAHeight, dAWidth: Single; iAColor: TAlphaColor; dAOpacity: Single);
        procedure DrawSnowflake(dAX, dAY, dARadius, dAOpacity: Single);
        procedure PaintFlames(bAFront: Boolean; dAOpacity: Single);
        procedure PaintIce(dALeft, dATop, dARight, dABottom, dAOpacity: Single);
        procedure PaintBase(dAX: Single; bAWide: Boolean; dAOpacity: Single);
        procedure DrawHeartAt(dAX, dAY, dASize, dAOpacity: Single);
        procedure PaintSprite(oABitmap: TBitmap; dAOpacity: Single);
        procedure PaintLimb(dAX, dAY, dAAngle: Single; bALeg, bAShort: Boolean; dAOpacity: Single);
        procedure PaintHeart(dAOpacity: Single);
        procedure PaintFace(dAOpacity: Single);
        procedure PaintExtras(bASprite: Boolean; dAOpacity: Single);
        procedure PaintMascot(dAOpacity: Single);
        procedure PaintColumn(dAOpacity: Single);
        procedure PaintEcg(dAOpacity: Single);
        procedure PaintShield(dAOpacity: Single);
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
    end;

const
    BarColor: array[TMascotBar] of TAlphaColor = (COLOR_HEALTH, COLOR_OXYGEN, COLOR_HUNGER, COLOR_THIRST);

var
    /// immagini grigie lette dalle risorse (nil = mancante) e immagini colorate (copia per stato e stile)
    aGSprite: array[TMascotMood, Boolean] of TBitmap;
    aGSpriteTried: array[TMascotMood, Boolean] of Boolean;
    aGTinted: array[TMascotMood, Boolean] of TBitmap;
    aGTintColor: array[TMascotMood, Boolean] of TAlphaColor;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oSourceSprite
//** Parametri di ingresso: eAMood: TMascotMood; bA3D: Boolean
//** Parametri di uscita: Result: TBitmap
//** Scopo: Immagine grigia di uno stato della mascotte, letta una volta sola dalle risorse dell'exe.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: la risorsa RCDATA si chiama MASC_nn_2D o MASC_nn_3D
//** (nn = stato + 1, da 01 a 16). Nell'immagine (PNG grigio con
//** trasparenza) il grigio e' la luminosita' dell'ologramma, con il bordo
//** gia' schiarito e l'alone attorno alla figura. Se la risorsa manca o
//** non si legge il risultato e' nil e il widget disegna la mascotte con
//** le forme (riserva).
//***********************************************************************************************************
//***********************************************************************************************************
function oSourceSprite(eAMood: TMascotMood; bA3D: Boolean): TBitmap;
const
    STYLE: array[Boolean] of string = ('2D', '3D');
var
    sName: string;
    oStream: TResourceStream;
begin
    if not aGSpriteTried[eAMood, bA3D] then
    begin
        aGSpriteTried[eAMood, bA3D] := True;
        sName := Format('MASC_%.2d_%s', [Ord(eAMood) + 1, STYLE[bA3D]]);
        try
            if FindResource(HInstance, PChar(sName), RT_RCDATA) <> 0 then
            begin
                oStream := TResourceStream.Create(HInstance, sName, RT_RCDATA);
                try
                    aGSprite[eAMood, bA3D] := TBitmap.Create;
                    aGSprite[eAMood, bA3D].LoadFromStream(oStream);
                finally
                    oStream.Free;
                end;
            end;
        except
            FreeAndNil(aGSprite[eAMood, bA3D]);
        end;
    end;
    Result := aGSprite[eAMood, bA3D];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TintSprite
//** Parametri di ingresso: oASource: TBitmap; iAColor: TAlphaColor
//** Parametri di uscita: oATarget: TBitmap
//** Scopo: Colorare l'immagine grigia come un ologramma nel colore indicato (quello della skin).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: per ogni pixel la luminosita' L (0..1) diventa colore *
//** min(1, L * 1,3) piu' bianco per la parte sopra 0,72 (i chiari quasi
//** bianchi, cosi' viso e dettagli restano leggibili); una riga ogni
//** quattro e' scurita al 55% (linee di scansione). I pixel delle bitmap
//** FMX sono BGRA con l'alfa premoltiplicato: il grigio letto si divide per
//** l'alfa e il colore scritto si moltiplica per l'alfa. Se l'immagine
//** risulta non premoltiplicata (un canale maggiore dell'alfa) il grigio si
//** usa cosi' com'e'.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TintSprite(oASource, oATarget: TBitmap; iAColor: TAlphaColor);
var
    oSrc, oDst: TBitmapData;
    iX, iY, iA, iL: Integer;
    iPixel: TAlphaColor;
    pSrc, pDst: PSpritePixels;
    bPremultiplied: Boolean;
    dL, dWhite, dScan, dR, dG, dB: Single;
begin
    oATarget.SetSize(oASource.Width, oASource.Height);
    if not oASource.Map(TMapAccess.Read, oSrc) then
        Exit;
    try
        // premoltiplicata se nessun canale supera l'alfa
        bPremultiplied := True;
        for iY := 0 to oASource.Height - 1 do
        begin
            pSrc := PSpritePixels(oSrc.GetScanline(iY));
            for iX := 0 to oASource.Width - 1 do
                if TAlphaColorRec(pSrc[iX]).R > TAlphaColorRec(pSrc[iX]).A then
                begin
                    bPremultiplied := False;
                    Break;
                end;
            if not bPremultiplied then
                Break;
        end;
        if not oATarget.Map(TMapAccess.Write, oDst) then
            Exit;
        try
            for iY := 0 to oASource.Height - 1 do
            begin
                pSrc := PSpritePixels(oSrc.GetScanline(iY));
                pDst := PSpritePixels(oDst.GetScanline(iY));
                dScan := 1;
                if iY mod 4 = 0 then
                    dScan := 0.55;
                for iX := 0 to oASource.Width - 1 do
                begin
                    iPixel := pSrc[iX];
                    iA := TAlphaColorRec(iPixel).A;
                    if iA = 0 then
                    begin
                        pDst[iX] := 0;
                        Continue;
                    end;
                    iL := TAlphaColorRec(iPixel).R;
                    if bPremultiplied then
                        iL := Min(255, iL * 255 div iA);
                    dL := iL / 255;
                    dWhite := (dL - 0.72) * 1.4 * 255;
                    if dWhite < 0 then
                        dWhite := 0;
                    dL := dL * 1.3;
                    if dL > 1 then
                        dL := 1;
                    dR := (TAlphaColorRec(iAColor).R * dL + dWhite) * dScan;
                    dG := (TAlphaColorRec(iAColor).G * dL + dWhite) * dScan;
                    dB := (TAlphaColorRec(iAColor).B * dL + dWhite) * dScan;
                    if dR > 255 then
                        dR := 255;
                    if dG > 255 then
                        dG := 255;
                    if dB > 255 then
                        dB := 255;
                    TAlphaColorRec(iPixel).A := Byte(iA);
                    TAlphaColorRec(iPixel).R := Byte(Round(dR * iA / 255));
                    TAlphaColorRec(iPixel).G := Byte(Round(dG * iA / 255));
                    TAlphaColorRec(iPixel).B := Byte(Round(dB * iA / 255));
                    pDst[iX] := iPixel;
                end;
            end;
        finally
            oATarget.Unmap(oDst);
        end;
    finally
        oASource.Unmap(oSrc);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oTintedSprite
//** Parametri di ingresso: eAMood: TMascotMood; bA3D: Boolean; iAColor: TAlphaColor
//** Parametri di uscita: Result: TBitmap
//** Scopo: Immagine di uno stato colorata nel colore indicato (nil se l'immagine manca).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: tiene una copia colorata per stato e stile e la rifa'
//** solo se il colore cambia (cambio di skin o pausa), cosi' il disegno di
//** ogni fotogramma non costa nulla in piu'.
//***********************************************************************************************************
//***********************************************************************************************************
function oTintedSprite(eAMood: TMascotMood; bA3D: Boolean; iAColor: TAlphaColor): TBitmap;
var
    oSource: TBitmap;
begin
    Result := nil;
    oSource := oSourceSprite(eAMood, bA3D);
    if oSource = nil then
        Exit;
    if (aGTinted[eAMood, bA3D] = nil) or (aGTintColor[eAMood, bA3D] <> iAColor) then
    begin
        if aGTinted[eAMood, bA3D] = nil then
            aGTinted[eAMood, bA3D] := TBitmap.Create;
        try
            TintSprite(oSource, aGTinted[eAMood, bA3D], iAColor);
            aGTintColor[eAMood, bA3D] := iAColor;
        except
            FreeAndNil(aGTinted[eAMood, bA3D]);
            Exit;
        end;
    end;
    Result := aGTinted[eAMood, bA3D];
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FreeSprites
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare le immagini della mascotte (alla chiusura del programma).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure FreeSprites;
var
    eMood: TMascotMood;
    b3D: Boolean;
begin
    for eMood := Low(TMascotMood) to High(TMascotMood) do
        for b3D := False to True do
        begin
            FreeAndNil(aGSprite[eMood, b3D]);
            FreeAndNil(aGTinted[eMood, b3D]);
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: mRotateAt
//** Parametri di ingresso: dADegrees, dAX, dAY: Single
//** Parametri di uscita: Result: TMatrix
//** Scopo: Matrice di una rotazione di dADegrees gradi (orari sullo schermo) attorno al punto dAX, dAY.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function mRotateAt(dADegrees, dAX, dAY: Single): TMatrix;
begin
    Result := TMatrix.CreateTranslation(-dAX, -dAY) * TMatrix.CreateRotation(DegToRad(dADegrees)) *
        TMatrix.CreateTranslation(dAX, dAY);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sId
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Identificativo del widget (Id della pagina nel file .ini).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotMascotWidget.sId: string;
begin
    Result := 'pil.mascotte';
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sDisplayName
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Titolo del widget nella lingua corrente.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotMascotWidget.sDisplayName: string;
begin
    Result := sTr('widget.pil.mascotte', 'Parametri Vitali (Mascotte)');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.iDefaultWidth
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Larghezza predefinita del widget in stile pannello (pixel), come Parametri vitali.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotMascotWidget.iDefaultWidth: Integer;
begin
    Result := 336;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.iDefaultHeight
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Altezza predefinita del widget in stile pannello (pixel), come Parametri vitali.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotMascotWidget.iDefaultHeight: Integer;
begin
    Result := 300;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.bHasDataIn
//** Parametri di ingresso: rAFrame: TTelemetryFrame
//** Parametri di uscita: Result: Boolean
//** Scopo: True se il pacchetto contiene i parametri vitali del personaggio.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TPilotMascotWidget.bHasDataIn(const rAFrame: TTelemetryFrame): Boolean;
begin
    Result := rAFrame.bHasActor and rAFrame.rActor.bHasVitals;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.UpdateFromTelemetry
//** Parametri di ingresso: rAFrame: TTelemetryFrame; bAConnected: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Ricavare dal pacchetto i valori da mostrare, i colpi, il tempo che resta e lo stato.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: un calo della salute di piu' di HIT_DROP rispetto al
//** pacchetto precedente e' un colpo (stato "colpito" per HIT_SECONDS
//** secondi). Senza dati i valori tornano a zero e i campioni del tempo che
//** resta ripartono.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.UpdateFromTelemetry(const rAFrame: TTelemetryFrame; bAConnected: Boolean);
var
    eBar: TMascotBar;
begin
    inherited;
    if not bHasData then
    begin
        for eBar := Low(TMascotBar) to High(TMascotBar) do
        begin
            aFTarget[eBar] := 0;
            aFEtaStarted[eBar] := False;
            aFEtaKnown[eBar] := False;
        end;
        bFHasHealth := False;
        SetMood(eChooseMood);
        Exit;
    end;
    aFTarget[mbHealth] := rAFrame.rActor.rHealth.dRatio;
    aFTarget[mbOxygen] := rAFrame.rActor.rOxygen.dRatio;
    aFTarget[mbHunger] := rAFrame.rActor.rHunger.dRatio;
    aFTarget[mbThirst] := rAFrame.rActor.rThirst.dRatio;
    // colpo: calo improvviso della salute
    if bFHasHealth and (dFLastHealth - aFTarget[mbHealth] > HIT_DROP) then
    begin
        bFHit := True;
        dFHitTime := dFTime;
    end;
    dFLastHealth := aFTarget[mbHealth];
    bFHasHealth := True;
    UpdateEta;
    SetMood(eChooseMood);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.UpdateEta
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Misurare quanto in fretta scendono ossigeno, fame e sete.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: per ogni valore tiene un campione (valore e ora di
//** inizio); dopo ETA_SAMPLE_SECONDS la velocita' e' il calo diviso il
//** tempo, filtrata con ETA_FILTER, e il campione riparte. Se il valore
//** sale (si mangia, si beve, si ricarica l'ossigeno) la velocita' torna a
//** zero e il campione riparte subito.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.UpdateEta;
var
    eBar: TMascotBar;
    dValue, dRate: Single;
begin
    for eBar := mbOxygen to High(TMascotBar) do
    begin
        dValue := aFTarget[eBar];
        if not aFEtaStarted[eBar] then
        begin
            aFEtaStarted[eBar] := True;
            aFEtaRef[eBar] := dValue;
            aFEtaRefTime[eBar] := dFTime;
        end
        else if dValue > aFEtaRef[eBar] + 0.005 then
        begin
            aFEtaRate[eBar] := 0;
            aFEtaKnown[eBar] := True;
            aFEtaRef[eBar] := dValue;
            aFEtaRefTime[eBar] := dFTime;
        end
        else if dFTime - aFEtaRefTime[eBar] >= ETA_SAMPLE_SECONDS then
        begin
            dRate := (aFEtaRef[eBar] - dValue) / (dFTime - aFEtaRefTime[eBar]);
            if aFEtaKnown[eBar] then
                aFEtaRate[eBar] := aFEtaRate[eBar] + (dRate - aFEtaRate[eBar]) * ETA_FILTER
            else
                aFEtaRate[eBar] := dRate;
            aFEtaKnown[eBar] := True;
            aFEtaRef[eBar] := dValue;
            aFEtaRefTime[eBar] := dFTime;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sEtaText
//** Parametri di ingresso: eABar: TMascotBar
//** Parametri di uscita: Result: string
//** Scopo: Testo del tempo che resta prima che il valore finisca.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: "RESTA m:ss" sotto l'ora, "RESTA 3h10" oltre;
//** STABILE se non scende; "--" finche' la prima misura non e' pronta.
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.sEtaText(eABar: TMascotBar): string;
var
    iSeconds: Int64;
    dSeconds: Single;
begin
    if not bHasData or not aFEtaKnown[eABar] then
        Exit(NO_VALUE);
    if (aFEtaRate[eABar] <= ETA_MIN_RATE) or (aFTarget[eABar] <= 0) then
        Exit(sTr('mascotte.stabile', 'STABILE'));
    dSeconds := aFTarget[eABar] / aFEtaRate[eABar];
    if dSeconds > 99 * 3600 then
        dSeconds := 99 * 3600;
    iSeconds := Round(dSeconds);
    if iSeconds >= 3600 then
        Result := sTrFmt('mascotte.resta', 'RESTA %s', [Format('%dh%.2d', [iSeconds div 3600,
            (iSeconds mod 3600) div 60])])
    else
        Result := sTrFmt('mascotte.resta', 'RESTA %s', [Format('%d:%.2d', [iSeconds div 60, iSeconds mod 60])]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.dGForce
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Accelerazione sentita dal personaggio (G).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: la maggiore fra la gravita' del personaggio e, se e' in
//** un veicolo con il G-meter, il valore del G-meter.
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.dGForce: Single;
begin
    Result := Abs(rFFrame.rActor.dGravity);
    if rFFrame.bHasVehicle and rFFrame.rVehicle.bHasFlight and rFFrame.rVehicle.rFlight.bHasGMeter then
        Result := Max(Result, Abs(rFFrame.rVehicle.rFlight.rGMeter.dCurrent));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.eChooseMood
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TMascotMood
//** Scopo: Scegliere lo stato della mascotte dalle condizioni del personaggio.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: controlla le condizioni dalla piu' grave alla meno grave
//** e prende la prima vera (l'ordine e' nell'intestazione della unit); se
//** nessuna e' vera decide la posizione (seduto, EVA, gravita' zero) o, in
//** mancanza, contento.
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.eChooseMood: TMascotMood;
var
    dTemp: Single;
    rActor: TTlmActor;
begin
    if not bHasData or bGameMenuOpen then
        Exit(mmPause);
    rActor := rFFrame.rActor;
    if aFTarget[mbHealth] <= HEALTH_DOWN then
        Exit(mmDown);
    if aFTarget[mbOxygen] < OXYGEN_LOW then
        Exit(mmOxygen);
    if bFHit and (dFTime - dFHitTime < HIT_SECONDS) then
        Exit(mmHurt);
    if aFTarget[mbHealth] < HEALTH_CRITICAL then
        Exit(mmZombie);
    if dGForce >= HIGH_G then
        Exit(mmHighG);
    dTemp := rActor.rBodyTemp.dCurrent;
    if (dTemp > 0) and (dTemp < TEMP_COLD) then
        Exit(mmCold);
    if dTemp > TEMP_HOT then
        Exit(mmHot);
    if rActor.dHeartRate >= STRESS_BPM then
        Exit(mmStress);
    if aFTarget[mbThirst] < FOOD_LOW then
        Exit(mmThirsty);
    if aFTarget[mbHunger] < FOOD_LOW then
        Exit(mmHungry);
    if rFFrame.bHasHeader and rActor.bHasState and (rActor.iCrimeStat >= WANTED_LEVEL) then
        Exit(mmWanted);
    if rActor.bHasState and (rActor.eLocomotion = loSeated) then
        Exit(mmSeat);
    if rActor.bHasState and (rActor.eLocomotion = loEva) then
        Exit(mmEva);
    if Abs(rActor.dGravity) < ZERO_G then
        Exit(mmZeroG);
    Result := mmOk;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.ePose
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TMascotPose
//** Scopo: Posa del corpo per lo stato attuale.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: alcuni stati hanno la loro posa (sdraiata, schiacciata,
//** in piedi nel ghiaccio o in pausa); gli altri seguono la posizione del
//** personaggio: seduta, fluttuante in EVA, a gravita' zero; colpito e
//** zombie in piedi sono un po' inclinati.
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.ePose: TMascotPose;
var
    rActor: TTlmActor;
begin
    case eFMood of
        mmDown:
            Exit(mpLie);
        mmHighG:
            Exit(mpSquat);
        mmCold, mmPause:
            Exit(mpStand);
    end;
    rActor := rFFrame.rActor;
    if rActor.bHasState and (rActor.eLocomotion = loSeated) then
        Result := mpSeat
    else if rActor.bHasState and (rActor.eLocomotion = loEva) then
        Result := mpFloat
    else if Abs(rActor.dGravity) < ZERO_G then
        Result := mpZeroG
    else if eFMood in [mmHurt, mmZombie] then
        Result := mpLean
    else
        Result := mpStand;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sMoodText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Nome dello stato attuale, mostrato nel titolo dell'MFD.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.sMoodText: string;
begin
    case eFMood of
        mmSeat:
            Result := sTr('mascotte.comandi', 'AI COMANDI');
        mmZeroG:
            Result := sTr('mascotte.gravitazero', 'GRAVITA'' ZERO');
        mmEva:
            Result := sTr('mascotte.eva', 'EVA');
        mmCold:
            Result := sTr('mascotte.freddo', 'FREDDO');
        mmHot:
            Result := sTr('mascotte.caldo', 'CALDO');
        mmHungry:
            Result := sTrFmt('mascotte.fame', 'FAME %d%%', [Round(aFTarget[mbHunger] * 100)]);
        mmThirsty:
            Result := sTrFmt('mascotte.sete', 'SETE %d%%', [Round(aFTarget[mbThirst] * 100)]);
        mmOxygen:
            Result := sTrFmt('mascotte.ossigeno', 'O2 %d%%', [Round(aFTarget[mbOxygen] * 100)]);
        mmStress:
            Result := sTr('mascotte.stress', 'SOTTO STRESS');
        mmHighG:
            Result := sTr('mascotte.gelevati', 'G ELEVATI');
        mmHurt:
            Result := sTr('mascotte.colpito', 'COLPITO');
        mmZombie:
            Result := sTr('mascotte.critica', 'SALUTE CRITICA');
        mmWanted:
            Result := sTrFmt('mascotte.ricercato', 'CRIME STAT %d', [rFFrame.rActor.iCrimeStat]);
        mmDown:
            Result := sTr('mascotte.incosciente', 'INCOSCIENTE');
        mmPause:
            Result := sTr('mascotte.pausa', 'IN PAUSA');
    else
        Result := sTr('mascotte.ok', 'TUTTO OK');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sStatusText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Stato in alto a destra: il nome dello stato della mascotte.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.sStatusText: string;
begin
    Result := sMoodText;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.iZoneColor
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore della zona del battito: verde a riposo, ambra sotto sforzo, rosso sotto stress.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.iZoneColor: TAlphaColor;
begin
    if not bHasData or (rFFrame.rActor.dHeartRate <= 0) then
        Result := rColors.iDim
    else if rFFrame.rActor.dHeartRate >= STRESS_BPM then
        Result := COLOR_RED
    else if rFFrame.rActor.dHeartRate >= EFFORT_BPM then
        Result := COLOR_AMBER
    else
        Result := COLOR_GREEN;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sZoneText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Nome della zona del battito (RIPOSO, SFORZO, STRESS).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.sZoneText: string;
begin
    if not bHasData or (rFFrame.rActor.dHeartRate <= 0) then
        Result := ''
    else if rFFrame.rActor.dHeartRate >= STRESS_BPM then
        Result := sTr('mascotte.zonastress', 'STRESS')
    else if rFFrame.rActor.dHeartRate >= EFFORT_BPM then
        Result := sTr('mascotte.sforzo', 'SFORZO')
    else
        Result := sTr('mascotte.riposo', 'RIPOSO');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sPlaceText
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Riga in basso: posizione del personaggio (a piedi / EVA / seduto, ruolo) e gravita'.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.sPlaceText: string;
var
    rActor: TTlmActor;
begin
    if not bHasData then
        Exit(sTr('widget.nodata', 'NESSUN DATO'));
    rActor := rFFrame.rActor;
    Result := '';
    if rActor.bHasState then
        case rActor.eLocomotion of
            loOnFoot:
                Result := sTr('vitali.apiedi', 'A PIEDI');
            loEva:
                Result := sTr('vitali.eva', 'EVA');
            loSeated:
                if rActor.eCrewRole = crPilot then
                    Result := sTr('vitali.seduto', 'SEDUTO') + ' ' + #$00B7 + ' ' +
                        sTr('vitali.pilota', 'PILOTA')
                else
                    Result := sTr('vitali.seduto', 'SEDUTO');
        end;
    if Result <> '' then
        Result := Result + ' ' + #$00B7 + ' ';
    Result := Result + Format('%.2f g', [dGForce]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.iBodyColor
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore del corpo della mascotte: il primario della skin, attenuato in pausa.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.iBodyColor: TAlphaColor;
begin
    if eFMood = mmPause then
        Result := rColors.iDim
    else
        Result := rColors.iPrimary;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.iLedColor
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore dei LED della visiera per lo stato attuale.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.iLedColor: TAlphaColor;
begin
    case eFMood of
        mmSeat, mmEva:
            Result := rColors.iPrimary;
        mmCold, mmOxygen:
            Result := COLOR_OXYGEN;
        mmHot, mmHighG:
            Result := COLOR_FIRE;
        mmHungry:
            Result := COLOR_HUNGER;
        mmThirsty:
            Result := COLOR_THIRST;
        mmStress, mmHurt, mmDown:
            Result := COLOR_RED;
        mmZombie:
            Result := COLOR_ZOMBIE;
        mmWanted:
            Result := COLOR_AMBER;
        mmPause:
            Result := rColors.iText;
    else
        Result := COLOR_ECG;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.Animate
//** Parametri di ingresso: dADeltaT: Single; bAAnimate: Boolean
//** Parametri di uscita: nessuno
//** Scopo: Avanzare l'orologio, il battito del cuore, la traccia ECG e i valori mostrati.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: l'orologio (dFTime) avanza sempre: serve alla durata del
//** colpo, al tempo che resta e al tremolio delle fiamme. Cuore e traccia
//** avanzano di un battito ogni 60 / battito secondi (ritmo vero). Lo stato
//** viene ricalcolato anche qui, cosi' il colpo finisce dopo HIT_SECONDS
//** anche se i pacchetti non arrivano.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.Animate(dADeltaT: Single; bAAnimate: Boolean);
var
    eBar: TMascotBar;
begin
    dFTime := dFTime + dADeltaT;
    for eBar := Low(TMascotBar) to High(TMascotBar) do
        if bAAnimate then
            aFShown[eBar] := dApproach(aFShown[eBar], aFTarget[eBar], dADeltaT)
        else
            aFShown[eBar] := aFTarget[eBar];
    if bHasData and (rFFrame.rActor.dHeartRate > 0) then
    begin
        dFBeat := Frac(dFBeat + dADeltaT * rFFrame.rActor.dHeartRate / 60);
        dFEcgPhase := Frac(dFEcgPhase + dADeltaT * rFFrame.rActor.dHeartRate / 60);
    end;
    SetMood(eChooseMood);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.SetMood
//** Parametri di ingresso: eAMood: TMascotMood
//** Parametri di uscita: nessuno
//** Scopo: Cambiare lo stato della mascotte e far partire la frase del nuovo stato.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: se lo stato non cambia non fa nulla. Al cambio la frase
//** del nuovo stato parte da adesso, a meno che la stessa frase non sia
//** stata mostrata meno di PHRASE_REPEAT secondi fa (uno stato che va e
//** viene vicino a una soglia non la ripete di continuo): in quel caso la
//** frase in corso, che parla dello stato precedente, sparisce. Anche il
//** primo stato calcolato ha la sua frase.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.SetMood(eAMood: TMascotMood);
begin
    if bFMoodKnown and (eAMood = eFMood) then
        Exit;
    eFMood := eAMood;
    bFMoodKnown := True;
    if aFPhraseSaid[eAMood] and (dFTime - aFPhraseTime[eAMood] < PHRASE_REPEAT) then
    begin
        bFPhraseOn := False;
        Exit;
    end;
    bFPhraseOn := True;
    eFPhraseMood := eAMood;
    dFPhraseStart := dFTime;
    aFPhraseSaid[eAMood] := True;
    aFPhraseTime[eAMood] := dFTime;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.sPhrase
//** Parametri di ingresso: eAMood: TMascotMood
//** Parametri di uscita: Result: string
//** Scopo: Frase di Major G.Litch per uno stato.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: una frase breve (circa 25 caratteri, una riga sopra la
//** mascotte) per ognuno dei 16 stati, tradotta dai file di lingua
//** (chiavi mascotte.frase.*).
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.sPhrase(eAMood: TMascotMood): string;
begin
    case eAMood of
        mmSeat:
            Result := sTr('mascotte.frase.seduto', 'Cintura allacciata. Si va!');
        mmZeroG:
            Result := sTr('mascotte.frase.gravita0', 'Su, gi' + #$00F9 + '... dov''' + #$00E8 + ' il gi' +
                #$00F9 + '?');
        mmEva:
            Result := sTr('mascotte.frase.eva', 'Passeggiata spaziale!');
        mmCold:
            Result := sTr('mascotte.frase.freddo', 'Ghiacciolo d''ordinanza.');
        mmHot:
            Result := sTr('mascotte.frase.caldo', 'Qui si arrostisce!');
        mmHungry:
            Result := sTr('mascotte.frase.fame', 'Un burrito, per piet' + #$00E0 + '!');
        mmThirsty:
            Result := sTr('mascotte.frase.sete', 'Acqua! Anche riciclata.');
        mmOxygen:
            Result := sTr('mascotte.frase.ossigeno', 'Aria... mi serve aria!');
        mmStress:
            Result := sTr('mascotte.frase.stress', 'Calma. Respira. Panico!');
        mmHighG:
            Result := sTr('mascotte.frase.forzag', 'Mi sento un francobollo.');
        mmHurt:
            Result := sTr('mascotte.frase.colpito', 'Ahi! Questa l''ho sentita.');
        mmZombie:
            Result := sTr('mascotte.frase.zombie', 'Cervello... ehm, medpen!');
        mmWanted:
            Result := sTr('mascotte.frase.ricercato', 'Non sono stato io. Forse.');
        mmDown:
            Result := sTr('mascotte.frase.svenuto', 'Chiamate un medico...');
        mmPause:
            Result := sTr('mascotte.frase.pausa', 'Pausa. Non disturbare.');
    else
        Result := sTr('mascotte.frase.ok', 'Tutto nominale, Citizen!');
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TPilotMascotWidget.dPhraseLevel
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Visibilita' (0..1) della frase in questo momento.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: compare in PHRASE_IN secondi, resta fino a
//** PHRASE_SECONDS dall'inizio e sparisce in PHRASE_FADE; nessuna frase: 0.
//***********************************************************************************************************
//***********************************************************************************************************
function TPilotMascotWidget.dPhraseLevel: Single;
var
    dAge: Single;
begin
    Result := 0;
    if not bFPhraseOn then
        Exit;
    dAge := dFTime - dFPhraseStart;
    if (dAge < 0) or (dAge >= PHRASE_SECONDS + PHRASE_FADE) then
        Exit;
    if dAge < PHRASE_IN then
        Result := dAge / PHRASE_IN
    else if dAge <= PHRASE_SECONDS then
        Result := 1
    else
        Result := 1 - (dAge - PHRASE_SECONDS) / PHRASE_FADE;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintPhrase
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la frase di Major G.Litch in un fumetto sopra la mascotte.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: fumetto scuro con il bordo nel colore della skin, largo
//** quanto il testo intero (cosi' non si allarga mentre si scrive) e
//** centrato su PHRASE_CX, con la punta verso la testa. Il testo compare
//** a macchina da scrivere (PHRASE_CPS caratteri al secondo) con un
//** cursore "_" che lampeggia finche' la scrittura non finisce; il tutto
//** segue la visibilita' (dPhraseLevel). Un testo troppo lungo (traduzioni)
//** e' accorciato con i puntini (sFitText).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintPhrase(dAOpacity: Single);
var
    sText, sShown: string;
    dLevel, dWidth, dLeft, dRight, dBottom: Single;
    iChars: Integer;
begin
    dLevel := dPhraseLevel;
    if dLevel <= 0.001 then
        Exit;
    dAOpacity := dAOpacity * dLevel;
    sText := sFitText(sPhrase(eFPhraseMood), PHRASE_SIZE, True, PHRASE_MAX_W);
    // sFitText ha impostato il carattere del testo: la larghezza e' nelle unita' del riquadro
    dWidth := Canvas.TextWidth(sText);
    dLeft := PHRASE_CX - dWidth / 2 - PHRASE_PAD;
    dRight := PHRASE_CX + dWidth / 2 + PHRASE_PAD;
    dBottom := PHRASE_TOP + PHRASE_H;
    // punta verso la testa, poi il fumetto sopra
    FillPolygon3D([PointF(PHRASE_CX + 8, dBottom - 1), PointF(PHRASE_CX + 20, dBottom - 1),
        PointF(PHRASE_CX + 12, dBottom + 7)], iWithAlpha(rColors.iPrimary, $D0), dAOpacity);
    FillBoxFlat(RectF(dLeft, PHRASE_TOP, dRight, dBottom), iWithAlpha(COLOR_VISOR, $E6), 5, dAOpacity);
    StrokeBox(RectF(dLeft, PHRASE_TOP, dRight, dBottom), rColors.iPrimary, 1.2, 5, dAOpacity);
    // scrittura a macchina con il cursore
    iChars := Trunc((dFTime - dFPhraseStart) * PHRASE_CPS);
    if iChars < 0 then
        iChars := 0;
    if iChars >= Length(sText) then
        sShown := sText
    else
    begin
        sShown := Copy(sText, 1, iChars);
        if Frac((dFTime - dFPhraseStart) * 3) < 0.5 then
            sShown := sShown + '_';
    end;
    DrawTextAt(PHRASE_CX - dWidth / 2, PHRASE_TOP + PHRASE_H / 2 + PHRASE_SIZE * 0.35, sShown, PHRASE_SIZE,
        rColors.iText, TTextAlign.Leading, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PushMatrix
//** Parametri di ingresso: mAMatrix: TMatrix
//** Parametri di uscita: nessuno
//** Scopo: Applicare una trasformazione locale prima di quella attuale del canvas.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: chi la chiama salva prima lo stato del canvas
//** (Canvas.SaveState) e lo ripristina dopo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PushMatrix(const mAMatrix: TMatrix);
begin
    Canvas.SetMatrix(mAMatrix * Canvas.Matrix);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.FillVolume
//** Parametri di ingresso: rARect: TRectF; dARadius: Single; bAEllipse: Boolean; iAColor: TAlphaColor;
//**                        dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una parte del corpo: un rettangolo arrotondato o un'ellisse.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: piatto, riempimento tenue e contorno del colore; 3D,
//** sfumatura radiale da chiaro (centro) a scuro (bordo), contorno chiaro e
//** un riflesso in alto a sinistra. Nel gradiente radiale di FMX il primo
//** colore e' quello del bordo.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.FillVolume(const rARect: TRectF; dARadius: Single; bAEllipse: Boolean;
    iAColor: TAlphaColor; dAOpacity: Single);
var
    oBrush: TBrush;
begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    if b3D then
    begin
        oBrush := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
        try
            oBrush.Gradient.Style := TGradientStyle.Radial;
            oBrush.Gradient.Color := iMixColors(iAColor, TAlphaColors.Black, 0.55);
            oBrush.Gradient.Color1 := iMixColors(iAColor, COLOR_WHITE, 0.5);
            if bAEllipse then
                Canvas.FillEllipse(rARect, dAOpacity, oBrush)
            else
                Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity, oBrush);
        finally
            oBrush.Free;
        end;
        Canvas.Stroke.Thickness := 1.2;
        Canvas.Stroke.Color := iMixColors(iAColor, COLOR_WHITE, 0.35);
    end
    else
    begin
        Canvas.Fill.Kind := TBrushKind.Solid;
        Canvas.Fill.Color := iWithAlpha(iAColor, $1A);
        if bAEllipse then
            Canvas.FillEllipse(rARect, dAOpacity)
        else
            Canvas.FillRect(rARect, dARadius, dARadius, AllCorners, dAOpacity);
        Canvas.Stroke.Thickness := 1.4;
        Canvas.Stroke.Color := iAColor;
    end;
    if bAEllipse then
        Canvas.DrawEllipse(rARect, dAOpacity)
    else
        Canvas.DrawRect(rARect, dARadius, dARadius, AllCorners, dAOpacity);
    if b3D then
        FillEllipseFlat(RectF(rARect.Left + rARect.Width * 0.16, rARect.Top + rARect.Height * 0.1,
            rARect.Left + rARect.Width * 0.5, rARect.Top + rARect.Height * 0.3), iWithAlpha(COLOR_WHITE, $40),
            dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.LedPath
//** Parametri di ingresso: oAPath: TPathData; iAColor: TAlphaColor; dAWidth, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un tratto dell'espressione come LED: alone largo e tenue, poi il tratto.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.LedPath(oAPath: TPathData; iAColor: TAlphaColor; dAWidth, dAOpacity: Single);
begin
    Canvas.Stroke.Kind := TBrushKind.Solid;
    Canvas.Stroke.Dash := TStrokeDash.Solid;
    Canvas.Stroke.Cap := TStrokeCap.Round;
    Canvas.Stroke.Join := TStrokeJoin.Round;
    Canvas.Stroke.Thickness := dAWidth * 2.6;
    Canvas.Stroke.Color := iWithAlpha(iAColor, $38);
    Canvas.DrawPath(oAPath, dAOpacity);
    Canvas.Stroke.Thickness := dAWidth;
    Canvas.Stroke.Color := iAColor;
    Canvas.DrawPath(oAPath, dAOpacity);
    Canvas.Stroke.Cap := TStrokeCap.Flat;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.FillPathColor
//** Parametri di ingresso: oAPath: TPathData; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Riempire un percorso con un colore.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.FillPathColor(oAPath: TPathData; iAColor: TAlphaColor; dAOpacity: Single);
begin
    Canvas.Fill.Kind := TBrushKind.Solid;
    Canvas.Fill.Color := iAColor;
    Canvas.FillPath(oAPath, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.DrawDrop
//** Parametri di ingresso: dAX, dAY, dAHeight: Single; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una goccia (sudore, lacrima) con la punta in alto in dAX, dAY.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.DrawDrop(dAX, dAY, dAHeight: Single; iAColor: TAlphaColor; dAOpacity: Single);
var
    oPath: TPathData;
begin
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(dAX, dAY));
        oPath.QuadCurveTo(PointF(dAX + dAHeight * 0.36, dAY + dAHeight * 0.72), PointF(dAX, dAY + dAHeight));
        oPath.QuadCurveTo(PointF(dAX - dAHeight * 0.36, dAY + dAHeight * 0.72), PointF(dAX, dAY));
        oPath.ClosePath;
        FillPathColor(oPath, iAColor, dAOpacity);
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.DrawFlame
//** Parametri di ingresso: dAX, dABase, dAHeight, dAWidth: Single; iAColor: TAlphaColor; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare una fiamma stilizzata con la base in dAX, dABase e la punta in alto.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.DrawFlame(dAX, dABase, dAHeight, dAWidth: Single; iAColor: TAlphaColor;
    dAOpacity: Single);
var
    oPath: TPathData;
begin
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(dAX, dABase));
        oPath.CurveTo(PointF(dAX - dAWidth, dABase - dAHeight * 0.25),
            PointF(dAX - dAWidth * 0.15, dABase - dAHeight * 0.62), PointF(dAX, dABase - dAHeight));
        oPath.CurveTo(PointF(dAX + dAWidth * 0.15, dABase - dAHeight * 0.62),
            PointF(dAX + dAWidth, dABase - dAHeight * 0.25), PointF(dAX, dABase));
        oPath.ClosePath;
        FillPathColor(oPath, iAColor, dAOpacity);
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.DrawSnowflake
//** Parametri di ingresso: dAX, dAY, dARadius, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un fiocco di neve (tre segmenti incrociati).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.DrawSnowflake(dAX, dAY, dARadius, dAOpacity: Single);
var
    iArm: Integer;
    dAngle: Single;
begin
    for iArm := 0 to 2 do
    begin
        dAngle := iArm * Pi / 3;
        DrawSegment(dAX - dARadius * Cos(dAngle), dAY - dARadius * Sin(dAngle), dAX + dARadius * Cos(dAngle),
            dAY + dARadius * Sin(dAngle), COLOR_ICE_EDGE, 1.3, dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintFlames
//** Parametri di ingresso: bAFront: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare le fiamme dello stato "caldo": dietro la mascotte (bAFront False) o davanti.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni fiamma ha un corpo arancio e un cuore giallo piu'
//** piccolo; l'altezza tremola con l'orologio (dFTime), ognuna con la sua
//** fase. Dietro: attorno alla testa, alle spalle, ai fianchi e ai piedi;
//** davanti: piccole fiamme ai piedi e alle mani. In 3D i corpi sfumano dal
//** rosso al giallo (due passate).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintFlames(bAFront: Boolean; dAOpacity: Single);
const
    BACK: array[0..8, 0..3] of Single = ((56, 214, 70, 16), (144, 214, 70, 16), (66, 150, 78, 16),
        (134, 150, 78, 16), (80, 40, 52, 14), (120, 40, 52, 14), (100, 26, 62, 15), (48, 110, 56, 13),
        (152, 110, 56, 13));
    FRONT: array[0..3, 0..3] of Single = ((86, 226, 22, 8), (114, 226, 22, 8), (66, 166, 20, 7),
        (134, 166, 20, 7));
var
    iFlame: Integer;
    dFlicker: Single;
begin
    if bAFront then
    begin
        for iFlame := 0 to High(FRONT) do
        begin
            dFlicker := 0.9 + 0.12 * Sin(dFTime * 13 + iFlame * 2.1);
            DrawFlame(FRONT[iFlame, 0], FRONT[iFlame, 1], FRONT[iFlame, 2] * dFlicker, FRONT[iFlame, 3],
                COLOR_FLAME_CORE, dAOpacity);
        end;
        Exit;
    end;
    for iFlame := 0 to High(BACK) do
    begin
        dFlicker := 0.88 + 0.14 * Sin(dFTime * 11 + iFlame * 1.7);
        if b3D then
            DrawFlame(BACK[iFlame, 0], BACK[iFlame, 1], BACK[iFlame, 2] * dFlicker * 1.06,
                BACK[iFlame, 3] * 1.1, COLOR_RED, dAOpacity * 0.8);
        DrawFlame(BACK[iFlame, 0], BACK[iFlame, 1], BACK[iFlame, 2] * dFlicker, BACK[iFlame, 3], COLOR_FIRE,
            dAOpacity * 0.9);
        DrawFlame(BACK[iFlame, 0], BACK[iFlame, 1] - 2, BACK[iFlame, 2] * dFlicker * 0.6,
            BACK[iFlame, 3] * 0.55, COLOR_FLAME_CORE, dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintIce
//** Parametri di ingresso: dALeft, dATop, dARight, dABottom, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il blocco di ghiaccio dello stato "freddo" davanti alla mascotte.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: la faccia davanti e' il rettangolo dALeft..dARight,
//** dATop..dABottom (attorno alla figura). Un parallelepipedo trasparente in prospettiva (faccia
//** davanti, sopra e di lato, con opacita' diverse), riflessi bianchi, una
//** crepa, ghiaccioli sotto e fiocchi di neve attorno. In 3D le facce sono
//** un po' piu' piene.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintIce(dALeft, dATop, dARight, dABottom, dAOpacity: Single);
const
    DEPTH = 18;
    ICICLES: array[0..3] of Single = (0.145, 0.364, 0.618, 0.873);
var
    dFill, dX: Single;
    iItem: Integer;
    oPath: TPathData;
begin
    dFill := 1;
    if b3D then
        dFill := 1.4;
    // sopra e di lato
    FillPolygon3D([PointF(dALeft, dATop), PointF(dALeft + DEPTH, dATop - DEPTH), PointF(dARight + DEPTH,
        dATop - DEPTH), PointF(dARight, dATop)], COLOR_ICE, dAOpacity * 0.3 * dFill);
    FillPolygon3D([PointF(dARight, dATop), PointF(dARight + DEPTH, dATop - DEPTH), PointF(dARight + DEPTH,
        dABottom - DEPTH), PointF(dARight, dABottom)], COLOR_ICE, dAOpacity * 0.14 * dFill);
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(dALeft, dATop));
        oPath.LineTo(PointF(dALeft + DEPTH, dATop - DEPTH));
        oPath.LineTo(PointF(dARight + DEPTH, dATop - DEPTH));
        oPath.LineTo(PointF(dARight + DEPTH, dABottom - DEPTH));
        oPath.LineTo(PointF(dARight, dABottom));
        oPath.MoveTo(PointF(dARight, dATop));
        oPath.LineTo(PointF(dARight + DEPTH, dATop - DEPTH));
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Join := TStrokeJoin.Round;
        Canvas.Stroke.Thickness := 1;
        Canvas.Stroke.Color := iWithAlpha(COLOR_ICE_EDGE, $B0);
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    // davanti
    FillBoxFlat(RectF(dALeft, dATop, dARight, dABottom), iWithAlpha(COLOR_ICE, Byte(Round($33 * dFill))), 6,
        dAOpacity);
    StrokeBox(RectF(dALeft, dATop, dARight, dABottom), iWithAlpha(COLOR_ICE_EDGE, $D9), 1.4, 6, dAOpacity);
    // riflessi e crepa
    DrawSegment(dALeft + 10, dATop + 32, dALeft + 34, dATop + 8, iWithAlpha(COLOR_WHITE, $8C), 2.2, dAOpacity);
    DrawSegment(dALeft + 10, dATop + 50, dALeft + 50, dATop + 10, iWithAlpha(COLOR_WHITE, $8C), 2.2, dAOpacity);
    DrawSegment(dARight - 26, dABottom - 16, dARight - 6, dABottom - 36, iWithAlpha(COLOR_WHITE, $8C), 2.2,
        dAOpacity);
    DrawSegment(dARight - 34, dATop + 92, dARight - 22, dATop + 100, iWithAlpha(COLOR_ICE_EDGE, $99), 1,
        dAOpacity);
    DrawSegment(dARight - 22, dATop + 100, dARight - 28, dATop + 112, iWithAlpha(COLOR_ICE_EDGE, $99), 1,
        dAOpacity);
    DrawSegment(dARight - 28, dATop + 112, dARight - 16, dATop + 122, iWithAlpha(COLOR_ICE_EDGE, $99), 1,
        dAOpacity);
    // ghiaccioli e fiocchi
    for iItem := 0 to High(ICICLES) do
    begin
        dX := dALeft + (dARight - dALeft) * ICICLES[iItem];
        FillPolygon3D([PointF(dX - 4, dABottom), PointF(dX, dABottom + 12), PointF(dX + 4, dABottom)],
            COLOR_ICE_EDGE, dAOpacity * 0.7);
    end;
    DrawSnowflake(dALeft - 14, dATop + 32, 5, dAOpacity);
    DrawSnowflake(dARight + 32, dATop + 68, 4, dAOpacity);
    DrawSnowflake(dALeft - 20, dATop + 142, 4, dAOpacity);
    DrawSnowflake(dARight + 28, dATop + 12, 5, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintLimb
//** Parametri di ingresso: dAX, dAY, dAAngle: Single; bALeg, bAShort: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare un braccio (con la mano) o una gamba (con lo stivale) attaccati in dAX, dAY.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: il pezzo e' disegnato in verticale verso il basso dal
//** punto di attacco e ruotato di dAAngle gradi (orari); bAShort (gambe da
//** seduti) lo accorcia a meta', come visto di scorcio.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintLimb(dAX, dAY, dAAngle: Single; bALeg, bAShort: Boolean; dAOpacity: Single);
var
    oState: TCanvasSaveState;
    mLocal: TMatrix;
begin
    oState := Canvas.SaveState;
    try
        mLocal := TMatrix.CreateRotation(DegToRad(dAAngle)) * TMatrix.CreateTranslation(dAX, dAY);
        if bAShort then
            mLocal := TMatrix.CreateScaling(1, 0.5) * mLocal;
        PushMatrix(mLocal);
        if bALeg then
        begin
            FillVolume(RectF(-10, 0, 10, 44), 10, False, iBodyColor, dAOpacity);
            FillVolume(RectF(-13, 38, 13, 54), 7, False, iBodyColor, dAOpacity);
        end
        else
        begin
            FillVolume(RectF(-9, 0, 9, 42), 9, False, iBodyColor, dAOpacity);
            FillVolume(RectF(-9.5, 34.5, 9.5, 53.5), 0, True, iBodyColor, dAOpacity);
        end;
    finally
        Canvas.RestoreState(oState);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintHeart
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il pannello sul petto con il cuore che batte al ritmo vero.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: il cuore (DrawHeartAt) e' nel colore della zona del
//** battito; senza battito resta fermo e attenuato.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintHeart(dAOpacity: Single);
begin
    FillBoxFlat(RectF(88, 112, 112, 130), COLOR_VISOR, 5, dAOpacity);
    StrokeBox(RectF(88, 112, 112, 130), iWithAlpha(rColors.iPrimary, $80), 1, 5, dAOpacity);
    if eFMood = mmStress then
        DrawHeartAt(100, 121, 7, dAOpacity)
    else
        DrawHeartAt(100, 121, 5.5, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.DrawHeartAt
//** Parametri di ingresso: dAX, dAY, dASize, dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare il cuore che batte, centrato in dAX, dAY, nel colore della zona del battito.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: all'inizio di ogni battito (dFBeat) si gonfia fino al
//** 28% in piu' e torna come prima; un alone tenue lo fa sembrare una luce.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.DrawHeartAt(dAX, dAY, dASize, dAOpacity: Single);
var
    oPath: TPathData;
    dSize, dBump: Single;
begin
    dBump := 1 - Abs(dFBeat - 0.12) / 0.12;
    if dBump < 0 then
        dBump := 0;
    dSize := dASize * (1 + 0.28 * dBump);
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(dAX, dAY + dSize * 0.9));
        oPath.CurveTo(PointF(dAX - dSize * 1.2, dAY + dSize * 0.1),
            PointF(dAX - dSize * 0.9, dAY - dSize * 0.8),
            PointF(dAX, dAY - dSize * 0.3));
        oPath.CurveTo(PointF(dAX + dSize * 0.9, dAY - dSize * 0.8),
            PointF(dAX + dSize * 1.2, dAY + dSize * 0.1),
            PointF(dAX, dAY + dSize * 0.9));
        oPath.ClosePath;
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Thickness := 3;
        Canvas.Stroke.Color := iWithAlpha(iZoneColor, $40);
        Canvas.DrawPath(oPath, dAOpacity);
        FillPathColor(oPath, iZoneColor, dAOpacity);
    finally
        oPath.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintFace
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la visiera e l'espressione a LED per lo stato attuale.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: la visiera e' un rettangolo scuro arrotondato (in 3D con
//** un riflesso); occhi e bocca sono tratti LED (LedPath) nel colore dello
//** stato: sorriso (contento, EVA, gravita' zero), concentrato (ai
//** comandi), triste con la lacrimuccia (colpito), zombie (un occhio a X,
//** uno sbarrato, bocca con i punti), denti che battono (freddo), occhi
//** stanchi (caldo), bocca aperta (fame), lingua fuori (sete), occhi
//** sbarrati e bocca a O (ossigeno), spavento (stress), occhi strizzati
//** (G elevati), occhiali da sole (ricercato), occhi a X (incosciente),
//** occhi chiusi (pausa).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintFace(dAOpacity: Single);
var
    oPath: TPathData;
    iLed: TAlphaColor;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Arc2
    //** Parametri di ingresso: dAX1, dAY1, dACX, dACY, dAX2, dAY2: Single
    //** Parametri di uscita: nessuno
    //** Scopo: Aggiungere al percorso un arco (curva quadratica) da dAX1, dAY1 a dAX2, dAY2.
    //** Data Ultima Modifica: 25/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Arc2(dAX1, dAY1, dACX, dACY, dAX2, dAY2: Single);
    begin
        oPath.MoveTo(PointF(dAX1, dAY1));
        oPath.QuadCurveTo(PointF(dACX, dACY), PointF(dAX2, dAY2));
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Seg
    //** Parametri di ingresso: dAX1, dAY1, dAX2, dAY2: Single
    //** Parametri di uscita: nessuno
    //** Scopo: Aggiungere al percorso un segmento.
    //** Data Ultima Modifica: 25/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Seg(dAX1, dAY1, dAX2, dAY2: Single);
    begin
        oPath.MoveTo(PointF(dAX1, dAY1));
        oPath.LineTo(PointF(dAX2, dAY2));
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Ring
    //** Parametri di ingresso: dACX, dACY, dARadius: Single
    //** Parametri di uscita: nessuno
    //** Scopo: Aggiungere al percorso un cerchio.
    //** Data Ultima Modifica: 25/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Ring(dACX, dACY, dARadius: Single);
    begin
        oPath.AddEllipse(RectF(dACX - dARadius, dACY - dARadius, dACX + dARadius, dACY + dARadius));
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Dot
    //** Parametri di ingresso: dACX, dACY, dARadius: Single
    //** Parametri di uscita: nessuno
    //** Scopo: Disegnare un punto pieno nel colore dei LED.
    //** Data Ultima Modifica: 25/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Dot(dACX, dACY, dARadius: Single);
    begin
        FillEllipseFlat(RectF(dACX - dARadius, dACY - dARadius, dACX + dARadius, dACY + dARadius), iLed,
            dAOpacity);
    end;

begin
    // visiera
    FillBoxFlat(RectF(70, 44, 130, 84), COLOR_VISOR, 18, dAOpacity);
    if b3D then
        FillBoxGradient(RectF(70, 44, 130, 84), iWithAlpha($FF2A4B57, $C0), iWithAlpha(COLOR_VISOR, 0), 18,
            dAOpacity);
    StrokeBox(RectF(70, 44, 130, 84), iWithAlpha(rColors.iPrimary, $99), 1, 18, dAOpacity);
    iLed := iLedColor;
    oPath := TPathData.Create;
    try
        case eFMood of
            mmSeat:
                begin
                    Seg(83, 58, 94, 61);
                    Seg(117, 58, 106, 61);
                    Seg(85, 65, 93, 65);
                    Seg(107, 65, 115, 65);
                    Arc2(93, 74, 100, 77, 107, 74);
                end;
            mmHurt:
                begin
                    Seg(83, 58, 94, 55);
                    Seg(117, 58, 106, 55);
                    Arc2(84, 65, 89, 60, 94, 65);
                    Arc2(106, 65, 111, 60, 116, 65);
                    Arc2(91, 78, 100, 71, 109, 78);
                end;
            mmZombie:
                begin
                    Seg(84, 58, 93, 67);
                    Seg(93, 58, 84, 67);
                    Ring(111, 62, 6.5);
                    oPath.MoveTo(PointF(88, 76));
                    oPath.LineTo(PointF(93, 73));
                    oPath.LineTo(PointF(98, 77));
                    oPath.LineTo(PointF(103, 72));
                    oPath.LineTo(PointF(108, 76));
                    oPath.LineTo(PointF(113, 73));
                    Seg(95, 72, 95, 78);
                    Seg(101, 72, 101, 78);
                    Seg(107, 71, 107, 77);
                end;
            mmCold:
                begin
                    oPath.MoveTo(PointF(88, 74));
                    oPath.LineTo(PointF(92, 71));
                    oPath.LineTo(PointF(96, 75));
                    oPath.LineTo(PointF(100, 71));
                    oPath.LineTo(PointF(104, 75));
                    oPath.LineTo(PointF(108, 71));
                    oPath.LineTo(PointF(112, 74));
                end;
            mmHot:
                begin
                    Arc2(84, 64, 89, 60, 94, 64);
                    Arc2(106, 64, 111, 60, 116, 64);
                    Seg(84, 61, 94, 61);
                    Seg(106, 61, 116, 61);
                    oPath.MoveTo(PointF(90, 75));
                    oPath.QuadCurveTo(PointF(95, 72), PointF(100, 75));
                    oPath.QuadCurveTo(PointF(105, 78), PointF(110, 75));
                end;
            mmHungry:
                begin
                    Arc2(84, 60, 89, 66, 94, 60);
                    Arc2(106, 60, 111, 66, 116, 60);
                    oPath.AddEllipse(RectF(94, 69, 106, 79));
                end;
            mmThirsty:
                begin
                    Seg(84, 63, 94, 63);
                    Seg(106, 63, 116, 63);
                    Arc2(84, 60, 89, 56, 94, 60);
                    Arc2(106, 60, 111, 56, 116, 60);
                    Seg(91, 73, 109, 73);
                end;
            mmOxygen:
                begin
                    Ring(89, 62, 6);
                    Ring(111, 62, 6);
                    oPath.AddEllipse(RectF(95.5, 70.5, 104.5, 81.5));
                end;
            mmStress:
                begin
                    Seg(83, 55, 94, 58);
                    Seg(117, 55, 106, 58);
                    Ring(89, 64, 4.5);
                    Ring(111, 64, 4.5);
                    oPath.AddRectangle(RectF(90, 71, 110, 79), 2, 2, AllCorners);
                    Seg(95, 71, 95, 79);
                    Seg(100, 71, 100, 79);
                    Seg(105, 71, 105, 79);
                end;
            mmHighG:
                begin
                    Seg(83, 60, 95, 63);
                    Seg(83, 66, 95, 63);
                    Seg(117, 60, 105, 63);
                    Seg(117, 66, 105, 63);
                    oPath.AddRectangle(RectF(86, 70, 114, 77), 3, 3, AllCorners);
                    Seg(93, 70, 93, 77);
                    Seg(100, 70, 100, 77);
                    Seg(107, 70, 107, 77);
                end;
            mmWanted:
                Arc2(92, 76, 102, 79, 109, 73);
            mmDown:
                begin
                    Seg(85, 58, 93, 66);
                    Seg(93, 58, 85, 66);
                    Seg(107, 58, 115, 66);
                    Seg(115, 58, 107, 66);
                    Seg(92, 75, 108, 75);
                end;
            mmPause:
                begin
                    Arc2(84, 62, 89, 67, 94, 62);
                    Arc2(106, 62, 111, 67, 116, 62);
                    Arc2(96, 75, 100, 77, 104, 75);
                end;
        else
            begin
                // contento (anche in EVA e a gravita' zero)
                Arc2(84, 64, 89, 57, 94, 64);
                Arc2(106, 64, 111, 57, 116, 64);
                Arc2(90, 72, 100, 80, 110, 72);
            end;
        end;
        LedPath(oPath, iLed, 2.6, dAOpacity);
    finally
        oPath.Free;
    end;
    // dettagli pieni
    case eFMood of
        mmHurt:
            DrawDrop(113, 67, 11, COLOR_OXYGEN, dAOpacity);
        mmZombie:
            Dot(113, 64, 2);
        mmCold:
            begin
                Dot(89, 62, 3.2);
                Dot(111, 62, 3.2);
            end;
        mmThirsty:
            begin
                oPath := TPathData.Create;
                try
                    oPath.MoveTo(PointF(97, 73));
                    oPath.LineTo(PointF(97, 78));
                    oPath.QuadCurveTo(PointF(100, 82), PointF(103, 78));
                    oPath.LineTo(PointF(103, 73));
                    oPath.ClosePath;
                    FillPathColor(oPath, COLOR_TONGUE, dAOpacity);
                finally
                    oPath.Free;
                end;
            end;
        mmOxygen:
            begin
                Dot(89, 62, 1.8);
                Dot(111, 62, 1.8);
            end;
        mmWanted:
            begin
                // occhiali da sole
                FillPolygon3D([PointF(78, 58), PointF(122, 58), PointF(120, 66), PointF(106, 68),
                    PointF(102, 62), PointF(98, 62), PointF(94, 68), PointF(80, 66)], TAlphaColors.Black,
                    dAOpacity);
                DrawSegment(84, 61, 89, 61, iWithAlpha(COLOR_WHITE, $B0), 1.5, dAOpacity);
            end;
    end;
    // riflesso del casco in 3D
    if b3D then
    begin
        oPath := TPathData.Create;
        try
            Arc2(76, 54, 82, 46, 94, 46);
            Canvas.Stroke.Cap := TStrokeCap.Round;
            Canvas.Stroke.Thickness := 2.5;
            Canvas.Stroke.Color := iWithAlpha(COLOR_WHITE, $59);
            Canvas.DrawPath(oPath, dAOpacity);
            Canvas.Stroke.Cap := TStrokeCap.Flat;
        finally
            oPath.Free;
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintExtras
//** Parametri di ingresso: bASprite: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare i dettagli attorno alla mascotte per lo stato (sudore, brividi, fumetto...).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: sono nello stesso sistema della mascotte (ruotano con
//** lei): crepe e ondine verdi (zombie), segni dei brividi (freddo), gocce
//** di sudore (caldo, stress), brontolio della pancia e fumetto con il
//** cibo (fame), goccia vuota (sete), bollicine (ossigeno), frecce verso il
//** basso (G elevati), "Z z z" (pausa), fasce (colpito, zombie). Con le
//** immagini (bASprite) fasce e crepe sono gia' nel disegno e non si
//** ripetono. Fumetto, goccia, bollicine e "Z z z", sopra la testa, si
//** attenuano mentre e' mostrata la frase (dPhraseLevel).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintExtras(bASprite: Boolean; dAOpacity: Single);
var
    oPath: TPathData;
    iItem: Integer;
    dTop: Single;
begin
    // con le immagini fasce, crepe e lacrime sono gia' nel disegno
    if bASprite and (eFMood in [mmHurt, mmZombie]) then
        Exit;
    // i dettagli sopra la testa si attenuano mentre c'e' la frase, che occupa lo stesso spazio
    dTop := 1 - dPhraseLevel;
    oPath := TPathData.Create;
    try
        case eFMood of
            mmHurt:
                begin
                    FillBoxFlat(RectF(82, 182, 96, 187), COLOR_BANDAGE, 1, dAOpacity);
                    FillBoxFlat(RectF(82, 189, 96, 194), COLOR_BANDAGE, 1, dAOpacity);
                end;
            mmZombie:
                begin
                    oPath.MoveTo(PointF(118, 26));
                    oPath.LineTo(PointF(124, 34));
                    oPath.LineTo(PointF(119, 38));
                    oPath.LineTo(PointF(126, 46));
                    oPath.MoveTo(PointF(72, 40));
                    oPath.LineTo(PointF(78, 44));
                    oPath.LineTo(PointF(74, 50));
                    for iItem := 0 to 1 do
                    begin
                        oPath.MoveTo(PointF(46 + iItem * 92, 26 - iItem * 8));
                        oPath.QuadCurveTo(PointF(50 + iItem * 92, 20 - iItem * 8), PointF(54 + iItem * 92,
                            26 - iItem * 8));
                        oPath.QuadCurveTo(PointF(58 + iItem * 92, 32 - iItem * 8), PointF(62 + iItem * 92,
                            26 - iItem * 8));
                    end;
                    LedPath(oPath, COLOR_ZOMBIE, 1.5, dAOpacity * 0.8);
                end;
            mmCold:
                begin
                    for iItem := 0 to 1 do
                    begin
                        oPath.MoveTo(PointF(50 + iItem * 96, 50));
                        oPath.LineTo(PointF(46 + iItem * 96, 55));
                        oPath.LineTo(PointF(50 + iItem * 96, 60));
                        oPath.LineTo(PointF(46 + iItem * 96, 65));
                    end;
                    LedPath(oPath, COLOR_OXYGEN, 1.6, dAOpacity);
                end;
            mmHot:
                begin
                    DrawDrop(138, 48, 11, COLOR_OXYGEN, dAOpacity * 0.85);
                    DrawDrop(62, 56, 11, COLOR_OXYGEN, dAOpacity * 0.85);
                    DrawDrop(144, 66, 11, COLOR_OXYGEN, dAOpacity * 0.85);
                end;
            mmStress:
                begin
                    DrawDrop(138, 46, 11, COLOR_OXYGEN, dAOpacity * 0.85);
                    DrawDrop(62, 50, 11, COLOR_OXYGEN, dAOpacity * 0.85);
                end;
            mmHungry:
                begin
                    for iItem := 0 to 1 do
                    begin
                        oPath.MoveTo(PointF(60 + iItem * 64, 128));
                        oPath.QuadCurveTo(PointF(64 + iItem * 64, 125), PointF(68 + iItem * 64, 128));
                        oPath.QuadCurveTo(PointF(72 + iItem * 64, 131), PointF(76 + iItem * 64, 128));
                    end;
                    LedPath(oPath, COLOR_HUNGER, 1.6, dAOpacity);
                    // fumetto con una coscia di pollo stilizzata (lascia il posto alla frase)
                    FillEllipseFlat(RectF(134, 16, 158, 40), COLOR_VISOR, dAOpacity * dTop);
                    Canvas.Stroke.Thickness := 1;
                    Canvas.Stroke.Color := COLOR_HUNGER;
                    Canvas.DrawEllipse(RectF(134, 16, 158, 40), dAOpacity * dTop);
                    Canvas.DrawEllipse(RectF(133, 41, 139, 47), dAOpacity * dTop);
                    FillEllipseFlat(RectF(140, 20, 152, 32), COLOR_FIRE, dAOpacity * dTop);
                    FillBoxFlat(RectF(144, 30, 150, 36), COLOR_WHITE, 1.5, dAOpacity * dTop);
                end;
            mmThirsty:
                begin
                    oPath.MoveTo(PointF(146, 16));
                    oPath.QuadCurveTo(PointF(154, 30), PointF(146, 36));
                    oPath.QuadCurveTo(PointF(138, 30), PointF(146, 16));
                    Canvas.Stroke.Kind := TBrushKind.Solid;
                    Canvas.Stroke.Dash := TStrokeDash.Dash;
                    Canvas.Stroke.Thickness := 1.8;
                    Canvas.Stroke.Color := COLOR_THIRST;
                    Canvas.DrawPath(oPath, dAOpacity * dTop);
                    Canvas.Stroke.Dash := TStrokeDash.Solid;
                end;
            mmOxygen:
                begin
                    Canvas.Stroke.Thickness := 1;
                    Canvas.Stroke.Color := COLOR_OXYGEN;
                    Canvas.DrawEllipse(RectF(137, 27, 143, 33), dAOpacity * dTop);
                    Canvas.DrawEllipse(RectF(146, 20, 150, 24), dAOpacity * dTop);
                    Canvas.DrawEllipse(RectF(150.5, 12.5, 153.5, 15.5), dAOpacity * dTop);
                end;
            mmHighG:
                begin
                    for iItem := 0 to 1 do
                    begin
                        oPath.MoveTo(PointF(40 + iItem * 120, 20));
                        oPath.LineTo(PointF(40 + iItem * 120, 44));
                        oPath.MoveTo(PointF(35 + iItem * 120, 38));
                        oPath.LineTo(PointF(40 + iItem * 120, 44));
                        oPath.LineTo(PointF(45 + iItem * 120, 38));
                    end;
                    LedPath(oPath, COLOR_FIRE, 2, dAOpacity);
                end;
            mmPause:
                begin
                    DrawTextAt(140, 34, 'Z', 14, rColors.iText, TTextAlign.Leading, dAOpacity * dTop, True);
                    DrawTextAt(152, 20, 'z', 10, rColors.iText, TTextAlign.Leading, dAOpacity * dTop, True);
                    DrawTextAt(160, 10, 'z', 8, rColors.iText, TTextAlign.Leading, dAOpacity * dTop, True);
                end;
        end;
    finally
        oPath.Free;
    end;
    if eFMood = mmZombie then
    begin
        // fascia sul casco
        FillPolygon3D([PointF(66, 33), PointF(133, 24), PointF(134, 31), PointF(67, 40)], COLOR_BANDAGE,
            dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintMascot
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la mascotte nella sua posa, con fiamme, ghiaccio e dettagli dello stato.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: se c'e' l'immagine dello stato disegna quella
//** (PaintSprite); altrimenti la mascotte con le forme: base (in 3D una
//** piattaforma luminosa, in piatto un'ombra) e, per la posa sdraiata,
//** spostata a destra; sedile dietro la mascotte
//** seduta; fiamme dietro; poi la mascotte nel suo sistema (ruotato,
//** schiacciato o sdraiato secondo la posa): gambe, braccia, torso, casco,
//** antenna, visiera, cuore e dettagli; infine fiamme davanti, ghiaccio e
//** particelle della gravita' zero. Le braccia seguono lo stato (alzate,
//** incrociate, tese avanti...), le gambe la posa.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintMascot(dAOpacity: Single);
const
    ARMS: array[TMascotMood, 0..1] of Single = ((32, -32), (-20, 20), (100, -80), (118, -118), (-34, 34),
        (46, -46), (-30, 30), (20, -20), (150, -150), (150, -150), (8, -8), (14, -20), (84, -84), (-10, 10),
        (20, -20), (12, -12));
var
    oState: TCanvasSaveState;
    ePoseNow: TMascotPose;
    dArmR, dArmL, dLegR, dLegL: Single;
    bShort: Boolean;
    iItem: Integer;
    oSprite: TBitmap;
begin
    // immagini della mascotte (ologramma nel colore della skin), se ci sono
    if eFMood = mmPause then
        oSprite := oTintedSprite(eFMood, b3D, COLOR_PAUSE)
    else
        oSprite := oTintedSprite(eFMood, b3D, rColors.iPrimary);
    if oSprite <> nil then
    begin
        PaintSprite(oSprite, dAOpacity);
        Exit;
    end;
    ePoseNow := ePose;
    // braccia: dallo stato; se contento, dalla posa
    dArmR := ARMS[eFMood, 0];
    dArmL := ARMS[eFMood, 1];
    if eFMood = mmOk then
        case ePoseNow of
            mpSeat:
                begin
                    dArmR := ARMS[mmSeat, 0];
                    dArmL := ARMS[mmSeat, 1];
                end;
            mpFloat:
                begin
                    dArmR := ARMS[mmEva, 0];
                    dArmL := ARMS[mmEva, 1];
                end;
            mpZeroG:
                begin
                    dArmR := ARMS[mmZeroG, 0];
                    dArmL := ARMS[mmZeroG, 1];
                end;
        end;
    // gambe: dalla posa
    case ePoseNow of
        mpSeat:
            begin
                dLegR := 0;
                dLegL := 0;
            end;
        mpFloat:
            begin
                dLegR := 22;
                dLegL := -22;
            end;
        mpZeroG:
            begin
                dLegR := 30;
                dLegL := -10;
            end;
        mpSquat:
            begin
                dLegR := 14;
                dLegL := -14;
            end;
        mpLean:
            begin
                dLegR := 2;
                dLegL := -10;
            end;
    else
        begin
            dLegR := 4;
            dLegL := -4;
        end;
    end;
    if eFMood = mmCold then
    begin
        dLegR := -4;
        dLegL := 4;
    end;
    bShort := ePoseNow = mpSeat;
    // base
    if ePoseNow = mpLie then
        PaintBase(123, True, dAOpacity)
    else
        PaintBase(100, False, dAOpacity);
    if ePoseNow = mpSeat then
    begin
        FillBoxFlat(RectF(62, 76, 138, 184), iWithAlpha(rColors.iPrimary, $1A), 16, dAOpacity);
        StrokeBox(RectF(62, 76, 138, 184), iWithAlpha(rColors.iPrimary, $59), 1, 16, dAOpacity);
        FillBoxFlat(RectF(54, 176, 146, 188), iWithAlpha(rColors.iPrimary, $1F), 4, dAOpacity);
        StrokeBox(RectF(54, 176, 146, 188), iWithAlpha(rColors.iPrimary, $66), 1, 4, dAOpacity);
    end;
    if eFMood = mmHot then
        PaintFlames(False, dAOpacity);
    oState := Canvas.SaveState;
    try
        case ePoseNow of
            mpFloat:
                PushMatrix(mRotateAt(-12, 100, 140));
            mpZeroG:
                PushMatrix(TMatrix.CreateTranslation(0, -8) * mRotateAt(14, 100, 140));
            mpLie:
                PushMatrix(mRotateAt(-90, 100, 140) * TMatrix.CreateTranslation(26, 40));
            mpSquat:
                PushMatrix(TMatrix.CreateScaling(1, 0.88) * TMatrix.CreateTranslation(0, 26));
            mpLean:
                PushMatrix(mRotateAt(-4, 100, 140));
        end;
        // braccia dietro al corpo quando sono alzate, davanti negli altri casi
        if eFMood in [mmOxygen, mmStress, mmEva, mmZeroG] then
        begin
            PaintLimb(89, 158, dLegR, True, bShort, dAOpacity);
            PaintLimb(111, 158, dLegL, True, bShort, dAOpacity);
            FillVolume(RectF(74, 100, 126, 166), 22, False, iBodyColor, dAOpacity);
            PaintLimb(78, 112, dArmR, False, False, dAOpacity);
            PaintLimb(122, 112, dArmL, False, False, dAOpacity);
        end
        else
        begin
            PaintLimb(78, 112, dArmR, False, False, dAOpacity);
            PaintLimb(122, 112, dArmL, False, False, dAOpacity);
            PaintLimb(89, 158, dLegR, True, bShort, dAOpacity);
            PaintLimb(111, 158, dLegL, True, bShort, dAOpacity);
            FillVolume(RectF(74, 100, 126, 166), 22, False, iBodyColor, dAOpacity);
        end;
        // casco e antenna
        FillVolume(RectF(60, 20, 140, 100), 0, True, iBodyColor, dAOpacity);
        DrawSegment(100, 20, 100, 8, rColors.iText, 2, dAOpacity);
        if (eFMood = mmPause) or bBlinkOn then
            FillEllipseFlat(RectF(96.5, 3.5, 103.5, 10.5), iZoneColor, dAOpacity)
        else
            FillEllipseFlat(RectF(96.5, 3.5, 103.5, 10.5), iWithAlpha(iZoneColor, $60), dAOpacity);
        PaintFace(dAOpacity);
        PaintHeart(dAOpacity);
        if ePoseNow <> mpLie then
            PaintExtras(False, dAOpacity);
    finally
        Canvas.RestoreState(oState);
    end;
    if eFMood = mmHot then
        PaintFlames(True, dAOpacity);
    if eFMood = mmCold then
        PaintIce(44, 28, 154, 226, dAOpacity);
    if eFMood = mmZeroG then
        for iItem := 0 to 4 do
            FillEllipseFlat(RectF(30 + iItem * 33 - 1.8, 40 + (iItem * 53) mod 160 - 1.8,
                30 + iItem * 33 + 1.8, 40 + (iItem * 53) mod 160 + 1.8), iWithAlpha(rColors.iPrimary, $B0),
                dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintBase
//** Parametri di ingresso: dAX: Single; bAWide: Boolean; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la base sotto la mascotte, centrata in dAX (larga per la posa sdraiata).
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: in 3D una piattaforma luminosa (sfumatura radiale nel
//** primario della skin), in piatto un'ombra tenue.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintBase(dAX: Single; bAWide: Boolean; dAOpacity: Single);
var
    oBrush: TBrush;
    dHalf: Single;
begin
    if b3D then
    begin
        dHalf := 46;
        if bAWide then
            dHalf := 70;
        oBrush := TBrush.Create(TBrushKind.Gradient, TAlphaColors.Null);
        try
            oBrush.Gradient.Style := TGradientStyle.Radial;
            oBrush.Gradient.Color := iWithAlpha(rColors.iPrimary, 0);
            oBrush.Gradient.Color1 := iWithAlpha(rColors.iPrimary, $D0);
            Canvas.FillEllipse(RectF(dAX - dHalf, 224, dAX + dHalf, 240), dAOpacity, oBrush);
        finally
            oBrush.Free;
        end;
    end
    else
    begin
        dHalf := 38;
        if bAWide then
            dHalf := 80;
        FillEllipseFlat(RectF(dAX - dHalf, 225, dAX + dHalf, 235), iWithAlpha(rColors.iPrimary, $26),
            dAOpacity);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintSprite
//** Parametri di ingresso: oABitmap: TBitmap; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la mascotte dall'immagine dello stato, con il cuore e gli effetti sopra.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: l'immagine e' gia' colorata (oTintedSprite) e si
//** disegna con la scala SPRITE_UNIT (la stessa per tutti gli stati, cosi'
//** il personaggio ha sempre la stessa misura), ridotta solo se non sta in
//** SPRITE_MAX_W x SPRITE_MAX_H, centrata in SPRITE_CX con la base in
//** SPRITE_BOTTOM; in 3D con il cono di luce del proiettore. In EVA e a
//** gravita' zero la figura ondeggia piano, in EVA e' anche inclinata. Il
//** cuore pulsa sulla luce del petto (SPRITE_CHEST; non se le braccia la
//** coprono). Gli effetti (PaintExtras) sono quelli della mascotte con le
//** forme, ingranditi attorno alla testa dell'immagine; fiamme, ghiaccio e
//** particelle come per le forme, il ghiaccio attorno alla figura.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintSprite(oABitmap: TBitmap; dAOpacity: Single);
const
    HEAD_MIN_Y = 62;
var
    oState: TCanvasSaveState;
    dScale, dW, dH, dLeft, dTop, dBob, dPad, dChestX, dChestY: Single;
    dIceLeft, dIceTop, dIceRight, dIceBottom, dHeadY: Single;
    iItem: Integer;
begin
    dScale := SPRITE_UNIT;
    if oABitmap.Width * dScale > SPRITE_MAX_W then
        dScale := SPRITE_MAX_W / oABitmap.Width;
    if oABitmap.Height * dScale > SPRITE_MAX_H then
        dScale := SPRITE_MAX_H / oABitmap.Height;
    dW := oABitmap.Width * dScale;
    dH := oABitmap.Height * dScale;
    dPad := SPRITE_PAD * dScale;
    dBob := 0;
    if eFMood in [mmEva, mmZeroG] then
        dBob := 3 * Sin(dFTime * 1.6);
    dLeft := SPRITE_CX - dW / 2;
    dTop := SPRITE_BOTTOM - dH + dBob;
    // base e cono di luce del proiettore
    PaintBase(SPRITE_CX, eFMood = mmDown, dAOpacity);
    if b3D then
        FillPolygon3D([PointF(SPRITE_CX - 42, 232), PointF(SPRITE_CX + 42, 232), PointF(SPRITE_CX + 66, 6),
            PointF(SPRITE_CX - 66, 6)], iWithAlpha(rColors.iPrimary, $10), dAOpacity);
    if eFMood = mmHot then
        PaintFlames(False, dAOpacity);
    oState := Canvas.SaveState;
    try
        if eFMood = mmEva then
            PushMatrix(mRotateAt(-10, SPRITE_CX, dTop + dH / 2));
        Canvas.DrawBitmap(oABitmap, RectF(0, 0, oABitmap.Width, oABitmap.Height),
            RectF(dLeft, dTop, dLeft + dW, dTop + dH), dAOpacity, False);
        dChestX := SPRITE_CHEST[Ord(eFMood), b3D, 0];
        dChestY := SPRITE_CHEST[Ord(eFMood), b3D, 1];
        if (dChestX >= 0) and bHasData and (rFFrame.rActor.dHeartRate > 0) then
            DrawHeartAt(dLeft + dChestX * dW, dTop + dChestY * dH, 5 * dScale / SPRITE_UNIT, dAOpacity);
        // effetti attorno alla testa: gli stessi delle forme, ingranditi e spostati sulla testa dell'immagine
        if eFMood <> mmDown then
        begin
            // testa a circa un quinto della figura, non piu' in alto di HEAD_MIN_Y (gli effetti sopra la testa
            // devono restare nello schermo)
            dHeadY := dTop + dPad + 0.19 * (dH - 2 * dPad);
            if dHeadY < HEAD_MIN_Y then
                dHeadY := HEAD_MIN_Y;
            PushMatrix(TMatrix.CreateTranslation(-100, -60) * TMatrix.CreateScaling(1.25, 1.25) *
                TMatrix.CreateTranslation(SPRITE_CX, dHeadY));
            PaintExtras(True, dAOpacity);
        end;
    finally
        Canvas.RestoreState(oState);
    end;
    if eFMood = mmHot then
        PaintFlames(True, dAOpacity);
    if eFMood = mmCold then
    begin
        // blocco attorno alla figura (l'immagine senza l'alone), dentro l'area della mascotte
        dIceLeft := dLeft + dPad - 6;
        if dIceLeft < 14 then
            dIceLeft := 14;
        dIceTop := dTop + dPad - 4;
        if dIceTop < 22 then
            dIceTop := 22;
        dIceRight := dLeft + dW - dPad + 2;
        if dIceRight > 178 then
            dIceRight := 178;
        dIceBottom := dTop + dH - dPad + 4;
        if dIceBottom > 232 then
            dIceBottom := 232;
        PaintIce(dIceLeft, dIceTop, dIceRight, dIceBottom, dAOpacity);
    end;
    if eFMood = mmZeroG then
        for iItem := 0 to 4 do
            FillEllipseFlat(RectF(30 + iItem * 33 - 1.8, 40 + (iItem * 53) mod 160 - 1.8,
                30 + iItem * 33 + 1.8, 40 + (iItem * 53) mod 160 + 1.8), iWithAlpha(rColors.iPrimary, $B0),
                dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintColumn
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare a destra temperatura corporea, ossigeno, fame, sete e salute.
//** Data Ultima Modifica: 29/12/2026
//***********************************************************************************************************
//** Funzionamento: i cinque blocchi (temperatura, ossigeno, fame, sete,
//** salute) sono distanziati in modo uguale fra COL_TOP e COL_BOTTOM: lo
//** spazio vuoto fra la fine di un blocco e l'inizio del successivo e' lo
//** stesso per tutti. La temperatura ha una fascia da TEMP_SCALE_MIN a
//** TEMP_SCALE_MAX con la zona normale (TEMP_COLD..TEMP_HOT) in verde, un
//** indicatore e la scritta NELLA NORMA / IPOTERMIA IN ARRIVO /
//** SURRISCALDAMENTO. Ossigeno, fame e sete hanno una barra alta
//** COL_BAR_H con dentro nome e percentuale, sotto il tempo che resta
//** (sEtaText); la salute una barra piu' alta (COL_HEALTH_H), senza scritta
//** sotto. Le scritte dentro la barra sono nel colore del testo (il nome) e
//** dell'indicatore (la percentuale) dove la barra e' vuota, nel colore
//** dello sfondo dello schermo dove e' piena (PaintTextBar). Il colore
//** della barra diventa rosso sotto FOOD_LOW (salute: HEALTH_CRITICAL).
//** Senza dati i valori sono "--".
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintColumn(dAOpacity: Single);
var
    eBar: TMascotBar;
    dTemp, dMark, dRatio, dY, dGap: Single;
    iTempColor, iColor: TAlphaColor;
    sTemp, sState, sLabel, sValue: string;

    //** Barra con nome e percentuale dentro ********************************************************************
    procedure PaintTextBar(dATop, dAHeight, dALabelSize, dAValueSize: Single; const sALabel, sAValue: string;
        dARatio: Single; iABarColor, iAValueColor: TAlphaColor);
    var
        rBar, rFill: TRectF;
        dBase: Single;
        oClip: TCanvasSaveState;
    begin
        rBar := RectF(COL_LEFT, dATop, COL_RIGHT, dATop + dAHeight);
        rFill := RectF(COL_LEFT, dATop, COL_LEFT + (COL_RIGHT - COL_LEFT) * dARatio, dATop + dAHeight);
        // traccia: tutta la barra, scura nel colore dell'indicatore
        FillBoxFlat(rBar, iMixColors(rColors.iScreenBack, iABarColor, 0.22), 3, dAOpacity);
        if dARatio > 0.005 then
        begin
            if b3D then
                FillBoxGradient(rFill, iMixColors(iABarColor, COLOR_WHITE, 0.3), iMixColors(iABarColor,
                    TAlphaColors.Black, 0.35), 3, dAOpacity)
            else
                FillBoxFlat(rFill, iABarColor, 3, dAOpacity);
        end;
        // scritte: chiare sulla parte vuota, nel colore dello sfondo sulla parte piena
        dBase := dATop + dAHeight / 2 + dAValueSize * 0.36;
        DrawTextAt(COL_LEFT + 5, dATop + dAHeight / 2 + dALabelSize * 0.36, sALabel, dALabelSize, rColors.iText,
            TTextAlign.Leading, dAOpacity, True);
        DrawTextAt(COL_RIGHT - 5, dBase, sAValue, dAValueSize, iAValueColor, TTextAlign.Trailing, dAOpacity,
            True);
        if dARatio > 0.005 then
        begin
            oClip := Canvas.SaveState;
            try
                Canvas.IntersectClipRect(rFill);
                FillBoxFlat(rFill, iABarColor, 3, dAOpacity);
                if b3D then
                    FillBoxGradient(rFill, iMixColors(iABarColor, COLOR_WHITE, 0.3), iMixColors(iABarColor,
                        TAlphaColors.Black, 0.35), 3, dAOpacity);
                DrawTextAt(COL_LEFT + 5, dATop + dAHeight / 2 + dALabelSize * 0.36, sALabel, dALabelSize,
                    rColors.iScreenBack, TTextAlign.Leading, dAOpacity, True);
                DrawTextAt(COL_RIGHT - 5, dBase, sAValue, dAValueSize, rColors.iScreenBack, TTextAlign.Trailing,
                    dAOpacity, True);
            finally
                Canvas.RestoreState(oClip);
            end;
        end;
    end;

begin
    // spazio uguale fra i cinque blocchi
    dGap := (COL_BOTTOM - COL_TOP - COL_TEMP_H - 3 * (COL_BAR_H + COL_ETA_H) - COL_HEALTH_H) / 4;
    // temperatura corporea (blocco da COL_TOP, alto COL_TEMP_H)
    dTemp := rFFrame.rActor.rBodyTemp.dCurrent;
    iTempColor := COLOR_WHITE;
    sState := sTr('mascotte.normale', 'NELLA NORMA');
    iColor := COLOR_GREEN;
    if bHasData and (dTemp > 0) and (dTemp < TEMP_COLD) then
    begin
        iTempColor := COLOR_OXYGEN;
        iColor := COLOR_OXYGEN;
        sState := sTr('mascotte.ipotermia', 'IPOTERMIA IN ARRIVO');
    end
    else if bHasData and (dTemp > TEMP_HOT) then
    begin
        iTempColor := COLOR_FIRE;
        iColor := COLOR_FIRE;
        sState := sTr('mascotte.surriscaldamento', 'SURRISCALDAMENTO');
    end;
    sTemp := NO_VALUE;
    if bHasData then
        sTemp := Format('%.1f', [dTemp]) + #$00B0
    else
        iTempColor := rColors.iText;
    dY := COL_TOP;
    DrawTextAt(COL_LEFT, dY + 8, sTr('vitali.temperatura', 'TEMP. CORPOREA'), 9, rColors.iText,
        TTextAlign.Leading, dAOpacity, False);
    DrawTextAt(COL_RIGHT, dY + 10, sTemp, 16, iTempColor, TTextAlign.Trailing, dAOpacity, True);
    FillBoxFlat(RectF(COL_LEFT, dY + 18, COL_RIGHT, dY + 23), iWithAlpha(rColors.iDim, $99), 2, dAOpacity);
    FillBoxFlat(RectF(COL_LEFT + (TEMP_COLD - TEMP_SCALE_MIN) / (TEMP_SCALE_MAX - TEMP_SCALE_MIN) *
        (COL_RIGHT - COL_LEFT), dY + 18, COL_LEFT + (TEMP_HOT - TEMP_SCALE_MIN) /
        (TEMP_SCALE_MAX - TEMP_SCALE_MIN) * (COL_RIGHT - COL_LEFT), dY + 23), iWithAlpha(COLOR_GREEN, $B3), 2,
        dAOpacity);
    if bHasData and (dTemp > 0) then
    begin
        dMark := COL_LEFT + EnsureRange((dTemp - TEMP_SCALE_MIN) / (TEMP_SCALE_MAX - TEMP_SCALE_MIN), 0, 1) *
            (COL_RIGHT - COL_LEFT);
        FillBoxFlat(RectF(dMark - 1, dY + 14, dMark + 1, dY + 27), iTempColor, 0, dAOpacity);
        DrawTextAt(COL_LEFT, dY + 36, sState, 8, iColor, TTextAlign.Leading, dAOpacity, True);
    end;
    dY := dY + COL_TEMP_H + dGap;
    // ossigeno, fame e sete: barra con le scritte dentro, tempo che resta sotto
    for eBar := mbOxygen to High(TMascotBar) do
    begin
        case eBar of
            mbOxygen:
                sLabel := sTr('vitali.ossigeno', 'OSSIGENO');
            mbHunger:
                sLabel := sTr('vitali.fame', 'FAME');
        else
            sLabel := sTr('vitali.sete', 'SETE');
        end;
        dRatio := EnsureRange(aFShown[eBar], 0, 1);
        iColor := BarColor[eBar];
        if bHasData and (aFTarget[eBar] < FOOD_LOW) then
            iColor := COLOR_RED;
        if bHasData then
            sValue := Format('%.0f%%', [dRatio * 100])
        else
        begin
            sValue := NO_VALUE;
            dRatio := 0;
        end;
        PaintTextBar(dY, COL_BAR_H, 9, 12, sLabel, sValue, dRatio, iColor, iColor);
        if bHasData then
            DrawTextAt(COL_LEFT, dY + COL_BAR_H + COL_ETA_H, sEtaText(eBar), 8, rColors.iText,
                TTextAlign.Leading, dAOpacity, True);
        dY := dY + COL_BAR_H + COL_ETA_H + dGap;
    end;
    // salute: barra piu' alta
    dRatio := EnsureRange(aFShown[mbHealth], 0, 1);
    iColor := COLOR_HEALTH;
    sValue := NO_VALUE;
    if bHasData then
    begin
        sValue := Format('%.0f%%', [dRatio * 100]);
        if aFTarget[mbHealth] < HEALTH_CRITICAL then
            iColor := COLOR_RED;
    end
    else
        dRatio := 0;
    PaintTextBar(dY, COL_HEALTH_H, 10, 18, sTr('vitali.salute', 'SALUTE'), sValue, dRatio, iColor, COLOR_WHITE);
    DrawSegment(COL_LEFT, 236, COL_RIGHT, 236, iWithAlpha(rColors.iPrimary, $33), 1, dAOpacity);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintEcg
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare in basso la traccia ECG, il battito con la zona e la posizione.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: la traccia scorre al ritmo dei battiti (dFEcgPhase,
//** come in Parametri vitali); da incosciente e' bassa, senza battito e'
//** piatta.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintEcg(dAOpacity: Single);
var
    oPath: TPathData;
    iSample, iSamples: Integer;
    dPosX, dPosY, dShift, dAmp: Single;
    bBeat: Boolean;
begin
    DrawSegment(8, 246, 344, 246, iWithAlpha(rColors.iPrimary, $40), 1, dAOpacity);
    bBeat := bHasData and (rFFrame.rActor.dHeartRate > 0);
    dAmp := 0.5;
    if eFMood = mmDown then
        dAmp := 0.2;
    iSamples := Trunc((180 - 8) / ECG_STEP);
    dShift := dFEcgPhase * Length(ECG_BEAT);
    oPath := TPathData.Create;
    try
        for iSample := 0 to iSamples do
        begin
            dPosX := 8 + iSample * ECG_STEP;
            dPosY := 272;
            if bBeat then
                dPosY := 272 + ECG_BEAT[(iSample + Trunc(dShift)) mod Length(ECG_BEAT)] * dAmp;
            if iSample = 0 then
                oPath.MoveTo(PointF(dPosX, dPosY))
            else
                oPath.LineTo(PointF(dPosX, dPosY));
        end;
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Join := TStrokeJoin.Round;
        Canvas.Stroke.Thickness := 1.6;
        if bBeat then
            Canvas.Stroke.Color := COLOR_ECG
        else
            Canvas.Stroke.Color := iWithAlpha(rColors.iText, $80);
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    if bBeat then
    begin
        DrawTextAt(190, 268, Format('%.0f', [rFFrame.rActor.dHeartRate]), 15, iZoneColor, TTextAlign.Leading,
            dAOpacity, True);
        DrawTextAt(222, 268, 'BPM ' + #$00B7 + ' ' + sZoneText, 8, iZoneColor, TTextAlign.Leading, dAOpacity,
            True);
    end
    else
        DrawTextAt(190, 268, NO_VALUE + ' BPM', 12, rColors.iText, TTextAlign.Leading, dAOpacity, True);
    DrawTextAt(190, 286, sFitText(sPlaceText, 9, False, 118), 9, rColors.iText, TTextAlign.Leading, dAOpacity,
        False);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintShield
//** Parametri di ingresso: dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare in basso a destra lo scudo del crime stat con il livello.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: come nel widget Parametri vitali: scudo riempito al
//** CRIME_FILL del colore del livello (CRIME_COLORS), contorno pieno dello
//** stesso colore e numero in bianco; senza il dato (versioni prima della
//** 5.0.204 o nessun dato) e' attenuato con "--".
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintShield(dAOpacity: Single);
const
    SX = 330;
    SY = 254;
    SS = 0.8;
var
    oPath: TPathData;
    iColor: TAlphaColor;
    sLevel: string;
begin
    if bHasData and rFFrame.bHasHeader and rFFrame.rActor.bHasState then
    begin
        iColor := CRIME_COLORS[Min(Max(0, rFFrame.rActor.iCrimeStat), High(CRIME_COLORS))];
        sLevel := IntToStr(Max(0, rFFrame.rActor.iCrimeStat));
    end
    else
    begin
        iColor := rColors.iDim;
        sLevel := NO_VALUE;
    end;
    oPath := TPathData.Create;
    try
        oPath.MoveTo(PointF(SX, SY));
        oPath.LineTo(PointF(SX + 13 * SS, SY + 5 * SS));
        oPath.LineTo(PointF(SX + 13 * SS, SY + 14 * SS));
        oPath.QuadCurveTo(PointF(SX + 13 * SS, SY + 25 * SS), PointF(SX, SY + 31 * SS));
        oPath.QuadCurveTo(PointF(SX - 13 * SS, SY + 25 * SS), PointF(SX - 13 * SS, SY + 14 * SS));
        oPath.LineTo(PointF(SX - 13 * SS, SY + 5 * SS));
        oPath.ClosePath;
        FillPathColor(oPath, iColor, dAOpacity * CRIME_FILL);
        Canvas.Stroke.Kind := TBrushKind.Solid;
        Canvas.Stroke.Dash := TStrokeDash.Solid;
        Canvas.Stroke.Join := TStrokeJoin.Round;
        Canvas.Stroke.Thickness := 2;
        Canvas.Stroke.Color := iColor;
        Canvas.DrawPath(oPath, dAOpacity);
    finally
        oPath.Free;
    end;
    DrawTextAt(SX, SY + 18 * SS, sLevel, 12 * SS, COLOR_WHITE, TTextAlign.Center, dAOpacity, True);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TPilotMascotWidget.PaintContent
//** Parametri di ingresso: rARect: TRectF; dAOpacity: Single
//** Parametri di uscita: nessuno
//** Scopo: Disegnare la mascotte, la colonna dei valori, la traccia ECG e il crime stat.
//** Data Ultima Modifica: 25/12/2026
//***********************************************************************************************************
//** Funzionamento: tutto nel riquadro di riferimento (oBeginDesign); in
//** pausa la mascotte e' attenuata.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TPilotMascotWidget.PaintContent(const rARect: TRectF; dAOpacity: Single);
var
    oState: TCanvasSaveState;
begin
    oState := oBeginDesign(rARect);
    try
        if eFMood = mmPause then
            PaintMascot(dAOpacity * 0.55)
        else
            PaintMascot(dAOpacity);
        PaintPhrase(dAOpacity);
        PaintColumn(dAOpacity);
        PaintEcg(dAOpacity);
        PaintShield(dAOpacity);
    finally
        EndDesign(oState);
    end;
end;

initialization
    RegisterWidget(TPilotMascotWidget);

finalization
    FreeSprites;

end.
