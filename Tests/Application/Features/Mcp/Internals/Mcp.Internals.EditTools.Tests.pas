unit Mcp.Internals.EditTools.Tests;

// Tests für die Sicherheit der MCP-Schicht (#99), schreibende Werkzeuge (#61),
// Projektkonventionen als Ressource (#272), Befund an KI (#158) und
// Sammelkorrektur fix_findings (#1352) und format_code (#1358).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TMcpEditToolsTests = class
  public
    [Test]
    procedure DisabledAndRestrictedToolsAreHiddenAndRefused;
    [Test]
    procedure WritingCallsAreAudited;
    [Test]
    procedure ListsAndReadsResources;
    [Test]
    procedure AppliesEditsFromBackToFront;
    /// <summary>Zeichen hinter dem Zeilenende bleiben in ihrer Zeile; CR allein ist ein Zeilenende.</summary>
    [Test]
    procedure ClampsCharacterToLineEnd;
    [Test]
    procedure DryRunWritesNothingAndShowsDiff;
    [Test]
    procedure WritesAllFilesAndAuditsThem;
    [Test]
    procedure DirtyOrChangedFileAbortsWithoutChanges;
    /// <summary>Zurückhalten (#2605): Die ungespeicherte Datei geht an die IDE, der Rest wird geschrieben.</summary>
    [Test]
    procedure DirtyFileIsHeldInTheIde;
    /// <summary>Lehnt die IDE das Zurückhalten ab, wird nichts geschrieben.</summary>
    [Test]
    procedure RefusedHoldWritesNothing;
    [Test]
    procedure FailedWriteRestoresWrittenFiles;
    [Test]
    procedure CodeActionListsAndAppliesFix;
    [Test]
    procedure PromptHasRuleCodeAndExamples;
    [Test]
    procedure ConventionsListActiveRules;
    /// <summary>fix_findings (#1352): Vorschau, Schreiben, ungespeicherte Dateien, Untergrenze.</summary>
    [Test]
    procedure FixFindingsPreviewsAndWrites;
    [Test]
    procedure FixFindingsSkipsDirtyFiles;
    [Test]
    procedure FixFindingsRefusesLowerConfidence;
    /// <summary>Rückfrage (#2620): ab cConfirmFiles Dateien fragt fix_findings vor dem Schreiben.</summary>
    [Test]
    procedure FixFindingsAsksBeforeManyFiles;
    /// <summary>#1358: format_code mit Text liefert den formatierten Text und schreibt nichts.</summary>
    [Test]
    procedure FormatCodeWithTextWritesNothing;
    /// <summary>#1358: Vorschau zeigt den Diff, dryRun=false schreibt über denselben Weg, nur den Bereich.</summary>
    [Test]
    procedure FormatCodeWritesFileOrRange;
    /// <summary>#1358: Syntaxfehler: nicht formatiert, Fehler statt Änderung.</summary>
    [Test]
    procedure FormatCodeRefusesSyntaxErrors;
    /// <summary>Betrifft ein Umbau eine Datei mit Merge-Konflikt, ändert der Aufruf nichts und nennt sie, auch in der
    /// Vorschau und bei zu löschenden Dateien.</summary>
    [Test]
    procedure RefusesConflictedFiles;
    /// <summary>apply_code_action löst den Konflikt mit der Korrektur von merge-conflict-marker auf.</summary>
    [Test]
    procedure CodeActionResolvesConflict;
    [Test]
    procedure CodeActionHeadingFollowsLanguage;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.Generics.Collections,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Pascal.Contract,
  Rules.Contract,
  Rules.Internals.Trees,
  Rules.Internals.Catalog,
  Rules.Internals.Prompt,
  Rules.Internals.Conventions,
  Rules.Internals.Builtin,
  Mcp.Contract.Errors,
  Mcp.Internals.Server,
  Mcp.Internals.RuleScope,
  Rules.Internals.Builtin.MergeConflicts,
  Mcp.Contract.Formatting,
  Shell.Composition.Mcp,
  Mcp.Internals.Confirm,
  Mcp.Internals.EditTools,
  Atlas.Tests.RuleAssert,
  Atlas.Common.Findings.Contract,
  Atlas.Common.Severity.Contract,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Meldet jeden Bezeichner "Alt" mit der Korrektur "Neu".</summary>
  TRenameRule = class(TInterfacedObject, IRule)
  public
    function Descriptor: TRuleDescriptor;
    procedure Check(const AContext: TRuleContext; const AReport: IRuleReport);
  end;

  /// <summary>Dateien im Speicher; FailOn lässt das Schreiben dieser Datei scheitern.</summary>
  TMemoryFiles = class
  public
    Files: TDictionary<string, string>;
    FailOn: string;
    Writes: Integer;
    constructor Create;
    destructor Destroy; override;
    function Read(const AFileName: string; out AText: string): Boolean;
    procedure Write(const AFileName, AText: string);
  end;

