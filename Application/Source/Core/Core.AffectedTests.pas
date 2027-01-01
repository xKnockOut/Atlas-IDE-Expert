/// <summary>Betroffene Tests einer Änderung für --affected-tests, get_affected_tests und atlas/affectedTests.</summary>
/// <remarks>
/// Host-Rolle Core: betroffene Tests einer Änderung (#1353) für
/// --affected-tests, das MCP-Werkzeug get_affected_tests und die LSP-Anfrage
/// atlas/affectedTests. Holt den Unterschied wie --changed über TVcsChanges
/// (Git oder SVN nach vcs.provider, mit geänderten Zeilen) und übergibt ihn an
/// TAffectedTests.Determine.
///
/// Basis: '' = Vorgabe, bei Git die Merge-Base mit main, bei SVN BASE. Eine
/// eigene Basis vergleicht bei Git mit der Merge-Base dieser Basis und HEAD,
/// bei SVN mit der Revision. Mit IncludeUncommitted zählen Index,
/// Arbeitsverzeichnis und neue Dateien mit (bei SVN die unversionierten).
/// tests.affected = false: EAffectedTestsOff.</remarks>
unit Core.AffectedTests;

interface

uses
  Atlas.Common.Pascal.Contract,
  System.SysUtils,
  Atlas.Common.Architecture.UsesService,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Semantics.Impact,
  Atlas.Common.Testing.AffectedTests,
  Atlas.Common.Testing.AffectedTests.Types,
  Core.VersionControlChanges,
  Atlas.Common.Semantics.References,
  Atlas.Common.Documents.Contract;

