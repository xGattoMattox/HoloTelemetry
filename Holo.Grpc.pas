//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome unit: Holo.Grpc
//** Scopo: Thread che si collega al server gRPC della telemetria di Star Citizen, riceve i
//**        pacchetti e invia i comandi.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: il gioco, con la telemetria attiva (vedi Holo.GameSetup),
//** apre un server gRPC su 127.0.0.1 (porta predefinita 2942) con il servizio
//** sc.game.telemetry.v1.GameTelemetryService. Il metodo TelemetryStream
//** riceve una richiesta vuota e risponde con un flusso continuo di messaggi
//** (circa 20 al secondo).
//** gRPC viaggia su HTTP/2 in chiaro ("h2c"): Delphi non ha un client gRPC,
//** quindi qui c'e' solo la parte di HTTP/2 che serve, scritta a mano sopra un
//** socket TCP (Winsock):
//**   1. prefazione della connessione "PRI * HTTP/2.0..." e frame SETTINGS
//**      (finestra di ricezione di 1 MB, niente push);
//**   2. frame HEADERS con la richiesta (POST /servizio/metodo, content-type
//**      application/grpc e, se impostata, la passphrase come
//**      "authorization: Bearer <passphrase>") codificata in HPACK solo con
//**      campi "letterali" (nessuna tabella dinamica da far mantenere al
//**      server);
//**   3. frame DATA con il messaggio gRPC vuoto (5 byte) e fine dello stream;
//**   4. ciclo di lettura dei frame: DATA contiene i messaggi gRPC (1 byte di
//**      compressione + 4 byte di lunghezza + messaggio protobuf), decodificati
//**      con Holo.Telemetry e pubblicati nel TTelemetryStore; SETTINGS e PING
//**      ricevono la conferma; WINDOW_UPDATE restituisce al server lo spazio
//**      dei dati gia' letti (controllo di flusso).
//** Le intestazioni di risposta (HEADERS) vengono decodificate (HPACK con
//** tabella dinamica e codifica Huffman) solo per leggere grpc-status e
//** grpc-message quando chiudono lo stream (flag END_STREAM): cosi' una
//** passphrase mancante o errata (UNAUTHENTICATED / PERMISSION_DENIED) si
//** distingue dagli altri rifiuti e diventa lo stato csAuthFailed.
//** Dalla PTU di dicembre 2026 il gioco chiede la passphrase: la genera da
//** solo e la mostra nelle opzioni ("Passphrase telemetria di gioco"), da
//** dove si copia nel Setup (pagina Telemetria).
//** Sicurezza: la passphrase viene inviata solo se la porta e' aperta da
//** StarCitizen.exe (sListenerExeName): a gioco chiuso un altro programma
//** potrebbe mettersi in ascolto sulla stessa porta per farsela mandare.
//** I blocchi di intestazioni della risposta oltre MAX_HEADER_BLOCK byte
//** vengono rifiutati senza decodificarli.
//** Comandi (dalla PTU 5.0.205): il servizio ha anche TriggerGameAction, che
//** esegue un'azione del gioco per nome (solo quelle ammesse dal gioco e con
//** server.game.telemetry.trigger.actions.enabled = 1 in user.cfg). I comandi
//** chiesti dall'interfaccia (TTelemetryStore.iRequestAction) partono sulla
//** stessa connessione, ognuno su un nuovo stream (3, 5, 7...): HEADERS con
//** il percorso del metodo e DATA con TriggerGameActionRequest (action_name e
//** hold_ms). La risposta (TriggerGameActionResponse: status e message) e il
//** grpc-status finale diventano l'esito pubblicato nel deposito. Le
//** intestazioni di ogni stream vengono decodificate in ordine, perche' la
//** tabella dinamica HPACK e' unica per la connessione. Se la connessione
//** cade, i comandi senza risposta ricevono l'esito asNoResponse.
//** Se il gioco non risponde, chiude lo stream o la connessione, il thread
//** aspetta RETRY_DELAY_MS e riprova, finche' non viene terminato.
//** Il server ascolta solo sull'indirizzo locale: questa unit si collega solo
//** a 127.0.0.1.
//***********************************************************************************************************
//***********************************************************************************************************
unit Holo.Grpc;

interface

uses
    System.SysUtils, System.Classes,
    Holo.Telemetry;

type
    /// Errore della connessione HTTP/2 / gRPC (chiude la sessione e fa riprovare).
    EGrpcError = class(Exception);
    /// Il gioco ha rifiutato la passphrase (mancante o errata).
    EGrpcAuthError = class(EGrpcError);

    /// Comando inviato al gioco in attesa della risposta (uno stream HTTP/2).
    TActionCall = record
        iStream: Cardinal;      // numero dello stream
        iId: Integer;           // numero della richiesta nel deposito
        aData: TBytes;          // dati gRPC ricevuti (la risposta e' piccola)
        iGrpcStatus: Integer;   // grpc-status ricevuto (-1 = non ancora)
        sGrpcMessage: string;   // grpc-message ricevuto
    end;

    /// Thread di ricezione della telemetria e di invio dei comandi.
    TTelemetryClient = class(TThread)
    private
        oFStore: TTelemetryStore;
        iFPort: Integer;
        sFPassphrase: AnsiString;   // passphrase da inviare ('' = nessuna intestazione authorization)
        hFSocket: NativeUInt;
        aFMessage: TBytes;          // dati gRPC ricevuti e non ancora decodificati
        iFMessageLen: Integer;      // byte validi in aFMessage
        iFStreamUnacked: Integer;   // byte ricevuti sullo stream non ancora restituiti con WINDOW_UPDATE
        iFConnUnacked: Integer;     // idem per la connessione
        iFBadMessages: Integer;     // messaggi scartati perche' non decodificabili
        aFTableNames: TArray<string>;   // tabella dinamica HPACK del server (nomi, la voce piu' nuova prima)
        aFTableValues: TArray<string>;  // valori corrispondenti
        iFTableSize: Integer;           // dimensione della tabella secondo HPACK (nome + valore + 32)
        iFTableMax: Integer;            // dimensione massima della tabella
        aFCalls: TArray<TActionCall>;   // comandi inviati in attesa della risposta
        iFNextStream: Cardinal;         // numero del prossimo stream per un comando
        bFSessionReady: Boolean;        // chiamata della telemetria avviata: si possono inviare comandi
        function bConnect: Boolean;
        procedure CloseConnection;
        procedure SendBytes(const aABytes: TBytes);
        procedure SendFrame(iAType, iAFlags: Byte; iAStream: Cardinal; const aAPayload: TBytes);
        procedure SendWindowUpdate(iAStream: Cardinal; iAIncrement: Integer);
        procedure StartCall;
        function bReadExact(var aABuffer: TBytes; iACount: Integer): Boolean;
        procedure HandleData(iAFlags: Byte; const aAPayload: TBytes);
        procedure ResetHpack;
        procedure AddTableEntry(const sAName, sAValue: string);
        function sFieldName(iAIndex: Integer): string;
        procedure DecodeHeaders(const aABlock: TBytes; var iAStatus: Integer; var sAMessage: string);
        procedure CheckCallHeaders(iAFlags: Byte; const aAPayload: TBytes);
        procedure CheckServerProcess;
        procedure ProcessMessages;
        procedure SendPendingActions;
        function iFindCall(iAStream: Cardinal): Integer;
        procedure HandleActionFrame(iAType, iAFlags: Byte; iAStream: Cardinal; const aAPayload: TBytes);
        procedure FinishAction(iAIndex: Integer);
        procedure FailPendingActions;
        procedure RunSession;
        procedure WaitBeforeRetry;
    protected
        procedure Execute; override;
    public
        /// Crea il thread (gia' avviato) che si collega a 127.0.0.1:iAPort con la passphrase
        /// sAPassphrase ('' = nessuna) e scrive in oAStore.
        constructor Create(oAStore: TTelemetryStore; iAPort: Integer; const sAPassphrase: string);
    end;

/// Passphrase ripulita come la accetta il gioco: solo caratteri ASCII stampabili, al massimo
/// MAX_PASSPHRASE caratteri, senza spazi all'inizio e alla fine.
function sCleanPassphrase(const sAText: string): string;

const
    /// lunghezza massima della passphrase (server.game.telemetry.passphrase)
    MAX_PASSPHRASE = 128;

implementation

uses
    System.Math, Winapi.Windows, Winapi.TlHelp32, Holo.Proto;

