/// <summary>Versionen eines Trackers für Tests: fester Stand, ohne Netz.</summary>
/// <remarks>
/// TTrackerVersions liefert den gesetzten Stand oder Fehler und zählt die Abfragen; OnLoad läuft vor jeder Antwort im
/// Hintergrund (Warten, Ausnahme). Geschrieben wird nichts: Jeder Versuch schlägt fehl.</remarks>
unit Atlas.IDE.Tracker.Issues.VersionsLoad.TestSupport;

interface

uses
  System.SysUtils,
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Versions;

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
    /// <summary>Letzter Auftrag an Load.</summary>
    FRequest: TAtlasTrackerVersionRequest;
    /// <summary>Läuft bei jeder Abfrage; nil ohne.</summary>
    FOnLoad: TProc;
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
    /// <summary>Antwort von Load, wenn Error None ist.</summary>
    property Snapshot: TAtlasTrackerVersionSnapshot read FSnapshot write FSnapshot;
    /// <summary>Fehler von Load; None = Erfolg.</summary>
    property Error: TAtlasCiFetchError read FError write FError;
    /// <summary>Zahl der Abfragen.</summary>
    property Loads: Integer read FLoads;
    /// <summary>Letzter Auftrag an Load.</summary>
    property Request: TAtlasTrackerVersionRequest read FRequest;
    /// <summary>Läuft bei jeder Abfrage im Hintergrund; nil ohne.</summary>
    property OnLoad: TProc read FOnLoad write FOnLoad;
  end;

implementation

uses
  System.SyncObjs;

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
  Result := 'offen in ' + AVersion.Name;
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
  Result := TAtlasTrackerWriteResult.Failed(TAtlasCiFetchError.Network, 0, '');
end;

end.
