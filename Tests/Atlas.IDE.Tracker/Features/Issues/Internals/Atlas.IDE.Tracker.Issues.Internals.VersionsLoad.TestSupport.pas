/// <summary>Versionen eines Trackers für Tests: fester Stand, ohne Netz.</summary>
/// <remarks>
/// - TTrackerVersions liefert den gesetzten Stand oder Fehler und zählt die Abfragen; OnLoad läuft vor jeder Antwort
///   im Hintergrund (Warten, Ausnahme). Geschrieben wird nichts: Jeder Versuch schlägt fehl.
/// - TVersionBench stellt die Haken einer Ansicht: Projekt, Schalter, Sichtbarkeit und Uhr setzt der Test.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.VersionsLoad.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Ci,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions,
  Atlas.IDE.Tracker.Issues.Internals.VersionsQuery,
  Atlas.IDE.Tracker.Issues.Internals.VersionsAccess,
  Atlas.Tests.TrackerPages;

type
  /// <summary>Versionen mit festen Antworten.</summary>
  TTrackerVersions = class(TInterfacedObject, IAtlasTrackerVersions)
  strict private
    /// <summary>Antwort von Load, wenn FError None ist.</summary>
    FSnapshot: TAtlasTrackerVersionSnapshot;
    /// <summary>Fehler von Load; None = Erfolg.</summary>
    FError: TAtlasCiFetchError;
    /// <summary>Zahl der Abfragen.</summary>
    FLoads: Integer;
    /// <summary>Zahl der Aufrufe von MarkReleased.</summary>
    FMarks: Integer;
    /// <summary>Letzter Auftrag an Load.</summary>
    FRequest: TAtlasTrackerVersionRequest;
    /// <summary>Läuft bei jeder Abfrage; nil ohne.</summary>
    FOnLoad: TProc;
    /// <summary>Die Suchsprache kann keine Version nennen.</summary>
    FNoSearch: Boolean;
  public
    /// <summary>Version AName mit der Kennung AId und den Zahlen AOpen, ADone, ABlocked.</summary>
    class function Version(const AId, AName: string; AOpen, ADone, ABlocked: Integer): TAtlasTrackerVersion; static;
    /// <summary>Stand von YouTrack mit dem Feld „Fix versions“ und den Versionen AVersions.</summary>
    class function YouTrack(const AVersions: TArray<TAtlasTrackerVersion>): TAtlasTrackerVersionSnapshot; static;
    /// <inheritdoc/>
    function Load(const ARequest: TAtlasTrackerVersionRequest; out ASnapshot: TAtlasTrackerVersionSnapshot;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function OpenQuery(const AField: TAtlasTrackerVersionField; const AVersion: TAtlasTrackerVersion): string;
    /// <inheritdoc/>
    function OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
      out AError: TAtlasCiFetchError): Boolean;
    /// <inheritdoc/>
    function MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
      const AKeys: TArray<string>): TAtlasTrackerVersionMove;
    /// <inheritdoc/>
    function MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
      const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
    /// <summary>OpenQuery liefert nichts.</summary>
    property NoSearch: Boolean read FNoSearch write FNoSearch;
    /// <summary>Antwort von Load, wenn Error None ist.</summary>
    property Snapshot: TAtlasTrackerVersionSnapshot read FSnapshot write FSnapshot;
    /// <summary>Fehler von Load; None = Erfolg.</summary>
    property Error: TAtlasCiFetchError read FError write FError;
    /// <summary>Zahl der Abfragen.</summary>
    property Loads: Integer read FLoads;
    /// <summary>So oft sollte eine Version markiert werden.</summary>
    property Marks: Integer read FMarks;
    /// <summary>Letzter Auftrag an Load.</summary>
    property Request: TAtlasTrackerVersionRequest read FRequest;
    /// <summary>Läuft bei jeder Abfrage im Hintergrund; nil ohne.</summary>
    property OnLoad: TProc read FOnLoad write FOnLoad;
  end;

  /// <summary>Haken einer Ansicht der Versionen, vom Test gestellt.</summary>
  TVersionBench = class
  private
    FAccess: TTrackerVersions;
    FAccessRef: IAtlasTrackerVersions;
    FPages: TTrackerPages;
    FPagesRef: IAtlasCiTransport;
    FTarget: TAtlasTrackerTarget;
    FVersionField: string;
    FNoProject: Boolean;
    FNoToken: Boolean;
    FInactive: Boolean;
    FHidden: Boolean;
    FTick: UInt64;
    FChanges: Integer;
    /// <summary>Projekt, Anbieter und Zugang in AHooks.</summary>
    procedure AddAccess(var AHooks: TAtlasTrackerVersionQueryHooks);
  public const
    /// <summary>Tracker-Projekt nach Create.</summary>
    cServer = 'https://firma.youtrack.cloud';
  public
    /// <summary>YouTrack-Projekt ATL mit den Versionen v2 (3 offen) und v3 (nichts offen).</summary>
    constructor Create;
    /// <summary>Haken über diesen Aufbau; er muss länger leben als sie.</summary>
    function Hooks: TAtlasTrackerVersionQueryHooks;
    /// <summary>Uhr um AMinutes vorstellen.</summary>
    procedure Advance(AMinutes: Integer);
    /// <summary>Auf das Projekt AProject umstellen.</summary>
    procedure Switch(const AProject: string);
    /// <summary>Hintergrund abwarten, bis AAccess.Loads den Wert ALoads hat und das Ergebnis da ist.</summary>
    function Settled(ALoads: Integer; const AIdle: TFunc<Boolean>): Boolean;
    /// <summary>Zugriff auf die Versionen.</summary>
    property Access: TTrackerVersions read FAccess;
    /// <summary>Transport.</summary>
    property Pages: TTrackerPages read FPages;
    /// <summary>Tracker des Projekts der Ansicht.</summary>
    property Target: TAtlasTrackerTarget read FTarget write FTarget;
    /// <summary>Eingestelltes Versionsfeld.</summary>
    property VersionField: string read FVersionField write FVersionField;
    /// <summary>Kein Projekt.</summary>
    property NoProject: Boolean read FNoProject write FNoProject;
    /// <summary>Kein Token hinterlegt.</summary>
    property NoToken: Boolean read FNoToken write FNoToken;
    /// <summary>Ansicht ausgeschaltet.</summary>
    property Inactive: Boolean read FInactive write FInactive;
    /// <summary>Ansicht verdeckt.</summary>
    property Hidden: Boolean read FHidden write FHidden;
    /// <summary>So oft wurde ein geänderter Stand gemeldet.</summary>
    property Changes: Integer read FChanges;
  end;

