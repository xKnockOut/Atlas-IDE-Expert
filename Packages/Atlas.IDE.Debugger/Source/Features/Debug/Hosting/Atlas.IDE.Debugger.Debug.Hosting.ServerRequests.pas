/// <summary>Anfragen eines Teils des Debuggers an den Server, im Hintergrund über Base.</summary>
/// <remarks>
/// Base zählt die Anfrage mit und wartet beim Anhalten des Servers auf sie; ein eigener Thread mit der Sitzung liefe
/// danach auf einem freigegebenen Objekt (#4713). Die Antwort kommt im Hauptthread und nur, solange das Modul
/// angemeldet ist und dieses Objekt lebt: Der Teil gibt es in seinem Destruktor frei und bekommt danach keine
/// Antwort mehr. Warten muss er nicht. Den Text der Datei gleicht der Teil
/// vorher im Hauptthread ab: Die Sitzung führt ihre Dokumentstände
/// nicht threadsicher. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Hosting.ServerRequests;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Hosting.LifeMark;

type
  /// <summary>Anfrage AMethod im Hintergrund an den laufenden Server, abbrechbar über ACancelled; ADone läuft im
  /// Hauptthread mit der Antwort als JSON ('' ohne) und nur, solange das Modul angemeldet ist. False = nicht gestartet
  /// (kein Server).</summary>
  TAtlasDebugRequestRunner = reference to function(const AMethod, AParamsJson: string; ATimeoutMs: Cardinal;
    const ACancelled: TFunc<Boolean>; const ADone: TProc<string>): Boolean;
  /// <summary>Antwort im Hauptthread; nil ohne Antwort. AAnswer gilt nur während des Aufrufs.</summary>
  TAtlasDebugAnswered = reference to procedure(const AAnswer: TJSONValue);

  /// <summary>Anfragen eines Teils; gelten, bis er dieses Objekt freigibt.</summary>
  TAtlasIdeDebugRequests = class
  private
    FRun: TAtlasDebugRequestRunner;
    FMark: IAtlasDebugLifeMark;
  public
    /// <summary>Fragt über ARun (TAtlasDebugHost.RunRequest).</summary>
    constructor Create(const ARun: TAtlasDebugRequestRunner);
    /// <summary>Laufende Anfragen verfallen.</summary>
    destructor Destroy; override;
    /// <summary>Anfrage AMethod mit AParams (übernimmt das Objekt), höchstens ATimeoutMs lang; danach AAnswered. False,
    /// wenn kein Server läuft: Dann kommt keine Antwort.</summary>
    function Ask(const AMethod: string; AParams: TJSONObject; ATimeoutMs: Cardinal;
      const AAnswered: TAtlasDebugAnswered): Boolean;
  end;

implementation

{ TAtlasIdeDebugRequests }

constructor TAtlasIdeDebugRequests.Create(const ARun: TAtlasDebugRequestRunner);
begin
  inherited Create;
  FRun := ARun;
  FMark := TAtlasDebugLifeMark.Create;
end;

destructor TAtlasIdeDebugRequests.Destroy;
begin
  if FMark <> nil then
  begin
    FMark.Finish;
  end;
  inherited Destroy;
end;

/// <summary>Abbruch für die Anfrage: hält nur die Marke.</summary>
function CancelledBy(const AMark: IAtlasDebugLifeMark): TFunc<Boolean>;
begin
  Result :=
    function: Boolean
    begin
      Result := not AMark.Alive;
    end;
end;

/// <summary>Antwort lesen und weitergeben, solange AMark gilt.</summary>
function DoneBy(const AMark: IAtlasDebugLifeMark; const AAnswered: TAtlasDebugAnswered): TProc<string>;
begin
  Result :=
    procedure(AText: string)
    var
      mAnswer: TJSONValue;
    begin
      if not AMark.Alive then
      begin
        Exit;
      end;
      mAnswer := nil;
      if AText <> '' then
      begin
        mAnswer := TJSONObject.ParseJSONValue(AText);
      end;
      try
        AAnswered(mAnswer);
      finally
        mAnswer.Free;
      end;
    end;
end;

function TAtlasIdeDebugRequests.Ask(const AMethod: string; AParams: TJSONObject; ATimeoutMs: Cardinal;
  const AAnswered: TAtlasDebugAnswered): Boolean;
var
  mParams: string;
begin
  try
    mParams := AParams.ToJSON([]);
  finally
    AParams.Free;
  end;
  Result := Assigned(FRun) and FRun(AMethod, mParams, ATimeoutMs, CancelledBy(FMark), DoneBy(FMark, AAnswered));
end;

end.