{ TRenameRule }

function TRenameRule.Descriptor: TRuleDescriptor;
begin
  Result := TRuleDescriptor.Create('test-alt', TRuleSeverity.Warning, 'Alt durch Neu ersetzen');
end;

procedure TRenameRule.Check(const AContext: TRuleContext; const AReport: IRuleReport);
var
  mToken: TPascalToken;
  mRange: TTextRange;
begin
  for mToken in AContext.Tree.Tokens do
  begin
    if (mToken.Kind = TPascalTokenKind.Identifier) and SameText(mToken.Text, 'Alt') then
    begin
      mRange := TTextRange.Create(mToken.StartPos, mToken.EndPos);
      AReport.Add(mRange, 'Alt gefunden', [TRuleFix.Create('Alt durch Neu ersetzen', [TTextEdit.Create(mRange, 'Neu')])]);
    end;
  end;
end;

{ TMemoryFiles }

constructor TMemoryFiles.Create;
begin
  inherited Create;
  Files := TDictionary<string, string>.Create;
end;

destructor TMemoryFiles.Destroy;
begin
  Files.Free;
  inherited Destroy;
end;

function TMemoryFiles.Read(const AFileName: string; out AText: string): Boolean;
begin
  Result := Files.TryGetValue(AFileName, AText);
end;

procedure TMemoryFiles.Write(const AFileName, AText: string);
begin
  if SameText(AFileName, FailOn) then
  begin
    raise Exception.Create('gesperrt');
  end;
  Files[AFileName] := AText;
  Inc(Writes);
end;

/// <summary>Scope, der nur mit ARule prüft, ohne Projekt und Symbole. ARule ohne const: Ein direkt übergebenes
/// T….Create wird sonst nie freigegeben.</summary>
function ScopeWith(ARule: IRule): TMcpRuleScope;
begin
  Result := TMcpRuleScope.Checking(TMcpComposition.TextChecksWith([ARule], nil, nil), Default(TServerSettings), '');
end;

function Tools(AFiles: TMemoryFiles): TMcpEditTools;
begin
  Result := TMcpEditTools.Create(nil,
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := AFiles.Read(AFileName, AText);
    end,
    procedure(const AFileName, AText: string)
    begin
      AFiles.Write(AFileName, AText);
    end,
    function: TArray<string>
    begin
      Result := nil;
    end,
    nil);
  Result.Formatting := TMcpComposition.Formatting;
  Result.BulkFix := TMcpComposition.BulkFix(nil, nil);
end;

function Edits: TArray<TMcpFileEdit>;
begin
  Result := [TMcpFileEdit.Create('A.pas', TTextRange.Create(0, 0, 0, 3), 'Neu'),
    TMcpFileEdit.Create('B.dfm', TTextRange.Create(1, 2, 1, 5), 'Neu')];
end;

/// <summary>Der Aufruf von AName scheitert mit einer Meldung, die AExpected enthält.</summary>
procedure AssertToolRefused(const AServer: TMcpServer; const AName, AExpected: string);
var
  mParams, mCalled: TJSONObject;
begin
  mParams := TJSONObject.ParseJSONValue('{"name":"' + AName + '"}') as TJSONObject;
  try
    mCalled := AServer.CallTool(mParams);
    try
      Assert.IsTrue(mCalled.GetValue<Boolean>('isError'));
      Assert.Contains(mCalled.ToJSON, AExpected);
    finally
      mCalled.Free;
    end;
  finally
    mParams.Free;
  end;
end;

{ TMcpEditToolsTests }