const
    WS2_DLL = 'ws2_32.dll';

    AF_INET = 2;
    SOCK_STREAM = 1;
    IPPROTO_TCP = 6;
    TCP_NODELAY = 1;
    INVALID_SOCKET_HANDLE = NativeUInt(not NativeUInt(0));
    SOCKET_ERROR_RESULT = -1;
    LOOPBACK_ADDR = $0100007F;      // 127.0.0.1 in ordine di rete (byte 7F 00 00 01)

    /// tipi di frame HTTP/2 (RFC 9113)
    FT_DATA = $0;
    FT_HEADERS = $1;
    FT_RST_STREAM = $3;
    FT_SETTINGS = $4;
    FT_PING = $6;
    FT_GOAWAY = $7;
    FT_WINDOW_UPDATE = $8;
    /// flag dei frame
    FLAG_END_STREAM = $1;
    FLAG_ACK = $1;
    FLAG_END_HEADERS = $4;
    FLAG_PADDED = $8;
    FLAG_PRIORITY = $20;
    /// impostazioni (frame SETTINGS)
    SETTINGS_ENABLE_PUSH = $2;
    SETTINGS_INITIAL_WINDOW_SIZE = $4;

    /// stream della chiamata (il primo stream aperto dal client ha numero 1)
    CALL_STREAM = 1;
    /// finestra di ricezione (byte che il server puo' inviare prima di un WINDOW_UPDATE)
    RECEIVE_WINDOW = 1048576;
    /// finestra iniziale della connessione prevista da HTTP/2
    DEFAULT_WINDOW = 65535;
    /// soglia oltre la quale si restituisce al server lo spazio dei dati letti
    WINDOW_REFILL = 262144;
    /// frame e messaggi piu' grandi di cosi' vengono considerati un errore
    MAX_FRAME_SIZE = 16777215;
    MAX_MESSAGE_SIZE = 16777216;
    /// attesa massima di select (ms) prima di controllare se il thread deve terminare
    POLL_MS = 250;
    /// pausa tra un tentativo di connessione e il successivo
    RETRY_DELAY_MS = 2000;

    /// dimensione predefinita della tabella dinamica HPACK
    HPACK_TABLE_SIZE = 4096;
    /// blocco di intestazioni della risposta piu' grande di cosi' = errore (di solito sono poche decine
    /// di byte)
    MAX_HEADER_BLOCK = 16384;
    /// processo che deve aprire la porta della telemetria perche' gli si invii la passphrase
    GAME_PROCESS = 'StarCitizen.exe';
    /// GetExtendedTcpTable: tabella delle porte in ascolto con il processo proprietario
    TCP_TABLE_OWNER_PID_LISTENER = 3;
    /// codici di stato gRPC che indicano una passphrase mancante o errata
    GRPC_PERMISSION_DENIED = 7;
    GRPC_UNAUTHENTICATED = 16;

    /// nomi della tabella statica HPACK (RFC 7541, appendice A), indici 1..61
    HPACK_STATIC_NAMES: array[1..61] of string = (
        ':authority', ':method', ':method', ':path',
        ':path', ':scheme', ':scheme', ':status',
        ':status', ':status', ':status', ':status',
        ':status', ':status', 'accept-charset', 'accept-encoding',
        'accept-language', 'accept-ranges', 'accept', 'access-control-allow-origin',
        'age', 'allow', 'authorization', 'cache-control',
        'content-disposition', 'content-encoding', 'content-language', 'content-length',
        'content-location', 'content-range', 'content-type', 'cookie',
        'date', 'etag', 'expect', 'expires',
        'from', 'host', 'if-match', 'if-modified-since',
        'if-none-match', 'if-range', 'if-unmodified-since', 'last-modified',
        'link', 'location', 'max-forwards', 'proxy-authenticate',
        'proxy-authorization', 'range', 'referer', 'refresh',
        'retry-after', 'server', 'set-cookie', 'strict-transport-security',
        'transfer-encoding', 'user-agent', 'vary', 'via',
        'www-authenticate');

    /// codice Huffman HPACK di ogni byte (RFC 7541, appendice B) e sua lunghezza in bit
    HUFFMAN_CODES: array[0..255] of Cardinal = (
        $00001FF8, $007FFFD8, $0FFFFFE2, $0FFFFFE3, $0FFFFFE4, $0FFFFFE5, $0FFFFFE6, $0FFFFFE7,
        $0FFFFFE8, $00FFFFEA, $3FFFFFFC, $0FFFFFE9, $0FFFFFEA, $3FFFFFFD, $0FFFFFEB, $0FFFFFEC,
        $0FFFFFED, $0FFFFFEE, $0FFFFFEF, $0FFFFFF0, $0FFFFFF1, $0FFFFFF2, $3FFFFFFE, $0FFFFFF3,
        $0FFFFFF4, $0FFFFFF5, $0FFFFFF6, $0FFFFFF7, $0FFFFFF8, $0FFFFFF9, $0FFFFFFA, $0FFFFFFB,
        $00000014, $000003F8, $000003F9, $00000FFA, $00001FF9, $00000015, $000000F8, $000007FA,
        $000003FA, $000003FB, $000000F9, $000007FB, $000000FA, $00000016, $00000017, $00000018,
        $00000000, $00000001, $00000002, $00000019, $0000001A, $0000001B, $0000001C, $0000001D,
        $0000001E, $0000001F, $0000005C, $000000FB, $00007FFC, $00000020, $00000FFB, $000003FC,
        $00001FFA, $00000021, $0000005D, $0000005E, $0000005F, $00000060, $00000061, $00000062,
        $00000063, $00000064, $00000065, $00000066, $00000067, $00000068, $00000069, $0000006A,
        $0000006B, $0000006C, $0000006D, $0000006E, $0000006F, $00000070, $00000071, $00000072,
        $000000FC, $00000073, $000000FD, $00001FFB, $0007FFF0, $00001FFC, $00003FFC, $00000022,
        $00007FFD, $00000003, $00000023, $00000004, $00000024, $00000005, $00000025, $00000026,
        $00000027, $00000006, $00000074, $00000075, $00000028, $00000029, $0000002A, $00000007,
        $0000002B, $00000076, $0000002C, $00000008, $00000009, $0000002D, $00000077, $00000078,
        $00000079, $0000007A, $0000007B, $00007FFE, $000007FC, $00003FFD, $00001FFD, $0FFFFFFC,
        $000FFFE6, $003FFFD2, $000FFFE7, $000FFFE8, $003FFFD3, $003FFFD4, $003FFFD5, $007FFFD9,
        $003FFFD6, $007FFFDA, $007FFFDB, $007FFFDC, $007FFFDD, $007FFFDE, $00FFFFEB, $007FFFDF,
        $00FFFFEC, $00FFFFED, $003FFFD7, $007FFFE0, $00FFFFEE, $007FFFE1, $007FFFE2, $007FFFE3,
        $007FFFE4, $001FFFDC, $003FFFD8, $007FFFE5, $003FFFD9, $007FFFE6, $007FFFE7, $00FFFFEF,
        $003FFFDA, $001FFFDD, $000FFFE9, $003FFFDB, $003FFFDC, $007FFFE8, $007FFFE9, $001FFFDE,
        $007FFFEA, $003FFFDD, $003FFFDE, $00FFFFF0, $001FFFDF, $003FFFDF, $007FFFEB, $007FFFEC,
        $001FFFE0, $001FFFE1, $003FFFE0, $001FFFE2, $007FFFED, $003FFFE1, $007FFFEE, $007FFFEF,
        $000FFFEA, $003FFFE2, $003FFFE3, $003FFFE4, $007FFFF0, $003FFFE5, $003FFFE6, $007FFFF1,
        $03FFFFE0, $03FFFFE1, $000FFFEB, $0007FFF1, $003FFFE7, $007FFFF2, $003FFFE8, $01FFFFEC,
        $03FFFFE2, $03FFFFE3, $03FFFFE4, $07FFFFDE, $07FFFFDF, $03FFFFE5, $00FFFFF1, $01FFFFED,
        $0007FFF2, $001FFFE3, $03FFFFE6, $07FFFFE0, $07FFFFE1, $03FFFFE7, $07FFFFE2, $00FFFFF2,
        $001FFFE4, $001FFFE5, $03FFFFE8, $03FFFFE9, $0FFFFFFD, $07FFFFE3, $07FFFFE4, $07FFFFE5,
        $000FFFEC, $00FFFFF3, $000FFFED, $001FFFE6, $003FFFE9, $001FFFE7, $001FFFE8, $007FFFF3,
        $003FFFEA, $003FFFEB, $01FFFFEE, $01FFFFEF, $00FFFFF4, $00FFFFF5, $03FFFFEA, $007FFFF4,
        $03FFFFEB, $07FFFFE6, $03FFFFEC, $03FFFFED, $07FFFFE7, $07FFFFE8, $07FFFFE9, $07FFFFEA,
        $07FFFFEB, $0FFFFFFE, $07FFFFEC, $07FFFFED, $07FFFFEE, $07FFFFEF, $07FFFFF0, $03FFFFEE);
    HUFFMAN_LENGTHS: array[0..255] of Byte = (
        13, 23, 28, 28, 28, 28, 28, 28, 28, 24, 30, 28, 28, 30, 28, 28, 28, 28, 28, 28,
        28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 28, 6, 10, 10, 12, 13, 6, 8, 11,
        10, 10, 8, 11, 8, 6, 6, 6, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 8,
        15, 6, 12, 10, 13, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7,
        7, 7, 7, 7, 7, 7, 7, 7, 8, 7, 8, 13, 19, 13, 14, 6, 15, 5, 6, 5,
        6, 5, 6, 6, 6, 5, 7, 7, 6, 6, 6, 5, 6, 7, 6, 5, 5, 6, 7, 7,
        7, 7, 7, 15, 11, 14, 13, 28, 20, 22, 20, 20, 22, 22, 22, 23, 22, 23, 23, 23,
        23, 23, 24, 23, 24, 24, 22, 23, 24, 23, 23, 23, 23, 21, 22, 23, 22, 23, 23, 24,
        22, 21, 20, 22, 22, 23, 23, 21, 23, 22, 22, 24, 21, 22, 23, 23, 21, 21, 22, 21,
        23, 22, 23, 23, 20, 22, 22, 22, 23, 22, 22, 23, 26, 26, 20, 19, 22, 23, 22, 25,
        26, 26, 26, 27, 27, 26, 24, 25, 19, 21, 26, 27, 27, 26, 27, 24, 21, 21, 26, 26,
        28, 27, 27, 27, 20, 24, 20, 21, 22, 21, 21, 23, 22, 22, 25, 25, 24, 24, 26, 23,
        26, 27, 26, 26, 27, 27, 27, 27, 27, 28, 27, 27, 27, 27, 27, 26);

    CLIENT_PREFACE: AnsiString = 'PRI * HTTP/2.0'#13#10#13#10'SM'#13#10#13#10;
    GRPC_PATH: AnsiString = '/sc.game.telemetry.v1.GameTelemetryService/TelemetryStream';
    TRIGGER_PATH: AnsiString = '/sc.game.telemetry.v1.GameTelemetryService/TriggerGameAction';
    /// codice gRPC di un metodo che il server non ha (versione del gioco senza comandi)
    GRPC_UNIMPLEMENTED = 12;
    /// comandi in attesa di risposta sulla connessione al massimo
    MAX_ACTION_CALLS = 8;
    /// lunghezza massima del nome di un'azione e della risposta di un comando
    MAX_ACTION_NAME = 96;
    MAX_ACTION_RESPONSE = 4096;

