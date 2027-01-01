/// <summary>--query: Code-Abfrage über das Ziel als Text, JSON oder CSV.</summary>
/// <remarks>
/// Host-Rolle Core: --query (#1351). Code-Abfrage über das Ziel aus --check (sonst den aktuellen Ordner) mit
/// Symbolindex wie --check; Ergebnis als Text, JSON oder CSV (--format) auf stdout bzw. in --output. "@name" führt
/// eine gespeicherte Abfrage aus. Das Feld findings der Menge usages (#3924) prüft die gefragten Dateien mit den
/// Regeln wie --check (Profil, --rules und --min-severity), ohne Baseline.</remarks>
unit Core.Linter.Query;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Findings.Filter,
  Atlas.Common.Query.Contract,
  Core.CommandLine,
  Core.Linter.Host;

type
  /// <summary>Abfrage nach dem Auflösen gespeicherter Abfragen.</summary>
  TLinterQueryText = record
    Text: string;
    FailOnMatch: Boolean;
  end;

  /// <summary>Worüber eine Abfrage ohne Projekt läuft und wie das Feld findings prüft.</summary>
  TLinterQueryScope = record
    /// <summary>Ordner der Einstellungen.</summary>
    ConfigRoot: string;
    /// <summary>Datei oder Ordner wie bei --check.</summary>
    Target: string;
    Settings: TServerSettings;
    /// <summary>Welche Befunde findings zählt (--rules, --min-severity); Default = alle.</summary>
    Filter: TFindingFilter;
    /// <summary>Umfang ohne Filter.</summary>
    class function Create(const AConfigRoot, ATarget: string; const ASettings: TServerSettings): TLinterQueryScope;
      static;
  end;

  TLinterQuery = class
  public
    /// <summary>Exit-Code 0; 1 mit --fail-on-match (oder failIfAny der gespeicherten Abfrage), wenn sie etwas
    /// findet; 3 bei einem Fehler in der Abfrage, bei Aufruffehlern und bei query.enabled aus.</summary>
    class function Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer; static;
    /// <summary>"@name" aus ASettings.Queries, sonst AText (auch mitgelieferte Kurzformen wie @examples); False,
    /// wenn es die gespeicherte Abfrage nicht gibt.</summary>
    class function Resolve(const AText: string; AFailOnMatch: Boolean; const ASettings: TServerSettings;
      out AQuery: TLinterQueryText): Boolean; static;
    /// <summary>Abfrage über die Dateien von AScope ohne Projekt: Index aus denselben Dateien wie --check.</summary>
    class function InFolder(const AScope: TLinterQueryScope; const AQuery: string; const AHost: TCoreLinterHost):
      TQueryResult; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Index.Contract,
  Atlas.Common.Query.Requests,
  Atlas.Common.Query.Language,
  Atlas.Common.Query.Output,
  Atlas.Common.Query.Service,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Findings.Output,
  Atlas.Common.Findings.Contract.Scopes,
  Atlas.Common.Projects.Facts,
  Atlas.Common.Projects.PackageReader,
  Core.WorkspaceGroup,
  Core.Linter.Output,
  Core.Linter.Settings,
  Core.Linter.Files,
  Core.Linter.Index,
  Atlas.Common.Localization.Texts,
  Core.Workspace.Listings,
  Atlas.Common.Semantics.References.Settings,
  Atlas.Common.Query.Settings,
  Atlas.Common.Query.SavedQueries.Settings,
  Atlas.Common.Documents.Contract;

type
{$SCOPEDENUMS ON}
  TLinterQueryMessage = (NoSavedQuery, Off, Formats);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TLinterQueryMessage] of TAtlasText = (
    (De: 'Keine gespeicherte Abfrage "%s" in atlas.json (queries)';
    En: 'No saved query "%s" in atlas.json (queries)'),
    (De: 'Code-Abfragen sind ausgeschaltet (query.enabled in atlas.json bzw. settings.json)';
    En: 'Code queries are turned off (query.enabled in atlas.json or settings.json)'),
    (De: '--query gibt es mit --format text (Standard), json oder csv';
    En: '--query exists with --format text (default), json or csv'));