procedure TMcpEditToolsTests.DisabledAndRestrictedToolsAreHiddenAndRefused;
var
  mServer: TMcpServer;
  mListed: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mServer.AddTool('lesen', 'l', '{}',
      function(const AArguments: TJSONObject): string
      begin
        Result := 'ok';
      end);
    mServer.AddTool('schreiben', 's', '{}',
      function(const AArguments: TJSONObject): string
      begin
        Result := 'geschrieben';
      end, TMcpToolKind.Write);
    mServer.OnDisabledTools :=
      function: TArray<string>
      begin
        Result := ['Lesen'];
      end;
    mListed := mServer.ListTools;
    try
      Assert.AreEqual(1, Integer(TJSONArray(mListed.GetValue('tools')).Count), 'abgeschaltet fehlt');
    finally
      mListed.Free;
    end;
    AssertToolRefused(mServer, 'lesen', 'mcp.disabledTools');
    mServer.OnDisabledTools := nil;
    mServer.Restricted := True;
    mListed := mServer.ListTools;
    try
      Assert.AreEqual(1, Integer(TJSONArray(mListed.GetValue('tools')).Count), 'eingeschränkt: nur lesend');
      Assert.Contains(mListed.ToJSON, '"lesen"');
    finally
      mListed.Free;
    end;
    AssertToolRefused(mServer, 'schreiben', 'Modus aus');
  finally
    mServer.Free;
  end;
end;

procedure TMcpEditToolsTests.WritingCallsAreAudited;
var
  mServer: TMcpServer;
  mLog: TList<string>;
  mParams, mCalled: TJSONObject;
begin
  mLog := nil;
  mServer := nil;
  try
    mLog := TList<string>.Create;
    mServer := TMcpServer.Create('Atlas', '0');
    mServer.AddTool('schreiben', 's', '{}',
      function(const AArguments: TJSONObject): string
      begin
        Result := 'geschrieben';
      end, TMcpToolKind.Write);
    mServer.AddTool('lesen', 'l', '{}',
      function(const AArguments: TJSONObject): string
      begin
        Result := 'ok';
      end);
    mServer.OnAudit :=
      procedure(AText: string)
      begin
        mLog.Add(AText);
      end;
    mParams := TJSONObject.ParseJSONValue('{"name":"schreiben","arguments":{"file":"A.pas"}}') as TJSONObject;
    try
      mServer.CallTool(mParams).Free;
    finally
      mParams.Free;
    end;
    mParams := TJSONObject.ParseJSONValue('{"name":"lesen"}') as TJSONObject;
    try
      mCalled := mServer.CallTool(mParams);
      mCalled.Free;
    finally
      mParams.Free;
    end;
    Assert.AreEqual(1, Integer(mLog.Count), 'nur der schreibende Aufruf');
    Assert.Contains(mLog[0], 'schreiben');
    Assert.Contains(mLog[0], 'A.pas');
  finally
    mServer.Free;
    mLog.Free;
  end;
end;

procedure TMcpEditToolsTests.ListsAndReadsResources;
var
  mServer: TMcpServer;
  mListed, mRead, mParams, mInit: TJSONObject;
begin
  mServer := TMcpServer.Create('Atlas', '0');
  try
    mServer.AddResource('atlas://conventions', 'Konventionen', 'd', 'text/markdown',
      function: string
      begin
        Result := '# Konventionen';
      end);
    mInit := mServer.Initialize(nil);
    try
      Assert.IsNotNull(mInit.GetValue<TJSONObject>('capabilities').GetValue('resources'));
    finally
      mInit.Free;
    end;
    mListed := mServer.ListResources;
    try
      Assert.Contains(mListed.ToJSON, 'atlas://conventions');
    finally
      mListed.Free;
    end;
    mParams := TJSONObject.ParseJSONValue('{"uri":"atlas://conventions"}') as TJSONObject;
    try
      mRead := mServer.ReadResource(mParams);
      try
        Assert.Contains(mRead.ToJSON, '# Konventionen');
      finally
        mRead.Free;
      end;
    finally
      mParams.Free;
    end;
  finally
    mServer.Free;
  end;
end;