type
    /// Strutture di Winsock (nomi dei campi come in winsock2.h).
    TWsSockAddrIn = record
        sin_family: Word;
        sin_port: Word;
        sin_addr: Cardinal;
        sin_zero: array[0..7] of Byte;
    end;

    TWsFdSet = record
        fd_count: Cardinal;
        fd_array: array[0..63] of NativeUInt;
    end;

    TWsTimeVal = record
        tv_sec: Integer;
        tv_usec: Integer;
    end;

//** funzioni di ws2_32.dll: caricate al primo uso (delayed), dopo Holo.SafeDll
function WS_WSAStartup(wVersionRequired: Word; lpWSAData: Pointer): Integer; stdcall;
    external WS2_DLL name 'WSAStartup' delayed;
function WS_WSACleanup: Integer; stdcall; external WS2_DLL name 'WSACleanup' delayed;
function WS_WSAGetLastError: Integer; stdcall; external WS2_DLL name 'WSAGetLastError' delayed;
function WS_socket(af, stype, protocol: Integer): NativeUInt; stdcall; external WS2_DLL name 'socket' delayed;
function WS_connect(s: NativeUInt; addr: Pointer; namelen: Integer): Integer; stdcall;
    external WS2_DLL name 'connect' delayed;
function WS_send(s: NativeUInt; buf: Pointer; len, flags: Integer): Integer; stdcall;
    external WS2_DLL name 'send' delayed;
function WS_recv(s: NativeUInt; buf: Pointer; len, flags: Integer): Integer; stdcall;
    external WS2_DLL name 'recv' delayed;
function WS_select(nfds: Integer; readfds, writefds, exceptfds: Pointer; timeout: Pointer): Integer; stdcall;
    external WS2_DLL name 'select' delayed;
function WS_setsockopt(s: NativeUInt; level, optname: Integer; optval: Pointer; optlen: Integer): Integer;
    stdcall; external WS2_DLL name 'setsockopt' delayed;
function WS_closesocket(s: NativeUInt): Integer; stdcall; external WS2_DLL name 'closesocket' delayed;
function WS_htons(hostshort: Word): Word; stdcall; external WS2_DLL name 'htons' delayed;
//** iphlpapi.dll: elenco delle porte TCP con il processo che le usa
function HoloGetExtendedTcpTable(pATable: Pointer; var iASize: DWORD; bAOrder: BOOL; iAFamily: ULONG;
    iAClass: Integer; iAReserved: ULONG): DWORD; stdcall;
    external 'iphlpapi.dll' name 'GetExtendedTcpTable' delayed;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: AppendBytes
//** Parametri di ingresso: aABytes: TBytes; aAData: array of Byte
//** Parametri di uscita: aABytes: TBytes
//** Scopo: Aggiungere dei byte in fondo a un buffer.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure AppendBytes(var aABytes: TBytes; const aAData: array of Byte);
var
    iOldLength: Integer;
begin
    if Length(aAData) = 0 then
        Exit;
    iOldLength := Length(aABytes);
    SetLength(aABytes, iOldLength + Length(aAData));
    Move(aAData[0], aABytes[iOldLength], Length(aAData));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: AppendHpackString
//** Parametri di ingresso: aABytes: TBytes; sAText: AnsiString
//** Parametri di uscita: aABytes: TBytes
//** Scopo: Aggiungere una stringa HPACK (lunghezza + testo, senza compressione Huffman).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: la lunghezza e' un intero HPACK con prefisso di 7 bit (il
//** bit alto = 0 indica il testo non compresso): fino a 126 un solo byte,
//** oltre 127 seguito dal resto in gruppi di 7 bit.
//***********************************************************************************************************
//***********************************************************************************************************
procedure AppendHpackString(var aABytes: TBytes; const sAText: AnsiString);
var
    iLength: Integer;
    aText: TBytes;
begin
    iLength := Length(sAText);
    if iLength < 127 then
        AppendBytes(aABytes, [Byte(iLength)])
    else
    begin
        AppendBytes(aABytes, [127]);
        Dec(iLength, 127);
        while iLength >= 128 do
        begin
            AppendBytes(aABytes, [Byte((iLength and $7F) or $80)]);
            iLength := iLength shr 7;
        end;
        AppendBytes(aABytes, [Byte(iLength)]);
    end;
    if Length(sAText) > 0 then
    begin
        SetLength(aText, Length(sAText));
        Move(sAText[1], aText[0], Length(sAText));
        AppendBytes(aABytes, aText);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sCleanPassphrase
//** Parametri di ingresso: sAText: string
//** Parametri di uscita: Result: string
//** Scopo: Ripulire la passphrase come la accetta il gioco (ASCII stampabile, al massimo 128 caratteri).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: il gioco accetta solo caratteri da spazio a tilde (niente
//** tabulazioni ne' lettere accentate) e al massimo MAX_PASSPHRASE
//** caratteri; gli altri vengono tolti, poi gli spazi ai bordi (copiando
//** dalle opzioni del gioco a volte se ne aggiunge uno).
//***********************************************************************************************************
//***********************************************************************************************************
function sCleanPassphrase(const sAText: string): string;
var
    cChar: Char;
begin
    Result := '';
    for cChar in sAText do
        if (cChar >= ' ') and (cChar <= '~') then
            Result := Result + cChar;
    Result := Copy(Trim(Result), 1, MAX_PASSPHRASE);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: iHpackInteger
//** Parametri di ingresso: aABlock: TBytes; iAPos: Integer; iAPrefix: Integer
//** Parametri di uscita: iAPos: Integer; Result: Integer
//** Scopo: Leggere un intero HPACK con prefisso di iAPrefix bit (RFC 7541, 5.1).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: il valore sta nei bit bassi del primo byte; se sono tutti
//** a 1 continua nei byte seguenti, 7 bit alla volta, finche' il bit alto e'
//** a 1. Un blocco troncato o un numero esagerato sollevano EGrpcError.
//***********************************************************************************************************
//***********************************************************************************************************
function iHpackInteger(const aABlock: TBytes; var iAPos: Integer; iAPrefix: Integer): Integer;
var
    iMask, iShift: Integer;
    iByte: Byte;
begin
    if iAPos >= Length(aABlock) then
        raise EGrpcError.Create('intestazioni troncate');
    iMask := (1 shl iAPrefix) - 1;
    Result := aABlock[iAPos] and iMask;
    Inc(iAPos);
    if Result < iMask then
        Exit;
    iShift := 0;
    repeat
        if (iAPos >= Length(aABlock)) or (iShift > 21) then
            raise EGrpcError.Create('intestazioni non valide');
        iByte := aABlock[iAPos];
        Inc(iAPos);
        Inc(Result, (iByte and $7F) shl iShift);
        Inc(iShift, 7);
    until (iByte and $80) = 0;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sHuffmanDecode
//** Parametri di ingresso: aABlock: TBytes; iAStart, iACount: Integer
//** Parametri di uscita: Result: string
//** Scopo: Decodificare una stringa HPACK compressa con il codice Huffman (RFC 7541, 5.2).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: legge un bit alla volta e, a ogni bit, cerca un simbolo
//** con lo stesso codice e la stessa lunghezza (HUFFMAN_CODES e
//** HUFFMAN_LENGTHS). Le intestazioni sono poche e corte, quindi la ricerca
//** lineare basta. I bit avanzati alla fine (al massimo 7, tutti a 1) sono
//** riempimento e vengono ignorati; un codice piu' lungo di 30 bit e' un
//** errore.
//***********************************************************************************************************
//***********************************************************************************************************
function sHuffmanDecode(const aABlock: TBytes; iAStart, iACount: Integer): string;
var
    iCode: Cardinal;
    iLength, iByte, iBit, iSymbol: Integer;