type
  /// <summary>tests.affected ist aus.</summary>
  EAffectedTestsOff = class(Exception);

  TCoreAffectedQuery = record
    /// <summary>Ordner in der Arbeitskopie; dort laufen git bzw. svn.</summary>
    WorkingDir: string;
    /// <summary>Ref bzw. Revision; '' = main (Git) bzw. BASE (SVN).</summary>
    Base: string;
    IncludeUncommitted: Boolean;
    /// <summary>1–5; 0 = tests.affectedDepth.</summary>
    Depth: Integer;
    /// <summary>Nur diese Dateien zählen (volle Pfade); leer = alle geänderten (#1775, Tests beim Speichern).
    /// </summary>
    Files: TArray<string>;
    /// <summary>Ohne eigene Basis mit dem letzten Commit vergleichen statt mit der Merge-Base (Git: HEAD, SVN wie
    /// immer BASE; #1775).</summary>
    SinceCommit: Boolean;
  end;

  /// <summary>Woraus die Analyse liest: Namensauflösung, Symbolindex und Dateitexte.</summary>
  TCoreAffectedSources = record
    Resolver: TNameResolver;
    Index: ISymbolIndex;
    ReadText: TReferenceReadText;
    /// <summary>Symbole, Includes und Declared je Datei aus ihrem Projekt; nil = Vordefinitionen.</summary>
    SourceOf: TPascalSourceFunc;
    /// <summary>Quellen mit dem Namensauflöser AResolver, dem Index AIndex, dem Leser AReadText und den Symbolen
    /// ASourceOf.</summary>
    class function New(AResolver: TNameResolver; const AIndex: ISymbolIndex;
      const AReadText: TReferenceReadText; const ASourceOf: TPascalSourceFunc): TCoreAffectedSources; static;
  end;

  TCoreAffectedTests = class
  public const
    cDefaultGitBase = 'main';
    /// <summary>Basis für SinceCommit unter Git (#1775).</summary>
    cHeadRef = 'HEAD';
    cSvnBase = 'BASE';
  public
    /// <summary>Meldung, wenn tests.affected aus ist.</summary>
    class function OffMessage: string; static;
    /// <summary>Grund für „alle Tests“, wenn die Namen nicht in ein --run-Argument passen.</summary>
    class function TooManyForRun: string; static;
    /// <summary>Geänderte Dateien samt Zeilen aus AChanges.</summary>
    class function Inputs(AChanges: TVcsChanges): TArray<TAffectedInput>; static;
    /// <summary>Nur die Eingaben, deren Datei unter AFiles steht (ohne Groß-/Kleinschreibung, / und \ gleich);
    /// AFiles leer = alle (#1775).</summary>
    class function OnlyFiles(const AInputs: TArray<TAffectedInput>;
      const AFiles: TArray<string>): TArray<TAffectedInput>; static;
    /// <summary>Ist ATest einer der gesuchten Tests AWanted: derselbe Name, eine Methode der gesuchten Fixture oder
    /// der Test zum gesuchten Testfall?</summary>
    class function IsWanted(const ATest: string; const AWanted: TArray<string>): Boolean; static;
    /// <summary>Vergleichsbasis: AQuery.Base, sonst HEAD mit SinceCommit, sonst main (#1775).</summary>
    class function RefOf(const AQuery: TCoreAffectedQuery): string; static;
    /// <summary>Liest Dateien wie der Server (TCoreBootstrap.ReadSourceText), für TestPrograms und TestScope.
    /// </summary>
    class function FileReader(const AEncodings: IFileEncodings): TReferenceReadText; static;
    /// <summary>Hauptdateien (.dpr) unter AFiles, die DUnitX verwenden.</summary>
    class function TestPrograms(const AFiles: TArray<string>; const AReadText: TReferenceReadText): TArray<string>;
      static;
    /// <summary>Testunits nach testUnits.pattern und den uses aller Testprogramme APrograms.</summary>
    class function TestScope(const APattern: string; const APrograms: TArray<string>;
      const AReadText: TReferenceReadText): TImpactTestScope; static;
    /// <summary>Ermittelt die betroffenen Tests. ARequest bringt Projektdateien, Testprogramme und Optionen (Tiefe
    /// wird aus AQuery bzw. tests.affectedDepth gesetzt); EAffectedTestsOff, wenn die Funktion aus ist,
    /// EVcsChanges ohne Arbeitskopie.</summary>
    class function Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
      const AQuery: TCoreAffectedQuery; const ASources: TCoreAffectedSources; const ARequest: TAffectedRequest;
      const ACancellation: IJsonRpcCancellationToken): TAffectedResult; static;
    /// <summary>Testunits laut ATests, die eine der Units AUnits (Name oder Pfad, relativ zu ARoot) direkt oder
    /// über uses einbinden, höchstens ADepth Ebenen (0 = alle; #4053). False mit dem Grund in AError, wenn eine
    /// Unit nicht im Uses-Graphen steht.</summary>
    class function ForUnits(AGraph: TUsesGraphService; const AUnits: TArray<string>; ADepth: Integer;
      const ARoot: string; const ATests: TImpactTestScope; out AFound: TAffectedResult; out AError: string): Boolean;
      static;
  end;

implementation

uses
  System.IOUtils,
  Atlas.Common.Architecture.UsesGraph,
  Atlas.Common.Testing.AffectedTests.Units,
  Atlas.Common.History.ChangedFiles,
  Atlas.Text.Lines,
  Atlas.Text.DUnitX,
  Atlas.Text.PathKeys,
  Atlas.Common.Localization.Texts,
  Core.Bootstrap,
  Atlas.Common.Testing.Settings;

type
{$SCOPEDENUMS ON}
  TCoreAffectedText = (Off, TooManyForRun, UnknownUnits);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TCoreAffectedText] of TAtlasText = (
    (De: 'Betroffene Tests sind ausgeschaltet (tests.affected)';
    En: 'Affected tests are turned off (tests.affected)'),
    (De: 'zu viele Tests für ein --run-Argument'; En: 'too many tests for one --run argument'),
    (De: 'Nicht im Uses-Graphen der Projekte: %s'; En: 'Not in the uses graph of the projects: %s'));