{ TLinterQueryScope }

class function TLinterQueryScope.Create(const AConfigRoot, ATarget: string; const ASettings: TServerSettings):
  TLinterQueryScope;
begin
  Result := Default(TLinterQueryScope);
  Result.ConfigRoot := AConfigRoot;
  Result.Target := ATarget;
  Result.Settings := ASettings;
end;

{ TLinterQuery }

class function TLinterQuery.Resolve(const AText: string; AFailOnMatch: Boolean; const ASettings: TServerSettings;
  out AQuery: TLinterQueryText): Boolean;
var
  mSaved: TSavedQuery;
  mName: string;
begin
  AQuery.Text := Trim(AText);
  AQuery.FailOnMatch := AFailOnMatch;
  Result := not AQuery.Text.StartsWith('@');
  if Result then
  begin
    Exit;
  end;
  mName := Copy(AQuery.Text, 2, MaxInt);
  for mSaved in TSavedQuerySettings.From(ASettings).Items do
  begin
    if not Result and SameText(mSaved.Name, mName) then
    begin
      AQuery.Text := mSaved.Query;
      AQuery.FailOnMatch := AQuery.FailOnMatch or mSaved.FailIfAny;
      Result := True;
    end;
  end;
  // Mitgelieferte Kurzform wie "@examples TFoo" (#3924): die Auswertung schreibt sie aus.
  Result := Result or TQueryParser.IsBuiltin(AQuery.Text);
  if not Result then
  begin
    TLinterOutput.Error(cTexts[TLinterQueryMessage.NoSavedQuery].Fmt([mName]));
  end;
end;

/// <summary>Eingaben der Abfrage-Datenquelle für --check: ohne Namensräume und Nachladen von Units.</summary>
function QueryInput(const AIndex: ISymbolIndex; const ARoot: string; const AFiles: TArray<string>;
  const AEncodings: IFileEncodings): TQueryRequestInput;
begin
  // Ohne Quelle: Der Ordner-Lauf kennt kein Projekt, es gelten die Vordefinitionen.
  Result := Default(TQueryRequestInput);
  Result.Index := AIndex;
  Result.Root := ARoot;
  Result.Files := AFiles;
  Result.ReadText := TCoreFileAccess.ReadTextFunc(AEncodings);
end;

/// <summary>Abfragedienst über AIndex und AFiles; eigene Routine, damit der Dienst nicht den Rahmen festhält, in
/// dem er liegt (Leck).</summary>
function FolderQueries(const AIndex: ISymbolIndex; const ARoot: string; const AFiles: TArray<string>;
  const AReferences: TReferenceSettings; const AEncodings: IFileEncodings): ICodeQueries;
var
  mEncodings: IFileEncodings;
begin
  mEncodings := AEncodings;
  Result := TCodeQueryService.Create(
    function(out AQuerySource: TQuerySource): Boolean
    begin
      AQuerySource := TQueryRequests.Source(QueryInput(AIndex, ARoot, AFiles, mEncodings), AReferences);
      Result := True;
    end);
end;

type
  /// <summary>Was die Regeln für das Feld findings brauchen; die Dateien und die Projektdaten erst, wenn eine Abfrage
  /// danach fragt.</summary>
  TFindingsInput = record
    Scope: TLinterQueryScope;
    Host: TCoreLinterHost;
    /// <summary>Arbeitsbereiche mit Index; nil ohne Projekt.</summary>
    Group: TCoreWorkspaceGroup;
    /// <summary>Dateien des Ziels, der Ordner, zu dem ihre Pfade relativ sind, und ihre Quellen; ab CollectFiles.
    /// </summary>
    Files: TArray<string>;
    Root: string;
    Sources: TPascalSourceFunc;
    /// <summary>Ab LoadProjects: Ordner der atlas.json (die Regeln bekommen Pfade relativ dazu), Packages und
    /// Programme des Ziels.</summary>
    Loaded: Boolean;
    RulesRoot: string;
    Packages: TArray<TPackageSource>;
    Programs: TArray<TProgramFacts>;
    /// <summary>Sucht die Dateien des Ziels, einmal.</summary>
    procedure CollectFiles;
    /// <summary>Liest die Projektdaten für die Regeln, einmal; sucht vorher die Dateien.</summary>
    procedure LoadProjects;
    /// <summary>Zeilen der Befunde in der Datei AFileName wie --check mit dem Filter, ohne Baseline.</summary>
    function LinesOf(const AFileName: string): TArray<Integer>;
  end;

