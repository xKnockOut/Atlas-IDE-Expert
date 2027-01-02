/// <summary>Prüfungen der Seite Issue-Tracker: Verbindung, Werte vom Tracker und Testabfrage.</summary>
/// <remarks>
/// Setzt IAtlasTrackerSettingsPlan um: Verbindung prüfen, Werte laden und Abfrage testen über Verbindungen, Ablauf und
/// Testabfrage des Features. Tokenstand, Tracker für die Werte und Protokollzeilen bestimmt diese Unit
/// selbst.</remarks>
unit Atlas.IDE.Tracker.Issues.Providers.SettingsPlan;

interface

uses
  Atlas.Plugin.CiBuild.Contract,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Connections,
  Atlas.IDE.Tracker.Issues.Contract.MyIssues,
  Atlas.IDE.Tracker.Issues.Contract.QueryTest,
  Atlas.IDE.Tracker.Issues.Contract.SettingsPlan,
  Atlas.IDE.Tracker.Issues.Contract.ValueSet,
  Atlas.IDE.Tracker.Issues.Contract.Ci;

type
  /// <summary>Setzt IAtlasTrackerSettingsPlan über die Rechenkerne des Features um.</summary>
  TAtlasTrackerSettingsPlan = class(TInterfacedObject, IAtlasTrackerSettingsPlan)
  public
    /// <inheritdoc/>
    function StateKey(const ATarget: TAtlasTrackerTarget): string;
    /// <inheritdoc/>
    function StateOf(AHasToken, AKnown: Boolean; const AKnownStatus: TAtlasTrackerTokenStatus):
      TAtlasTrackerTokenStatus;
    /// <inheritdoc/>
    function ValuesTarget(const ATarget: TAtlasTrackerTarget; ATeamConfigured: Boolean;
      const ATeam: TAtlasTrackerTarget): TAtlasTrackerTarget;
    /// <inheritdoc/>
    function QueryTarget(const AConnections: TArray<TAtlasTrackerConnection>; const AQuery: TAtlasTrackerQuery;
      out ATarget: TAtlasTrackerTarget): Boolean;
    /// <inheritdoc/>
    function TeamName(const AProject: string): string;
    /// <inheritdoc/>
    function CheckConnection(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; ANow: TDateTime): TAtlasTrackerTokenStatus;
    /// <inheritdoc/>
    function LoadValues(const AWriter: IAtlasTrackerWriter; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport; const AStateField, AProject: string): TAtlasTrackerValueSet;
    /// <inheritdoc/>
    function TestQuery(const AProvider: IAtlasTrackerProvider; const ATarget: TAtlasTrackerTarget;
      const ATransport: IAtlasCiTransport): TAtlasTrackerQueryTestResult;
    /// <inheritdoc/>
    function ErrorText(const AResult: TAtlasTrackerWriteResult): string;
    /// <inheritdoc/>
    function CheckedLog(AState: TAtlasTrackerTokenState): string;
    /// <inheritdoc/>
    function ValuesLog(AError: TAtlasCiFetchError; AStates: Integer): string;
    /// <inheritdoc/>
    function QueryLog(const AProvider: string; AOutcome: TAtlasTrackerQueryOutcome): string;
    /// <summary>Schlüssel des Tokenstands AState.</summary>
    class function TokenStateKey(AState: TAtlasTrackerTokenState): string; static;
    /// <summary>Schlüssel des Ergebnisses AOutcome einer Testabfrage.</summary>
    class function OutcomeKey(AOutcome: TAtlasTrackerQueryOutcome): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.Connections,
  Atlas.IDE.Tracker.Issues.Internals.Queries,
  Atlas.IDE.Tracker.Issues.Internals.QueryTest,
  Atlas.IDE.Tracker.Issues.Internals.Texts,
  Atlas.IDE.Tracker.Issues.Internals.Workflow;

const
  // Protokoll: anonym, nur Anbieter, Zustand und Anzahl.
  cLogValuesLoaded = 'Issue-Tracker: Werte geladen (%s, %d Zustände)'; // german-ok: Protokollzeile, unverändert
  cLogChecked = 'Issue-Tracker: Verbindung geprüft (%s)'; // german-ok: Protokollzeile, unverändert
  cLogQueryTested = 'Issue-Tracker: Abfrage getestet (%s, %s)'; // german-ok: Protokollzeile, unverändert
  cTrackerStateKeys: array[TAtlasTrackerTokenState] of string = ('missing', 'saved', 'verified', 'rejected',
    'unreachable', 'unexpected');
  cOutcomeKeys: array[TAtlasTrackerQueryOutcome] of string = ('found', 'empty', 'noToken', 'notConfigured',
    'rejected', 'projectUnknown', 'queryRejected', 'unreadable', 'serverError', 'unreachable', 'rateLimited');