{ TCoreAffectedTests }

class function TCoreAffectedTests.FileReader(const AEncodings: IFileEncodings): TReferenceReadText;
begin
  Result := TCoreBootstrap.SourceReader(AEncodings);
end;

class function TCoreAffectedTests.OffMessage: string;
begin
  Result := cTexts[TCoreAffectedText.Off].Text;
end;

class function TCoreAffectedTests.TooManyForRun: string;
begin
  Result := cTexts[TCoreAffectedText.TooManyForRun].Text;
end;

{ TCoreAffectedSources }

class function TCoreAffectedSources.New(AResolver: TNameResolver; const AIndex: ISymbolIndex;
  const AReadText: TReferenceReadText; const ASourceOf: TPascalSourceFunc): TCoreAffectedSources;
begin
  Result.Resolver := AResolver;
  Result.Index := AIndex;
  Result.ReadText := AReadText;
  Result.SourceOf := ASourceOf;
end;

class function TCoreAffectedTests.Inputs(AChanges: TVcsChanges): TArray<TAffectedInput>;
var
  mFile: string;
  mInput: TAffectedInput;
begin
  Result := nil;
  for mFile in AChanges.Files do
  begin
    mInput := Default(TAffectedInput);
    mInput.FileName := mFile;
    // Ohne Zeilen (umbenannt ohne Inhaltsänderung, binär) gilt die Datei als ganz geändert.
    mInput.HasLines := TChangedFiles.LinesOf(AChanges.Lines, AChanges.RepoRoot, mFile, mInput.Lines) and
      ((Length(mInput.Lines.Spans) > 0) or (Length(mInput.Lines.Gaps) > 0));
    Result := Result + [mInput];
  end;
end;

class function TCoreAffectedTests.OnlyFiles(const AInputs: TArray<TAffectedInput>;
  const AFiles: TArray<string>): TArray<TAffectedInput>;
var
  mInput: TAffectedInput;
  mFile: string;
begin
  if Length(AFiles) = 0 then
  begin
    Result := AInputs;
    Exit;
  end;
  Result := nil;
  for mInput in AInputs do
  begin
    for mFile in AFiles do
    begin
      if TPathKeys.Same(mInput.FileName, mFile) then
      begin
        Result := Result + [mInput];
        Break;
      end;
    end;
  end;
end;

class function TCoreAffectedTests.IsWanted(const ATest: string; const AWanted: TArray<string>): Boolean;
var
  mWanted: string;
begin
  for mWanted in AWanted do
  begin
    if SameText(ATest, mWanted) or ATest.StartsWith(mWanted + '.', True) or mWanted.StartsWith(ATest + '.', True) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TCoreAffectedTests.RefOf(const AQuery: TCoreAffectedQuery): string;
begin
  Result := AQuery.Base;
  if Result <> '' then
  begin
    Exit;
  end;
  if AQuery.SinceCommit then
  begin
    Result := cHeadRef;
  end
  else
  begin
    Result := cDefaultGitBase;
  end;
end;

class function TCoreAffectedTests.TestPrograms(const AFiles: TArray<string>;
  const AReadText: TReferenceReadText): TArray<string>;
var
  mFile, mText: string;
begin
  Result := nil;
  for mFile in AFiles do
  begin
    if SameText(ExtractFileExt(mFile), '.dpr') and Assigned(AReadText) and AReadText(mFile, mText) and
      TDUnitXSource.UsesDUnitX(TTextLines.SplitLines(mText)) then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

class function TCoreAffectedTests.TestScope(const APattern: string; const APrograms: TArray<string>;
  const AReadText: TReferenceReadText): TImpactTestScope;
var
  mProgram, mText: string;
