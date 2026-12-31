unit Atlas.Tests.LocalHistoryAccess;

// Zugang zum lokalen Verlauf ohne IDE und ohne Thread (#4005): Aufträge warten, bis der Test sie mit Step oder Drain
// laufen lässt. Dahinter steht die echte Ablage eines TLocalHistoryFolder.

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract,
  Atlas.Tests.LocalHistoryFolder;

type
  /// <summary>Offene Puffer eines Tests.</summary>
  TLocalHistoryBuffers = class
  public
    /// <summary>Hängt den Puffer der Datei AName aus AFolder mit dem Text AText an ABuffers.</summary>
    class procedure Add(var ABuffers: TArray<TAtlasLocalHistoryBuffer>; AFolder: TLocalHistoryFolder;
      const AName, AText: string); static;
  end;

  /// <summary>Zugang mit einer Schlange, die der Test abarbeitet.</summary>
  TLocalHistoryAccessDouble = class(TInterfacedObject, IAtlasLocalHistoryAccess)
  private type
    /// <summary>Ein wartender Auftrag.</summary>
    TJob = record
      /// <summary>Arbeit im Hintergrund.</summary>
      Work: TProc<IAtlasLocalHistory>;
      /// <summary>Antwort im Hauptthread.</summary>
      Done: TProc;
    end;
  private
    FHistory: IAtlasLocalHistory;
    FAvailability: TAtlasLocalHistoryAvailability;
    FJobs: TList<TJob>;
    FListener: TProc;
    FMarkError: string;
    FInsideEdit: Boolean;
    FRuns: Integer;
  public
    /// <summary>Zugang zur Ablage AHistory.</summary>
    constructor Create(const AHistory: IAtlasLocalHistory);
    /// <summary>Vergisst wartende Aufträge.</summary>
    destructor Destroy; override;
    /// <summary>Führt den ältesten Auftrag aus; False ohne.</summary>
    function Step: Boolean;
    /// <summary>Führt alle Aufträge aus, auch die dabei neu entstehenden.</summary>
    procedure Drain;
    /// <summary>Meldet dem Fenster eine Änderung.</summary>
    procedure Notify;
    /// <summary>Anderer Ordner: Wartende Aufträge fallen weg, wie beim echten Zugang.</summary>
    procedure Switch(const AHistory: IAtlasLocalHistory; AAvailability: TAtlasLocalHistoryAvailability);
    /// <summary>Hört jemand zu?</summary>
    function Heard: Boolean;
    { IAtlasLocalHistoryAccess }
    function Availability: TAtlasLocalHistoryAvailability;
    function Root: string;
    function Run(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc): Boolean;
    function SetMark(const AMark: TAtlasLocalHistoryMark; const ADone: TProc<TAtlasLocalHistoryOutcome>): Boolean;
    procedure WithoutEditMark(const AApply: TProc);
    function AddListener(const AChanged: TProc): Integer;
    procedure RemoveListener(AListener: Integer);
    /// <summary>Fehler jeder Marke; '' = sie gelingt.</summary>
    property MarkError: string read FMarkError write FMarkError;
    /// <summary>Läuft gerade WithoutEditMark?</summary>
    property InsideEdit: Boolean read FInsideEdit;
    /// <summary>Zahl der angenommenen Aufträge.</summary>
    property Runs: Integer read FRuns;
  end;

implementation

const
  /// <summary>Die einzige Kennung.</summary>
  cListener = 1;
  /// <summary>So viele Aufträge laufen in einem Drain höchstens; mehr wäre eine Endlosschleife.</summary>
  cMaxSteps = 1000;

{ TLocalHistoryBuffers }

class procedure TLocalHistoryBuffers.Add(var ABuffers: TArray<TAtlasLocalHistoryBuffer>;
  AFolder: TLocalHistoryFolder; const AName, AText: string);
var
  mBuffer: TAtlasLocalHistoryBuffer;
begin
  mBuffer.FileName := AFolder.PathOf(AName);
  mBuffer.Text := AText;
  ABuffers := ABuffers + [mBuffer];