implementation

uses
  System.SyncObjs,
  Atlas.IDE.Tracker.Issues.Providers.YouTrack,
  Atlas.Tests.Wait;

{ TTrackerVersions }

class function TTrackerVersions.Version(const AId, AName: string; AOpen, ADone,
  ABlocked: Integer): TAtlasTrackerVersion;
begin
  Result := Default(TAtlasTrackerVersion);
  Result.Id := AId;
  Result.Name := AName;
  Result.Page := 'https://firma.youtrack.cloud/issues?q=' + AName;
  Result.Counts.Open := AOpen;
  Result.Counts.Done := ADone;
  Result.Counts.Blocked := ABlocked;
end;

class function TTrackerVersions.YouTrack(const AVersions: TArray<TAtlasTrackerVersion>): TAtlasTrackerVersionSnapshot;
begin
  Result := Default(TAtlasTrackerVersionSnapshot);
  Result.Field.Id := '92-7';
  Result.Field.Name := 'Fix versions';
  Result.Field.LocalName := 'Beheben in';
  Result.Field.BundleId := '75-3';
  Result.Field.Multi := True;
  Result.Field.Query := 'Fix versions';
  Result.Versions := AVersions;
end;

function TTrackerVersions.Load(const ARequest: TAtlasTrackerVersionRequest;
  out ASnapshot: TAtlasTrackerVersionSnapshot; out AError: TAtlasCiFetchError): Boolean;
begin
  TInterlocked.Increment(FLoads);
  FRequest := ARequest;
  // Den Transport nicht über den Auftrag hinaus halten.
  FRequest.Call.Transport := nil;
  ASnapshot := FSnapshot;
  ASnapshot.Setting := ARequest.Setting;
  AError := FError;
  if Assigned(FOnLoad) then
  begin
    FOnLoad();
  end;
  Result := AError = TAtlasCiFetchError.None;
