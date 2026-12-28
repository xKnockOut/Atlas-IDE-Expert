/// <summary>Dienst der Code-Abfragen je Arbeitsbereich (#1351) für IDE-Fenster, MCP, Kommandozeile und Regeln, mit
/// Zwischenspeicher der Ergebnisse.</summary>
/// <remarks>
/// Code-Abfragen je Arbeitsbereich (#1351) für IDE-Fenster, MCP query_code,
/// --query und die Regeln query:&lt;name&gt;: ein Dienst, dieselben Zahlen.
///
/// Ein Ergebnis gilt, solange Index-Generation, Umfang und Anfrage gleich
/// bleiben; so rechnet eine gespeicherte Abfrage mit failIfAny einmal je
/// Index-Stand, nicht je geprüfter Datei. Abgebrochene Läufe merkt der Dienst
/// sich nicht. Rechnen läuft ohne Sperre im Thread des Aufrufers; die Sperre
/// schützt nur den Zwischenspeicher. Die Metriken unveränderter Dateien hält
/// ein TMetricsCollector über alle Abfragen.</remarks>
unit Atlas.Common.Query.Service;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Metrics.Collector,
  Atlas.Common.Query.Contract;

type
  /// <summary>Aktuelle Datenquelle (Index, Umfang, Lesen, Aufrufhierarchie); False, wenn es keine gibt (Projekt
  /// lädt noch nicht).</summary>
  TQuerySourceFunc = reference to function(out ASource: TQuerySource): Boolean;

  TCodeQueryService = class(TInterfacedObject, ICodeQueries)
  private type
    TEntry = record
      Generation: Int64;
      Scope: string;
      Result: TQueryResult;
    end;
  private const
    /// <summary>Höchstzahl gemerkter Ergebnisse; darüber beginnt der Speicher von vorn.</summary>
    cMaxEntries = 64;
  private
    FSourceOf: TQuerySourceFunc;
    FCollector: TMetricsCollector;
    FLock: TObject;
    FCache: TDictionary<string, TEntry>;
    FComputations: Integer;
  public
    /// <summary>ASourceOf liefert bei jedem Aufruf die aktuelle Datenquelle; der Dienst legt Metriksammler und
    /// Ergebnisspeicher an.</summary>
    constructor Create(const ASourceOf: TQuerySourceFunc);
    destructor Destroy; override;
    /// <inheritdoc/>
    /// <remarks>Ohne Datenquelle ein Fehlerergebnis; abgebrochene Läufe werden nicht gemerkt.</remarks>
    function Execute(const ARequest: TQueryRequest): TQueryResult;
    /// <summary>Wie oft wirklich gerechnet wurde (Tests, Diagnoselog).</summary>
    function Computations: Integer;
    /// <summary>Schlüssel des Umfangs: Wurzel und Dateien, sortiert und klein.</summary>
    class function ScopeKey(const ASource: TQuerySource): string; static;
  end;

implementation

uses
  Atlas.Common.Query.Engine,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Locked,
  Atlas.Text.PathKeys;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TQueryServiceText = (NoProjectLoaded);

const
  cTexts: array[TQueryServiceText] of TAtlasText = (
    (De: 'Kein Projekt geladen'; En: 'No project loaded'));

{$SCOPEDENUMS OFF}

/// <summary>Abbruch, sobald AFirst oder ASecond ihn meldet; eigene Routine, damit die Methodenreferenz keinen
/// Rahmen von Execute festhält.</summary>
function CombinedCancel(const AFirst, ASecond: TQueryCancelled): TQueryCancelled;
begin
  // Result zuweisen statt Exit(ASecond): Delphi riefe die Methodenreferenz dort auf (E2010).
  Result := ASecond;
  if not Assigned(AFirst) then
  begin
    Exit;
  end;
  Result :=
    function: Boolean
    begin
      Result := AFirst() or ASecond();
    end;
end;

{ TCodeQueryService }

constructor TCodeQueryService.Create(const ASourceOf: TQuerySourceFunc);
begin
  inherited Create;
  FSourceOf := ASourceOf;
  FCollector := TMetricsCollector.Create;
  FLock := TObject.Create;
  FCache := TDictionary<string, TEntry>.Create;
end;

destructor TCodeQueryService.Destroy;
begin
  FCache.Free;
  FLock.Free;
  FCollector.Free;
  inherited;
end;

function TCodeQueryService.Execute(const ARequest: TQueryRequest): TQueryResult;
var
  mSource: TQuerySource;
  mKey, mScope: string;
  mGeneration: Int64;
  mEntry: TEntry;
begin
  if not (Assigned(FSourceOf) and FSourceOf(mSource)) or (mSource.Index = nil) then
  begin
    Result := Default(TQueryResult);
    Result.Query := ARequest.Query;
    Result.Error := cTexts[TQueryServiceText.NoProjectLoaded].Text;
    Exit;
  end;
  mKey := ARequest.Query + #1 + string.Join(#2, ARequest.Fields) + #1 + IntToStr(ARequest.Limit) + #1 +
    IntToStr(ARequest.Members) + #1 + BoolToStr(Assigned(ARequest.Findings), True);
  mScope := ScopeKey(mSource);
  mGeneration := mSource.Index.Generation;
  System.TMonitor.Enter(FLock);
  try
    if FCache.TryGetValue(mKey, mEntry) and (mEntry.Generation = mGeneration) and (mEntry.Scope = mScope) then
    begin
      Exit(mEntry.Result);
    end;
  finally
    System.TMonitor.Exit(FLock);
  end;
  if Assigned(ARequest.Cancelled) then
  begin
    mSource.Cancelled := CombinedCancel(mSource.Cancelled, ARequest.Cancelled);
  end;
  if Assigned(ARequest.Findings) then
  begin
    mSource.Findings := ARequest.Findings;
  end;
  Result := TCodeQueryEngine.Run(mSource, ARequest, FCollector);
  // Abgebrochene Läufe nicht merken: Der nächste Aufruf soll rechnen.
  if Result.Failed and (Result.ErrorColumn = 0) then
  begin
    Exit;
  end;
  mEntry.Generation := mGeneration;
  mEntry.Scope := mScope;
  mEntry.Result := Result;
  System.TMonitor.Enter(FLock);
  try
    Inc(FComputations);
    if (FCache.Count >= cMaxEntries) and not FCache.ContainsKey(mKey) then
    begin
      FCache.Clear;
    end;
    FCache.AddOrSetValue(mKey, mEntry);
  finally
    System.TMonitor.Exit(FLock);
  end;
end;

function TCodeQueryService.Computations: Integer;
begin
  Result := TTextLocked.ReadMonitored<Integer>(FLock, FComputations);
end;

class function TCodeQueryService.ScopeKey(const ASource: TQuerySource): string;
var
  mFiles: TArray<string>;
begin
  mFiles := Copy(ASource.Files);
  TArray.Sort<string>(mFiles);
  Result := TPathKeys.KeyOf(ASource.Root) + LowerCase(#1 + string.Join(#2, mFiles) + #1 +
    string.Join(#2, ASource.Namespaces));
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Query.Service', cTexts);

end.
