//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Ships
//** Scopo: Sagome delle navi e dei veicoli di terra viste dall'alto (file sagome.txt), modelli 3D
//**        (file navi3d.bin) e scelta della sagoma e del modello per classe di veicolo.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: sagome.txt sta accanto all'eseguibile ed e' generato a
//** partire dai file del gioco da sagome_navi.py (navi) e sagome_terra.py
//** (veicoli di terra, es. Cyclone, Ursa, ROC, Nova, Raptor). Contiene:
//**   - la sezione [Classi], con una riga classe=sagoma per ogni classe di
//**     veicolo (es. ANVL_Hornet_F7C_Mk2=anvl_hornet_f7a__anvl_hornet_f7c_mk2);
//**   - una sezione per sagoma con Larghezza e Lunghezza in metri e Punti, i
//**     vertici del contorno come coppie x,y normalizzate 0..1 (y 0 = muso).
//** Il file viene letto una sola volta, alla prima richiesta; se manca,
//** oFindShipShape restituisce nil e i widget usano la sagoma generica.
//** La classe arriva dalla telemetria (TTlmVehicle.sClassName) e si cerca,
//** senza badare a maiuscole e minuscole: uguale, poi la classe piu' lunga
//** con cui il nome comincia (nomi con suffissi), poi la classe piu' corta
//** che comincia con il nome (nomi abbreviati).
//** Con l'aspetto "Contenuto: 3D" i widget disegnano il modello 3D vero se
//** c'e' navi3d.bin (oFindShipModel, oBuildShipModel), altrimenti la sagoma
//** in rilievo (oBuildShipRelief): l'altezza, che sagome.txt non ha, si
//** ricava dalla distanza dal bordo.
//** navi3d.bin sta accanto all'eseguibile ed e' generato dai file del gioco
//** da TOOLS\navi3d.py: modelli semplificati (poche migliaia di triangoli)
//** con le classi che li usano. Come sagome.txt, contiene dati ricavati dal
//** gioco e non va pubblicato ne' distribuito.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Ships;

interface

uses
    System.Types, System.UITypes, FMX.Graphics;

type
    /// Sagoma di una nave vista dall'alto, con le proporzioni reali.
    TShipShape = class
    private
        sFId: string;
        dFWidth: Single;
        dFLength: Single;
        aFPoints: TArray<TPointF>;
    public
        procedure BuildPath(oAPath: TPathData; const rABox: TRectF);
        property sId: string read sFId;
        property dWidth: Single read dFWidth;
        property dLength: Single read dFLength;
    end;

    /// Modello 3D semplificato di una nave (navi3d.bin): vertici in metri (X destra, Y muso, Z su) e
    /// triangoli.
    TShipModel = class
    private
        sFId: string;
        aFVerts: TArray<Single>;        // x, y, z di ogni vertice
        aFTris: TArray<Integer>;        // tre indici di vertice per triangolo
        aFMin: array[0..2] of Single;   // riquadro del modello
        aFMax: array[0..2] of Single;
    public
        property sId: string read sFId;
    end;

    /// Matrice 3 x 3 per righe (BuildShipMatrix): dal modello (X destra, Y muso, Z su) alla vista (X destra,
    /// Y in alto, Z verso la camera).
    TShipMatrix = array[0..8] of Single;

    /// Vista con cui e' disegnata la nave in 3D (oBuildShipModel), per disegnarle attorno altre cose (gli
    /// scudi) con la stessa proiezione: un punto p (metri, relativo al centro del riquadro del modello) va
    /// in v = aMatrix x p; sullo schermo in rOrigin + (v.x, -v.y) * dUnit, a profondita' v.z (piu' grande =
    /// piu' vicino).
    TShipView = record
        aMatrix: TShipMatrix;           // modello -> vista (assetto compreso)
        rOrigin: TPointF;               // dove va il centro del modello, coordinate di riferimento
        dUnit: Single;                  // unita' di riferimento per metro
        aHalf: array[0..2] of Single;   // meta' delle dimensioni del modello (x, y, z) in metri
        /// quanto va allargato l'ellissoide di semiassi (aHalf[0], aHalf[1], altezza) per contenere tutti i
        /// vertici, con altezza = max(aHalf[2], SHIP_SHELL_MIN_HEIGHT x il piu' lungo dei tre)
        dReach: Single;
    end;

const
    /// altezza minima dell'ellissoide attorno a una nave (le navi sono piatte), frazione della meta' piu' lunga
    SHIP_SHELL_MIN_HEIGHT = 0.32;

function oFindShipShape(const sAClassName: string): TShipShape;
/// Matrice della vista: assetto della nave (rollio attorno all'asse del muso, poi beccheggio), rotazione di
/// dAYaw attorno alla verticale e camera dAElevation sopra l'orizzonte (tutto in gradi).
procedure BuildShipMatrix(dAYaw, dAElevation, dAPitch, dARoll: Single; out aAMatrix: TShipMatrix);
/// Modello 3D della classe di veicolo (navi3d.bin), oppure nil se il file o la classe mancano.
function oFindShipModel(const sAClassName: string): TShipModel;
function iShipHullColor(dAHull: Single): TAlphaColor;
/// Rilievo 3D della sagoma oAPath (coordinate di riferimento): immagine della nave bombata, illuminata,
/// inclinata e con l'ombra, da disegnare in rAOut (vedi l'implementazione).
function oBuildShipRelief(oAPath: TPathData; dAScale: Single; iAColor, iAHullColor: TAlphaColor;
    dAHull: Single; out rAOut: TRectF): TBitmap;
/// Immagine del modello 3D visto di tre quarti, illuminato e con l'ombra, il piu' grande possibile in
/// rABox (coordinate di riferimento), da disegnare in rAOut (vedi l'implementazione); dAPitch e dARoll sono
/// l'assetto in gradi, rAView e' la vista usata.
function oBuildShipModel(oAModel: TShipModel; const rABox: TRectF; dAScale: Single; iAColor,
    iAHullColor: TAlphaColor; dAHull, dAPitch, dARoll: Single; out rAOut: TRectF;
    out rAView: TShipView): TBitmap;

implementation

uses
    System.SysUtils, System.Classes, System.Math, System.IniFiles, System.Generics.Collections, System.ZLib,
    Holo.Widget, Holo.Skins;

const
    SHAPES_FILE = 'sagome.txt';
    CLASSES_SECTION = 'Classi';
    /// soglie dello scafo: sotto HULL_LOW rosso, sotto HULL_GOOD giallo, altrimenti verde
    HULL_LOW = 0.35;
    HULL_GOOD = 0.65;
    /// file dei modelli 3D: firma 'HN3D' (letta come intero little endian), versione, limiti di sicurezza
    MODELS_FILE = 'navi3d.bin';
    MODELS_MAGIC = $44334E48;
    MODELS_VERSION = 1;
    MODELS_MAX = 100000;
    MODELS_MAX_BLOCK = 256 * 1024 * 1024;

type
    /// Voce dell'indice di navi3d.bin; il modello si legge al primo uso.
    TModelEntry = record
        sId: string;
        aBox: array[0..5] of Single;    // x0, y0, z0, x1, y1, z1 in metri
        iOffset: Cardinal;              // posizione del blocco compresso nel file
        iPacked: Cardinal;              // dimensione compressa
        iSize: Cardinal;                // dimensione decompressa
        oModel: TShipModel;
        bTried: Boolean;                // lettura gia' tentata (anche se fallita)
    end;