end;

function TTrackerVersions.OpenQuery(const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): string;
begin
  Result := '';
  if not FNoSearch then
  begin
    Result := 'offen in ' + AVersion.Name;
  end;
end;

function TTrackerVersions.OpenIssues(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion; AMax: Integer; out AIssues: TArray<TAtlasTrackerIssue>;
  out AError: TAtlasCiFetchError): Boolean;
begin
  AIssues := nil;
  AError := TAtlasCiFetchError.Network;
  Result := False;
end;

function TTrackerVersions.MoveOf(const AField: TAtlasTrackerVersionField; const AFrom, ATo: TAtlasTrackerVersion;
  const AKeys: TArray<string>): TAtlasTrackerVersionMove;
begin
  Result := Default(TAtlasTrackerVersionMove);
end;

function TTrackerVersions.MarkReleased(const ACall: TAtlasTrackerCall; const AField: TAtlasTrackerVersionField;
  const AVersion: TAtlasTrackerVersion): TAtlasTrackerWriteResult;
begin
  Inc(FMarks);
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
end;

{ TVersionBench }

constructor TVersionBench.Create;
begin
  inherited Create;
  FAccess := TTrackerVersions.Create;
  FAccessRef := FAccess;
  FAccess.Snapshot := TTrackerVersions.YouTrack([TTrackerVersions.Version('75-1', 'v2', 3, 7, 1),
    TTrackerVersions.Version('75-2', 'v3', 0, 4, 0)]);
  FPages := TTrackerPages.Create;
  FPagesRef := FPages;
  FTick := 1000;
  Switch('ATL');
end;

procedure TVersionBench.Switch(const AProject: string);
begin
  FTarget := TAtlasTrackerTarget.Create(TAtlasTrackerTarget.cYouTrack, cServer, AProject, 'for: me');
end;

procedure TVersionBench.Advance(AMinutes: Integer);
begin
  FTick := FTick + UInt64(AMinutes) * 60000;
end;

function TVersionBench.Settled(ALoads: Integer; const AIdle: TFunc<Boolean>): Boolean;
var
  mAccess: TTrackerVersions;
  mIdle: TFunc<Boolean>;
begin
  mAccess := FAccess;
  mIdle := AIdle;
  Result := TTestWait.Synchronized(
    function: Boolean
    begin
      Result := (mAccess.Loads = ALoads) and mIdle();
    end, 5000);
end;

procedure TVersionBench.AddAccess(var AHooks: TAtlasTrackerVersionQueryHooks);
var
  mBench: TVersionBench;
begin
  mBench := Self;
  AHooks.Target :=
    function(out ATarget: TAtlasTrackerTarget): Boolean
    begin
      Result := not mBench.FNoProject;
      if Result then
      begin
        ATarget := mBench.FTarget;
      end;
    end;
  AHooks.Provider :=
    function(const AName: string): IAtlasTrackerProvider
    begin
      Result := TAtlasYouTrackTracker.Create;
    end;
  AHooks.Transport :=
    function(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget): IAtlasCiTransport
    begin
      Result := nil;
      if not mBench.FNoToken then
      begin
        Result := mBench.FPagesRef;
      end;
    end;
  AHooks.Access :=
    function(AProvider: string): IAtlasTrackerVersions
    begin
      Result := nil;
      if AProvider = TAtlasTrackerTarget.cYouTrack then
      begin
        Result := mBench.FAccessRef;
      end;
    end;
  AHooks.VersionField :=
    function(ATarget: TAtlasTrackerTarget): string
    begin
      Result := mBench.FVersionField;
    end;
end;

function TVersionBench.Hooks: TAtlasTrackerVersionQueryHooks;
var
  mBench: TVersionBench;
begin
  mBench := Self;
  Result := Default(TAtlasTrackerVersionQueryHooks);
  AddAccess(Result);
  Result.Active :=
    function: Boolean
    begin
      Result := not mBench.FInactive;
    end;
  Result.Visible :=
    function: Boolean
    begin
      Result := not mBench.FHidden;
    end;
  Result.Tick :=
    function: UInt64
    begin
      Result := mBench.FTick;
    end;
  Result.Changed :=
    procedure
    begin
      Inc(mBench.FChanges);
    end;
end;

end.