{ TAtlasTrackerSettingsPlan }

function TAtlasTrackerSettingsPlan.StateKey(const ATarget: TAtlasTrackerTarget): string;
begin
  Result := LowerCase(ATarget.CredentialTarget);
end;

function TAtlasTrackerSettingsPlan.StateOf(AHasToken, AKnown: Boolean;
  const AKnownStatus: TAtlasTrackerTokenStatus): TAtlasTrackerTokenStatus;
begin
  if not AHasToken then
  begin
    Result := TAtlasTrackerTokenStatus.Stored(False);
  end
  else if AKnown then
  begin
    Result := AKnownStatus;
  end
  else
  begin
    Result := TAtlasTrackerTokenStatus.Stored(True);
  end;
end;

function TAtlasTrackerSettingsPlan.ValuesTarget(const ATarget: TAtlasTrackerTarget; ATeamConfigured: Boolean;
  const ATeam: TAtlasTrackerTarget): TAtlasTrackerTarget;
begin
  Result := ATarget;
  if ATeamConfigured and SameText(ATeam.Provider, ATarget.Provider) and SameText(ATeam.Server, ATarget.Server) then
  begin
    Result := ATeam;
  end;
end;

function TAtlasTrackerSettingsPlan.QueryTarget(const AConnections: TArray<TAtlasTrackerConnection>;
  const AQuery: TAtlasTrackerQuery; out ATarget: TAtlasTrackerTarget): Boolean;
begin
  Result := TAtlasTrackerQueries.TargetOf(AConnections, AQuery, ATarget);
end;

function TAtlasTrackerSettingsPlan.TeamName(const AProject: string): string;
begin
  Result := ChangeFileExt(ExtractFileName(AProject), '');
end;

class function TAtlasTrackerSettingsPlan.TokenStateKey(AState: TAtlasTrackerTokenState): string;
begin
  Result := cTrackerStateKeys[AState];
end;

class function TAtlasTrackerSettingsPlan.OutcomeKey(AOutcome: TAtlasTrackerQueryOutcome): string;
begin
  Result := cOutcomeKeys[AOutcome];
end;

function TAtlasTrackerSettingsPlan.CheckedLog(AState: TAtlasTrackerTokenState): string;
begin
  Result := Format(cLogChecked, [TokenStateKey(AState)], TFormatSettings.Invariant);
end;

function TAtlasTrackerSettingsPlan.ValuesLog(AError: TAtlasCiFetchError; AStates: Integer): string;
begin
  Result := Format(cLogValuesLoaded, [TAtlasCiBuild.ErrorKey(AError), AStates], TFormatSettings.Invariant);
end;

function TAtlasTrackerSettingsPlan.QueryLog(const AProvider: string; AOutcome: TAtlasTrackerQueryOutcome):
  string;
begin
  Result := Format(cLogQueryTested, [AProvider, OutcomeKey(AOutcome)], TFormatSettings.Invariant);
end;

function TAtlasTrackerSettingsPlan.CheckConnection(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport;
  ANow: TDateTime): TAtlasTrackerTokenStatus;
begin
  Result := TAtlasTrackerConnections.Check(AProvider, ATarget, ATransport, ANow);
end;

function TAtlasTrackerSettingsPlan.LoadValues(const AWriter: IAtlasTrackerWriter; const ATarget: TAtlasTrackerTarget;
  const ATransport: IAtlasCiTransport; const AStateField, AProject: string): TAtlasTrackerValueSet;
begin
  Result := TAtlasTrackerWorkflow.LoadValues(AWriter, ATarget, ATransport, AStateField, AProject);
end;

function TAtlasTrackerSettingsPlan.TestQuery(const AProvider: IAtlasTrackerProvider;
  const ATarget: TAtlasTrackerTarget; const ATransport: IAtlasCiTransport): TAtlasTrackerQueryTestResult;
begin
  Result := TAtlasTrackerQueryTest.Run(AProvider, ATarget, ATransport);
end;

function TAtlasTrackerSettingsPlan.ErrorText(const AResult: TAtlasTrackerWriteResult): string;
begin
  Result := TAtlasWorkflowMessages.WriteError('', AResult);
end;

end.
