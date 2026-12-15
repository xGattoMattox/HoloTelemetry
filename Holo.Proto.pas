//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Proto
//** Scopo: Lettura dei messaggi protobuf (formato binario) inviati dalla telemetria di Star Citizen.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: un messaggio protobuf e' una sequenza di campi; ogni campo
//** inizia con una chiave (varint) = numero del campo * 8 + tipo di codifica
//** (wire type):
//**   0 varint      interi, booleani ed enumerati (7 bit per byte, il bit alto
//**                 indica che segue un altro byte)
//**   1 fixed64     double, 8 byte little-endian
//**   2 length      stringhe, sotto-messaggi e liste "packed": lunghezza
//**                 (varint) seguita dai byte
//**   5 fixed32     float, 4 byte little-endian
//** TProtoReader legge i campi uno alla volta (bNextField) senza copiare i
//** dati: un sotto-messaggio e' un altro TProtoReader sulla stessa area di
//** memoria (rReadMessage). I campi che il chiamante non conosce si saltano
//** con SkipField, cosi' un campo aggiunto da CIG in una nuova versione del
//** gioco non disturba la lettura degli altri.
//** Un messaggio troncato o non valido solleva EProtoError.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Proto;

interface

uses
    System.SysUtils;

const
    /// tipi di codifica (wire type) dei campi protobuf
    PB_VARINT = 0;
    PB_FIXED64 = 1;
    PB_LENGTH = 2;
    PB_FIXED32 = 5;

type
    /// Errore di lettura: messaggio troncato o codifica non valida.
    EProtoError = class(Exception);

    /// Lettore di un messaggio protobuf su un'area di memoria che resta del
    /// chiamante (non viene copiata).
    TProtoReader = record
    private
        pFData: PByte;      // inizio del messaggio
        iFSize: Integer;    // lunghezza del messaggio (byte)
        iFPos: Integer;     // posizione di lettura
        iFWire: Integer;    // tipo di codifica dell'ultimo campo letto da bNextField
        procedure Need(iACount: Integer);
        function iReadLength: Integer;
    public
        /// Lettore sui iASize byte che iniziano in pAData.
        class function rCreate(pAData: PByte; iASize: Integer): TProtoReader; static;
        /// Legge la chiave del campo successivo; False alla fine del messaggio.
        function bNextField(out iAField: Integer): Boolean;
        function iReadVarint: UInt64;
        function iReadInt: Int64;
        function bReadBool: Boolean;
        function dReadFloat: Single;
        function dReadDouble: Double;
        function sReadString: string;
        /// Sotto-messaggio (campo di tipo length) come nuovo lettore.
        function rReadMessage: TProtoReader;
        /// Lista di float: "packed" (un campo length) oppure un singolo valore fixed32.
        function aReadFloats: TArray<Single>;
        /// Salta il valore del campo appena letto con bNextField.
        procedure SkipField;
        property iWire: Integer read iFWire;
    end;

implementation

const
    /// varint piu' lungo ammesso (10 byte = 64 bit)
    MAX_VARINT_BYTES = 10;

//** TProtoReader *******************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.rCreate
//** Parametri di ingresso: pAData: PByte; iASize: Integer
//** Parametri di uscita: Result: TProtoReader
//** Scopo: Creare un lettore posizionato all'inizio dei dati.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
class function TProtoReader.rCreate(pAData: PByte; iASize: Integer): TProtoReader;
begin
    Result.pFData := pAData;
    Result.iFSize := iASize;
    if Result.iFSize < 0 then
        Result.iFSize := 0;
    Result.iFPos := 0;
    Result.iFWire := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TProtoReader.Need
//** Parametri di ingresso: iACount: Integer
//** Parametri di uscita: nessuno
//** Scopo: Verificare che restino almeno iACount byte da leggere.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: solleva EProtoError se il messaggio finisce prima (o se
//** la lunghezza richiesta e' negativa, cioe' letta da dati non validi).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TProtoReader.Need(iACount: Integer);
begin
    if (iACount < 0) or (iACount > iFSize - iFPos) then
        raise EProtoError.Create('messaggio protobuf troncato');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.bNextField
//** Parametri di ingresso: nessuno
//** Parametri di uscita: iAField: Integer; Result: Boolean
//** Scopo: Leggere la chiave del campo successivo (numero del campo e tipo di codifica).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: restituisce False quando il messaggio e' finito; il tipo
//** di codifica resta in iWire e serve ai metodi di lettura e a SkipField.
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.bNextField(out iAField: Integer): Boolean;
var
    iKey: UInt64;
begin
    iAField := 0;
    if iFPos >= iFSize then
        Exit(False);
    iKey := iReadVarint;
    iAField := Integer(iKey shr 3);
    iFWire := Integer(iKey and 7);
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.iReadVarint
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: UInt64
//** Scopo: Leggere un intero codificato come varint.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: 7 bit per byte, dal meno significativo; il bit alto di
//** ogni byte vale 1 se segue un altro byte. Oltre 10 byte il dato non e'
//** valido.
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.iReadVarint: UInt64;
var
    iByte: Byte;
    iShift, iCount: Integer;
