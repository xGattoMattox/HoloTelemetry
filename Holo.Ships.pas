//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Ships
//** Scopo: Sagome delle navi e dei veicoli di terra viste dall'alto (file sagome.txt) e scelta della
//**        sagoma per classe di veicolo.
//** Data Ultima Modifica: 12/12/2026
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

function oFindShipShape(const sAClassName: string): TShipShape;
function iShipHullColor(dAHull: Single): TAlphaColor;

implementation

uses
    System.SysUtils, System.Classes, System.Math, System.IniFiles, System.Generics.Collections,
    Holo.Widget;

const
    SHAPES_FILE = 'sagome.txt';
    CLASSES_SECTION = 'Classi';
    /// soglie dello scafo: sotto HULL_LOW rosso, sotto HULL_GOOD giallo, altrimenti verde
    HULL_LOW = 0.35;
    HULL_GOOD = 0.65;

var
    oGShapes: TObjectDictionary<string, TShipShape> = nil;     // sagome per nome (minuscolo)
    oGClasses: TDictionary<string, string> = nil;              // classe (minuscolo) -> nome della sagoma
    sGLastClass: string = #0;                                  // ultima classe cercata
    oGLastShape: TShipShape = nil;                             // sagoma trovata per sGLastClass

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
//** Nome funzione: oFindShipShape
//** Parametri di ingresso: sAClassName: string
//** Parametri di uscita: Result: TShipShape
//** Scopo: Sagoma della classe di veicolo indicata, oppure nil se non c'e'.
//** Data Ultima Modifica: 02/12/2026
//***********************************************************************************************************
//** Funzionamento: vedi l'intestazione della unit. L'ultima ricerca viene
//** ricordata, perche' la classe resta la stessa per molti disegni di fila.
//** La sagoma appartiene alla unit: chi chiama non la libera.
//***********************************************************************************************************
//***********************************************************************************************************
function oFindShipShape(const sAClassName: string): TShipShape;
var
    sClass, sKey, sBest: string;
    rPair: TPair<string, string>;
begin
    sClass := LowerCase(Trim(sAClassName));
    if sClass = sGLastClass then
        Exit(oGLastShape);
    LoadShapes;
    sBest := '';
    if sClass <> '' then
    begin
        if not oGClasses.TryGetValue(sClass, sBest) then
        begin
            sBest := '';
            // la classe piu' lunga con cui il nome comincia
            sKey := '';
            for rPair in oGClasses do
                if (Length(rPair.Key) > Length(sKey)) and sClass.StartsWith(rPair.Key) then
                begin
                    sKey := rPair.Key;
                    sBest := rPair.Value;
                end;
            // altrimenti la classe piu' corta che comincia con il nome
            if sBest = '' then
                for rPair in oGClasses do
                    if rPair.Key.StartsWith(sClass) and ((sKey = '') or (Length(rPair.Key) < Length(sKey))) then
                    begin
                        sKey := rPair.Key;
                        sBest := rPair.Value;
                    end;
        end;
    end;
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

initialization

finalization
    oGLastShape := nil;
    FreeAndNil(oGClasses);
    FreeAndNil(oGShapes);

end.