var
    oGShapes: TObjectDictionary<string, TShipShape> = nil;     // sagome per nome (minuscolo)
    oGClasses: TDictionary<string, string> = nil;              // classe (minuscolo) -> nome della sagoma
    sGLastClass: string = #0;                                  // ultima classe cercata
    oGLastShape: TShipShape = nil;                             // sagoma trovata per sGLastClass
    aGModels: TArray<TModelEntry>;                             // indice dei modelli di navi3d.bin
    oGModelClasses: TDictionary<string, Integer> = nil;        // classe (minuscolo) -> modello
    sGLastModelClass: string = #0;                             // ultima classe cercata fra i modelli
    oGLastModel: TShipModel = nil;                             // modello trovato per sGLastModelClass

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TShipShape.BuildPath
//** Parametri di ingresso: oAPath: TPathData; rABox: TRectF
//** Parametri di uscita: nessuno
//** Scopo: Riempire oAPath con il contorno della nave, il piu' grande possibile dentro rABox.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: la scala e' la stessa in orizzontale e in verticale, cosi'
//** restano le proporzioni reali (larghezza x lunghezza); la sagoma e'
//** centrata nel riquadro, con il muso in alto.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TShipShape.BuildPath(oAPath: TPathData; const rABox: TRectF);
var
    dScale, dLeft, dTop: Single;
    iPoint: Integer;
begin
    oAPath.Clear;
    if (Length(aFPoints) < 3) or (dFWidth <= 0) or (dFLength <= 0) then
        Exit;
    dScale := Min(rABox.Width / dFWidth, rABox.Height / dFLength);
    dLeft := rABox.Left + (rABox.Width - dFWidth * dScale) / 2;
    dTop := rABox.Top + (rABox.Height - dFLength * dScale) / 2;
    oAPath.MoveTo(PointF(dLeft + aFPoints[0].X * dFWidth * dScale, dTop + aFPoints[0].Y * dFLength * dScale));
    for iPoint := 1 to High(aFPoints) do
        oAPath.LineTo(PointF(dLeft + aFPoints[iPoint].X * dFWidth * dScale,
            dTop + aFPoints[iPoint].Y * dFLength * dScale));
    oAPath.ClosePath;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: aParsePoints
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: Result: TArray<TPointF>
//** Scopo: Leggere i punti "x,y x,y ..." di una sagoma (separatore decimale: punto).
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function aParsePoints(const sAText: string): TArray<TPointF>;
var
    aPairs: TArray<string>;
    sPair: string;
    iComma, iCount: Integer;
    dX, dY: Double;
begin
    aPairs := sAText.Split([' '], TStringSplitOptions.ExcludeEmpty);
    SetLength(Result, Length(aPairs));
    iCount := 0;
    for sPair in aPairs do
    begin
        iComma := Pos(',', sPair);
        if (iComma > 0) and TryStrToFloat(Copy(sPair, 1, iComma - 1), dX, TFormatSettings.Invariant) and
            TryStrToFloat(Copy(sPair, iComma + 1, MaxInt), dY, TFormatSettings.Invariant) then
        begin
            Result[iCount] := PointF(EnsureRange(dX, 0, 1), EnsureRange(dY, 0, 1));
            Inc(iCount);
        end;
    end;
    SetLength(Result, iCount);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: LoadShapes
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Leggere sagome.txt (una volta sola) nei dizionari delle sagome e delle classi.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: i dizionari vengono creati anche se il file manca o e'
//** illeggibile, cosi' il tentativo non si ripete a ogni disegno. Le sagome
//** con meno di tre punti o senza dimensioni vengono scartate, e cosi' le
//** classi che puntano a una sagoma inesistente.
//***********************************************************************************************************
//***********************************************************************************************************
procedure LoadShapes;
var
    oIni: TMemIniFile;
    oSections, oClasses: TStringList;
    sFile, sSection, sShape: string;
    oShape: TShipShape;
    iLine: Integer;
begin
    if oGShapes <> nil then
        Exit;
    oGShapes := TObjectDictionary<string, TShipShape>.Create([doOwnsValues]);
    oGClasses := TDictionary<string, string>.Create;
    sFile := ExtractFilePath(ParamStr(0)) + SHAPES_FILE;
    if not FileExists(sFile) then
        Exit;
    oSections := TStringList.Create;
    oClasses := TStringList.Create;
    try
        try
            oIni := TMemIniFile.Create(sFile, TEncoding.ASCII);
            try
                oIni.ReadSections(oSections);
                for sSection in oSections do
                begin
                    if SameText(sSection, CLASSES_SECTION) then
                        Continue;
                    oShape := TShipShape.Create;
                    oShape.sFId := LowerCase(sSection);
                    oShape.dFWidth := StrToFloatDef(oIni.ReadString(sSection, 'Larghezza', ''), 0,
                        TFormatSettings.Invariant);
                    oShape.dFLength := StrToFloatDef(oIni.ReadString(sSection, 'Lunghezza', ''), 0,
                        TFormatSettings.Invariant);
                    oShape.aFPoints := aParsePoints(oIni.ReadString(sSection, 'Punti', ''));
                    if (Length(oShape.aFPoints) < 3) or (oShape.dFWidth <= 0) or (oShape.dFLength <= 0) then
                        oShape.Free
                    else
                        oGShapes.AddOrSetValue(oShape.sFId, oShape);
                end;
                oIni.ReadSectionValues(CLASSES_SECTION, oClasses);
                for iLine := 0 to oClasses.Count - 1 do
                begin
                    sShape := LowerCase(Trim(oClasses.ValueFromIndex[iLine]));
                    if oGShapes.ContainsKey(sShape) then
                        oGClasses.AddOrSetValue(LowerCase(Trim(oClasses.Names[iLine])), sShape);
                end;
            finally
                oIni.Free;
            end;
        except
            // file illeggibile: nessuna sagoma, i widget usano quella generica
            oGShapes.Clear;
            oGClasses.Clear;
        end;
    finally
        oClasses.Free;
        oSections.Free;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sMatchClass
//** Parametri di ingresso: sAClass: string; aAKeys: TArray<string>
//** Parametri di uscita: Result: string
//** Scopo: Classe di aAKeys che corrisponde alla classe del veicolo sAClass (minuscola), oppure ''.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: prima la classe uguale, poi la classe piu' lunga con cui
//** il nome comincia (nomi con suffissi), poi la classe piu' corta che
//** comincia con il nome (nomi abbreviati). Vale per sagome.txt e navi3d.bin.
//***********************************************************************************************************
//***********************************************************************************************************
function sMatchClass(const sAClass: string; const aAKeys: TArray<string>): string;
var
    sKey: string;
begin
    Result := '';
    if sAClass = '' then
        Exit;
    for sKey in aAKeys do
        if sKey = sAClass then
            Exit(sKey);
    // la classe piu' lunga con cui il nome comincia
    for sKey in aAKeys do
        if (Length(sKey) > Length(Result)) and sAClass.StartsWith(sKey) then
            Result := sKey;
    if Result <> '' then
        Exit;
    // altrimenti la classe piu' corta che comincia con il nome
    for sKey in aAKeys do
        if sKey.StartsWith(sAClass) and ((Result = '') or (Length(sKey) < Length(Result))) then
            Result := sKey;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oFindShipShape
//** Parametri di ingresso: sAClassName: string
//** Parametri di uscita: Result: TShipShape
//** Scopo: Sagoma della classe di veicolo indicata, oppure nil se non c'e'.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. L'ultima ricerca viene
//** ricordata, perche' la classe resta la stessa per molti disegni di fila.
//** La sagoma appartiene alla unit: chi chiama non la libera.
//***********************************************************************************************************
//***********************************************************************************************************
function oFindShipShape(const sAClassName: string): TShipShape;
var
    sClass, sKey, sBest: string;
begin
    sClass := LowerCase(Trim(sAClassName));
    if sClass = sGLastClass then
        Exit(oGLastShape);
    LoadShapes;
    sBest := '';
    sKey := sMatchClass(sClass, oGClasses.Keys.ToArray);
    if sKey <> '' then
        sBest := oGClasses[sKey];
    oGLastShape := nil;
    if sBest <> '' then
        oGShapes.TryGetValue(sBest, oGLastShape);
    sGLastClass := sClass;
    Result := oGLastShape;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iShipHullColor
