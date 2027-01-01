//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Skins
//** Scopo: Registro delle skin colore dell'applicazione.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni skin e' una piccola unit nella cartella SKINS che dichiara una classe
//** discendente da TSkin e la registra nella sezione "initialization".
//** Il resto dell'applicazione chiede i colori solo tramite questo registro,
//** quindi per aggiungere una skin basta aggiungere la unit al progetto.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Skins;

interface

uses
    System.SysUtils, System.UITypes, System.Math, System.Generics.Collections;

type
    /// Palette usata da widget, pulsanti e modelli 3D.
    TSkinColors = record
        iPrimary: TAlphaColor;      // linee olografiche e superfici normali
        iAccent: TAlphaColor;       // evidenziazione degli input attivi
        iDim: TAlphaColor;          // parti secondarie (basi, piastre)
        iText: TAlphaColor;         // testi e legende
        iPanelBack: TAlphaColor;    // sfondo semitrasparente dei widget
        iPanelBorder: TAlphaColor;  // cornici e angoli dei widget
        iScreenBack: TAlphaColor;   // sfondo dello schermo degli MFD (pannello scurito, tinto col primario)
    end;

    /// Classe base astratta di una skin (si usano solo metodi di classe).
    TSkin = class abstract
    public
        class function sId: string; virtual; abstract;           // chiave salvata nel file .ini
        class function sDisplayName: string; virtual; abstract;  // nome mostrato nel setup
        class function rColors: TSkinColors; virtual; abstract;  // palette
    end;
    TSkinClass = class of TSkin;

function iWithAlpha(iAColor: TAlphaColor; iAAlpha: Byte): TAlphaColor;
function iMixColors(iAFrom, iATo: TAlphaColor; dAAmount: Single): TAlphaColor;
function rMakeSkinColors(iAPrimary, iAAccent, iAPanel: TAlphaColor): TSkinColors;
function rDefaultSkinColors: TSkinColors;

procedure RegisterSkin(oAClass: TSkinClass);
function iSkinCount: Integer;
function oSkinByIndex(iAIndex: Integer): TSkinClass;
function iSkinIndexOf(const sAId: string): Integer;
function oFindSkin(const sAId: string): TSkinClass;
/// Tonalita' (0..360 gradi) del colore primario della skin.
function dSkinHue(oASkin: TSkinClass): Single;
/// Skin successiva per la modalita' di prova: la piu' lontana per tonalita' da quella attuale, tra
/// quelle non ancora usate nel giro (aAUsed).
function sContrastSkinId(const sACurrentId: string; var aAUsed: TArray<string>): string;

implementation

var
    oGSkins: TList<TSkinClass> = nil;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oSkins
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TList<TSkinClass>
//** Scopo: Restituire la lista globale delle skin.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//** Funzionamento: la crea alla prima chiamata, cosi' l'ordine di
//** inizializzazione delle unit non ha importanza.
//***********************************************************************************************************
//***********************************************************************************************************
function oSkins: TList<TSkinClass>;
begin
    if oGSkins = nil then
        oGSkins := TList<TSkinClass>.Create;
    Result := oGSkins;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iWithAlpha
//** Parametri di ingresso: iAColor: TAlphaColor; iAAlpha: Byte
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Cambiare il canale alfa di un colore.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//** Funzionamento: sovrascrive il byte A della struttura TAlphaColorRec.
//***********************************************************************************************************
//***********************************************************************************************************
function iWithAlpha(iAColor: TAlphaColor; iAAlpha: Byte): TAlphaColor;
var
    rColorRec: TAlphaColorRec;
begin
    rColorRec.Color := iAColor;
    rColorRec.A := iAAlpha;
    Result := rColorRec.Color;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iMixColors
//** Parametri di ingresso: iAFrom, iATo: TAlphaColor; dAAmount: Single
//** Parametri di uscita: Result: TAlphaColor
//** Scopo: Interpolare linearmente due colori (T=0 -> A, T=1 -> B).
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//** Funzionamento: interpola separatamente i quattro canali ARGB.
//***********************************************************************************************************
//***********************************************************************************************************
function iMixColors(iAFrom, iATo: TAlphaColor; dAAmount: Single): TAlphaColor;
var
    rFromRec, rToRec, rResultRec: TAlphaColorRec;