procedure TFindingsInput.CollectFiles;
begin
  if not Assigned(Sources) then
  begin
    Files := TLinterFiles.Collect(Scope.Target, Scope.Settings, Host.InstalledVersions, Host.Encodings, Root, Sources);
  end;
end;

procedure TFindingsInput.LoadProjects;
begin
  if Loaded then
  begin
    Exit;
  end;
  CollectFiles;
  RulesRoot := TLinterSettings.ConfigFolderOf(Scope.ConfigRoot);
  Packages := TLinterFiles.Packages(Files, Host.Encodings);
  Programs := TProjectFacts.ProgramsOf(TLinterFiles.Programs(Files, Host.Encodings));
  Loaded := True;
end;

function TFindingsInput.LinesOf(const AFileName: string): TArray<Integer>;
var
  mText: string;
  mFindings: TArray<TRuleFinding>;
  mScopes: TFindingScopes;
  mIndex: Integer;
begin
  Result := nil;
  LoadProjects;
  if Assigned(Sources) and TLinterFiles.ReadText(AFileName, Host.Encodings, mText) then
  begin
    mFindings := Scope.Filter.Apply(Host.Rules.CheckAll(Scope.Settings, TLinterFiles.RulePathOf(RulesRoot, AFileName,
      ExtractRelativePath(IncludeTrailingPathDelimiter(Root), AFileName)), mText,
      TLinterIndex.ProjectOf(AFileName, Packages, Programs, Group, Host.Encodings), Sources(AFileName), mScopes));
    SetLength(Result, Length(mFindings));
    for mIndex := 0 to High(mFindings) do
    begin
      Result[mIndex] := mFindings[mIndex].Range.StartPos.Line;
    end;
  end;
end;

/// <summary>Zeilen der Befunde je Datei; nil, wenn der Host keine Regeln hat. Geprüft wird erst, wenn die Abfrage
/// nach den Befunden einer Datei fragt.</summary>
function FindingLines(const AInput: TFindingsInput): TQueryFindingsFunc;
var
  mInput: TFindingsInput;
begin
  Result := nil;
  if not Assigned(AInput.Host.Rules.CheckAll) then
  begin
    Exit;
  end;
  mInput := AInput;
  Result :=
    function(const AFileName: string): TArray<Integer>
    begin
      Result := mInput.LinesOf(AFileName);
    end;
end;

/// <summary>Anfrage AQuery ohne Grenze, mit den Befunden aus AInput.</summary>
function RequestOf(const AQuery: string; const AInput: TFindingsInput): TQueryRequest;
begin
  Result := TQueryRequest.Create(AQuery, 0);
  Result.Findings := FindingLines(AInput);
end;

/// <summary>Eingaben des Felds findings für AScope; AGroup ist nil ohne Projekt.</summary>
function InputOf(const AScope: TLinterQueryScope; const AHost: TCoreLinterHost; AGroup: TCoreWorkspaceGroup):
  TFindingsInput;
begin
  Result := Default(TFindingsInput);
  Result.Scope := AScope;
  Result.Host := AHost;
  Result.Group := AGroup;
end;

class function TLinterQuery.InFolder(const AScope: TLinterQueryScope; const AQuery: string;
  const AHost: TCoreLinterHost): TQueryResult;
var
  mInput: TFindingsInput;
begin
  mInput := InputOf(AScope, AHost, nil);
  mInput.CollectFiles;
  Result := FolderQueries(TLinterFiles.IndexOf(mInput.Files, mInput.Sources, AHost.Encodings), mInput.Root,
    mInput.Files,
    TReferenceSettings.From(AScope.Settings), AHost.Encodings).Execute(RequestOf(AQuery, mInput));
end;