//** Parametri di ingresso: dAHull: Single
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Colore della sagoma secondo lo scafo (0..1): verde, giallo sotto HULL_GOOD, rosso sotto HULL_LOW.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iShipHullColor(dAHull: Single): TAlphaColor;
begin
    if dAHull < HULL_LOW then
        Result := COLOR_RED
    else if dAHull < HULL_GOOD then
        Result := COLOR_YELLOW
    else
        Result := COLOR_GREEN;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oBuildShipRelief
//** Parametri di ingresso: oAPath: TPathData; dAScale: Single; iAColor, iAHullColor: TAlphaColor;
//**                         dAHull: Single
//** Parametri di uscita: Result: TBitmap; rAOut: TRectF
//** Scopo: Costruire l'immagine in rilievo (aspetto "Contenuto: 3D") di una sagoma vista dall'alto.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: sagome.txt ha solo il contorno visto dall'alto, quindi
//** l'altezza si ricava dalla forma: piu' un punto e' lontano dal bordo, piu'
//** e' alto (radice della distanza, per un profilo bombato), fino a
//** RELIEF_HEIGHT del lato corto della sagoma.
//**  1. il contorno (oAPath, nelle coordinate di riferimento del widget) si
//**     rasterizza in una griglia a dAScale pixel per unita', con un margine
//**     RELIEF_MARGIN per l'altezza e l'ombra;
//**  2. la distanza dal bordo di ogni cella interna si calcola con la
//**     distanza "chamfer" 3-4 in due passate; altezza = radice della
//**     distanza normalizzata, ammorbidita con tre medie 3x3;
//**  3. la luce viene dall'alto a sinistra (RELIEF_LIGHT_*): intensita' =
//**     RELIEF_AMBIENT + il resto secondo il coseno fra normale e luce;
//**  4. la vista e' inclinata di RELIEF_TILT gradi verso la coda: una cella
//**     va in alto di (y - centro) * cos + altezza * sin; si dipinge dalla
//**     piu' lontana (muso) alla piu' vicina, riempiendo fino alla riga sotto
//**     per non lasciare buchi;
//**  5. sotto la nave, sul piano, un'ombra nera semitrasparente sfumata;
//**  6. colore: iAColor; la parte bassa della sagoma, alta dAHull (0..1),
//**     si mescola al 45% con iAHullColor (lo scafo, come il riempimento
//**     della sagoma piatta); il bordo e' piu' chiaro.
//** rAOut e' il rettangolo, nelle coordinate di riferimento, in cui va
//** disegnata l'immagine. Nil se il contorno ha meno di tre punti.
//***********************************************************************************************************
//***********************************************************************************************************
function oBuildShipRelief(oAPath: TPathData; dAScale: Single; iAColor, iAHullColor: TAlphaColor;
    dAHull: Single; out rAOut: TRectF): TBitmap;
const
    RELIEF_MARGIN = 14;         // margine attorno alla sagoma, in unita' di riferimento
    RELIEF_HEIGHT = 0.22;       // altezza massima rispetto al lato corto della sagoma
    RELIEF_TILT = 28;           // inclinazione della vista, in gradi
    RELIEF_AMBIENT = 0.22;      // luce minima
    RELIEF_LIGHT_X = -0.5;      // direzione della luce (verso la luce)
    RELIEF_LIGHT_Y = -0.6;
    RELIEF_LIGHT_Z = 0.65;
    RELIEF_SHADOW = 0.45;       // opacita' massima dell'ombra
var
    aPoly: TArray<TPointF>;
    aInside: TArray<Boolean>;
    aDist: TArray<Integer>;
    aHeight, aTemp, aShadow: TArray<Single>;
    aX: TArray<Single>;
    rBounds: TRectF;
    iW, iH, iX, iY, iK, iCount, iPoint, iIndex, iTop, iBottom, iRow, iShapeTop, iShapeBottom: Integer;
    dMargin, dX0, dY0, dX1, dY1, dYc, dMax, dTop, dCos, dSin, dCenter, dNX, dNY, dNZ, dLen, dLight: Single;
    dLX, dLY, dLZ, dShade, dLift, dRow, dHullLine: Single;
    oData: TBitmapData;
    iPixel: TAlphaColor;
    bEdge: Boolean;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome funzione: iShade
    //** Parametri di ingresso: iABase: TAlphaColor; dAK: Single
    //** Parametri di uscita: Result: TAlphaColor
    //** Scopo: Colore opaco iABase scurito (dAK < 1) o schiarito verso il bianco (dAK > 1).
    //** Data Ultima Modifica: 19/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    function iShade(iABase: TAlphaColor; dAK: Single): TAlphaColor;
    var
        rIn, rOut: TAlphaColorRec;
    begin
        rIn.Color := iABase;
        rOut.A := $FF;
        if dAK <= 1 then
        begin
            rOut.R := Round(rIn.R * dAK);
            rOut.G := Round(rIn.G * dAK);
            rOut.B := Round(rIn.B * dAK);
        end
        else
        begin
            dAK := Min(dAK - 1, 1);
            rOut.R := Round(rIn.R + (255 - rIn.R) * dAK);
            rOut.G := Round(rIn.G + (255 - rIn.G) * dAK);
            rOut.B := Round(rIn.B + (255 - rIn.B) * dAK);
        end;
        Result := rOut.Color;
    end;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Smooth
    //** Parametri di ingresso: aAValues: TArray<Single> (anche in uscita)
    //** Parametri di uscita: nessuno
    //** Scopo: Media 3x3 dei valori della griglia (i bordi restano com'erano).
    //** Data Ultima Modifica: 19/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Smooth(var aAValues: TArray<Single>);
    var
        iSX, iSY: Integer;
    begin
        aTemp := Copy(aAValues);
        for iSY := 1 to iH - 2 do
            for iSX := 1 to iW - 2 do
                aAValues[iSY * iW + iSX] := (aTemp[(iSY - 1) * iW + iSX - 1] + aTemp[(iSY - 1) * iW + iSX] +
                    aTemp[(iSY - 1) * iW + iSX + 1] + aTemp[iSY * iW + iSX - 1] + aTemp[iSY * iW + iSX] +
                    aTemp[iSY * iW + iSX + 1] + aTemp[(iSY + 1) * iW + iSX - 1] + aTemp[(iSY + 1) * iW + iSX] +
                    aTemp[(iSY + 1) * iW + iSX + 1]) / 9;
    end;