begin
    Result := '';
    iCode := 0;
    iLength := 0;
    for iByte := iAStart to iAStart + iACount - 1 do
        for iBit := 7 downto 0 do
        begin
            iCode := (iCode shl 1) or ((aABlock[iByte] shr iBit) and 1);
            Inc(iLength);
            for iSymbol := 0 to 255 do
                if (HUFFMAN_LENGTHS[iSymbol] = iLength) and (HUFFMAN_CODES[iSymbol] = iCode) then
                begin
                    Result := Result + Char(iSymbol);
                    iCode := 0;
                    iLength := 0;
                    Break;
                end;
            if iLength > 30 then
                raise EGrpcError.Create('codice Huffman non valido');
        end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sHpackString
//** Parametri di ingresso: aABlock: TBytes; iAPos: Integer
//** Parametri di uscita: iAPos: Integer; Result: string
//** Scopo: Leggere una stringa HPACK (lunghezza + testo, eventualmente compresso con Huffman).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function sHpackString(const aABlock: TBytes; var iAPos: Integer): string;
var
    bHuffman: Boolean;
    iLength, iIndex: Integer;
begin
    if iAPos >= Length(aABlock) then
        raise EGrpcError.Create('intestazioni troncate');
    bHuffman := (aABlock[iAPos] and $80) <> 0;
    iLength := iHpackInteger(aABlock, iAPos, 7);
    if iAPos + iLength > Length(aABlock) then
        raise EGrpcError.Create('intestazioni troncate');
    if bHuffman then
        Result := sHuffmanDecode(aABlock, iAPos, iLength)
    else
    begin
        SetLength(Result, iLength);
        for iIndex := 0 to iLength - 1 do
            Result[iIndex + 1] := Char(aABlock[iAPos + iIndex]);
    end;
    Inc(iAPos, iLength);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sProcessExeName
//** Parametri di ingresso: iAPid: DWORD
//** Parametri di uscita: Result: string
//** Scopo: Nome dell'eseguibile del processo iAPid ('' se non c'e').
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: scorre l'elenco dei processi (Toolhelp32), senza aprire
//** il processo: funziona anche con quelli protetti (anti-cheat).
//***********************************************************************************************************
//***********************************************************************************************************
function sProcessExeName(iAPid: DWORD): string;
var
    hSnapshot: THandle;
    rEntry: TProcessEntry32;
begin
    Result := '';
    hSnapshot := CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if hSnapshot = INVALID_HANDLE_VALUE then
        Exit;
    try
        rEntry.dwSize := SizeOf(rEntry);
        if Process32First(hSnapshot, rEntry) then
            repeat
                if rEntry.th32ProcessID = iAPid then
                    Exit(string(rEntry.szExeFile));
            until not Process32Next(hSnapshot, rEntry);
    finally
        CloseHandle(hSnapshot);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: sListenerExeName
//** Parametri di ingresso: iAPort: Integer
//** Parametri di uscita: Result: string
//** Scopo: Nome dell'eseguibile in ascolto sulla porta TCP iAPort di 127.0.0.1 ('' se nessuno).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: GetExtendedTcpTable (IPv4, solo porte in ascolto) da'
//** per ogni porta l'indirizzo, la porta (in ordine di rete nei 16 bit
//** bassi) e il PID del processo; vale la riga su 127.0.0.1 o su 0.0.0.0
//** (tutte le schede). La tabella si chiede due volte se la prima volta il
//** buffer e' troppo piccolo (le porte possono cambiare nel frattempo).
//***********************************************************************************************************
//***********************************************************************************************************
function sListenerExeName(iAPort: Integer): string;
type
    TTcpRowOwnerPid = record
        iState, iLocalAddr, iLocalPort, iRemoteAddr, iRemotePort, iOwningPid: DWORD;
    end;
var
    aTable: TBytes;
    iSize, iResult, iCount: DWORD;
    iRow: Integer;
    pRow: ^TTcpRowOwnerPid;
    iRowPort: Integer;
    iAttempt: Integer;
begin
    Result := '';
    iSize := 0;
    iResult := ERROR_INSUFFICIENT_BUFFER;
    for iAttempt := 1 to 3 do
    begin
        iResult := HoloGetExtendedTcpTable(nil, iSize, False, AF_INET, TCP_TABLE_OWNER_PID_LISTENER, 0);
        if iResult <> ERROR_INSUFFICIENT_BUFFER then
            Exit;
        SetLength(aTable, iSize);
        iResult := HoloGetExtendedTcpTable(@aTable[0], iSize, False, AF_INET, TCP_TABLE_OWNER_PID_LISTENER, 0);
        if iResult <> ERROR_INSUFFICIENT_BUFFER then
            Break;
    end;
    if (iResult <> NO_ERROR) or (Length(aTable) < SizeOf(DWORD)) then
        Exit;
    Move(aTable[0], iCount, SizeOf(DWORD));
    if Int64(iCount) * SizeOf(TTcpRowOwnerPid) + SizeOf(DWORD) > Length(aTable) then
        Exit;
    for iRow := 0 to Integer(iCount) - 1 do
    begin
        pRow := @aTable[SizeOf(DWORD) + iRow * SizeOf(TTcpRowOwnerPid)];
        iRowPort := ((pRow^.iLocalPort and $FF) shl 8) or ((pRow^.iLocalPort shr 8) and $FF);
        if (iRowPort = iAPort) and ((pRow^.iLocalAddr = LOOPBACK_ADDR) or (pRow^.iLocalAddr = 0)) then
            Exit(sProcessExeName(pRow^.iOwningPid));
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: aRequestHeaders
//** Parametri di ingresso: iAPort: Integer; sAPassphrase, sAPath: AnsiString
//** Parametri di uscita: Result: TBytes
//** Scopo: Costruire il blocco di intestazioni HPACK della richiesta gRPC al metodo sAPath.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: usa solo rappresentazioni che non toccano la tabella
//** dinamica del server:
//**   $83 / $86        campi completi della tabella statica (:method POST,
//**                    :scheme http);
//**   $04 / $01 + val  "letterale senza indicizzazione" con il nome preso
//**                    dalla tabella statica (:path, :authority);
//**   $00 + nome + val letterale senza indicizzazione con nome nuovo
//**                    (content-type, te);
//**   $1F $08 + val    "letterale mai indicizzato" (dato riservato) con il
//**                    nome authorization (indice 23 della tabella statica:
//**                    15 nel primo byte + 8 nel secondo), valore
//**                    "Bearer <passphrase>"; solo se la passphrase c'e'.
//***********************************************************************************************************
//***********************************************************************************************************
function aRequestHeaders(iAPort: Integer; const sAPassphrase, sAPath: AnsiString): TBytes;
begin
    Result := nil;
    AppendBytes(Result, [$83, $86]);
    AppendBytes(Result, [$04]);
    AppendHpackString(Result, sAPath);
    AppendBytes(Result, [$01]);
    AppendHpackString(Result, AnsiString('127.0.0.1:' + IntToStr(iAPort)));
    AppendBytes(Result, [$00]);
    AppendHpackString(Result, 'content-type');
    AppendHpackString(Result, 'application/grpc');
    AppendBytes(Result, [$00]);
    AppendHpackString(Result, 'te');
    AppendHpackString(Result, 'trailers');
    if sAPassphrase <> '' then
    begin
        AppendBytes(Result, [$1F, $08]);
        AppendHpackString(Result, 'Bearer ' + sAPassphrase);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: AppendVarint
//** Parametri di ingresso: aABytes: TBytes; iAValue: UInt64
//** Parametri di uscita: aABytes: TBytes
//** Scopo: Aggiungere in fondo a aABytes un intero protobuf (varint).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure AppendVarint(var aABytes: TBytes; iAValue: UInt64);
begin
    while iAValue >= $80 do
    begin
        AppendBytes(aABytes, [Byte(iAValue and $7F) or $80]);
        iAValue := iAValue shr 7;
    end;
    AppendBytes(aABytes, [Byte(iAValue)]);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: aTriggerMessage
//** Parametri di ingresso: sAName: string; iAHoldMs: Cardinal
//** Parametri di uscita: Result: TBytes
//** Scopo: Costruire il messaggio gRPC TriggerGameActionRequest (5 byte di intestazione + protobuf).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: campo 1 action_name (stringa UTF-8), campo 2 hold_ms
//** (varint, solo se diverso da 0). L'intestazione gRPC e' 1 byte di
//** compressione (0) e la lunghezza del messaggio su 4 byte (big-endian).
//***********************************************************************************************************
//***********************************************************************************************************
function aTriggerMessage(const sAName: string; iAHoldMs: Cardinal): TBytes;
var
    aBody, aName: TBytes;
begin
    aName := TEncoding.UTF8.GetBytes(sAName);
    aBody := nil;
    AppendBytes(aBody, [$0A]);
    AppendVarint(aBody, Length(aName));
    AppendBytes(aBody, aName);
    if iAHoldMs > 0 then
    begin
        AppendBytes(aBody, [$10]);
        AppendVarint(aBody, iAHoldMs);
    end;
    Result := TBytes.Create(0, Byte(Length(aBody) shr 24), Byte(Length(aBody) shr 16),
        Byte(Length(aBody) shr 8), Byte(Length(aBody)));
    AppendBytes(Result, aBody);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: bValidActionName