begin
    dAAmount := EnsureRange(dAAmount, 0, 1);
    rFromRec.Color := iAFrom;
    rToRec.Color := iATo;
    rResultRec.A := Round(rFromRec.A + (rToRec.A - rFromRec.A) * dAAmount);
    rResultRec.R := Round(rFromRec.R + (rToRec.R - rFromRec.R) * dAAmount);
    rResultRec.G := Round(rFromRec.G + (rToRec.G - rFromRec.G) * dAAmount);
    rResultRec.B := Round(rFromRec.B + (rToRec.B - rFromRec.B) * dAAmount);
    Result := rResultRec.Color;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: rMakeSkinColors
//** Parametri di ingresso: iAPrimary, iAAccent, iAPanel: TAlphaColor
//** Parametri di uscita: Result: TSkinColors
//** Scopo: Costruire una palette completa partendo da tre colori chiave.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: ricava i colori secondari (dim, testo, pannello)
//** mescolando il primario con il colore del pannello o con il bianco. Lo
//** sfondo dello schermo degli MFD e' il pannello scurito verso il nero e
//** tinto con SCREEN_TINT di primario: i pannelli delle skin sono tutti
//** quasi neri, e senza la tinta lo sfondo sarebbe uguale in ogni skin.
//***********************************************************************************************************
//***********************************************************************************************************
function rMakeSkinColors(iAPrimary, iAAccent, iAPanel: TAlphaColor): TSkinColors;
const
    SCREEN_DARKEN = 0.4;    // quanto il pannello va verso il nero
    SCREEN_TINT = 0.20 ;    // quanto primario entra nello sfondo dello schermo
begin
    Result.iPrimary := iWithAlpha(iAPrimary, $FF);
    Result.iAccent := iWithAlpha(iAAccent, $FF);
    Result.iDim := iWithAlpha(iMixColors(iAPrimary, iAPanel, 0.55), $FF);
    Result.iText := iWithAlpha(iMixColors(iAPrimary, TAlphaColors.White, 0.55), $FF);
    Result.iPanelBack := iWithAlpha(iAPanel, $A8);
    Result.iPanelBorder := iWithAlpha(iAPrimary, $D0);
    Result.iScreenBack := iWithAlpha(iMixColors(iMixColors(iAPanel, TAlphaColors.Black, SCREEN_DARKEN),
        iAPrimary, SCREEN_TINT), $FF);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: rDefaultSkinColors
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TSkinColors
//** Scopo: Palette di riserva se nessuna skin e' registrata/trovata.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//** Funzionamento: usa la prima skin registrata, altrimenti un ciano/arancio.
//***********************************************************************************************************
//***********************************************************************************************************
function rDefaultSkinColors: TSkinColors;
begin
    if iSkinCount > 0 then
        Result := oSkinByIndex(0).rColors
    else
        Result := rMakeSkinColors($FF2BC4F0, $FFFF9A1F, $FF07121C);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: RegisterSkin
//** Parametri di ingresso: oAClass: TSkinClass
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere una skin al registro (chiamata dalle unit in SKINS).
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//** Funzionamento: evita duplicati e mantiene l'ordine di registrazione.
//***********************************************************************************************************
//***********************************************************************************************************
procedure RegisterSkin(oAClass: TSkinClass);
begin
    if (oAClass <> nil) and (oSkins.IndexOf(oAClass) < 0) then
        oSkins.Add(oAClass);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iSkinCount
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Numero di skin disponibili.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iSkinCount: Integer;
begin
    Result := oSkins.Count;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oSkinByIndex
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: TSkinClass
//** Scopo: Skin per indice (ordine di registrazione), nil se fuori range.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//***********************************************************************************************************
function oSkinByIndex(iAIndex: Integer): TSkinClass;
begin
    if (iAIndex >= 0) and (iAIndex < oSkins.Count) then
        Result := oSkins[iAIndex]
    else
        Result := nil;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iSkinIndexOf
//** Parametri di ingresso: sAId: string
//** Parametri di uscita: Result: Integer
//** Scopo: Posizione di una skin dato il suo Id (case-insensitive), -1 se assente.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//***********************************************************************************************************
function iSkinIndexOf(const sAId: string): Integer;
var
    iSkin: Integer;
begin
    for iSkin := 0 to oSkins.Count - 1 do
        if SameText(oSkins[iSkin].sId, sAId) then
            Exit(iSkin);
    Result := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: oFindSkin