/// <summary>Führt AQuery aus: mit Projekt über den Index der Gruppe, ohne über die Dateien des Ziels.</summary>
function Execute(const AOptions: TCommandLineOptions; const AScope: TLinterQueryScope; const AQuery: string;
  const AHost: TCoreLinterHost): TQueryResult;
var
  mGroup: TCoreWorkspaceGroup;
  mTimings: TCheckTimings;
begin
  // Die Abfrage misst nicht (--timings gilt nur für die Prüfung).
  mTimings := Default(TCheckTimings);
  mGroup := TLinterIndex.Load(AOptions, AScope.ConfigRoot, mTimings, nil, AHost);
  try
    if Length(mGroup.AllFiles) > 0 then
    begin
      Result := mGroup.Queries.Execute(RequestOf(AQuery, InputOf(AScope, AHost, mGroup)));
    end
    else
    begin
      // Ohne Projekt die Dateien des Ziels wie --check und --architecture, in einem eigenen Index.
      Result := TLinterQuery.InFolder(AScope, AQuery, AHost);
    end;
  finally
    TLinterIndex.Release(mGroup);
  end;
end;

/// <summary>Einstellungen laden, Abfrage auflösen, ausführen und ausgeben; Exit-Code.</summary>
function Answer(const AOptions: TCommandLineOptions; const ATarget: TLinterTarget;
  AFormat: TQueryOutputFormat; const AHost: TCoreLinterHost): Integer;
var
  mSettings: TServerSettings;
  mScope: TLinterQueryScope;
  mQuery: TLinterQueryText;
  mResult: TQueryResult;
begin
  mSettings := TLinterSettings.Load(ATarget.ConfigRoot);
  if not TQuerySettings.From(mSettings).Enabled then
  begin
    TLinterOutput.Error(cTexts[TLinterQueryMessage.Off].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  AHost.Encodings.SetFolder(ATarget.ConfigRoot, mSettings.DefaultEncoding);
  // Wie --check: Profil und Filter der Kommandozeile gelten für das Feld findings.
  TLinterSettings.ApplyProfile(AOptions, mSettings);
  if not TLinterQuery.Resolve(AOptions.QueryText, AOptions.FailOnMatch, mSettings, mQuery) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  mScope := TLinterQueryScope.Create(ATarget.ConfigRoot, ATarget.Target, mSettings);
  mScope.Filter := TLinterSettings.FilterOf(AOptions);
  mResult := Execute(AOptions, mScope, mQuery.Text, AHost);
  if mResult.Failed then
  begin
    TLinterOutput.Error(TQueryOutput.ErrorText(mResult));
    Exit(TFindingsOutput.cExitFailure);
  end;
  TLinterOutput.Write(AOptions, TQueryOutput.Render(mResult, AFormat));
  Result := TFindingsOutput.cExitClean;
  if mQuery.FailOnMatch and (mResult.Total > 0) then
  begin
    Result := TFindingsOutput.cExitFindings;
  end;
end;

class function TLinterQuery.Run(const AOptions: TCommandLineOptions; const AHost: TCoreLinterHost): Integer;
var
  mFormat: TQueryOutputFormat;
  mTarget: TLinterTarget;
begin
  TLinterOutput.Warnings(AOptions);
  if not TQueryOutput.TryParseFormat(AOptions.FormatText, TQueryOutputFormat.Text, mFormat) or
    (mFormat = TQueryOutputFormat.Markdown) then
  begin
    TLinterOutput.Error(cTexts[TLinterQueryMessage.Formats].Text);
    Exit(TFindingsOutput.cExitFailure);
  end;
  if not TLinterTarget.ResolveOrCurrent(AOptions.CheckTarget, mTarget) then
  begin
    Exit(TFindingsOutput.cExitFailure);
  end;
  try
    Result := Answer(AOptions, mTarget, mFormat, AHost);
  except
    on E: Exception do
    begin
      TLinterOutput.Error(E.Message);
      Result := TFindingsOutput.cExitFailure;
    end;
  end;
end;

initialization
  TAtlasTextTables.Add('Core.Linter.Query', cTexts);

end.