//** Parametri di ingresso: sAName: string
//** Parametri di uscita: Result: Boolean
//** Scopo: True se sAName ha la forma di un nome di azione del gioco (lettere minuscole, cifre, _).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function bValidActionName(const sAName: string): Boolean;
var
    cChar: Char;
begin
    Result := (sAName <> '') and (Length(sAName) <= MAX_ACTION_NAME);
    if not Result then
        Exit;
    for cChar in sAName do
        if not CharInSet(cChar, ['a'..'z', '0'..'9', '_']) then
            Exit(False);
end;

//** TTelemetryClient ***************************************************************************************

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.Create
//** Parametri di ingresso: oAStore: TTelemetryStore; iAPort: Integer; sAPassphrase: string
//** Parametri di uscita: nuova istanza della classe
//** Scopo: Creare e avviare il thread di ricezione.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: i campi sono impostati prima di inherited Create, perche'
//** il thread parte subito. Il thread non libera se stesso (FreeOnTerminate
//** resta False): lo ferma e lo libera la finestra principale, prima del
//** deposito in cui scrive. La passphrase viene ripulita (sCleanPassphrase)
//** prima di finire nelle intestazioni.
//***********************************************************************************************************
//***********************************************************************************************************
constructor TTelemetryClient.Create(oAStore: TTelemetryStore; iAPort: Integer; const sAPassphrase: string);
begin
    oFStore := oAStore;
    iFPort := EnsureRange(iAPort, 1024, 65535);
    sFPassphrase := AnsiString(sCleanPassphrase(sAPassphrase));
    iFTableMax := HPACK_TABLE_SIZE;
    hFSocket := INVALID_SOCKET_HANDLE;
    inherited Create(False);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.Execute
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Ciclo del thread: collegarsi, ricevere, riprovare se la connessione cade.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: inizializza Winsock una volta; poi, finche' il thread non
//** viene terminato, si collega (bConnect), controlla chi e' in ascolto
//** sulla porta (CheckServerProcess), esegue la sessione (RunSession) e
//** in caso di errore pubblica lo stato csConnecting con il motivo (oppure
//** csAuthFailed se il gioco ha rifiutato la passphrase), chiude il socket e
//** aspetta RETRY_DELAY_MS prima di riprovare.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.Execute;
var
    aWsaData: array[0..1023] of Byte;
    sReason: string;
    eFailState: TConnectionState;
begin
    NameThreadForDebugging('HoloTelemetry.Grpc');
    if WS_WSAStartup($0202, @aWsaData[0]) <> 0 then
    begin
        oFStore.SetState(csConnecting, 'Winsock non disponibile');
        Exit;
    end;
    try
        while not Terminated do
        begin
            sReason := '';
            eFailState := csConnecting;
            try
                if bConnect then
                begin
                    CheckServerProcess;
                    RunSession;
                end
                else
                    sReason := 'il gioco non risponde (non avviato o telemetria non attiva)';
            except
                on oError: EGrpcAuthError do
                begin
                    sReason := oError.Message;
                    eFailState := csAuthFailed;
                end;
                on oError: Exception do
                    sReason := oError.Message;
            end;
            CloseConnection;
            if Terminated then
                Break;
            oFStore.SetState(eFailState, sReason);
            WaitBeforeRetry;
        end;
    finally
        CloseConnection;
        WS_WSACleanup;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.WaitBeforeRetry
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Aspettare RETRY_DELAY_MS, interrompendosi subito se il thread viene terminato.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.WaitBeforeRetry;
var
    iWaited: Integer;
begin
    iWaited := 0;
    while (iWaited < RETRY_DELAY_MS) and not Terminated do
    begin
        Sleep(100);
        Inc(iWaited, 100);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryClient.bConnect
//** Parametri di ingresso: nessuno
//** Parametri di uscita: Result: Boolean
//** Scopo: Aprire la connessione TCP con il server della telemetria (127.0.0.1:porta).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: con il gioco chiuso o la telemetria spenta la connessione
//** viene rifiutata subito (False). TCP_NODELAY evita che le piccole
//** risposte (conferme di SETTINGS e PING) vengano trattenute.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryClient.bConnect: Boolean;
var
    rAddress: TWsSockAddrIn;
    iNoDelay: Integer;
begin
    Result := False;
    hFSocket := WS_socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if hFSocket = INVALID_SOCKET_HANDLE then
        raise EGrpcError.CreateFmt('impossibile creare il socket (errore %d)', [WS_WSAGetLastError]);
    FillChar(rAddress, SizeOf(rAddress), 0);
    rAddress.sin_family := AF_INET;
    rAddress.sin_port := WS_htons(Word(iFPort));
    rAddress.sin_addr := LOOPBACK_ADDR;
    if WS_connect(hFSocket, @rAddress, SizeOf(rAddress)) = SOCKET_ERROR_RESULT then
        Exit;
    iNoDelay := 1;
    WS_setsockopt(hFSocket, IPPROTO_TCP, TCP_NODELAY, @iNoDelay, SizeOf(iNoDelay));
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.CheckServerProcess
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Verificare, prima di inviare la passphrase, che la porta sia aperta da Star Citizen.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: senza passphrase non c'e' niente da proteggere. Con la
//** passphrase, se in ascolto c'e' un altro programma (o non si riesce a
//** saperlo) solleva EGrpcError e la passphrase non parte: Execute riprova
//** piu' tardi, cosi' quando il gioco apre la porta il collegamento riesce.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.CheckServerProcess;
var
    sOwner: string;
begin
    if sFPassphrase = '' then
        Exit;
    sOwner := sListenerExeName(iFPort);
    if not SameText(sOwner, GAME_PROCESS) then
    begin
        if sOwner = '' then
            sOwner := 'un programma sconosciuto';
        raise EGrpcError.CreateFmt('sulla porta %d risponde %s, non Star Citizen: passphrase non inviata',
            [iFPort, sOwner]);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.CloseConnection
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Chiudere il socket (se aperto); i comandi senza risposta ricevono l'esito asNoResponse.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.CloseConnection;
begin
    bFSessionReady := False;
    FailPendingActions;
    if hFSocket <> INVALID_SOCKET_HANDLE then
    begin
        WS_closesocket(hFSocket);
        hFSocket := INVALID_SOCKET_HANDLE;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.SendBytes
//** Parametri di ingresso: aABytes: TBytes
//** Parametri di uscita: nessuno
//** Scopo: Inviare tutti i byte sul socket.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: send puo' inviare solo una parte dei dati: si ripete
//** finche' non sono partiti tutti; un errore solleva EGrpcError.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.SendBytes(const aABytes: TBytes);
var
    iSent, iResult: Integer;
begin
    iSent := 0;
    while iSent < Length(aABytes) do
    begin
        iResult := WS_send(hFSocket, @aABytes[iSent], Length(aABytes) - iSent, 0);
        if iResult <= 0 then
            raise EGrpcError.CreateFmt('invio non riuscito (errore %d)', [WS_WSAGetLastError]);
        Inc(iSent, iResult);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.SendFrame
//** Parametri di ingresso: iAType, iAFlags: Byte; iAStream: Cardinal; aAPayload: TBytes
//** Parametri di uscita: nessuno
//** Scopo: Inviare un frame HTTP/2 (intestazione di 9 byte + contenuto).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: intestazione = lunghezza (24 bit), tipo, flag, numero
//** dello stream (31 bit), tutti in ordine di rete (big-endian).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.SendFrame(iAType, iAFlags: Byte; iAStream: Cardinal; const aAPayload: TBytes);
var
    aFrame: TBytes;
    iLength: Integer;
begin
    iLength := Length(aAPayload);
    SetLength(aFrame, 9 + iLength);
    aFrame[0] := Byte(iLength shr 16);
    aFrame[1] := Byte(iLength shr 8);
    aFrame[2] := Byte(iLength);
    aFrame[3] := iAType;
    aFrame[4] := iAFlags;
    aFrame[5] := Byte((iAStream shr 24) and $7F);
    aFrame[6] := Byte(iAStream shr 16);
    aFrame[7] := Byte(iAStream shr 8);
    aFrame[8] := Byte(iAStream);
    if iLength > 0 then
        Move(aAPayload[0], aFrame[9], iLength);
    SendBytes(aFrame);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.SendWindowUpdate
//** Parametri di ingresso: iAStream: Cardinal; iAIncrement: Integer
//** Parametri di uscita: nessuno
//** Scopo: Allargare la finestra di ricezione di uno stream (0 = l'intera connessione).
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.SendWindowUpdate(iAStream: Cardinal; iAIncrement: Integer);
var
    aPayload: TBytes;
