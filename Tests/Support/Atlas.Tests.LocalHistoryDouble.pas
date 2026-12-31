unit Atlas.Tests.LocalHistoryDouble;

// Attrappe einer Ablage des lokalen Verlaufs (#4005): schreibt jeden Aufruf mit, statt Dateien zu lesen, und kann
// Fehler melden und aufgehalten werden. Aus jedem Thread.

interface

uses
  System.SyncObjs,
  System.Generics.Collections,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  /// <summary>Mitschrift aller Attrappen eines Tests in der Reihenfolge der Aufrufe.</summary>
  TLocalHistoryCalls = class
  private
    FLock: TCriticalSection;
    FItems: TList<string>;
    FTimes: TList<TDateTime>;
    FGate: TEvent;
    FEntered: TEvent;
  public
    /// <summary>Leere Mitschrift; das Tor steht offen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>Hängt AText an.</summary>
    procedure Add(const AText: string);
    /// <summary>Merkt die Zeit ATimeUtc einer Marke.</summary>
    procedure AddTime(const ATimeUtc: TDateTime);
    /// <summary>Zeiten der Marken in der Reihenfolge der Aufrufe.</summary>
    function Times: TArray<TDateTime>;
    /// <summary>Alle Aufrufe, mit „; “ getrennt.</summary>
    function Text: string;
    /// <summary>Vergisst die Aufrufe.</summary>
    procedure Clear;
    /// <summary>Hält den nächsten SetMark auf, bis Open kommt.</summary>
    procedure Close;
    /// <summary>Lässt aufgehaltene Aufrufe weiterlaufen.</summary>
    procedure Open;
    /// <summary>Wartet, bis ein Aufruf aufgehalten ist.</summary>
    function AwaitEntered(AMs: Cardinal): Boolean;
    /// <summary>Hält den Aufrufer auf, solange das Tor geschlossen ist, höchstens einige Sekunden.</summary>
    procedure Pass;
  end;

  /// <summary>Ablage, die nur mitschreibt.</summary>
  TLocalHistoryDouble = class(TInterfacedObject, IAtlasLocalHistory)
  private
    FRoot: string;
    FCalls: TLocalHistoryCalls;
    FError: string;
    FRevision: Int64;
    /// <summary>Ergebnis einer Änderung: der nächste Stand oder der eingestellte Fehler.</summary>
    function Outcome: TAtlasLocalHistoryOutcome;
  public
    /// <summary>Ablage des Ordners ARoot mit der Mitschrift ACalls.</summary>
    constructor Create(const ARoot: string; ACalls: TLocalHistoryCalls);
    { IAtlasLocalHistory }
    function Root: string;
    procedure UseRules(const ARules: TAtlasLocalHistoryRules);
    function RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    function Accepts(const AFileName: string): Boolean;
    function SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    function RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
    function SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
    function Index: TAtlasLocalHistoryIndex;
    function FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
    function FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
    function ReadContent(const AFileName: string;
      const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
    function CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
    function SizeBytes: Int64;
    function LastError: string;
    /// <summary>Fehler jeder Änderung; '' = alles gelingt. Vor dem Aufruf setzen, den er treffen soll.</summary>
    property Error: string read FError write FError;
  end;

implementation

uses
  System.SysUtils,
  System.TypInfo;

const
  /// <summary>So lange hält das Tor höchstens auf.</summary>
  cGateMs = 5000;

{ TLocalHistoryCalls }

constructor TLocalHistoryCalls.Create;
begin
  inherited Create;
  FLock := TCriticalSection.Create;
  FItems := TList<string>.Create;
  FTimes := TList<TDateTime>.Create;
  FGate := TEvent.Create(nil, True, True, '');
  FEntered := TEvent.Create(nil, True, False, '');
end;

destructor TLocalHistoryCalls.Destroy;
begin
  FEntered.Free;
  FGate.Free;
  FTimes.Free;
  FItems.Free;
  FLock.Free;
  inherited Destroy;
end;

procedure TLocalHistoryCalls.Add(const AText: string);
begin
  FLock.Enter;
  try
    FItems.Add(AText);
  finally
    FLock.Leave;
  end;
end;

procedure TLocalHistoryCalls.AddTime(const ATimeUtc: TDateTime);
begin
  FLock.Enter;
  try
    FTimes.Add(ATimeUtc);
  finally
    FLock.Leave;
  end;
end;

function TLocalHistoryCalls.Times: TArray<TDateTime>;
begin
  FLock.Enter;
  try
    Result := FTimes.ToArray;
  finally
    FLock.Leave;
  end;
end;

function TLocalHistoryCalls.Text: string;
begin
  FLock.Enter;
  try
    Result := string.Join('; ', FItems.ToArray);
  finally
    FLock.Leave;
  end;
end;

procedure TLocalHistoryCalls.Clear;
begin
  FLock.Enter;
  try
    FItems.Clear;
  finally
    FLock.Leave;
  end;
end;

procedure TLocalHistoryCalls.Close;
begin
  FEntered.ResetEvent;
  FGate.ResetEvent;
end;

procedure TLocalHistoryCalls.Open;
begin
  FGate.SetEvent;
end;

function TLocalHistoryCalls.AwaitEntered(AMs: Cardinal): Boolean;
begin
  Result := FEntered.WaitFor(AMs) = wrSignaled;
end;

procedure TLocalHistoryCalls.Pass;
begin
  FEntered.SetEvent;
  FGate.WaitFor(cGateMs);
end;

{ TLocalHistoryDouble }

/// <summary>Namen der Dateien AFiles ohne Ordner, mit „+“ getrennt.</summary>
function NamesOf(const AFiles: TArray<string>): string;
var
  mNames: TArray<string>;
  mIndex: Integer;
begin
  mNames := nil;
  SetLength(mNames, Length(AFiles));
  for mIndex := 0 to High(AFiles) do
  begin
    mNames[mIndex] := ExtractFileName(AFiles[mIndex]);
  end;
  Result := string.Join('+', mNames);
end;

constructor TLocalHistoryDouble.Create(const ARoot: string; ACalls: TLocalHistoryCalls);
begin
  inherited Create;
  FRoot := ARoot;
  FCalls := ACalls;
end;

function TLocalHistoryDouble.Outcome: TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
  Result.Error := FError;
  if FError = '' then
  begin
    Inc(FRevision);
    Result.EntryId := Integer(FRevision);
  end;
end;

function TLocalHistoryDouble.Root: string;
begin
  Result := FRoot;
end;

function TLocalHistoryDouble.Accepts(const AFileName: string): Boolean;
begin
  Result := True;
end;

procedure TLocalHistoryDouble.UseRules(const ARules: TAtlasLocalHistoryRules);
begin
  FCalls.Add(Format('Regeln %d', [ARules.Days]));
end;

function TLocalHistoryDouble.RecordOpened(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  FCalls.Add('geöffnet ' + NamesOf(AFiles));
  Result := Outcome;
end;

function TLocalHistoryDouble.SecureBaseline(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  FCalls.Add('Ausgangsstand ' + NamesOf(AFiles));
  Result := Outcome;
end;

function TLocalHistoryDouble.RecordSaved(const AFiles: TArray<string>): TAtlasLocalHistoryOutcome;
begin
  FCalls.Add('gespeichert ' + NamesOf(AFiles));
  Result := Outcome;
end;

function TLocalHistoryDouble.SetMark(const AMark: TAtlasLocalHistoryMark): TAtlasLocalHistoryOutcome;
var
  mBuffer: TAtlasLocalHistoryBuffer;
  mParts: TArray<string>;
begin
  FCalls.Pass;
  mParts := TArray<string>.Create(GetEnumName(TypeInfo(TAtlasLocalHistoryKind), Ord(AMark.Kind)), AMark.Text);
  for mBuffer in AMark.Buffers do
  begin
    mParts := mParts + [ExtractFileName(mBuffer.FileName) + '=' + mBuffer.Text];
  end;
  if AMark.Files <> nil then
  begin
    mParts := mParts + ['mit ' + NamesOf(AMark.Files)];
  end;
  FCalls.Add(string.Join(' ', mParts));
  FCalls.AddTime(AMark.TimeUtc);
  Result := Outcome;
end;

function TLocalHistoryDouble.Index: TAtlasLocalHistoryIndex;
begin
  Result := Default(TAtlasLocalHistoryIndex);
  Result.Revision := FRevision;
end;

function TLocalHistoryDouble.FilesAt(const ATimeUtc: TDateTime): TArray<TAtlasLocalHistoryFileState>;
begin
  Result := nil;
end;

function TLocalHistoryDouble.FilesOf(AEntryId: Integer): TArray<TAtlasLocalHistoryFileState>;
begin
  Result := nil;
end;

function TLocalHistoryDouble.ReadContent(const AFileName: string;
  const AVersion: TAtlasLocalHistoryVersion): TAtlasLocalHistoryContent;
begin
  Result := Default(TAtlasLocalHistoryContent);
end;

function TLocalHistoryDouble.CleanUp(AForced: Boolean): TAtlasLocalHistoryOutcome;
begin
  Result := Default(TAtlasLocalHistoryOutcome);
end;

function TLocalHistoryDouble.SizeBytes: Int64;
begin
  Result := 0;
end;

function TLocalHistoryDouble.LastError: string;
begin
  Result := FError;
end;

end.
