unit Mcp.Internals.Tools.Check.Tests;

// Prüfwerkzeuge über den eingerichteten MCP-Server an einem kleinen Projekt
// (Atlas.Tests.McpProject): get_metrics, get_todos mit Filtern, check_code mit neuem Text, hook_check vor und nach
// dem Schreiben, check_changes, get_dfm_info, explain_finding und search_atlas_docs, je mit den Fehlern der
// Argumente. check_changes dazu an einem leeren Server (Atlas.Tests.McpToolBench) mit ladendem Index und großer Unit.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Diagnostics.CheckCache,
  Atlas.Common.Documents.Contract,
  Atlas.Common.CodeActions.Contract,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Tests.McpProject,
  Atlas.Tests.McpToolBench,
  Mcp.Internals.CodeTools,
  Mcp.Contract.TextChecks,
  Mcp.Internals.Paths;

type
  [TestFixture]
  TMcpCheckToolTests = class
  private
    FProject: TTestMcpProject;
    /// <summary>Text von get_diagnostics ohne Datei; ACache: was der Befund-Cache dabei gezählt hat.</summary>
    function ProjectDiagnostics(out ACache: TCheckCacheCounts): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>get_metrics für eine Datei und das ganze Projekt, als Markdown und JSON; falsches Format.</summary>
    [Test]
    procedure MetricsForFileAndProject;
    /// <summary>get_todos findet das TODO in Lager, filtert nach Unit, Marke und Kategorie; JSON; falsches Format.
    /// </summary>
    [Test]
    procedure TodosFilterByUnitKeywordAndCategory;
    /// <summary>check_code prüft den übergebenen Text statt der Datei; ohne Text ein Fehler.</summary>
    [Test]
    procedure CheckCodeChecksGivenText;
    /// <summary>#1892: get_diagnostics meldet Merge-Konflikte auch in Formularen neben den Units des Projekts und in
    /// einer genannten Formulardatei; eine ohne Marken zählt nicht mit.</summary>
    [Test]
    procedure DiagnosticsFindConflictsInForms;
    /// <summary>#3957: Der zweite Aufruf von get_diagnostics ohne Datei übernimmt alle Befunde und antwortet gleich, auch
    /// in einem neuen Server; nach einer Änderung prüft er nur, was sie betrifft. Die Cache-Datei liegt neben dem
    /// Index.</summary>
    [Test]
    procedure ProjectDiagnosticsUseTheFindingsCache;
    /// <summary>hook_check nach dem Schreiben meldet den fehlenden case-Wert; vor dem Schreiben nichts; Pfade
    /// außerhalb des Projekts bleiben still; falscher Zeitpunkt ist ein Fehler.</summary>
    [Test]
    procedure HookCheckReportsAfterWriting;
    /// <summary>check_changes braucht files; get_dfm_info meldet eine fehlende Formulardatei.</summary>
    [Test]
    procedure ChangesAndDfmNeedTheirFiles;
    /// <summary>check_changes liest den geplanten Text mit den Symbolen aus {$I}-Dateien, wie der Index den
    /// gespeicherten: Eine unveränderte Unit hat keine geänderten Deklarationen.</summary>
    [Test]
    procedure ChangesKnowSymbolsOfIncludeFiles;
    /// <summary>Ohne die Unit System im Index lassen sich entfernte Deklarationen außer Typen in den Verwendern nicht
    /// finden; check_changes sagt das, statt Entwarnung zu geben.</summary>
    [Test]
    procedure ChangesWithoutSystemNameTheGap;
    /// <summary>check_changes prüft im Server beide Dateien gegen die geplante Deklaration: Ein passender Aufruf ist kein
    /// Fehler, einer mit falscher Argumentzahl ist einer.</summary>
    [Test]
    procedure ChangesAreCheckedAgainstEachOther;
    /// <summary>Eine Unit an neuem Ort ersetzt für check_changes die gespeicherte gleichen Namens.</summary>
    [Test]
    procedure ChangesCompareMovedUnitWithSavedOne;
    /// <summary>explain_finding erklärt den Befund in Zeile 1 mit Regel, Code und Prüfhinweis; ohne Befund in der
    /// Zeile ein Fehler.</summary>
    [Test]
    procedure ExplainFindingDescribesRuleAndCode;
    /// <summary>search_atlas_docs findet eine Regel mit Schweregrad im Projekt und Einstellungen.</summary>
    [Test]
    procedure SearchAtlasDocsFindsRulesAndSettings;
  end;

  /// <summary>Prüfung ohne Befunde: Der Test misst und liest nur, was check_changes selbst dazutut.</summary>
  TNoFindings = class(TInterfacedObject, IMcpTextChecks)
  public
    function Check(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    function BeginProject: Integer;
    function CheckInProject(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings):
      TArray<TRuleFinding>;
    procedure EndProject(ARun: Integer);
    function CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName, ARelativePath,
      AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
    function Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
      const ARange: TTextRange): TArray<TCodeAction>;
  end;

  /// <summary>check_changes ohne Projekt auf der Platte (Atlas.Tests.McpToolBench).</summary>
  [TestFixture]
  TMcpCheckChangesBenchTests = class
  private
    FBench: TMcpToolBench;
    FCode: TMcpCodeTools;
    FGuard: TMcpPathGuard;
    /// <summary>check_changes mit AText als neuem Inhalt von Werte.pas, ohne Verwender.</summary>
    function Changes(const AText: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Solange der Index lädt, steht das wie bei get_diagnostics über dem Bericht.</summary>
    [Test]
    procedure LoadingIndexIsNamed;
    /// <summary>Eine erzeugte Unit mit 4000 Konstanten: Der Vergleich wächst mit der Größe, nicht mit ihrem
    /// Quadrat.</summary>
    [Test]
    [Category('Benchmark')]
    procedure ComparesLargeUnitQuickly;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Diagnostics,
  Atlas.Common.Diagnostics.CheckProfile,
  Atlas.Common.Index.Extractor,
  Atlas.Text.Json,
  Mcp.Internals.Tools.Check,
  Mcp.Internals.Tools.Context;

{ TMcpCheckToolTests }

procedure TMcpCheckToolTests.Setup;
begin
  FProject := TTestMcpProject.Create;
  FProject.Start;
end;

procedure TMcpCheckToolTests.TearDown;
begin
  FreeAndNil(FProject);
end;

procedure TMcpCheckToolTests.MetricsForFileAndProject;
var
  mText: string;
begin
  mText := FProject.Text('get_metrics', '{"file":"Lager.pas"}');
  Assert.Contains(mText, '| TKiste.Fuellen | Lager.pas |');
  Assert.Contains(mText, '1 Dateien, 4 Methoden');
  mText := FProject.Text('get_metrics', '{"format":"json"}');
  Assert.StartsWith('{"format": 1', mText);
  Assert.Contains(mText, '"file": "Farben.pas"', 'ohne file das ganze Projekt');
  Assert.Contains(mText, '"file": "Lager.pas"');
  Assert.Contains(FProject.Error('get_metrics', '{"format":"xml"}'), 'json');
end;

procedure TMcpCheckToolTests.TodosFilterByUnitKeywordAndCategory;
var
  mText: string;
begin
  mText := FProject.Text('get_todos', '{}');
  Assert.Contains(mText, '| TODO |');
  Assert.Contains(mText, 'Obergrenze pruefen');
  mText := FProject.Text('get_todos', '{"format":"json","unit":"Lager","keyword":"TODO","includeDone":true}');
  Assert.Contains(mText, '"unit": "Lager"');
  Assert.Contains(mText, '"open": 1');
  Assert.Contains(FProject.Text('get_todos', '{"file":"Lager.pas","category":"x"}'), '0 offene');
  Assert.Contains(FProject.Text('get_todos', '{"unit":"Wahl"}'), '0 offene');
  Assert.Contains(FProject.Error('get_todos', '{"format":"xml"}'), 'json');
end;

procedure TMcpCheckToolTests.CheckCodeChecksGivenText;
var
  mText: string;
begin
  mText := FProject.Text('check_code', '{"file":"Wahl.pas","text":"unit Wahl;\ninterface\nimplementation\nend.\n"}');
  Assert.Contains(mText, 'Wahl.pas');
  Assert.Contains(mText, 'unused-unit');
  Assert.DoesNotContain(mText, 'case-missing-enum-value', 'geprüft wird der neue Text, nicht die Datei');
  Assert.Contains(FProject.Error('check_code', '{"file":"Wahl.pas"}'), '"text"');
end;

procedure TMcpCheckToolTests.HookCheckReportsAfterWriting;
var
  mText: string;
begin
  mText := FProject.Text('hook_check', '{"file":"Wahl.pas"}');
  Assert.Contains(mText, 'PostToolUse');
  Assert.Contains(mText, 'fbGruen', 'der fehlende case-Wert');
  Assert.AreEqual('', FProject.Text('hook_check', '{"file":"Wahl.pas","mode":"pre"}'), 'vor dem Schreiben');
  Assert.AreEqual('', FProject.Text('hook_check', '{"file":"../Anderswo.pas"}'), 'außerhalb des Projekts');
  Assert.Contains(FProject.Error('hook_check', '{"file":"Wahl.pas","mode":"block"}'), 'pre');
end;

procedure TMcpCheckToolTests.ChangesAndDfmNeedTheirFiles;
begin
  Assert.Contains(FProject.Error('check_changes', '{}'), '"files"');
  Assert.Contains(FProject.Error('get_dfm_info', '{"file":"Fehlt.dfm"}'), 'Fehlt.dfm');
end;

/// <summary>Argumente von check_changes mit AText als neuem Inhalt von AFileName.</summary>
function ChangeArguments(const AFileName, AText: string; const AMore: string): string;
begin
  Result := '{"files":[{"file":' + TJsonText.Quote(AFileName) + ',"text":' + TJsonText.Quote(AText) + '}]' + AMore +
    '}';
end;

procedure TMcpCheckToolTests.ChangesKnowSymbolsOfIncludeFiles;
const
  cUnit = 'unit Farben;'#13#10'interface'#13#10'{$I Defs.inc}'#13#10'{$IFDEF BUNT}'#13#10'procedure NurBunt;'#13#10 +
    '{$ELSE}'#13#10'procedure NurGrau;'#13#10'{$ENDIF}'#13#10'implementation'#13#10'{$IFDEF BUNT}'#13#10 +
    'procedure NurBunt;'#13#10'begin'#13#10'end;'#13#10'{$ELSE}'#13#10'procedure NurGrau;'#13#10'begin'#13#10 +
    'end;'#13#10'{$ENDIF}'#13#10'end.'#13#10;
begin
  // Ein neuer Ordner: Der Index-Cache des laufenden erkennt eine Änderung nur am Zeitstempel.
  FreeAndNil(FProject);
  FProject := TTestMcpProject.Create;
  FProject.WriteFile('Defs.inc', '{$DEFINE BUNT}'#13#10);
  FProject.WriteFile('Farben.pas', cUnit);
  FProject.Start;
  Assert.Contains(FProject.Text('check_changes', ChangeArguments('Farben.pas', cUnit, '')),
    'Keine geänderten Deklarationen');
end;

procedure TMcpCheckToolTests.ChangesWithoutSystemNameTheGap;
var
  mText: string;
begin
  mText := FProject.Text('check_changes', ChangeArguments('Farben.pas', 'unit Farben;'#10'interface'#10'type'#10 +
    '  TFarbe = (fbRot, fbGruen);'#10'  TFarbTafel = class'#10'  end;'#10'implementation'#10'end.'#10, ''));
  Assert.Contains(mText, 'TFarbTafel.Anzahl entfernt');
  Assert.DoesNotContain(mText, 'keine unpassende Stelle gefunden');
  Assert.Contains(mText, 'entfernte Deklarationen außer Typen');
  mText := FProject.Text('check_changes', ChangeArguments('Farben.pas',
    'unit Farben;'#10'interface'#10'type'#10'  TFarbe = (fbRot, fbGruen);'#10'implementation'#10'end.'#10, ''));
  Assert.Contains(mText, 'TFarbTafel entfernt');
  Assert.Contains(mText, 'FTafel: TFarbTafel;', 'ein Typ fällt schon am Namen auf');
end;

/// <summary>check_changes für Farben mit Anzahl(AArt: Integer) und Wahl mit dem Aufruf ACall darauf.</summary>
function ColourChanges(AProject: TTestMcpProject; const ACall: string): string;
var
  mColours, mChoice: string;
begin
  mColours := TFile.ReadAllText(AProject.PathOf('Farben.pas'), TEncoding.UTF8)
    .Replace('Anzahl: Integer', 'Anzahl(AArt: Integer): Integer');
  mChoice := TFile.ReadAllText(AProject.PathOf('Wahl.pas'), TEncoding.UTF8).Replace('implementation'#13#10,
    'implementation'#13#10'function Zahl(ATafel: TFarbTafel): Integer;'#13#10'begin'#13#10'  Result := ATafel.' + ACall +
    ';'#13#10'end;'#13#10);
  Result := AProject.Text('check_changes', '{"files":[{"file":"Farben.pas","text":' + TJsonText.Quote(mColours) +
    '},{"file":"Wahl.pas","text":' + TJsonText.Quote(mChoice) + '}]}');
end;

procedure TMcpCheckToolTests.ChangesAreCheckedAgainstEachOther;
begin
  Assert.DoesNotContain(ColourChanges(FProject, 'Anzahl(1)'), 'error [');
  Assert.Contains(ColourChanges(FProject, 'Anzahl(1, 2)'), 'error [argument-count-mismatch]');
end;

procedure TMcpCheckToolTests.ChangesCompareMovedUnitWithSavedOne;
var
  mText: string;
begin
  mText := TFile.ReadAllText(FProject.PathOf('Farben.pas'), TEncoding.UTF8);
  mText := FProject.Text('check_changes', ChangeArguments('Neu/Farben.pas',
    mText.Replace('Anzahl: Integer', 'Anzahl: Int64'), ''));
  Assert.Contains(mText, 'Geänderte Deklarationen im interface: 1');
  Assert.Contains(mText, 'Anzahl: Int64');
end;

procedure TMcpCheckToolTests.ExplainFindingDescribesRuleAndCode;
var
  mText: string;
begin
  mText := FProject.Text('explain_finding', '{"file":"Wahl.pas","line":1}');
  Assert.Contains(mText, 'unused-unit');
  Assert.Contains(mText, '>    1 | unit Wahl;', 'Code mit markierter Zeile');
  Assert.Contains(mText, 'check_code', 'Hinweis zum Nachprüfen');
  Assert.Contains(FProject.Error('explain_finding', '{"file":"Wahl.pas","line":3}'), 'Zeile 3');
end;

procedure TMcpCheckToolTests.SearchAtlasDocsFindsRulesAndSettings;
var
  mText: string;
begin
  mText := FProject.Text('search_atlas_docs', '{"query":"case-missing-enum-value"}');
  Assert.Contains(mText, '1 Treffer');
  Assert.Contains(mText, 'Im Projekt: warning');
  Assert.Contains(FProject.Text('search_atlas_docs', '{"query":"settings"}'), 'mcp.globalSettings');
end;

procedure TMcpCheckToolTests.DiagnosticsFindConflictsInForms;
begin
  FProject.WriteFile('Lager.dfm', 'object Lager: TLager'#13#10'end'#13#10);
  FProject.WriteFile('Wahl.dfm', 'object Wahl: TWahl'#13#10'<<<<<<< HEAD'#13#10'  Left = 1'#13#10'======='#13#10 +
    '  Left = 2'#13#10'>>>>>>> x'#13#10'end'#13#10);
  Assert.Contains(FProject.Text('get_diagnostics', '{}'), 'Wahl.dfm:2:');
  Assert.DoesNotContain(FProject.Text('get_diagnostics', '{}'), 'Lager.dfm:');
  Assert.Contains(FProject.Text('get_diagnostics', '{"file":"Wahl.dfm"}'), 'merge-conflict-marker');
  Assert.DoesNotContain(FProject.Text('get_diagnostics', '{"file":"Lager.dfm"}'), '[syntax]');
end;

function TMcpCheckToolTests.ProjectDiagnostics(out ACache: TCheckCacheCounts): string;
var
  mProfiler, mPrevious: TCheckProfiler;
begin
  mProfiler := TCheckProfiler.Create;
  try
    mProfiler.BeginRun(Now);
    mPrevious := TCheckProfiler.Attach(mProfiler);
    try
      Result := FProject.Text('get_diagnostics', '{}');
    finally
      TCheckProfiler.Attach(mPrevious);
    end;
    ACache := mProfiler.Snapshot(TCheckRunProfile.cTop).Cache;
  finally
    mProfiler.Free;
  end;
end;

procedure TMcpCheckToolTests.ProjectDiagnosticsUseTheFindingsCache;
var
  mCache: TCheckCacheCounts;
  mFirst, mFile: string;
begin
  mFirst := ProjectDiagnostics(mCache);
  Assert.Contains(mFirst, 'case-missing-enum-value');
  Assert.IsTrue(mCache.Total > 2, 'Units des Projekts');
  Assert.AreEqual(mCache.Total, mCache.Files[TCheckCacheResult.NewFile]);
  Assert.AreEqual(1, Integer(Length(TDirectory.GetFiles(FProject.Folder, 'mcp-findings-*',
    TSearchOption.soAllDirectories))));
  Assert.AreEqual(mFirst, ProjectDiagnostics(mCache));
  Assert.AreEqual(mCache.Total, mCache.Files[TCheckCacheResult.Reused], 'zweiter Aufruf');
  FProject.Restart;
  Assert.AreEqual(mFirst, ProjectDiagnostics(mCache));
  Assert.AreEqual(mCache.Total, mCache.Files[TCheckCacheResult.Reused], 'neuer Server');
  mFile := FProject.PathOf('Lager.pas');
  TFile.WriteAllText(mFile, TFile.ReadAllText(mFile, TEncoding.UTF8).Replace('Inc(FInhalt);', 'Inc(FInhalt, 2);'));
  TFile.SetLastWriteTime(mFile, Now + 2 / SecsPerDay);
  FProject.Restart;
  Assert.AreEqual(mFirst, ProjectDiagnostics(mCache));
  Assert.AreEqual(1, mCache.Checked, 'nur Lager');
  Assert.AreEqual(1, mCache.Files[TCheckCacheResult.FileChanged]);
end;

{ TNoFindings }

function TNoFindings.Check(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := nil;
end;

function TNoFindings.BeginProject: Integer;
begin
  Result := 0;
end;

function TNoFindings.CheckInProject(const AFileName, ARelativePath, AText: string;
  const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := Check(AFileName, ARelativePath, AText, ASettings);
end;

procedure TNoFindings.EndProject(ARun: Integer);
begin
end;

function TNoFindings.CheckOver(const AIndex: ISymbolIndex; const ARules: TArray<string>; const AFileName,
  ARelativePath, AText: string; const ASettings: TServerSettings): TArray<TRuleFinding>;
begin
  Result := Check(AFileName, ARelativePath, AText, ASettings);
end;

function TNoFindings.Actions(const AFileName, ARelativePath, AText: string; const ASettings: TServerSettings;
  const ARange: TTextRange): TArray<TCodeAction>;
begin
  Result := nil;
end;

{ TMcpCheckChangesBenchTests }

procedure TMcpCheckChangesBenchTests.Setup;
var
  mContext: TMcpToolContext;
begin
  FBench := TMcpToolBench.Create(TServerSettings.Default);
  FGuard := TMcpPathGuard.Create(TPath.GetTempPath);
  mContext := FBench.NewContext;
  FCode := TMcpCodeTools.Create(FBench.Workspace.Index, SourceReader(nil), nil);
  mContext.Root := FGuard.Root;
  mContext.Guard := FGuard;
  mContext.Index := FBench.Workspace.Index;
  mContext.Code := FCode;
  mContext.Adapters.TextChecks := TNoFindings.Create as IMcpTextChecks;
  RegisterCheckTools(mContext);
end;

procedure TMcpCheckChangesBenchTests.TearDown;
begin
  FreeAndNil(FBench);
  FreeAndNil(FCode);
  FreeAndNil(FGuard);
end;

function TMcpCheckChangesBenchTests.Changes(const AText: string): string;
begin
  Result := FBench.Text('check_changes', ChangeArguments('Werte.pas', AText, ',"dependents":false'));
end;

procedure TMcpCheckChangesBenchTests.LoadingIndexIsNamed;
const
  cUnit = 'unit Werte;'#10'interface'#10'implementation'#10'end.'#10;
begin
  Assert.DoesNotContain(Changes(cUnit), 'Projekte werden geladen');
  FBench.Workspace.Pending := 'Projekte werden geladen';
  Assert.StartsWith('Hinweis: Projekte werden geladen', Changes(cUnit));
end;

procedure TMcpCheckChangesBenchTests.ComparesLargeUnitQuickly;
const
  cCount = 4000;
  cLimitMs = 10000;
var
  mLines: TStringBuilder;
  mIndex: Integer;
  mText: string;
  mWatch: TStopwatch;
begin
  mLines := TStringBuilder.Create;
  try
    mLines.Append('unit Werte;'#10'interface'#10'const'#10);
    for mIndex := 1 to cCount do
    begin
      mLines.Append('  cWert').Append(mIndex).Append(': Integer = ').Append(mIndex).Append(';'#10);
    end;
    mText := mLines.Append('implementation'#10'end.'#10).ToString;
  finally
    mLines.Free;
  end;
  FBench.Workspace.Index.AddUnit(TIndexExtractor.ExtractText(mText, FGuard.Resolve('Werte.pas'), nil));
  mWatch := TStopwatch.StartNew;
  mText := Changes(mText.Replace('cWert7: Integer', 'cWert7: Int64'));
  Assert.Contains(mText, 'Geänderte Deklarationen im interface: 1');
  Assert.IsTrue(mWatch.ElapsedMilliseconds < cLimitMs, Format('%d ms', [mWatch.ElapsedMilliseconds]));
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpCheckToolTests);
  TDUnitX.RegisterTestFixture(TMcpCheckChangesBenchTests);

end.