begin
    Result := nil;
    rAOut := RectF(0, 0, 0, 0);
    // 1. contorno in pixel della griglia
    iCount := 0;
    SetLength(aPoly, oAPath.Count);
    for iPoint := 0 to oAPath.Count - 1 do
        if oAPath.Points[iPoint].Kind in [TPathPointKind.MoveTo, TPathPointKind.LineTo] then
        begin
            aPoly[iCount] := oAPath.Points[iPoint].Point;
            Inc(iCount);
        end;
    SetLength(aPoly, iCount);
    if (iCount < 3) or (dAScale <= 0) then
        Exit;
    rBounds := oAPath.GetBounds;
    dMargin := RELIEF_MARGIN;
    iW := Ceil((rBounds.Width + 2 * dMargin) * dAScale);
    iH := Ceil((rBounds.Height + 2 * dMargin) * dAScale);
    if (iW < 8) or (iH < 8) then
        Exit;
    for iPoint := 0 to iCount - 1 do
        aPoly[iPoint] := PointF((aPoly[iPoint].X - rBounds.Left + dMargin) * dAScale,
            (aPoly[iPoint].Y - rBounds.Top + dMargin) * dAScale);
    SetLength(aInside, iW * iH);
    iShapeTop := iH;
    iShapeBottom := -1;
    for iY := 0 to iH - 1 do
    begin
        // intersezioni della riga con i lati, riempite a coppie (pari-dispari)
        dYc := iY + 0.5;
        SetLength(aX, 0);
        for iPoint := 0 to iCount - 1 do
        begin
            dX0 := aPoly[iPoint].X;
            dY0 := aPoly[iPoint].Y;
            dX1 := aPoly[(iPoint + 1) mod iCount].X;
            dY1 := aPoly[(iPoint + 1) mod iCount].Y;
            if ((dY0 <= dYc) and (dY1 > dYc)) or ((dY1 <= dYc) and (dY0 > dYc)) then
                aX := aX + [dX0 + (dYc - dY0) / (dY1 - dY0) * (dX1 - dX0)];
        end;
        TArray.Sort<Single>(aX);
        iK := 0;
        while iK + 1 <= High(aX) do
        begin
            for iX := Max(0, Ceil(aX[iK] - 0.5)) to Min(iW - 1, Floor(aX[iK + 1] - 0.5)) do
            begin
                aInside[iY * iW + iX] := True;
                iShapeTop := Min(iShapeTop, iY);
                iShapeBottom := Max(iShapeBottom, iY);
            end;
            Inc(iK, 2);
        end;
    end;
    if iShapeBottom < 0 then
        Exit;

    // 2. distanza dal bordo (chamfer 3-4) e altezza
    SetLength(aDist, iW * iH);
    for iIndex := 0 to iW * iH - 1 do
        if aInside[iIndex] then
            aDist[iIndex] := MaxInt div 2
        else
            aDist[iIndex] := 0;
    for iY := 1 to iH - 1 do
        for iX := 1 to iW - 2 do
        begin
            iIndex := iY * iW + iX;
            if aDist[iIndex] > 0 then
                aDist[iIndex] := Min(aDist[iIndex], Min(Min(aDist[iIndex - 1] + 3, aDist[iIndex - iW] + 3),
                    Min(aDist[iIndex - iW - 1] + 4, aDist[iIndex - iW + 1] + 4)));
        end;
    for iY := iH - 2 downto 0 do
        for iX := iW - 2 downto 1 do
        begin
            iIndex := iY * iW + iX;
            if aDist[iIndex] > 0 then
                aDist[iIndex] := Min(aDist[iIndex], Min(Min(aDist[iIndex + 1] + 3, aDist[iIndex + iW] + 3),
                    Min(aDist[iIndex + iW + 1] + 4, aDist[iIndex + iW - 1] + 4)));
        end;
    dMax := 1;
    for iIndex := 0 to iW * iH - 1 do
        dMax := Max(dMax, aDist[iIndex]);
    SetLength(aHeight, iW * iH);
    dTop := RELIEF_HEIGHT * Min(rBounds.Width, rBounds.Height) * dAScale;
    for iIndex := 0 to iW * iH - 1 do
        if aInside[iIndex] then
            aHeight[iIndex] := Sqrt(aDist[iIndex] / dMax) * dTop;
    Smooth(aHeight);
    Smooth(aHeight);
    Smooth(aHeight);

    // 3.-5. luce, vista inclinata e ombra
    dLen := Sqrt(Sqr(RELIEF_LIGHT_X) + Sqr(RELIEF_LIGHT_Y) + Sqr(RELIEF_LIGHT_Z));
    dLX := RELIEF_LIGHT_X / dLen;
    dLY := RELIEF_LIGHT_Y / dLen;
    dLZ := RELIEF_LIGHT_Z / dLen;
    dCos := Cos(DegToRad(RELIEF_TILT));
    dSin := Sin(DegToRad(RELIEF_TILT));
    dCenter := iH / 2;
    // la nave sta sollevata di meta' altezza: l'ombra cade sotto di altrettanto
    dLift := dTop * 0.5;
    SetLength(aShadow, iW * iH);
    for iY := 0 to iH - 1 do
        for iX := 0 to iW - 1 do
            if aInside[iY * iW + iX] then
            begin
                iRow := Round(dCenter + (iY - dCenter) * dCos + dLift * dSin + dTop * 0.35);
                if (iRow >= 0) and (iRow < iH) then
                    aShadow[iRow * iW + iX] := 1;
            end;
    Smooth(aShadow);
    Smooth(aShadow);
    Smooth(aShadow);
    dHullLine := iShapeBottom - (iShapeBottom - iShapeTop) * EnsureRange(dAHull, 0, 1);

    Result := TBitmap.Create(iW, iH);
    if not Result.Map(TMapAccess.Write, oData) then
        Exit;
    try
        // si parte da un'immagine tutta trasparente
        for iY := 0 to iH - 1 do
            FillChar(oData.GetScanline(iY)^, iW * 4, 0);
        for iY := 0 to iH - 1 do
            for iX := 0 to iW - 1 do
                if aShadow[iY * iW + iX] > 0.01 then
                    // nero semitrasparente: premoltiplicato o no, i canali di colore restano a zero
                    oData.SetPixel(iX, iY,
                        TAlphaColor(Round(Min(1, aShadow[iY * iW + iX]) * RELIEF_SHADOW * 255)) shl 24);
        // dal muso (lontano) alla coda (vicina)
        for iY := 1 to iH - 2 do
            for iX := 1 to iW - 2 do
            begin
                iIndex := iY * iW + iX;
                if not aInside[iIndex] then
                    Continue;
                dNX := -(aHeight[iIndex + 1] - aHeight[iIndex - 1]) / 2;
                dNY := -(aHeight[iIndex + iW] - aHeight[iIndex - iW]) / 2;
                dNZ := 1;
                dLen := Sqrt(dNX * dNX + dNY * dNY + dNZ * dNZ);
                dLight := Max(0, (dNX * dLX + dNY * dLY + dNZ * dLZ) / dLen);
                dShade := RELIEF_AMBIENT + (1 - RELIEF_AMBIENT) * dLight;
                if iY >= dHullLine then
                    iPixel := iMixColors(iAColor, iAHullColor, 0.45)
                else
                    iPixel := iAColor;
                bEdge := not (aInside[iIndex - 1] and aInside[iIndex + 1] and aInside[iIndex - iW] and
                    aInside[iIndex + iW]);
                if bEdge then
                    iPixel := iShade(iPixel, 1.35)
                else
                    iPixel := iShade(iPixel, dShade);
                dRow := dCenter + (iY - dCenter) * dCos - (aHeight[iIndex] - dLift) * dSin;
                iTop := Round(dRow);
                iBottom := Round(dRow + dCos);
                for iRow := Max(0, iTop) to Min(iH - 1, iBottom) do
                    oData.SetPixel(iX, iRow, iPixel);
            end;
    finally
        Result.Unmap(oData);
    end;
    rAOut := RectF(rBounds.Left - dMargin, rBounds.Top - dMargin, rBounds.Left - dMargin + iW / dAScale,
        rBounds.Top - dMargin + iH / dAScale);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sReadModelString
//** Parametri di ingresso: oAStream: TStream
//** Parametri di uscita: Result: string
//** Scopo: Leggere da navi3d.bin una stringa: lunghezza a 16 bit e caratteri ASCII.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sReadModelString(oAStream: TStream): string;
var
    iLength: Word;
    aBytes: TBytes;
begin
    oAStream.ReadBuffer(iLength, SizeOf(iLength));
    SetLength(aBytes, iLength);
    if iLength > 0 then
        oAStream.ReadBuffer(aBytes[0], iLength);
    Result := TEncoding.ASCII.GetString(aBytes);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: LoadModelIndex
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Leggere (una volta sola) l'indice dei modelli e delle classi di navi3d.bin.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: navi3d.bin sta accanto all'eseguibile ed e' generato da
//** TOOLS\navi3d.py (formato descritto li'). Qui si leggono solo
//** l'intestazione ('HN3D' e versione), l'indice dei modelli (nome,
//** riquadro in metri, posizione e dimensioni del blocco compresso) e le
//** classi; la geometria si legge alla prima richiesta (LoadModel). Il
//** dizionario viene creato anche se il file manca o e' illeggibile, cosi' il
//** tentativo non si ripete a ogni disegno; le classi che puntano a un
//** modello inesistente vengono scartate.
//***********************************************************************************************************
//***********************************************************************************************************
procedure LoadModelIndex;
var
    oFile: TFileStream;
    sFile, sClass: string;
    iMagic, iVersion, iCount, iModel: Cardinal;
    iIndex: Integer;
