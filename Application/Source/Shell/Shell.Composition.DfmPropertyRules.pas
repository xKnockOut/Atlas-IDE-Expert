/// <summary>Befehl „Eigenschaftsregeln anwenden“ der Komposition: Befunde der Regel dfm-property als
/// WorkspaceEdit.</summary>
/// <remarks>
/// Befehl „Eigenschaftsregeln anwenden“ (#309) der Komposition: Units im Bereich form, project oder group und die
/// Befunde nur der Regel dfm-property, daraus ein WorkspaceEdit über die Formulardateien.</remarks>
unit Shell.Composition.DfmPropertyRules;

interface

uses
  Atlas.Common.Logging.Contract,
  Rules.Contract,
  Shell.Composition.Workspaces,
  Shell.Composition.RuleContext,
  Atlas.Common.Semantics.References,
  Atlas.Common.Findings.Contract,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  /// <summary>Was der Befehl von der Komposition braucht.</summary>
  TShellDfmPropertyRulesServices = record
    Logger: ILogger;
    Workspaces: TShellWorkspaceRegistry;
    RuleContext: TShellRuleContext;
    ReadText: TReferenceReadText;
  end;

  /// <summary>Wendet die Eigenschaftsregeln auf Formulardateien an.</summary>
  TShellDfmPropertyRules = class
  public
    /// <summary>Befehl zum Anmelden; ins Log gehen nur Zahlen, keine Pfade (#647).</summary>
    class function NewFeature(const AServices: TShellDfmPropertyRulesServices): IServerCommandFeature; static;
    /// <summary>Units im Bereich form, project oder group zur Unit AFileName.</summary>
    class function UnitsFor(const AServices: TShellDfmPropertyRulesServices; const AFileName, AScope: string):
      TArray<string>; static;
    /// <summary>Befunde nur der Regel dfm-property für eine Unit mit Formulardatei.</summary>
    class function FindingsFor(const AServices: TShellDfmPropertyRulesServices; const AFileName: string;
      out AFindings: TArray<TRuleFinding>): Boolean; static;
    /// <summary>Nur die Regeln mit der Kennung AId.</summary>
    class function RulesWithId(const ARules: TArray<IRule>; const AId: string): TArray<IRule>; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.SysUtils,
  System.JSON,
  Atlas.Common.Documents.Uris,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Rules.Contract.CheckContext,
  Shell.Composition.Rules,
  Lsp.Adapters.DfmPropertyRules,
  Core.Workspace,
  Adapters.JsonRpc.CommandLog;

/// <summary>UnitsFor als Methodenreferenz (eigene Routine: kein gemeinsamer Rahmen mit dem Aufrufer).</summary>
function UnitsOf(const AServices: TShellDfmPropertyRulesServices): TDfmRulesUnitsFunc;
begin
  Result :=
    function(const AFileName, AScope: string): TArray<string>
    begin
      Result := TShellDfmPropertyRules.UnitsFor(AServices, AFileName, AScope);
    end;
end;

/// <summary>FindingsFor als Methodenreferenz.</summary>
function CheckOf(const AServices: TShellDfmPropertyRulesServices): TDfmRulesCheckFunc;
begin
  Result :=
    function(const AFileName: string; out AFindings: TArray<TRuleFinding>): Boolean
    begin
      Result := TShellDfmPropertyRules.FindingsFor(AServices, AFileName, AFindings);
    end;
end;

/// <summary>Protokollzeile: Zahl der Änderungen und der Formulardateien im WorkspaceEdit.</summary>
function ProposedLine(AAnswer: TJSONObject; AElapsedMs: Int64): string;
var
  mChanges: TJSONArray;
  mChange: TJSONValue;
  mEdits: Integer;
begin
  mEdits := 0;
  mChanges := AAnswer.GetValue<TJSONArray>('documentChanges');
  for mChange in mChanges do
  begin
    mEdits := mEdits + mChange.GetValue<TJSONArray>('edits').Count;
  end;
  Result := Format('Eigenschaftsregeln: %d Änderungen in %d Formulardateien vorgeschlagen', [mEdits, mChanges.Count]);
end;

{ TShellDfmPropertyRules }

class function TShellDfmPropertyRules.NewFeature(
  const AServices: TShellDfmPropertyRulesServices): IServerCommandFeature;
begin
  Result := TLoggedServerFeature.Create(TLspDfmPropertyRules.Create(UnitsOf(AServices), CheckOf(AServices)),
    TLspDfmPropertyRules.cCommand, AServices.Logger, ProposedLine);
end;

class function TShellDfmPropertyRules.UnitsFor(const AServices: TShellDfmPropertyRulesServices;
  const AFileName, AScope: string): TArray<string>;
var
  mWorkspace, mPicked: TCoreWorkspace;
begin
  if SameText(AScope, TLspDfmPropertyRules.cScopeForm) then
  begin
    Result := TArray<string>.Create(AFileName);
    Exit;
  end;
  Result := nil;
  System.TMonitor.Enter(AServices.Workspaces.Lock);
  try
    mPicked := AServices.Workspaces.Pick(AFileName);
    for mWorkspace in AServices.Workspaces.Items do
    begin
      if SameText(AScope, TLspDfmPropertyRules.cScopeGroup) or (mWorkspace = mPicked) then
      begin
        Result := Result + mWorkspace.State.ProjectFiles;
      end;
    end;
  finally
    System.TMonitor.Exit(AServices.Workspaces.Lock);
  end;
end;

class function TShellDfmPropertyRules.FindingsFor(const AServices: TShellDfmPropertyRulesServices;
  const AFileName: string; out AFindings: TArray<TRuleFinding>): Boolean;
var
  mContext: TRuleCheckContext;
  mText: string;
  mTree: TSyntaxTree;
begin
  AFindings := nil;
  Result := SameText(ExtractFileExt(AFileName), '.pas') and
    AServices.RuleContext.RuleContextFor(TDocumentUris.FromPath(AFileName), mContext) and
    (mContext.FormFile <> '') and AServices.ReadText(AFileName, mText);
  if not Result then
  begin
    Exit;
  end;
  // Nur dfm-property; TRuleCheckContext.Findings zieht die Baseline nicht ab, der Befehl korrigiert alle Verstöße.
  mContext.Rules := RulesWithId(mContext.Rules, TLspDfmPropertyRules.cRuleId);
  mTree := TSyntaxTreeCache.ParseFile(AFileName, mText);
  try
    AFindings := TShellRules.Checks.Findings(mContext, mText, TSyntaxTree.HandleOf(mTree));
  finally
    mTree.Free;
  end;
end;

class function TShellDfmPropertyRules.RulesWithId(const ARules: TArray<IRule>; const AId: string): TArray<IRule>;
var
  mRule: IRule;
begin
  Result := nil;
  for mRule in ARules do
  begin
    if SameText(mRule.Descriptor.Id, AId) then
    begin
      Result := Result + [mRule];
    end;
  end;
end;

end.