procedure TMcpEditToolsTests.AppliesEditsFromBackToFront;
begin
  Assert.AreEqual('Neu x Neu'#13#10'Neu',
    TMcpEditTools.ApplyToText('Alt x Alt'#13#10'Alt', [
      TMcpFileEdit.Create('A', TTextRange.Create(0, 0, 0, 3), 'Neu'),
      TMcpFileEdit.Create('A', TTextRange.Create(0, 6, 0, 9), 'Neu'),
      TMcpFileEdit.Create('A', TTextRange.Create(1, 0, 1, 3), 'Neu')]));
  Assert.AreEqual('ab', TMcpEditTools.ApplyToText('aXb', [TMcpFileEdit.Create('A', TTextRange.Create(0, 1, 0, 2), '')]));
end;

procedure TMcpEditToolsTests.ClampsCharacterToLineEnd;
begin
  Assert.AreEqual('ab!'#10'cd',
    TMcpEditTools.ApplyToText('ab'#10'cd', [TMcpFileEdit.Create('A', TTextRange.Create(0, 9, 0, 9), '!')]));
  Assert.AreEqual('ab'#13'c!d',
    TMcpEditTools.ApplyToText('ab'#13'cd', [TMcpFileEdit.Create('A', TTextRange.Create(1, 1, 1, 1), '!')]));
  Assert.AreEqual('ab'#13#10'cd!',
    TMcpEditTools.ApplyToText('ab'#13#10'cd', [TMcpFileEdit.Create('A', TTextRange.Create(5, 0, 5, 0), '!')]));
end;

procedure TMcpEditToolsTests.DryRunWritesNothingAndShowsDiff;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mReport: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt;');
    mFiles.Files.Add('B.dfm', 'x'#10'  Alt'#10'y');
    mReport := mEdit.Apply('test', Edits, True);
    Assert.AreEqual(0, mFiles.Writes);
    Assert.AreEqual('Alt;', mFiles.Files['A.pas']);
    Assert.Contains(mReport, 'Vorschau');
    Assert.Contains(mReport, '- Alt;');
    Assert.Contains(mReport, '+ Neu;');
    Assert.Contains(mReport, '+   Neu');
    Assert.Contains(mReport, 'Zeile 2:', 'nur geänderte Zeilen mit Nummer');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.WritesAllFilesAndAuditsThem;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mLogged: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt;');
    mFiles.Files.Add('B.dfm', 'x'#10'  Alt'#10'y');
    mEdit.Audit :=
      procedure(const AText: string)
      begin
        mLogged := AText;
      end;
    mEdit.Apply('rename_symbol', Edits, False);
    Assert.AreEqual('Neu;', mFiles.Files['A.pas']);
    Assert.AreEqual('x'#10'  Neu'#10'y', mFiles.Files['B.dfm']);
    Assert.Contains(mLogged, 'rename_symbol');
    Assert.Contains(mLogged, 'B.dfm');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.DirtyOrChangedFileAbortsWithoutChanges;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt;');
    mFiles.Files.Add('B.dfm', 'x'#10'  Alt'#10'y');
    mEdit.DirtyFiles :=
      function: TArray<string>
      begin
        Result := ['b.dfm'];
      end;
    Assert.WillRaise(
      procedure
      begin
        mEdit.Apply('test', Edits, False);
      end, EMcpToolError);
    Assert.AreEqual(0, mFiles.Writes, 'ungespeichert im Editor: nichts geschrieben');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.DirtyFileIsHeldInTheIde;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mHeldFile, mHeldText, mReport: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt;');
    mFiles.Files.Add('B.dfm', 'x'#10'  Alt'#10'y');
    mEdit.DirtyFiles :=
      function: TArray<string>
      begin
        Result := ['b.dfm'];
      end;
    mEdit.HoldText :=
      function(const AFileName, AExpected, AText: string; out AReason: string): TMcpHoldResult
      begin
        mHeldFile := AFileName;
        mHeldText := AText;
        AReason := '';
        Result := TMcpHoldResult.Held;
      end;
    mReport := mEdit.Apply('test', Edits, False);
    Assert.AreEqual('B.dfm', mHeldFile);
    Assert.AreEqual('x'#10'  Neu'#10'y', mHeldText);
    Assert.AreEqual('x'#10'  Alt'#10'y', mFiles.Files['B.dfm'], 'zurückgehalten: nicht selbst geschrieben');
    Assert.AreEqual('Neu;', mFiles.Files['A.pas']);
    Assert.Contains(mReport, 'B.dfm');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.RefusedHoldWritesNothing;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt;');
    mFiles.Files.Add('B.dfm', 'x'#10'  Alt'#10'y');
    mEdit.DirtyFiles :=
      function: TArray<string>
      begin
        Result := ['B.dfm'];
      end;
    mEdit.HoldText :=
      function(const AFileName, AExpected, AText: string; out AReason: string): TMcpHoldResult
      begin
        AReason := 'IDE: nein';
        Result := TMcpHoldResult.Refused;
      end;
    Assert.WillRaise(
      procedure
      begin
        mEdit.Apply('test', Edits, False);
      end, EMcpToolError);
    Assert.AreEqual(0, mFiles.Writes);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.FailedWriteRestoresWrittenFiles;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt;');
    mFiles.Files.Add('B.dfm', 'x'#10'  Alt'#10'y');
    mFiles.FailOn := 'B.dfm';
    Assert.WillRaise(
      procedure
      begin
        mEdit.Apply('test', Edits, False);
      end, EMcpToolError);
    Assert.AreEqual('Alt;', mFiles.Files['A.pas'], 'zurückgesetzt');
    Assert.AreEqual('x'#10'  Alt'#10'y', mFiles.Files['B.dfm']);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.CodeActionListsAndAppliesFix;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mListed: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('U.pas', 'unit U;'#10'interface'#10'var'#10'  Alt: Integer;'#10'implementation'#10'end.');
    mListed := mEdit.ApplyCodeAction(ScopeWith(TRenameRule.Create),
      'U.pas', 4, '', False);
    Assert.Contains(mListed, 'Alt durch Neu ersetzen');
    Assert.AreEqual(0, mFiles.Writes, 'ohne title nur auflisten');
    mEdit.ApplyCodeAction(ScopeWith(TRenameRule.Create),
      'U.pas', 4, 'test-alt', False);
    Assert.Contains(mFiles.Files['U.pas'], '  Neu: Integer;');
    // Die Regelkennung wählt nie das Unterdrücken (#1109); das geht nur über seinen Titel.
    mFiles.Files['U.pas'] := 'unit U;'#10'interface'#10'var'#10'  Alt: Integer;'#10'implementation'#10'end.';
    Assert.WillRaise(
      procedure
      begin
        mEdit.ApplyCodeAction(ScopeWith(TMarkerRule.Create('test-ohne', 'Alt')),
          'U.pas', 4, 'test-ohne', False);
      end, EMcpToolError);
    Assert.IsFalse(Pos('lsp-ignore', mFiles.Files['U.pas']) > 0, 'nichts unterdrückt');
    mEdit.ApplyCodeAction(ScopeWith(TMarkerRule.Create('test-ohne', 'Alt')), 'U.pas', 4,
      '"test-ohne" für diese Zeile unterdrücken', False);
    Assert.IsTrue(Pos('lsp-ignore: test-ohne', mFiles.Files['U.pas']) > 0, 'mit Titel unterdrückt');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.PromptHasRuleCodeAndExamples;
var
  mFinding: TRuleFinding;
  mCatalog: TRuleCatalog;
  mText: string;
begin
  mFinding := Default(TRuleFinding);
  mFinding.RuleId := 'empty-except';
  mFinding.Range := TTextRange.Create(2, 2, 2, 8);
  mFinding.Message := 'Leerer except-Block';
  mFinding.Severity := TRuleSeverity.Warning;
  mCatalog := TFindingPrompt.GermanCatalog;
  try
    mText := TFindingPrompt.Markdown(mFinding, 'U.pas', 'a'#13#10'b'#13#10'c'#13#10'd', mCatalog, 1);
  finally
    mCatalog.Free;
  end;
  Assert.Contains(mText, '## Befund empty-except');
  Assert.Contains(mText, 'Zeile 3, Spalte 3');
  Assert.Contains(mText, '>    3 | c');
  Assert.Contains(mText, '     2 | b');
  Assert.IsFalse(mText.Contains('   1 | a'), 'nur ±1 Zeile');
  Assert.Contains(mText, '```pascal');
end;

procedure TMcpEditToolsTests.ConventionsListActiveRules;
var
  mSettings: TServerSettings;
  mCatalog: TRuleCatalog;
  mText: string;
begin
  mSettings := Default(TServerSettings);
  mCatalog := TFindingPrompt.GermanCatalog;
  try
    mText := TRuleConventions.Markdown(BuiltinRules, mSettings, mCatalog);
  finally
    mCatalog.Free;
  end;
  Assert.Contains(mText, '# Konventionen des Projekts');
  Assert.Contains(mText, 'Regelprofil: `standard`');
  Assert.Contains(mText, '## Aktive Regeln');
  Assert.IsFalse(mText.Contains('## Aktive Regeln (0)'), 'Standardprofil hat aktive Regeln');
  Assert.IsTrue(TRuleConventions.IsNamingRule('naming-convention'));
end;

const
  cAssignedFree = 'unit U;'#10#10'interface'#10#10'uses'#10'  System.Classes;'#10#10'implementation'#10#10 +
    'procedure Weg(AList: TStringList);'#10'begin'#10'  if Assigned(AList) then'#10'    AList.Free;'#10'end;'#10#10 +
    'end.'#10;

procedure TMcpEditToolsTests.FixFindingsPreviewsAndWrites;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mReport, mAudit: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mAudit := '';
    mEdit.Audit :=
      procedure(const AText: string)
      begin
        mAudit := mAudit + AText;
      end;
    mFiles.Files.Add('U.pas', cAssignedFree);
    mReport := mEdit.FixFindings(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, ''),
      ['U.pas'], ['redundant-assigned-free'], '', True);
    Assert.Contains(mReport, 'Vorschau: 1 Korrekturen in 1 Dateien');
    Assert.Contains(mReport, '--- a/U.pas');
    Assert.Contains(mReport, '-  if Assigned(AList) then');
    Assert.AreEqual(0, mFiles.Writes, 'Vorschau schreibt nichts');
    Assert.AreEqual('', mAudit);
    mReport := mEdit.FixFindings(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, ''),
      ['U.pas'], ['redundant-assigned-free'], '', False);
    Assert.Contains(mReport, '1 Korrekturen in 1 Dateien geschrieben');
    Assert.AreEqual(1, mFiles.Writes);
    Assert.IsFalse(Pos('Assigned', mFiles.Files['U.pas']) > 0, mFiles.Files['U.pas']);
    Assert.Contains(mAudit, 'fix_findings (redundant-assigned-free)');
    Assert.Contains(mAudit, 'U.pas');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

/// <summary>Rückfrage, die immer AChoice antwortet und AAsked hochzählt.</summary>
function Answering(AChoice: Integer; AAsked: PInteger): TMcpChooseFunc;
begin
  Result :=
    function(const AText: string; const AOptions: TArray<string>): Integer
    begin
      Inc(AAsked^);
      Result := AChoice;
    end;
end;

/// <summary>fix_findings über cConfirmFiles Dateien mit Assigned/Free; die Rückfrage antwortet AChoice.</summary>
function FixManyAnswering(AChoice: Integer; out AWrites, AAsked: Integer): string;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mIndex: Integer;
  mNames: TArray<string>;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    AAsked := 0;
    mEdit.Choose := Answering(AChoice, @AAsked);
    mNames := nil;
    for mIndex := 1 to TMcpEditTools.cConfirmFiles do
    begin
      mNames := mNames + [Format('U%d.pas', [mIndex])];
      mFiles.Files.Add(mNames[High(mNames)], StringReplace(cAssignedFree, 'unit U;',
        Format('unit U%d;', [mIndex]), []));
    end;
    Result := mEdit.FixFindings(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, ''), mNames,
      ['redundant-assigned-free'], '', False);
    AWrites := mFiles.Writes;
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.FixFindingsAsksBeforeManyFiles;
var
  mReport: string;
  mWrites, mAsked: Integer;
begin
  mReport := FixManyAnswering(1, mWrites, mAsked);
  Assert.AreEqual(1, mAsked);
  Assert.AreEqual(0, mWrites, '„Nur Vorschau“ schreibt nichts');
  Assert.Contains(mReport, 'Auf Rückfrage nichts geschrieben');
  mReport := FixManyAnswering(TMcpConfirm.cNoAnswer, mWrites, mAsked);
  Assert.AreEqual(0, mWrites, 'ohne Antwort nur die Vorschau');
  mReport := FixManyAnswering(0, mWrites, mAsked);
  Assert.AreEqual(TMcpEditTools.cConfirmFiles, mWrites, mReport);
  mReport := FixManyAnswering(TMcpConfirm.cNotAsked, mWrites, mAsked);
  Assert.AreEqual(TMcpEditTools.cConfirmFiles, mWrites, 'ohne Weg zum Menschen wie bisher');
end;

procedure TMcpEditToolsTests.FixFindingsSkipsDirtyFiles;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mReport: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mEdit.DirtyFiles :=
      function: TArray<string>
      begin
        Result := ['u.pas'];
      end;
    mFiles.Files.Add('U.pas', cAssignedFree);
    mFiles.Files.Add('V.pas', StringReplace(cAssignedFree, 'unit U;', 'unit V;', []));
    mReport := mEdit.FixFindings(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
      TServerSettings.Default, ''), ['U.pas', 'V.pas'],
      ['redundant-assigned-free'], '', False);
    Assert.Contains(mReport, 'Nicht angefasst (ungespeicherte Änderungen im Editor): U.pas');
    Assert.AreEqual(cAssignedFree, mFiles.Files['U.pas']);
    Assert.AreEqual(1, mFiles.Writes, 'V.pas geschrieben');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.FixFindingsRefusesLowerConfidence;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('U.pas', cAssignedFree);
    Assert.WillRaise(
      procedure
      begin
        mEdit.FixFindings(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil), TServerSettings.Default, ''),
          ['U.pas'], ['redundant-assigned-free'], 'medium', True);
      end, EMcpToolError);
    Assert.WillRaise(
      procedure
      begin
        mEdit.FixFindings(TMcpRuleScope.Checking(TMcpComposition.TextChecks(nil, nil),
          TServerSettings.Default, ''), ['U.pas'], nil, '', True);
      end, EMcpToolError);
    Assert.AreEqual(0, mFiles.Writes);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

const
  cSchief = 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'   P;'#10'     P;'#10'end;'#10 +
    'end.';

procedure TMcpEditToolsTests.FormatCodeWithTextWritesNothing;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mText: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mText := mEdit.FormatCode(TFormatStyle.Default, 'U.pas', cSchief, TMcpFormatLines.All);
    Assert.Contains(mText, '2 Abweichungen');
    Assert.Contains(mText, 'Zeile 6: Einrückung 3 statt 2');
    Assert.Contains(mText, #10'  P;'#10'  P;'#10);
    Assert.AreEqual(0, mFiles.Writes);
    Assert.Contains(mEdit.FormatCode(TFormatStyle.Default, 'U.pas', 'unit U;'#10'interface'#10'implementation'#10 +
      'end.', TMcpFormatLines.All), 'Keine Abweichung');
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.FormatCodeWritesFileOrRange;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mText: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('U.pas', cSchief);
    mText := mEdit.FormatCode(TFormatStyle.Default, 'U.pas', TMcpFormatLines.All, True);
    Assert.Contains(mText, 'Vorschau');
    Assert.Contains(mText, '-    P;');
    Assert.AreEqual(0, mFiles.Writes);
    // Nur Zeile 7 (0-basiert 6).
    mEdit.FormatCode(TFormatStyle.Default, 'U.pas', TMcpFormatLines.Range(6, 6), False);
    Assert.AreEqual(1, mFiles.Writes);
    Assert.AreEqual(StringReplace(cSchief, '     P;', '  P;', []), mFiles.Files['U.pas']);
    mEdit.FormatCode(TFormatStyle.Default, 'U.pas', TMcpFormatLines.All, False);
    Assert.AreEqual(StringReplace(StringReplace(cSchief, '     P;', '  P;', []), '   P;', '  P;', []),
      mFiles.Files['U.pas']);
    Assert.Contains(mEdit.FormatCode(TFormatStyle.Default, 'U.pas', TMcpFormatLines.All, False), 'keine Abweichung');
    Assert.AreEqual(2, mFiles.Writes);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.FormatCodeRefusesSyntaxErrors;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('U.pas', 'unit U;'#10'interface'#10'implementation'#10'procedure P;'#10'begin'#10'   if then;'#10 +
      'end;'#10'end.');
    Assert.WillRaise(
      procedure
      begin
        mEdit.FormatCode(TFormatStyle.Default, 'U.pas', TMcpFormatLines.All, False);
      end, EMcpToolError);
    Assert.AreEqual(0, mFiles.Writes);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

const
  cConflicted = 'unit K;'#10'interface'#10'implementation'#10'<<<<<<< HEAD'#10'procedure A; begin end;'#10'======='#10 +
    'procedure B; begin end;'#10'>>>>>>> x'#10'end.';

/// <summary>Meldung, mit der AEdit die Änderungen AChanges ablehnt; '' wenn sie durchgehen.</summary>
function RefusalOf(AEdit: TMcpEditTools; const AChanges: TMcpFileChanges; ADryRun: Boolean): string;
begin
  Result := '';
  try
    AEdit.ApplyChanges('refactor', AChanges, ADryRun);
  except
    on E: EMcpToolError do
    begin
      Result := E.Message;
    end;
  end;
end;

procedure TMcpEditToolsTests.RefusesConflictedFiles;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mChanges, mDeleting: TMcpFileChanges;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('A.pas', 'Alt'#10);
    mFiles.Files.Add('K.pas', cConflicted);
    mChanges := Default(TMcpFileChanges);
    mChanges.Edits := [TMcpFileEdit.Create('A.pas', TTextRange.Create(0, 0, 0, 3), 'Neu'),
      TMcpFileEdit.Create('K.pas', TTextRange.Create(0, 5, 0, 6), 'L')];
    Assert.Contains(RefusalOf(mEdit, mChanges, True), 'K.pas', 'Vorschau');
    Assert.Contains(RefusalOf(mEdit, mChanges, False), 'K.pas', 'Schreiben');
    mDeleting := Default(TMcpFileChanges);
    mDeleting.Deleted := ['K.pas'];
    Assert.Contains(RefusalOf(mEdit, mDeleting, False), 'K.pas', 'Löschen');
    Assert.WillRaise(
      procedure
      begin
        mEdit.FormatCode(TFormatStyle.Default, 'K.pas', cConflicted, TMcpFormatLines.All);
      end, EMcpToolError);
    Assert.AreEqual(0, mFiles.Writes);
    mFiles.Files['K.pas'] := 'unit K;'#10'end.';
    Assert.AreEqual('', RefusalOf(mEdit, mChanges, False), 'aufgelöst');
    Assert.AreEqual(2, mFiles.Writes);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.CodeActionResolvesConflict;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  try
    mFiles.Files.Add('K.pas', cConflicted);
    mEdit.ApplyCodeAction(ScopeWith(TMergeConflictMarkerRule.Create), 'K.pas', 4, 'Andere Fassung nehmen ("x")',
      False);
    Assert.AreEqual('unit K;'#10'interface'#10'implementation'#10'procedure B; begin end;'#10'end.',
      mFiles.Files['K.pas']);
  finally
    mEdit.Free;
    mFiles.Free;
  end;
end;

procedure TMcpEditToolsTests.CodeActionHeadingFollowsLanguage;
var
  mFiles: TMemoryFiles;
  mEdit: TMcpEditTools;
  mText: string;
begin
  mFiles := TMemoryFiles.Create;
  mEdit := Tools(mFiles);
  TAtlasLocale.Use(TTextLanguage.English);
  try
    mFiles.Files.Add('U.pas', 'unit U;'#10'interface'#10'var'#10'  Alt: Integer;'#10'implementation'#10'end.');
    mText := mEdit.ApplyCodeAction(ScopeWith(TRenameRule.Create), 'U.pas', 4, 'test-alt', True);
  finally
    TAtlasLocale.Use(TTextLanguage.German);
    mEdit.Free;
    mFiles.Free;
  end;
  Assert.IsTrue(mText.StartsWith('Fix: '), mText);
end;

initialization
  TDUnitX.RegisterTestFixture(TMcpEditToolsTests);

end.