begin
    if oGModelClasses <> nil then
        Exit;
    oGModelClasses := TDictionary<string, Integer>.Create;
    sFile := ExtractFilePath(ParamStr(0)) + MODELS_FILE;
    if not FileExists(sFile) then
        Exit;
    try
        oFile := TFileStream.Create(sFile, fmOpenRead or fmShareDenyWrite);
        try
            oFile.ReadBuffer(iMagic, SizeOf(iMagic));
            oFile.ReadBuffer(iVersion, SizeOf(iVersion));
            if (iMagic <> MODELS_MAGIC) or (iVersion <> MODELS_VERSION) then
                Exit;
            sReadModelString(oFile);        // data e origine: solo informativa
            oFile.ReadBuffer(iCount, SizeOf(iCount));
            if iCount > MODELS_MAX then
                Exit;
            SetLength(aGModels, iCount);
            for iIndex := 0 to Length(aGModels) - 1 do
            begin
                aGModels[iIndex].sId := LowerCase(sReadModelString(oFile));
                oFile.ReadBuffer(aGModels[iIndex].aBox, SizeOf(aGModels[iIndex].aBox));
                oFile.ReadBuffer(aGModels[iIndex].iOffset, SizeOf(Cardinal));
                oFile.ReadBuffer(aGModels[iIndex].iPacked, SizeOf(Cardinal));
                oFile.ReadBuffer(aGModels[iIndex].iSize, SizeOf(Cardinal));
                aGModels[iIndex].oModel := nil;
                aGModels[iIndex].bTried := False;
            end;
            oFile.ReadBuffer(iCount, SizeOf(iCount));
            if iCount > MODELS_MAX * 16 then
                Exit;
            for iIndex := 1 to Integer(iCount) do
            begin
                sClass := LowerCase(sReadModelString(oFile));
                oFile.ReadBuffer(iModel, SizeOf(iModel));
                if iModel < Cardinal(Length(aGModels)) then
                    oGModelClasses.AddOrSetValue(sClass, iModel);
            end;
        finally
            oFile.Free;
        end;
    except
        // file illeggibile o di un'altra versione: nessun modello, si usa il rilievo della sagoma
        oGModelClasses.Clear;
        SetLength(aGModels, 0);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oLoadModel
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: TShipModel
//** Scopo: Leggere e decomprimere la geometria del modello iAIndex di navi3d.bin, oppure nil.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: il blocco (zlib) contiene il numero di vertici e di
//** triangoli, i vertici (3 valori a 16 bit, 0..65535 nel riquadro del
//** modello) e gli indici dei triangoli (16 bit, oppure 32 se i vertici sono
//** piu' di 65535). I vertici si riportano in metri. Un blocco incoerente
//** (dimensioni o indici fuori misura) da' nil.
//***********************************************************************************************************
//***********************************************************************************************************
function oLoadModel(iAIndex: Integer): TShipModel;
var
    oFile: TFileStream;
    oPacked: TBytesStream;
    oZip: TZDecompressionStream;
    aPacked, aRaw: TBytes;
    iVerts, iTris, iValue: Cardinal;
    iWide, iPos, iIndex, iAxis: Integer;
    rEntry: TModelEntry;
    iShort: Word;
begin
    Result := nil;
    rEntry := aGModels[iAIndex];
    if (rEntry.iPacked = 0) or (rEntry.iSize < 8) or (rEntry.iPacked > MODELS_MAX_BLOCK) or
        (rEntry.iSize > MODELS_MAX_BLOCK) then
        Exit;
    try
        oFile := TFileStream.Create(ExtractFilePath(ParamStr(0)) + MODELS_FILE, fmOpenRead or fmShareDenyWrite);
        try
            oFile.Position := rEntry.iOffset;
            SetLength(aPacked, rEntry.iPacked);
            oFile.ReadBuffer(aPacked[0], rEntry.iPacked);
        finally
            oFile.Free;
        end;
        oPacked := TBytesStream.Create(aPacked);
        try
            oZip := TZDecompressionStream.Create(oPacked);
            try
                SetLength(aRaw, rEntry.iSize);
                oZip.ReadBuffer(aRaw[0], rEntry.iSize);
            finally
                oZip.Free;
            end;
        finally
            oPacked.Free;
        end;
        Move(aRaw[0], iVerts, 4);
        Move(aRaw[4], iTris, 4);
        if iVerts > 65535 then
            iWide := 4
        else
            iWide := 2;
        if (iVerts = 0) or (iTris = 0) or
            (UInt64(8) + UInt64(iVerts) * 6 + UInt64(iTris) * 3 * Cardinal(iWide) > rEntry.iSize) then
            Exit;
        Result := TShipModel.Create;
        Result.sFId := rEntry.sId;
        SetLength(Result.aFVerts, iVerts * 3);
        iPos := 8;
        for iIndex := 0 to Integer(iVerts) * 3 - 1 do
        begin
            Move(aRaw[iPos], iShort, 2);
            iAxis := iIndex mod 3;
            Result.aFVerts[iIndex] := rEntry.aBox[iAxis] + iShort / 65535 * (rEntry.aBox[iAxis + 3] -
                rEntry.aBox[iAxis]);
            Inc(iPos, 2);
        end;
        SetLength(Result.aFTris, iTris * 3);
        for iIndex := 0 to Integer(iTris) * 3 - 1 do
        begin
            iValue := 0;
            Move(aRaw[iPos], iValue, iWide);
            Inc(iPos, iWide);
            if iValue >= iVerts then
            begin
                FreeAndNil(Result);
                Exit;
            end;
            Result.aFTris[iIndex] := Integer(iValue);
        end;
        for iAxis := 0 to 2 do
        begin
            Result.aFMin[iAxis] := rEntry.aBox[iAxis];
            Result.aFMax[iAxis] := rEntry.aBox[iAxis + 3];
        end;
    except
        FreeAndNil(Result);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oFindShipModel
//** Parametri di ingresso: sAClassName: string
//** Parametri di uscita: Result: TShipModel
//** Scopo: Modello 3D (navi3d.bin) della classe di veicolo indicata, oppure nil se non c'e'.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: la classe si cerca come per le sagome (sMatchClass);
//** ogni modello si legge al primo uso e resta in memoria. L'ultima ricerca
//** viene ricordata. Il modello appartiene alla unit: chi chiama non lo
//** libera.
//***********************************************************************************************************
//***********************************************************************************************************
function oFindShipModel(const sAClassName: string): TShipModel;
var
    sClass, sKey: string;
    iModel: Integer;
begin
    sClass := LowerCase(Trim(sAClassName));
    if sClass = sGLastModelClass then
        Exit(oGLastModel);
    LoadModelIndex;
    oGLastModel := nil;
    sKey := sMatchClass(sClass, oGModelClasses.Keys.ToArray);
    if (sKey <> '') and oGModelClasses.TryGetValue(sKey, iModel) then
    begin
        if not aGModels[iModel].bTried then
        begin
            aGModels[iModel].bTried := True;
            aGModels[iModel].oModel := oLoadModel(iModel);
        end;
        oGLastModel := aGModels[iModel].oModel;
    end;
    sGLastModelClass := sClass;
    Result := oGLastModel;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: BuildShipMatrix