begin
    if iAIncrement <= 0 then
        Exit;
    SetLength(aPayload, 4);
    aPayload[0] := Byte((iAIncrement shr 24) and $7F);
    aPayload[1] := Byte(iAIncrement shr 16);
    aPayload[2] := Byte(iAIncrement shr 8);
    aPayload[3] := Byte(iAIncrement);
    SendFrame(FT_WINDOW_UPDATE, 0, iAStream, aPayload);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.StartCall
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Aprire la connessione HTTP/2 e inviare la chiamata TelemetryStream.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: prefazione del client, SETTINGS (push disattivato,
//** finestra iniziale degli stream RECEIVE_WINDOW), WINDOW_UPDATE della
//** connessione fino a RECEIVE_WINDOW, poi sullo stream 1 le intestazioni
//** (HEADERS con END_HEADERS, passphrase compresa) e il messaggio gRPC vuoto
//** (DATA con END_STREAM: la richiesta e' completa, il server puo'
//** rispondere).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.StartCall;
var
    aPreface, aSettings: TBytes;
begin
    SetLength(aPreface, Length(CLIENT_PREFACE));
    Move(CLIENT_PREFACE[1], aPreface[0], Length(CLIENT_PREFACE));
    SendBytes(aPreface);

    aSettings := nil;
    AppendBytes(aSettings, [0, SETTINGS_ENABLE_PUSH, 0, 0, 0, 0]);
    AppendBytes(aSettings, [0, SETTINGS_INITIAL_WINDOW_SIZE, Byte(RECEIVE_WINDOW shr 24),
        Byte(RECEIVE_WINDOW shr 16), Byte(RECEIVE_WINDOW shr 8), Byte(RECEIVE_WINDOW)]);
    SendFrame(FT_SETTINGS, 0, 0, aSettings);
    SendWindowUpdate(0, RECEIVE_WINDOW - DEFAULT_WINDOW);

    SendFrame(FT_HEADERS, FLAG_END_HEADERS, CALL_STREAM, aRequestHeaders(iFPort, sFPassphrase, GRPC_PATH));
    SendFrame(FT_DATA, FLAG_END_STREAM, CALL_STREAM, TBytes.Create(0, 0, 0, 0, 0));
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryClient.bReadExact
//** Parametri di ingresso: aABuffer: TBytes; iACount: Integer
//** Parametri di uscita: aABuffer: TBytes; Result: Boolean
//** Scopo: Ricevere esattamente iACount byte nel buffer.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: prima di ogni recv aspetta i dati con select per al
//** massimo POLL_MS, cosi' si accorge entro un quarto di secondo che il
//** thread deve terminare (restituisce False). Mentre aspetta invia i
//** comandi chiesti nel frattempo (SendPendingActions). La chiusura della
//** connessione o un errore sollevano EGrpcError.
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryClient.bReadExact(var aABuffer: TBytes; iACount: Integer): Boolean;
var
    iReceived, iResult: Integer;
    rReadSet: TWsFdSet;
    rTimeout: TWsTimeVal;
begin
    if Length(aABuffer) < iACount then
        SetLength(aABuffer, iACount);
    iReceived := 0;
    while iReceived < iACount do
    begin
        if Terminated then
            Exit(False);
        rReadSet.fd_count := 1;
        rReadSet.fd_array[0] := hFSocket;
        rTimeout.tv_sec := 0;
        rTimeout.tv_usec := POLL_MS * 1000;
        iResult := WS_select(0, @rReadSet, nil, nil, @rTimeout);
        if iResult = SOCKET_ERROR_RESULT then
            raise EGrpcError.CreateFmt('errore di rete (select %d)', [WS_WSAGetLastError]);
        if iResult = 0 then
        begin
            SendPendingActions;
            Continue;
        end;
        iResult := WS_recv(hFSocket, @aABuffer[iReceived], iACount - iReceived, 0);
        if iResult = 0 then
            raise EGrpcError.Create('il gioco ha chiuso la connessione');
        if iResult < 0 then
            raise EGrpcError.CreateFmt('errore di rete (recv %d)', [WS_WSAGetLastError]);
        Inc(iReceived, iResult);
    end;
    Result := True;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.RunSession
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Eseguire la chiamata e leggere i frame finche' la connessione e' aperta.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: dopo StartCall pubblica lo stato csConnected (in attesa
//** del primo pacchetto: csStreaming lo imposta il deposito), poi legge un
//** frame alla volta, inviando prima i comandi chiesti dall'interfaccia
//** (SendPendingActions). I frame DATA, HEADERS e RST_STREAM degli stream
//** dei comandi vanno a HandleActionFrame; quelli della telemetria:
//**   DATA          dati della risposta (HandleData);
//**   HEADERS       intestazioni o "trailer" (CheckCallHeaders): con
//**                 END_STREAM la chiamata e' finita (es. passphrase errata
//**                 o telemetria disattivata nel gioco);
//**   RST_STREAM    il server ha annullato la chiamata;
//**   SETTINGS      conferma (ACK) delle impostazioni del server;
//**   PING          risposta con lo stesso contenuto e il flag ACK;
//**   GOAWAY        il server chiude la connessione;
//** gli altri frame (WINDOW_UPDATE, PRIORITY, ...) vengono ignorati.
//** La fine della chiamata solleva EGrpcError: Execute riprova.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.RunSession;
var
    aHeader, aPayload: TBytes;
    iLength, iStream: Integer;
    iType, iFlags: Byte;
begin
    iFMessageLen := 0;
    iFStreamUnacked := 0;
    iFConnUnacked := 0;
    aFCalls := nil;
    iFNextStream := CALL_STREAM + 2;
    ResetHpack;
    StartCall;
    bFSessionReady := True;
    oFStore.SetState(csConnected, '');
    SetLength(aHeader, 9);
    while not Terminated do
    begin
        SendPendingActions;
        if not bReadExact(aHeader, 9) then
            Exit;
        iLength := (aHeader[0] shl 16) or (aHeader[1] shl 8) or aHeader[2];
        iType := aHeader[3];
        iFlags := aHeader[4];
        iStream := ((aHeader[5] and $7F) shl 24) or (aHeader[6] shl 16) or (aHeader[7] shl 8) or aHeader[8];
        if iLength > MAX_FRAME_SIZE then
            raise EGrpcError.Create('frame HTTP/2 troppo grande');
        SetLength(aPayload, iLength);
        if (iLength > 0) and not bReadExact(aPayload, iLength) then
            Exit;
        case iType of
            FT_DATA:
                if iStream = CALL_STREAM then
                begin
                    HandleData(iFlags, aPayload);
                    if (iFlags and FLAG_END_STREAM) <> 0 then
                        raise EGrpcError.Create('il gioco ha chiuso la telemetria');
                end
                else if iStream <> 0 then
                    HandleActionFrame(iType, iFlags, iStream, aPayload);
            FT_HEADERS:
                if iStream = CALL_STREAM then
                    CheckCallHeaders(iFlags, aPayload)
                else if iStream <> 0 then
                    HandleActionFrame(iType, iFlags, iStream, aPayload);
            FT_RST_STREAM:
                if iStream = CALL_STREAM then
                    raise EGrpcError.Create('il gioco ha annullato la telemetria')
                else if iStream <> 0 then
                    HandleActionFrame(iType, iFlags, iStream, aPayload);
            FT_SETTINGS:
                if (iFlags and FLAG_ACK) = 0 then
                    SendFrame(FT_SETTINGS, FLAG_ACK, 0, nil);
            FT_PING:
                if (iFlags and FLAG_ACK) = 0 then
                    SendFrame(FT_PING, FLAG_ACK, 0, aPayload);
            FT_GOAWAY:
                raise EGrpcError.Create('il gioco ha chiuso la connessione');
        end;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.ResetHpack
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Svuotare la tabella dinamica HPACK (ogni connessione ne ha una nuova).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.ResetHpack;
begin
    aFTableNames := nil;
    aFTableValues := nil;
    iFTableSize := 0;
    iFTableMax := HPACK_TABLE_SIZE;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.AddTableEntry
//** Parametri di ingresso: sAName, sAValue: string
//** Parametri di uscita: nessuno
//** Scopo: Aggiungere un campo in testa alla tabella dinamica HPACK, togliendo i piu' vecchi se serve.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: ogni voce "pesa" nome + valore + 32 byte (RFC 7541,
//** 4.1); finche' il totale supera iFTableMax si tolgono le voci in fondo
//** (le piu' vecchie). Con sAName = #0 si applica solo il limite, dopo un
//** cambio di dimensione.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.AddTableEntry(const sAName, sAValue: string);
begin
    if sAName <> #0 then
    begin
        Insert(sAName, aFTableNames, 0);
        Insert(sAValue, aFTableValues, 0);
        Inc(iFTableSize, Length(sAName) + Length(sAValue) + 32);
    end;
    while (iFTableSize > iFTableMax) and (Length(aFTableNames) > 0) do
    begin
        Dec(iFTableSize, Length(aFTableNames[High(aFTableNames)]) + Length(aFTableValues[High(aFTableValues)]) +
            32);
        SetLength(aFTableNames, Length(aFTableNames) - 1);
        SetLength(aFTableValues, Length(aFTableValues) - 1);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryClient.sFieldName
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: Result: string
//** Scopo: Nome del campo all'indice HPACK iAIndex (1..61 tabella statica, poi quella dinamica).
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryClient.sFieldName(iAIndex: Integer): string;
begin
    if (iAIndex >= Low(HPACK_STATIC_NAMES)) and (iAIndex <= High(HPACK_STATIC_NAMES)) then
        Result := HPACK_STATIC_NAMES[iAIndex]
    else if (iAIndex > High(HPACK_STATIC_NAMES)) and (iAIndex - 62 < Length(aFTableNames)) then
        Result := aFTableNames[iAIndex - 62]
    else
        raise EGrpcError.Create('indice delle intestazioni non valido');
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.DecodeHeaders
//** Parametri di ingresso: aABlock: TBytes; iAStatus: Integer; sAMessage: string
//** Parametri di uscita: iAStatus: Integer; sAMessage: string
//** Scopo: Decodificare un blocco di intestazioni HPACK e prenderne grpc-status e grpc-message.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: il primo byte di ogni campo dice come e' codificato
//** (RFC 7541, 6):
//**   1xxxxxxx  campo gia' in tabella (indice a 7 bit);
//**   01xxxxxx  letterale da aggiungere alla tabella dinamica (indice del
//**             nome a 6 bit, 0 = nome scritto per esteso);
//**   001xxxxx  nuova dimensione massima della tabella (5 bit);
//**   0000xxxx / 0001xxxx  letterale da non aggiungere (indice a 4 bit).
//** La tabella dinamica va tenuta aggiornata anche se interessano solo due
//** campi, perche' i blocchi successivi possono riferirsi alle sue voci.
//** iAStatus e sAMessage cambiano solo se il blocco contiene i campi.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.DecodeHeaders(const aABlock: TBytes; var iAStatus: Integer; var sAMessage: string);
var
    iPos, iIndex: Integer;
    iFirst: Byte;
    sName, sValue: string;
begin
    iPos := 0;
    while iPos < Length(aABlock) do
    begin
        iFirst := aABlock[iPos];
        if (iFirst and $80) <> 0 then
        begin
            iIndex := iHpackInteger(aABlock, iPos, 7);
            sName := sFieldName(iIndex);
            if iIndex > High(HPACK_STATIC_NAMES) then
                sValue := aFTableValues[iIndex - 62]
            else
                sValue := '';
        end
        else if (iFirst and $40) <> 0 then
        begin
            iIndex := iHpackInteger(aABlock, iPos, 6);
            if iIndex = 0 then
                sName := sHpackString(aABlock, iPos)
            else
                sName := sFieldName(iIndex);
            sValue := sHpackString(aABlock, iPos);
            AddTableEntry(sName, sValue);
        end
        else if (iFirst and $20) <> 0 then
        begin
            iFTableMax := Min(iHpackInteger(aABlock, iPos, 5), HPACK_TABLE_SIZE);
            AddTableEntry(#0, '');
            Continue;
        end
        else
        begin
            iIndex := iHpackInteger(aABlock, iPos, 4);
            if iIndex = 0 then
                sName := sHpackString(aABlock, iPos)
            else
                sName := sFieldName(iIndex);
            sValue := sHpackString(aABlock, iPos);
        end;
        if sName = 'grpc-status' then
            iAStatus := StrToIntDef(sValue, iAStatus)
        else if sName = 'grpc-message' then
            sAMessage := sValue;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.CheckCallHeaders
//** Parametri di ingresso: iAFlags: Byte; aAPayload: TBytes
//** Parametri di uscita: nessuno
//** Scopo: Leggere le intestazioni della risposta e, se chiudono la chiamata, sollevare l'errore giusto.
//** Data Ultima Modifica: 05/12/2026
//***********************************************************************************************************
//** Funzionamento: toglie riempimento (PADDED) e priorita' (PRIORITY) dal
//** frame e decodifica il blocco (DecodeHeaders); un blocco piu' grande di
//** MAX_HEADER_BLOCK e' un errore; un blocco illeggibile non
//** interrompe la chiamata, lascia solo il codice sconosciuto (-1).
//** Senza END_STREAM la chiamata continua. Con END_STREAM:
//**   UNAUTHENTICATED o PERMISSION_DENIED  EGrpcAuthError (passphrase
//**                                        mancante o errata);
//**   0 (OK)                               il gioco ha chiuso la telemetria;
//**   altri codici                         rifiuto, con codice e messaggio.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.CheckCallHeaders(iAFlags: Byte; const aAPayload: TBytes);
var
    aBlock: TBytes;
    iStart, iEnd, iStatus: Integer;
    sMessage: string;
begin
    iStart := 0;
    iEnd := Length(aAPayload);
    if ((iAFlags and FLAG_PADDED) <> 0) and (iEnd > 0) then
    begin
        Dec(iEnd, aAPayload[0]);
        iStart := 1;
    end;
    if (iAFlags and FLAG_PRIORITY) <> 0 then
        Inc(iStart, 5);
    if iEnd - iStart > MAX_HEADER_BLOCK then
        raise EGrpcError.Create('intestazioni della risposta troppo grandi');
    iStatus := -1;
    sMessage := '';
    if iEnd > iStart then
    begin
        aBlock := Copy(aAPayload, iStart, iEnd - iStart);
        try
            DecodeHeaders(aBlock, iStatus, sMessage);
        except
            on EGrpcError do
                iStatus := -1;
        end;
    end;
    if (iAFlags and FLAG_END_STREAM) = 0 then
        Exit;
    case iStatus of
        GRPC_UNAUTHENTICATED, GRPC_PERMISSION_DENIED:
            if sFPassphrase = '' then
                raise EGrpcAuthError.Create('il gioco chiede la passphrase della telemetria')
            else
                raise EGrpcAuthError.Create('il gioco ha rifiutato la passphrase della telemetria');
        0:
            raise EGrpcError.Create('il gioco ha chiuso la telemetria');
        -1:
            raise EGrpcError.Create('il gioco ha rifiutato la richiesta (telemetria disattivata?)');
    else
        if sMessage <> '' then
            raise EGrpcError.CreateFmt('il gioco ha rifiutato la richiesta (codice %d: %s)',
                [iStatus, sMessage])
        else
            raise EGrpcError.CreateFmt('il gioco ha rifiutato la richiesta (codice %d)', [iStatus]);
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.HandleData
//** Parametri di ingresso: iAFlags: Byte; aAPayload: TBytes
//** Parametri di uscita: nessuno
//** Scopo: Accodare i dati di un frame DATA e decodificare i messaggi gRPC completi.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: toglie l'eventuale riempimento (flag PADDED: il primo
//** byte e' la lunghezza del riempimento in fondo), accoda il resto in
//** aFMessage e chiama ProcessMessages. Conta i byte ricevuti e, oltre
//** WINDOW_REFILL, li restituisce al server con WINDOW_UPDATE sullo stream e
//** sulla connessione, altrimenti il server smetterebbe di inviare.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.HandleData(iAFlags: Byte; const aAPayload: TBytes);
var
    iStart, iCount, iPadding: Integer;
begin
    iStart := 0;
    iCount := Length(aAPayload);
    if ((iAFlags and FLAG_PADDED) <> 0) and (iCount > 0) then
    begin
        iPadding := aAPayload[0];
        iStart := 1;
        iCount := iCount - 1 - iPadding;
        if iCount < 0 then
            raise EGrpcError.Create('frame DATA non valido');
    end;
    if iCount > 0 then
    begin
        if iFMessageLen + iCount > Length(aFMessage) then
            SetLength(aFMessage, Max(iFMessageLen + iCount, 2 * Length(aFMessage)));
        Move(aAPayload[iStart], aFMessage[iFMessageLen], iCount);
        Inc(iFMessageLen, iCount);
        ProcessMessages;
    end;

    Inc(iFStreamUnacked, Length(aAPayload));
    Inc(iFConnUnacked, Length(aAPayload));
    if iFConnUnacked >= WINDOW_REFILL then
    begin
        SendWindowUpdate(0, iFConnUnacked);
        iFConnUnacked := 0;
    end;
    if ((iAFlags and FLAG_END_STREAM) = 0) and (iFStreamUnacked >= WINDOW_REFILL) then
    begin
        SendWindowUpdate(CALL_STREAM, iFStreamUnacked);
        iFStreamUnacked := 0;
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.ProcessMessages
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Estrarre da aFMessage i messaggi gRPC completi, decodificarli e pubblicarli.
//** Data Ultima Modifica: 27/11/2026
//***********************************************************************************************************
//** Funzionamento: ogni messaggio gRPC = 1 byte (compresso si / no) + 4 byte
//** di lunghezza (big-endian) + messaggio protobuf. La richiesta non chiede
//** compressione, quindi un messaggio compresso e' un errore. Un messaggio
//** che non si riesce a decodificare viene scartato (iFBadMessages) senza
//** interrompere la ricezione; i byte usati vengono tolti dal buffer.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.ProcessMessages;
var
    iMessageSize, iConsumed: Integer;
    rFrame: TTelemetryFrame;
begin
    iConsumed := 0;
    while iFMessageLen - iConsumed >= 5 do
    begin
        iMessageSize := (aFMessage[iConsumed + 1] shl 24) or (aFMessage[iConsumed + 2] shl 16) or
            (aFMessage[iConsumed + 3] shl 8) or aFMessage[iConsumed + 4];
        if (iMessageSize < 0) or (iMessageSize > MAX_MESSAGE_SIZE) then
            raise EGrpcError.Create('messaggio gRPC troppo grande');
        if iFMessageLen - iConsumed - 5 < iMessageSize then
            Break;
        if aFMessage[iConsumed] <> 0 then
            raise EGrpcError.Create('messaggio gRPC compresso non supportato');
        rFrame := Default(TTelemetryFrame);
        try
            if iMessageSize > 0 then
                DecodeTelemetry(@aFMessage[iConsumed + 5], iMessageSize, rFrame);
            oFStore.PublishFrame(rFrame);
        except
            on EProtoError do
                Inc(iFBadMessages);
        end;
        Inc(iConsumed, 5 + iMessageSize);
    end;
    if iConsumed > 0 then
    begin
        if iFMessageLen > iConsumed then
            Move(aFMessage[iConsumed], aFMessage[0], iFMessageLen - iConsumed);
        Dec(iFMessageLen, iConsumed);
    end;
end;


//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.SendPendingActions
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Inviare al gioco i comandi chiesti dall'interfaccia.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: solo a chiamata della telemetria avviata. Per ogni
//** richiesta del deposito apre un nuovo stream (numeri dispari crescenti):
//** HEADERS con il percorso di TriggerGameAction e DATA con il messaggio e
//** END_STREAM. Con troppi comandi gia' in attesa o un nome non valido la
//** richiesta riceve subito un esito di errore.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.SendPendingActions;
var
    rRequest: TActionRequest;
    rCall: TActionCall;
begin
    if not bFSessionReady or (hFSocket = INVALID_SOCKET_HANDLE) then
        Exit;
    while oFStore.bTakeActionRequest(rRequest) do
    begin
        if not bValidActionName(rRequest.sName) then
        begin
            oFStore.PublishActionResult(rRequest.iId, asUnknownAction);
            Continue;
        end;
        if Length(aFCalls) >= MAX_ACTION_CALLS then
        begin
            oFStore.PublishActionResult(rRequest.iId, asRateLimited);
            Continue;
        end;
        rCall := Default(TActionCall);
        rCall.iStream := iFNextStream;
        rCall.iId := rRequest.iId;
        rCall.iGrpcStatus := -1;
        Inc(iFNextStream, 2);
        aFCalls := aFCalls + [rCall];
        SendFrame(FT_HEADERS, FLAG_END_HEADERS, rCall.iStream, aRequestHeaders(iFPort, sFPassphrase,
            TRIGGER_PATH));
        SendFrame(FT_DATA, FLAG_END_STREAM, rCall.iStream, aTriggerMessage(rRequest.sName, rRequest.iHoldMs));
    end;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome funzione: TTelemetryClient.iFindCall
//** Parametri di ingresso: iAStream: Cardinal
//** Parametri di uscita: Result: Integer
//** Scopo: Posizione in aFCalls del comando dello stream iAStream, -1 se non c'e'.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
function TTelemetryClient.iFindCall(iAStream: Cardinal): Integer;
var
    iItem: Integer;
begin
    for iItem := 0 to High(aFCalls) do
        if aFCalls[iItem].iStream = iAStream then
            Exit(iItem);
    Result := -1;
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.HandleActionFrame
//** Parametri di ingresso: iAType, iAFlags: Byte; iAStream: Cardinal; aAPayload: TBytes
//** Parametri di uscita: nessuno
//** Scopo: Gestire un frame DATA, HEADERS o RST_STREAM di uno stream diverso da quello della telemetria.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento:
//**   HEADERS     il blocco viene sempre decodificato (anche per uno stream
//**               sconosciuto), perche' la tabella dinamica HPACK e' della
//**               connessione; grpc-status e grpc-message restano al comando;
//**   DATA        i dati si aggiungono alla risposta del comando (al massimo
//**               MAX_ACTION_RESPONSE byte) e lo spazio viene restituito alla
//**               finestra della connessione;
//**   RST_STREAM  il server ha annullato il comando.
//** Con END_STREAM (o RST_STREAM) il comando e' finito (FinishAction).
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.HandleActionFrame(iAType, iAFlags: Byte; iAStream: Cardinal;
    const aAPayload: TBytes);
var
    aBlock: TBytes;
    iCall, iStart, iEnd, iStatus: Integer;
    sMessage: string;
begin
    iCall := iFindCall(iAStream);
    iStart := 0;
    iEnd := Length(aAPayload);
    case iAType of
        FT_HEADERS:
            begin
                if ((iAFlags and FLAG_PADDED) <> 0) and (iEnd > 0) then
                begin
                    Dec(iEnd, aAPayload[0]);
                    iStart := 1;
                end;
                if (iAFlags and FLAG_PRIORITY) <> 0 then
                    Inc(iStart, 5);
                if iEnd - iStart > MAX_HEADER_BLOCK then
                    raise EGrpcError.Create('intestazioni della risposta troppo grandi');
                iStatus := -1;
                sMessage := '';
                if iEnd > iStart then
                begin
                    aBlock := Copy(aAPayload, iStart, iEnd - iStart);
                    DecodeHeaders(aBlock, iStatus, sMessage);
                end;
                if (iCall >= 0) and (iStatus >= 0) then
                begin
                    aFCalls[iCall].iGrpcStatus := iStatus;
                    aFCalls[iCall].sGrpcMessage := sMessage;
                end;
            end;
        FT_DATA:
            begin
                if ((iAFlags and FLAG_PADDED) <> 0) and (iEnd > 0) then
                begin
                    Dec(iEnd, aAPayload[0]);
                    iStart := 1;
                end;
                if (iCall >= 0) and (iEnd > iStart) and
                    (Length(aFCalls[iCall].aData) + iEnd - iStart <= MAX_ACTION_RESPONSE) then
                    aFCalls[iCall].aData := aFCalls[iCall].aData + Copy(aAPayload, iStart, iEnd - iStart);
                Inc(iFConnUnacked, Length(aAPayload));
                if iFConnUnacked >= WINDOW_REFILL then
                begin
                    SendWindowUpdate(0, iFConnUnacked);
                    iFConnUnacked := 0;
                end;
            end;
        FT_RST_STREAM:
            if iCall >= 0 then
            begin
                if aFCalls[iCall].iGrpcStatus < 0 then
                    aFCalls[iCall].iGrpcStatus := 13;
                FinishAction(iCall);
                Exit;
            end;
    end;
    if (iCall >= 0) and ((iAFlags and FLAG_END_STREAM) <> 0) then
        FinishAction(iCall);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.FinishAction
//** Parametri di ingresso: iAIndex: Integer
//** Parametri di uscita: nessuno
//** Scopo: Pubblicare l'esito del comando in posizione iAIndex e toglierlo dall'elenco.
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//** Funzionamento: grpc-status 0 = risposta valida: si legge il messaggio
//** TriggerGameActionResponse (campo 1 status, campo 2 message); senza
//** messaggio il comando vale come fallito. UNIMPLEMENTED = il gioco non ha
//** i comandi (asUnsupported); gli altri codici = asRejected con il testo
//** di grpc-message.
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.FinishAction(iAIndex: Integer);
var
    rCall: TActionCall;
    rReader: TProtoReader;
    iField, iSize, iGameStatus: Integer;
    sText: string;
    eStatus: TActionStatus;
begin
    rCall := aFCalls[iAIndex];
    Delete(aFCalls, iAIndex, 1);
    sText := rCall.sGrpcMessage;
    case rCall.iGrpcStatus of
        0:
            begin
                iGameStatus := 0;
                if Length(rCall.aData) >= 5 then
                begin
                    iSize := (rCall.aData[1] shl 24) or (rCall.aData[2] shl 16) or (rCall.aData[3] shl 8) or
                        rCall.aData[4];
                    if (rCall.aData[0] = 0) and (iSize >= 0) and (iSize <= Length(rCall.aData) - 5) then
                        try
                            if iSize > 0 then
                            begin
                                rReader := TProtoReader.rCreate(@rCall.aData[5], iSize);
                                while rReader.bNextField(iField) do
                                    case iField of
                                        1:
                                            iGameStatus := Integer(rReader.iReadVarint);
                                        2:
                                            sText := rReader.sReadString;
                                    else
                                        rReader.SkipField;
                                    end;
                            end;
                        except
                            on EProtoError do
                                iGameStatus := 0;
                        end;
                end;
                eStatus := eActionStatusOf(iGameStatus);
            end;
        GRPC_UNIMPLEMENTED:
            eStatus := asUnsupported;
    else
        eStatus := asRejected;
    end;
    oFStore.PublishActionResult(rCall.iId, eStatus, sText);
end;

//***********************************************************************************************************
//***********************************************************************************************************
//** Autore: Citizen GattoMatto
//** Nome procedura: TTelemetryClient.FailPendingActions
//** Parametri di ingresso: nessuno
//** Parametri di uscita: nessuno
//** Scopo: Dare l'esito asNoResponse ai comandi ancora senza risposta (connessione chiusa).
//** Data Ultima Modifica: 18/12/2026
//***********************************************************************************************************
//***********************************************************************************************************
procedure TTelemetryClient.FailPendingActions;
var
    rCall: TActionCall;
begin
    for rCall in aFCalls do
        oFStore.PublishActionResult(rCall.iId, asNoResponse);
    aFCalls := nil;
end;

end.