end;

{ TLocalHistoryAccessDouble }

constructor TLocalHistoryAccessDouble.Create(const AHistory: IAtlasLocalHistory);
begin
  inherited Create;
  FHistory := AHistory;
  FAvailability := TAtlasLocalHistoryAvailability.Ready;
  FJobs := TList<TJob>.Create;
end;

destructor TLocalHistoryAccessDouble.Destroy;
begin
  FJobs.Free;
  inherited Destroy;
end;

function TLocalHistoryAccessDouble.Step: Boolean;
var
  mJob: TJob;
begin
  Result := FJobs.Count > 0;
  if Result then
  begin
    mJob := FJobs[0];
    FJobs.Delete(0);
    mJob.Work(FHistory);
    if Assigned(mJob.Done) then
    begin
      mJob.Done();
    end;
  end;
end;

procedure TLocalHistoryAccessDouble.Drain;
var
  mStep: Integer;
begin
  for mStep := 1 to cMaxSteps do
  begin
    if not Step then
    begin
      Exit;
    end;
  end;
  raise Exception.Create('Die Aufträge nehmen kein Ende');
end;

procedure TLocalHistoryAccessDouble.Notify;
begin
  if Assigned(FListener) then
  begin
    FListener();
  end;
end;

procedure TLocalHistoryAccessDouble.Switch(const AHistory: IAtlasLocalHistory;
  AAvailability: TAtlasLocalHistoryAvailability);
begin
  FJobs.Clear;
  FHistory := AHistory;
  FAvailability := AAvailability;
  Notify;
end;

function TLocalHistoryAccessDouble.Availability: TAtlasLocalHistoryAvailability;
begin
  Result := FAvailability;
end;

function TLocalHistoryAccessDouble.Root: string;
begin
  Result := '';
  if FAvailability <> TAtlasLocalHistoryAvailability.NoFolder then
  begin
    Result := FHistory.Root;
  end;
end;

function TLocalHistoryAccessDouble.Run(const AWork: TProc<IAtlasLocalHistory>; const ADone: TProc): Boolean;
var
  mJob: TJob;
begin
  Result := FAvailability = TAtlasLocalHistoryAvailability.Ready;
  if Result then
  begin
    mJob.Work := AWork;
    mJob.Done := ADone;
    FJobs.Add(mJob);
    Inc(FRuns);
  end;
end;

function TLocalHistoryAccessDouble.SetMark(const AMark: TAtlasLocalHistoryMark;
  const ADone: TProc<TAtlasLocalHistoryOutcome>): Boolean;
var
  mMark: TAtlasLocalHistoryMark;
  mDone: TProc<TAtlasLocalHistoryOutcome>;
  mOutcome: TAtlasLocalHistoryOutcome;
begin
  mMark := AMark;
  mDone := ADone;
  Result := Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      mOutcome := Default(TAtlasLocalHistoryOutcome);
      mOutcome.Error := FMarkError;
      if mOutcome.Error = '' then
      begin
        mOutcome := AHistory.SetMark(mMark);
      end;
    end,
    procedure
    begin
      mDone(mOutcome);
      // Der echte Zugang meldet jeden neuen Stand.
      if mOutcome.Error = '' then
      begin
        Notify;
      end;
    end);
end;

procedure TLocalHistoryAccessDouble.WithoutEditMark(const AApply: TProc);
begin
  FInsideEdit := True;
  try
    AApply();
  finally
    FInsideEdit := False;
  end;
end;

function TLocalHistoryAccessDouble.AddListener(const AChanged: TProc): Integer;
begin
  FListener := AChanged;
  Result := cListener;
end;

procedure TLocalHistoryAccessDouble.RemoveListener(AListener: Integer);
begin
  if AListener = cListener then
  begin
    FListener := nil;
  end;
end;

function TLocalHistoryAccessDouble.Heard: Boolean;
begin
  Result := Assigned(FListener);
end;

end.