begin
  Result := TImpactTestScope.FromProgram(APattern, '');
  for mProgram in APrograms do
  begin
    if Assigned(AReadText) and AReadText(mProgram, mText) then
    begin
      Result.Units := Result.Units + TImpactTestScope.FromProgram(APattern, mText).Units;
    end;
  end;
end;

class function TCoreAffectedTests.Run(const AAccess: TCoreVcsAccess; const ASettings: TServerSettings;
  const AQuery: TCoreAffectedQuery; const ASources: TCoreAffectedSources; const ARequest: TAffectedRequest;
  const ACancellation: IJsonRpcCancellationToken): TAffectedResult;
var
  mChanges: TVcsChanges;
  mRequest: TAffectedRequest;
  mRef: string;
begin
  if not TTestsSettings.From(ASettings).Affected then
  begin
    raise EAffectedTestsOff.Create(OffMessage);
  end;
  mRequest := ARequest;
  mRequest.SourceOf := ASources.SourceOf;
  if AQuery.Depth > 0 then
  begin
    mRequest.Options.Depth := TImpactAnalysis.ClampDepth(AQuery.Depth);
  end
  else
  begin
    mRequest.Options.Depth := TImpactAnalysis.ClampDepth(TTestsSettings.From(ASettings).AffectedDepth);
  end;
  mChanges := TVcsChanges.Detect(AAccess, AQuery.WorkingDir, ASettings.VcsProvider, ASettings.VcsGitPath,
    ASettings.VcsSvnPath, ASettings.VcsTimeoutSeconds);
  try
    mRef := RefOf(AQuery);
    // Wie --changed: ohne eigene Basis vergleicht SVN mit BASE (svn status), Git mit der Merge-Base (mit
    // SinceCommit mit HEAD).
    mChanges.Load(mRef, True, AQuery.Base = '', AQuery.IncludeUncommitted, True);
    if (AQuery.Base = '') and (mChanges is TSvnChanges) then
    begin
      mRequest.Base := cSvnBase;
    end
    else
    begin
      mRequest.Base := mRef;
    end;
    Result := TAffectedTests.Determine(ASources.Resolver, ASources.Index, OnlyFiles(Inputs(mChanges), AQuery.Files),
      mRequest,
      ASources.ReadText, ACancellation);
  finally
    mChanges.Free;
  end;
end;

/// <summary>Pfade (mit Trenner oder Endung .pas) relativ zu ARoot werden absolut; Namen bleiben.</summary>
function RootedUnits(const AUnits: TArray<string>; const ARoot: string): TArray<string>;
var
  mUnit: string;
begin
  Result := nil;
  for mUnit in AUnits do
  begin
    if (ARoot <> '') and ((mUnit.IndexOfAny(['/', '\']) >= 0) or mUnit.EndsWith('.pas', True)) and
      not TPath.IsPathRooted(mUnit) then
    begin
      Result := Result + [TPath.Combine(ARoot, mUnit)];
    end
    else
    begin
      Result := Result + [mUnit];
    end;
  end;
end;

class function TCoreAffectedTests.ForUnits(AGraph: TUsesGraphService; const AUnits: TArray<string>; ADepth: Integer;
  const ARoot: string; const ATests: TImpactTestScope; out AFound: TAffectedResult; out AError: string): Boolean;
var
  mFound: TAffectedResult;
  mUnknown: TArray<string>;
begin
  AGraph.Read(
    procedure(const AUses: TUsesGraph)
    begin
      mFound := TAffectedUnits.Determine(AUses, RootedUnits(AUnits, ARoot), ADepth, ATests, mUnknown);
    end);
  // Im Bericht die Namen wie angegeben.
  mFound.Units := AUnits;
  AFound := mFound;
  AError := '';
  Result := mUnknown = nil;
  if not Result then
  begin
    AError := cTexts[TCoreAffectedText.UnknownUnits].Fmt([string.Join(', ', mUnknown)]);
  end;
end;

initialization
  TAtlasTextTables.Add('Core.AffectedTests', cTexts);

end.