begin
    Result := 0;
    iShift := 0;
    iCount := 0;
    repeat
        Need(1);
        iByte := (pFData + iFPos)^;
        Inc(iFPos);
        Inc(iCount);
        if iCount > MAX_VARINT_BYTES then
            raise EProtoError.Create('varint non valido');
        Result := Result or (UInt64(iByte and $7F) shl iShift);
        Inc(iShift, 7);
    until (iByte and $80) = 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.iReadInt
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Int64
//** Scopo: Leggere un intero con segno (int32 / int64 / enumerato).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: i numeri negativi sono scritti in complemento a due su 64
//** bit, quindi basta reinterpretare il varint come Int64. Se il campo non e'
//** un varint (tipo cambiato in una nuova versione del gioco) lo salta e
//** restituisce 0.
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.iReadInt: Int64;
begin
    if iFWire <> PB_VARINT then
    begin
        SkipField;
        Exit(0);
    end;
    Result := Int64(iReadVarint);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.bReadBool
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Leggere un booleano (varint diverso da zero = True).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.bReadBool: Boolean;
begin
    Result := iReadInt <> 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.dReadFloat
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Single
//** Scopo: Leggere un float (fixed32, little-endian come la memoria di Windows).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: accetta anche un valore codificato come varint o double,
//** convertendolo, nel caso CIG cambi il tipo di un campo.
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.dReadFloat: Single;
begin
    case iFWire of
        PB_FIXED32:
            begin
                Need(4);
                Move((pFData + iFPos)^, Result, 4);
                Inc(iFPos, 4);
            end;
        PB_FIXED64:
            Result := dReadDouble;
        PB_VARINT:
            Result := Int64(iReadVarint);
    else
        SkipField;
        Result := 0;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.dReadDouble
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Double
//** Scopo: Leggere un double (fixed64, little-endian).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.dReadDouble: Double;
begin
    Need(8);
    Move((pFData + iFPos)^, Result, 8);
    Inc(iFPos, 8);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.iReadLength
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Integer
//** Scopo: Leggere la lunghezza di un campo di tipo length e controllare che i byte ci siano.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.iReadLength: Integer;
var
    iLength: UInt64;
begin
    iLength := iReadVarint;
    if iLength > UInt64(iFSize - iFPos) then
        raise EProtoError.Create('lunghezza di un campo protobuf non valida');
    Result := Integer(iLength);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.sReadString
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: string
//** Scopo: Leggere una stringa (UTF-8 nel messaggio).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.sReadString: string;
var
    iLength: Integer;
    sUtf8: UTF8String;
begin
    if iFWire <> PB_LENGTH then
    begin
        SkipField;
        Exit('');
    end;
    iLength := iReadLength;
    SetString(sUtf8, PAnsiChar(pFData + iFPos), iLength);
    Inc(iFPos, iLength);
    Result := string(sUtf8);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.rReadMessage
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TProtoReader
//** Scopo: Restituire un lettore sul sotto-messaggio del campo corrente.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: se il campo non e' di tipo length lo salta e restituisce
//** un lettore vuoto (nessun campo).
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.rReadMessage: TProtoReader;
var
    iLength: Integer;
begin
    if iFWire <> PB_LENGTH then
    begin
        SkipField;
        Exit(TProtoReader.rCreate(nil, 0));
    end;
    iLength := iReadLength;
    Result := TProtoReader.rCreate(pFData + iFPos, iLength);
    Inc(iFPos, iLength);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TProtoReader.aReadFloats
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: TArray<Single>
//** Scopo: Leggere un elemento di un campo "repeated float".
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: in proto3 le liste di numeri sono "packed": un solo campo
//** length con i float uno dopo l'altro (4 byte ciascuno). Un elenco non
//** packed arriva invece come tanti campi fixed32 con lo stesso numero: in quel
//** caso si restituisce un solo valore e il chiamante li accoda.
//***********************************************************************************************************
//***********************************************************************************************************
function TProtoReader.aReadFloats: TArray<Single>;
var
    iLength, iItem: Integer;
begin
    Result := nil;
    if iFWire = PB_FIXED32 then
    begin
        SetLength(Result, 1);
        Result[0] := dReadFloat;
        Exit;
    end;
    if iFWire <> PB_LENGTH then
    begin
        SkipField;
        Exit;
    end;
    iLength := iReadLength;
    SetLength(Result, iLength div 4);
    for iItem := 0 to High(Result) do
        Move((pFData + iFPos + iItem * 4)^, Result[iItem], 4);
    Inc(iFPos, iLength);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TProtoReader.SkipField
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Saltare il valore del campo corrente (campo sconosciuto o non usato).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: avanza in base al tipo di codifica; i "gruppi" (tipi 3 e
//** 4, deprecati e mai usati in proto3) non sono ammessi.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TProtoReader.SkipField;
var
    iLength: Integer;
begin
    case iFWire of
        PB_VARINT:
            iReadVarint;
        PB_FIXED64:
            begin
                Need(8);
                Inc(iFPos, 8);
            end;
        PB_LENGTH:
            begin
                iLength := iReadLength;
                Inc(iFPos, iLength);
            end;
        PB_FIXED32:
            begin
                Need(4);
                Inc(iFPos, 4);
            end;
    else
        raise EProtoError.CreateFmt('tipo di codifica protobuf non supportato (%d)', [iFWire]);
    end;
end;

end.