//** Parametri di ingresso: sAId: string
//** Parametri di uscita: Result: TSkinClass
//** Scopo: Cercare una skin per Id.
//** Data Ultima Modifica: 15/09/2026
//***********************************************************************************************************
//** Funzionamento: se non esiste restituisce la prima registrata (o nil).
//***********************************************************************************************************
//***********************************************************************************************************
function oFindSkin(const sAId: string): TSkinClass;
var
    iSkinIndex: Integer;
begin
    iSkinIndex := iSkinIndexOf(sAId);
    if iSkinIndex < 0 then
        iSkinIndex := 0;
    Result := oSkinByIndex(iSkinIndex);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: dSkinHue
//** Parametri di ingresso: oASkin: TSkinClass
//** Parametri di uscita: Result: Single
//** Scopo: Tonalita' (0..360 gradi, 0 = rosso, 240 = blu) del colore primario della skin.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: la formula classica da RGB a HSV, solo per la tonalita';
//** un grigio puro vale 0.
//***********************************************************************************************************
//***********************************************************************************************************
function dSkinHue(oASkin: TSkinClass): Single;
var
    rColor: TAlphaColorRec;
    dRed, dGreen, dBlue, dMax, dMin, dDelta: Single;
begin
    Result := 0;
    if oASkin = nil then
        Exit;
    rColor.Color := oASkin.rColors.iPrimary;
    dRed := rColor.R / 255;
    dGreen := rColor.G / 255;
    dBlue := rColor.B / 255;
    dMax := Max(dRed, Max(dGreen, dBlue));
    dMin := Min(dRed, Min(dGreen, dBlue));
    dDelta := dMax - dMin;
    if dDelta <= 0 then
        Exit;
    if dMax = dRed then
        Result := 60 * (dGreen - dBlue) / dDelta
    else if dMax = dGreen then
        Result := 60 * ((dBlue - dRed) / dDelta + 2)
    else
        Result := 60 * ((dRed - dGreen) / dDelta + 4);
    if Result < 0 then
        Result := Result + 360;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sContrastSkinId
//** Parametri di ingresso: sACurrentId: string; aAUsed: TArray<string> (anche in uscita)
//** Parametri di uscita: Result: string
//** Scopo: Scegliere la skin successiva per la modalita' di prova, all'opposto di quella attuale.
//** Data Ultima Modifica: 19/12/2026
//***********************************************************************************************************
//** Funzionamento: tra le skin non ancora usate nel giro (aAUsed) e diverse
//** dall'attuale sceglie quella con la tonalita' piu' lontana sul cerchio dei
//** colori (dSkinHue): dopo una skin sul blu ne viene una sul rosso o
//** sull'arancio, e viceversa. Quando le ha usate tutte ricomincia il giro.
//** La scelta viene aggiunta a aAUsed.
//***********************************************************************************************************
//***********************************************************************************************************
function sContrastSkinId(const sACurrentId: string; var aAUsed: TArray<string>): string;
var
    iSkin, iRound: Integer;
    oSkin: TSkinClass;
    dCurrentHue, dDistance, dBest: Single;
    bUsed: Boolean;
    sUsed: string;
begin
    Result := sACurrentId;
    if oSkins.Count < 2 then
        Exit;
    dCurrentHue := dSkinHue(oFindSkin(sACurrentId));
    for iRound := 0 to 1 do
    begin
        dBest := -1;
        for iSkin := 0 to oSkins.Count - 1 do
        begin
            oSkin := oSkins[iSkin];
            if SameText(oSkin.sId, sACurrentId) then
                Continue;
            bUsed := False;
            for sUsed in aAUsed do
                if SameText(sUsed, oSkin.sId) then
                    bUsed := True;
            if bUsed then
                Continue;
            dDistance := Abs(dSkinHue(oSkin) - dCurrentHue);
            if dDistance > 180 then
                dDistance := 360 - dDistance;
            if dDistance > dBest then
            begin
                dBest := dDistance;
                Result := oSkin.sId;
            end;
        end;
        if dBest >= 0 then
            Break;
        // giro finito: si ricomincia, escludendo solo la skin attuale
        aAUsed := [sACurrentId];
    end;
    aAUsed := aAUsed + [Result];
end;

initialization

finalization
    FreeAndNil(oGSkins);

end.