//** Parametri di ingresso: dAYaw, dAElevation, dAPitch, dARoll: Single
//** Parametri di uscita: aAMatrix: TShipMatrix
//** Scopo: Matrice dal modello alla vista: assetto, rotazione attorno alla verticale e camera (gradi).
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: prodotto, da destra a sinistra, di
//**   - rollio dARoll attorno all'asse Y (muso): positivo = ala destra giu';
//**   - beccheggio dAPitch attorno all'asse X (destra): positivo = muso su;
//**   - rotazione dAYaw attorno alla verticale Z: x' = x cos - y sin,
//**     y' = x sin + y cos;
//**   - camera dAElevation sopra l'orizzonte: X resta, in alto = y' sin +
//**     z cos, verso la camera = -y' cos + z sin.
//***********************************************************************************************************
//***********************************************************************************************************
procedure BuildShipMatrix(dAYaw, dAElevation, dAPitch, dARoll: Single; out aAMatrix: TShipMatrix);
var
    aRoll, aPitch, aYaw, aCamera, aTemp, aTemp2: TShipMatrix;
    dC, dS: Single;

    //***********************************************************************************************************
    //***********************************************************************************************************
    //** Autore: Citizen GattoMatto
    //** Nome procedura: Multiply
    //** Parametri di ingresso: aAA, aAB: TShipMatrix
    //** Parametri di uscita: aAOut: TShipMatrix
    //** Scopo: Prodotto di due matrici 3 x 3 per righe (aAA x aAB).
    //** Data Ultima Modifica: 20/12/2026
    //***********************************************************************************************************
    //***********************************************************************************************************
    procedure Multiply(const aAA, aAB: TShipMatrix; out aAOut: TShipMatrix);
    var
        iRow, iColumn: Integer;
    begin
        for iRow := 0 to 2 do
            for iColumn := 0 to 2 do
                aAOut[iRow * 3 + iColumn] := aAA[iRow * 3] * aAB[iColumn] +
                    aAA[iRow * 3 + 1] * aAB[3 + iColumn] + aAA[iRow * 3 + 2] * aAB[6 + iColumn];
    end;

begin
    dC := Cos(DegToRad(dARoll));
    dS := Sin(DegToRad(dARoll));
    aRoll[0] := dC;
    aRoll[1] := 0;
    aRoll[2] := dS;
    aRoll[3] := 0;
    aRoll[4] := 1;
    aRoll[5] := 0;
    aRoll[6] := -dS;
    aRoll[7] := 0;
    aRoll[8] := dC;
    dC := Cos(DegToRad(dAPitch));
    dS := Sin(DegToRad(dAPitch));
    aPitch[0] := 1;
    aPitch[1] := 0;
    aPitch[2] := 0;
    aPitch[3] := 0;
    aPitch[4] := dC;
    aPitch[5] := -dS;
    aPitch[6] := 0;
    aPitch[7] := dS;
    aPitch[8] := dC;
    dC := Cos(DegToRad(dAYaw));
    dS := Sin(DegToRad(dAYaw));
    aYaw[0] := dC;
    aYaw[1] := -dS;
    aYaw[2] := 0;
    aYaw[3] := dS;
    aYaw[4] := dC;
    aYaw[5] := 0;
    aYaw[6] := 0;
    aYaw[7] := 0;
    aYaw[8] := 1;
    dC := Cos(DegToRad(dAElevation));
    dS := Sin(DegToRad(dAElevation));
    aCamera[0] := 1;
    aCamera[1] := 0;
    aCamera[2] := 0;
    aCamera[3] := 0;
    aCamera[4] := dS;
    aCamera[5] := dC;
    aCamera[6] := 0;
    aCamera[7] := -dC;
    aCamera[8] := dS;
    Multiply(aPitch, aRoll, aTemp);
    Multiply(aYaw, aTemp, aTemp2);
    Multiply(aCamera, aTemp2, aAMatrix);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oBuildShipModel
//** Parametri di ingresso: oAModel: TShipModel; rABox: TRectF; dAScale: Single; iAColor,
//**                         iAHullColor: TAlphaColor; dAHull, dAPitch, dARoll: Single
//** Parametri di uscita: Result: TBitmap; rAOut: TRectF; rAView: TShipView
//** Scopo: Disegnare il modello 3D della nave (aspetto "Contenuto: 3D") visto di tre quarti.
//** Data Ultima Modifica: 20/12/2026
//***********************************************************************************************************
//** Funzionamento: rasterizzazione software con lo z-buffer, in un'immagine
//** di dAScale pixel per unita' di riferimento.
//**  1. vista: il modello (X destra, Y muso, Z su) prende l'assetto
//**     (dARoll attorno all'asse del muso, positivo = ala destra giu', poi
//**     dAPitch, positivo = muso in su), ruota di MODEL_YAW gradi attorno
//**     alla verticale e si guarda dall'alto e da dietro, con la camera
//**     MODEL_ELEVATION gradi sopra l'orizzonte (BuildShipMatrix); la
//**     proiezione e' ortografica. Scala e centro si calcolano con la nave in
//**     piano (la piu' grande possibile dentro rABox, al centro), cosi' non
//**     cambiano con l'assetto; il margine MODEL_MARGIN lascia spazio
//**     all'ombra e alla nave inclinata;
//**  2. luce: ogni triangolo ha un colore solo: MODEL_AMBIENT + il resto
//**     secondo il coseno fra la sua normale (girata verso la camera, i
//**     triangoli valgono da entrambi i lati) e la luce MODEL_LIGHT_*, che
//**     viene dall'alto a sinistra, piu' un riflesso bianco MODEL_SPECULAR;
//**  3. colore: iAColor; i triangoli nella parte posteriore della nave
//**     (dalla coda verso il muso per la frazione dAHull della lunghezza) si
//**     mescolano al 45% con iAHullColor, come il riempimento della sagoma;
//**  4. ogni pixel interno a un triangolo tiene il colore del triangolo piu'
//**     vicino alla camera;
//**  5. ombra: la maschera della nave spostata in basso a destra e sfumata
//**     (tre medie mobili in orizzontale e in verticale, con le somme
//**     scorrevoli), nera semitrasparente; i pixel della nave sul bordo sono
//**     piu' chiari.
//** rAOut e' il rettangolo, nelle coordinate di riferimento, in cui va
//** disegnata l'immagine; rAView descrive la vista (vedi TShipView), per
//** disegnare gli scudi attorno alla nave con la stessa proiezione, con
//** dReach, quanto allargare l'ellissoide del riquadro perche' contenga
//** tutti i vertici. Nil se il
//** modello e' vuoto o la vista degenere.
//***********************************************************************************************************
//***********************************************************************************************************
function oBuildShipModel(oAModel: TShipModel; const rABox: TRectF; dAScale: Single; iAColor,
    iAHullColor: TAlphaColor; dAHull, dAPitch, dARoll: Single; out rAOut: TRectF;
    out rAView: TShipView): TBitmap;
const
    MODEL_YAW = 28;             // rotazione attorno alla verticale, in gradi
    MODEL_ELEVATION = 42;       // altezza della camera sopra l'orizzonte, in gradi
    MODEL_MARGIN = 30;          // margine attorno alla nave, in unita' di riferimento (ombra, assetto)
    MODEL_AMBIENT = 0.20;       // luce minima
    MODEL_DIFFUSE = 0.80;       // luce diretta
    MODEL_SPECULAR = 0.35;      // intensita' del riflesso
    MODEL_SHININESS = 16;       // esponente del riflesso
    MODEL_LIGHT_X = -0.55;      // direzione della luce nello spazio della vista (verso la luce)
    MODEL_LIGHT_Y = 0.60;
    MODEL_LIGHT_Z = 0.60;
    MODEL_SHADOW = 0.45;        // opacita' massima dell'ombra
    MODEL_SHADOW_X = 5;         // spostamento dell'ombra, in unita' di riferimento
    MODEL_SHADOW_Y = 7;
    MODEL_EDGE = 0.45;          // schiaritura del bordo verso il bianco
var
    aSX, aSY, aDepth, aZ, aShadow, aTemp: TArray<Single>;
    aPixels: TArray<TAlphaColor>;
    aInside: TArray<Boolean>;
    iVerts, iVert, iTri, iA, iB, iC, iW, iH, iX, iY, iX0, iX1, iY0, iY1, iIndex, iPass, iShiftX, iShiftY,
        iRadius, iK, iCount: Integer;
    dCX, dCY, dCZ, dPX, dPY, dPZ, dRX, dRY, dMinX, dMaxX, dMinY, dMaxY,
        dFit, dHalfW, dHalfH, dMidX, dMidY, dLen, dLX, dLY, dLZ, dNX, dNY, dNZ, dUX, dUY, dUZ, dVX, dVY, dVZ,
        dDot, dRefl, dLight, dSpec, dTail, dLength, dXa, dYa, dXb, dYb, dXc, dYc, dDen, dW0, dW1, dW2, dPixX,
        dPixY, dZ, dSum, dHX, dHY, dHZ: Single;
    iBase, iColor: TAlphaColor;
    rIn, rOut: TAlphaColorRec;
    oData: TBitmapData;
    aLevel, aView: TShipMatrix;
begin
    Result := nil;
    rAOut := RectF(0, 0, 0, 0);
    rAView := Default(TShipView);
    if (oAModel = nil) or (Length(oAModel.aFTris) < 3) or (dAScale <= 0) or (rABox.Width <= 0) or
        (rABox.Height <= 0) then
        Exit;

    // 1. vista: rotazione, inclinazione e misure della proiezione
    iVerts := Length(oAModel.aFVerts) div 3;
    dCX := (oAModel.aFMin[0] + oAModel.aFMax[0]) / 2;
    dCY := (oAModel.aFMin[1] + oAModel.aFMax[1]) / 2;
    dCZ := (oAModel.aFMin[2] + oAModel.aFMax[2]) / 2;
    BuildShipMatrix(MODEL_YAW, MODEL_ELEVATION, 0, 0, aLevel);
    BuildShipMatrix(MODEL_YAW, MODEL_ELEVATION, dAPitch, dARoll, aView);
    SetLength(aSX, iVerts);
    SetLength(aSY, iVerts);
    SetLength(aZ, iVerts);
    dMinX := MaxSingle;
    dMaxX := -MaxSingle;
    dMinY := MaxSingle;
    dMaxY := -MaxSingle;
    for iVert := 0 to iVerts - 1 do
    begin
        dPX := oAModel.aFVerts[iVert * 3] - dCX;
        dPY := oAModel.aFVerts[iVert * 3 + 1] - dCY;
        dPZ := oAModel.aFVerts[iVert * 3 + 2] - dCZ;
        // nave in piano: misure per scala e centro
        dRX := aLevel[0] * dPX + aLevel[1] * dPY + aLevel[2] * dPZ;
        dRY := aLevel[3] * dPX + aLevel[4] * dPY + aLevel[5] * dPZ;
        dMinX := Min(dMinX, dRX);
        dMaxX := Max(dMaxX, dRX);
        dMinY := Min(dMinY, dRY);
        dMaxY := Max(dMaxY, dRY);
        // nave con l'assetto: posizione da disegnare
        aSX[iVert] := aView[0] * dPX + aView[1] * dPY + aView[2] * dPZ;
        aSY[iVert] := aView[3] * dPX + aView[4] * dPY + aView[5] * dPZ;     // verso l'alto dello schermo
        aZ[iVert] := aView[6] * dPX + aView[7] * dPY + aView[8] * dPZ;      // piu' grande = piu' vicino
    end;
    if (dMaxX - dMinX < 1E-4) or (dMaxY - dMinY < 1E-4) then
        Exit;
    dFit := Min(rABox.Width / (dMaxX - dMinX), rABox.Height / (dMaxY - dMinY)) * dAScale;
    iW := Ceil((rABox.Width + 2 * MODEL_MARGIN) * dAScale);
    iH := Ceil((rABox.Height + 2 * MODEL_MARGIN) * dAScale);
    if (iW < 8) or (iH < 8) then
        Exit;
    dHalfW := iW / 2;
    dHalfH := iH / 2;
    dMidX := (dMinX + dMaxX) / 2;
    dMidY := (dMinY + dMaxY) / 2;
    // vista per chi disegna attorno alla nave: il centro dell'immagine e' il centro di rABox
    rAView.aMatrix := aView;
    rAView.dUnit := dFit / dAScale;
    rAView.rOrigin := PointF(rABox.CenterPoint.X - dMidX * rAView.dUnit,
        rABox.CenterPoint.Y + dMidY * rAView.dUnit);
    rAView.aHalf[0] := (oAModel.aFMax[0] - oAModel.aFMin[0]) / 2;
    rAView.aHalf[1] := (oAModel.aFMax[1] - oAModel.aFMin[1]) / 2;
    rAView.aHalf[2] := (oAModel.aFMax[2] - oAModel.aFMin[2]) / 2;
    // allargamento dell'ellissoide che contiene tutti i vertici
    dHX := Max(rAView.aHalf[0], 1E-4);
    dHY := Max(rAView.aHalf[1], 1E-4);
    dHZ := Max(Max(rAView.aHalf[2], SHIP_SHELL_MIN_HEIGHT * Max(dHX, dHY)), 1E-4);
    dSum := 0;
    for iVert := 0 to iVerts - 1 do
        dSum := Max(dSum, Sqr((oAModel.aFVerts[iVert * 3] - dCX) / dHX) +
            Sqr((oAModel.aFVerts[iVert * 3 + 1] - dCY) / dHY) +
            Sqr((oAModel.aFVerts[iVert * 3 + 2] - dCZ) / dHZ));
    rAView.dReach := Max(1, Sqrt(dSum));
    // coordinate in pixel dell'immagine (y verso il basso)
    for iVert := 0 to iVerts - 1 do
    begin
        aSX[iVert] := dHalfW + (aSX[iVert] - dMidX) * dFit;
        aSY[iVert] := dHalfH - (aSY[iVert] - dMidY) * dFit;
    end;

    // 2.-4. triangoli nello z-buffer
    dLen := Sqrt(Sqr(MODEL_LIGHT_X) + Sqr(MODEL_LIGHT_Y) + Sqr(MODEL_LIGHT_Z));
    dLX := MODEL_LIGHT_X / dLen;
    dLY := MODEL_LIGHT_Y / dLen;
    dLZ := MODEL_LIGHT_Z / dLen;
    dLength := Max(oAModel.aFMax[1] - oAModel.aFMin[1], 1E-4);
    SetLength(aDepth, iW * iH);
    SetLength(aPixels, iW * iH);
    SetLength(aInside, iW * iH);
    for iIndex := 0 to iW * iH - 1 do
        aDepth[iIndex] := -MaxSingle;
    iTri := 0;
    while iTri + 2 <= High(oAModel.aFTris) do
    begin
        iA := oAModel.aFTris[iTri];
        iB := oAModel.aFTris[iTri + 1];
        iC := oAModel.aFTris[iTri + 2];
        Inc(iTri, 3);
        // normale nello spazio della vista (x destra, y su, z verso la camera)
        dUX := aSX[iB] - aSX[iA];
        dUY := -(aSY[iB] - aSY[iA]);
        dUZ := (aZ[iB] - aZ[iA]) * dFit;
        dVX := aSX[iC] - aSX[iA];
        dVY := -(aSY[iC] - aSY[iA]);
        dVZ := (aZ[iC] - aZ[iA]) * dFit;
        dNX := dUY * dVZ - dUZ * dVY;
        dNY := dUZ * dVX - dUX * dVZ;
        dNZ := dUX * dVY - dUY * dVX;
        dLen := Sqrt(dNX * dNX + dNY * dNY + dNZ * dNZ);
        if dLen < 1E-9 then
            Continue;
        dNX := dNX / dLen;
        dNY := dNY / dLen;
        dNZ := dNZ / dLen;
        if dNZ < 0 then
        begin
            dNX := -dNX;
            dNY := -dNY;
            dNZ := -dNZ;
        end;
        dDot := dNX * dLX + dNY * dLY + dNZ * dLZ;
        dLight := MODEL_AMBIENT + MODEL_DIFFUSE * Max(dDot, 0);
        dSpec := 0;
        dRefl := 2 * dDot * dNZ - dLZ;
        if (dDot > 0) and (dRefl > 0) then
            dSpec := MODEL_SPECULAR * Power(dRefl, MODEL_SHININESS);
        // parte posteriore della nave secondo lo scafo
        dTail := ((oAModel.aFVerts[iA * 3 + 1] + oAModel.aFVerts[iB * 3 + 1] +
            oAModel.aFVerts[iC * 3 + 1]) / 3 - oAModel.aFMin[1]) / dLength;
        if dTail <= dAHull then
            iBase := iMixColors(iAColor, iAHullColor, 0.45)
        else
            iBase := iAColor;
        rIn.Color := iBase;
        rOut.A := $FF;
        rOut.R := EnsureRange(Round(rIn.R * dLight + 255 * dSpec), 0, 255);
        rOut.G := EnsureRange(Round(rIn.G * dLight + 255 * dSpec), 0, 255);
        rOut.B := EnsureRange(Round(rIn.B * dLight + 255 * dSpec), 0, 255);
        iColor := rOut.Color;
        // pixel del triangolo (coordinate baricentriche, centro del pixel)
        dXa := aSX[iA];
        dYa := aSY[iA];
        dXb := aSX[iB];
        dYb := aSY[iB];
        dXc := aSX[iC];
        dYc := aSY[iC];
        dDen := (dYb - dYc) * (dXa - dXc) + (dXc - dXb) * (dYa - dYc);
        if Abs(dDen) < 1E-9 then
            Continue;
        iX0 := Max(0, Floor(Min(dXa, Min(dXb, dXc))));
        iX1 := Min(iW - 1, Ceil(Max(dXa, Max(dXb, dXc))));
        iY0 := Max(0, Floor(Min(dYa, Min(dYb, dYc))));
        iY1 := Min(iH - 1, Ceil(Max(dYa, Max(dYb, dYc))));
        for iY := iY0 to iY1 do
        begin
            dPixY := iY + 0.5;
            for iX := iX0 to iX1 do
            begin
                dPixX := iX + 0.5;
                dW0 := ((dYb - dYc) * (dPixX - dXc) + (dXc - dXb) * (dPixY - dYc)) / dDen;
                if dW0 < 0 then
                    Continue;
                dW1 := ((dYc - dYa) * (dPixX - dXc) + (dXa - dXc) * (dPixY - dYc)) / dDen;
                if dW1 < 0 then
                    Continue;
                dW2 := 1 - dW0 - dW1;
                if dW2 < 0 then
                    Continue;
                dZ := dW0 * aZ[iA] + dW1 * aZ[iB] + dW2 * aZ[iC];
                iIndex := iY * iW + iX;
                if dZ > aDepth[iIndex] then
                begin
                    aDepth[iIndex] := dZ;
                    aPixels[iIndex] := iColor;
                    aInside[iIndex] := True;
                end;
            end;
        end;
    end;

    // 5. ombra: maschera spostata e sfumata (tre medie mobili, in orizzontale e in verticale)
    SetLength(aShadow, iW * iH);
    iShiftX := Round(MODEL_SHADOW_X * dAScale);
    iShiftY := Round(MODEL_SHADOW_Y * dAScale);
    for iY := 0 to iH - 1 do
        for iX := 0 to iW - 1 do
            if aInside[iY * iW + iX] and (iX + iShiftX < iW) and (iY + iShiftY < iH) then
                aShadow[(iY + iShiftY) * iW + iX + iShiftX] := 1;
    iRadius := Max(1, Round(2 * dAScale));
    SetLength(aTemp, iW * iH);
    for iPass := 1 to 3 do
    begin
        // in orizzontale: finestra [x - iRadius, x + iRadius] (meno ai bordi), somma scorrevole
        for iY := 0 to iH - 1 do
        begin
            dSum := 0;
            iCount := 0;
            for iK := 0 to Min(iRadius, iW - 1) do
            begin
                dSum := dSum + aShadow[iY * iW + iK];
                Inc(iCount);
            end;
            for iX := 0 to iW - 1 do
            begin
                aTemp[iY * iW + iX] := dSum / iCount;
                if iX + iRadius + 1 < iW then
                begin
                    dSum := dSum + aShadow[iY * iW + iX + iRadius + 1];
                    Inc(iCount);
                end;
                if iX - iRadius >= 0 then
                begin
                    dSum := dSum - aShadow[iY * iW + iX - iRadius];
                    Dec(iCount);
                end;
            end;
        end;
        // in verticale, da aTemp di nuovo in aShadow
        for iX := 0 to iW - 1 do
        begin
            dSum := 0;
            iCount := 0;
            for iK := 0 to Min(iRadius, iH - 1) do
            begin
                dSum := dSum + aTemp[iK * iW + iX];
                Inc(iCount);
            end;
            for iY := 0 to iH - 1 do
            begin
                aShadow[iY * iW + iX] := Max(0, dSum / iCount);
                if iY + iRadius + 1 < iH then
                begin
                    dSum := dSum + aTemp[(iY + iRadius + 1) * iW + iX];
                    Inc(iCount);
                end;
                if iY - iRadius >= 0 then
                begin
                    dSum := dSum - aTemp[(iY - iRadius) * iW + iX];
                    Dec(iCount);
                end;
            end;
        end;
    end;

    Result := TBitmap.Create(iW, iH);
    if not Result.Map(TMapAccess.Write, oData) then
        Exit;
    try
        for iY := 0 to iH - 1 do
        begin
            // si parte da una riga tutta trasparente
            FillChar(oData.GetScanline(iY)^, iW * 4, 0);
            for iX := 0 to iW - 1 do
            begin
                iIndex := iY * iW + iX;
                if aInside[iIndex] then
                begin
                    iColor := aPixels[iIndex];
                    // bordo: un vicino fuori dalla nave
                    if (iX = 0) or (iY = 0) or (iX = iW - 1) or (iY = iH - 1) or not (aInside[iIndex - 1] and
                        aInside[iIndex + 1] and aInside[iIndex - iW] and aInside[iIndex + iW]) then
                    begin
                        rIn.Color := iColor;
                        rOut.A := $FF;
                        rOut.R := Round(rIn.R + (255 - rIn.R) * MODEL_EDGE);
                        rOut.G := Round(rIn.G + (255 - rIn.G) * MODEL_EDGE);
                        rOut.B := Round(rIn.B + (255 - rIn.B) * MODEL_EDGE);
                        iColor := rOut.Color;
                    end;
                    oData.SetPixel(iX, iY, iColor);
                end
                else if aShadow[iIndex] > 0.01 then
                    // nero semitrasparente: premoltiplicato o no, i canali di colore restano a zero
                    oData.SetPixel(iX, iY,
                        TAlphaColor(Round(Min(1, aShadow[iIndex]) * MODEL_SHADOW * 255)) shl 24);
            end;
        end;
    finally
        Result.Unmap(oData);
    end;
    rAOut := RectF(rABox.CenterPoint.X - iW / dAScale / 2, rABox.CenterPoint.Y - iH / dAScale / 2,
        rABox.CenterPoint.X + iW / dAScale / 2, rABox.CenterPoint.Y + iH / dAScale / 2);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: FreeModels
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Liberare i modelli letti da navi3d.bin e l'indice (alla chiusura).
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure FreeModels;
var
    iModel: Integer;
begin
    oGLastModel := nil;
    sGLastModelClass := #0;
    for iModel := 0 to High(aGModels) do
        FreeAndNil(aGModels[iModel].oModel);
    SetLength(aGModels, 0);
    FreeAndNil(oGModelClasses);
end;

initialization

finalization
    oGLastShape := nil;
    FreeModels;
    FreeAndNil(oGClasses);
    FreeAndNil(oGShapes);

end.
