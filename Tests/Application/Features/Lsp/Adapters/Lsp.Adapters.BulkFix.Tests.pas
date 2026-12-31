unit Lsp.Adapters.BulkFix.Tests;

// Tests für den Befehl atlas.server.fixFindings (#1352): Antwort mit
// Zusammenfassung, Diff und WorkspaceEdit je Datei, nur geänderte Dateien,
// Baseline-Treffer bleiben, Fehler bei fehlenden Regeln und zu niedriger
// Untergrenze. Der Formular-Kommentar der .dpr ändert die .dproj im selben Edit
// mit (Dateien auf der Platte, die Regel liest die .dproj dort).

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TLspBulkFixTests = class
  private
    FFolder: string;
  public
    [TearDown]
    procedure TearDown;
    [Test]
    procedure AnswersWithDiffAndEdit;
    [Test]
    procedure UnchangedAndUnreadableFilesAreLeftOut;
    [Test]
    procedure BaselineFindingsStay;
    /// <summary>"ignoreBaseline" (#2606): Auch was die Baseline ausblendet, wird korrigiert.</summary>
    [Test]
    procedure IgnoreBaselineFixesHiddenFindings;
    [Test]
    procedure RefusesMissingRulesAndLowerConfidence;
    [Test]
    procedure FormCommentAlsoChangesProject;
    /// <summary>Mischstand nach Rückgängig im Editor: Die .dproj ist schon angeglichen, die .dpr nicht. Jede
    /// Korrektur der .dpr kommt, die .dproj bleibt passend (Handtest 08.12.2026, ProjC).</summary>
    [Test]
    procedure FormCommentWithProjectAlreadyAligned;
    [Test]
    procedure CycleFileIsListedWithItsRules;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Configuration.Contract,
  Rules.Internals.Checker,
  Atlas.Common.Findings.Contract.Baseline,
  Atlas.Common.Findings.Baseline,
  Rules.Internals.Builtin,
  Rules.Contract.CheckContext,
  Atlas.Common.Documents.Uris,
  Lsp.Contract,
  Lsp.Adapters.BulkFix,
  Atlas.Tests.LspRules,
  Atlas.Tests.TempFolder;

const
  cAssignedFree = 'unit U;'#13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure Weg(AList: TStringList);'#13#10'begin'#13#10 +
    '  if Assigned(AList) then'#13#10'    AList.Free;'#13#10'end;'#13#10#13#10'end.'#13#10;
  cClean = 'unit V;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  cKasse = 'program Kasse;'#13#10'uses'#13#10'  Vcl.Forms,'#13#10'  Kunden in ''Kunden.pas'';'#13#10 +
    '{$R *.res}'#13#10'begin'#13#10'end.'#13#10;
  cKasseProject = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10'        <MainSource>Kasse.dpr</MainSource>'#13#10'    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '        <DCCReference Include="Kunden.pas"/>'#13#10'    </ItemGroup>'#13#10'</Project>'#13#10;
  cKunden = 'unit Kunden;'#13#10'interface'#13#10'uses Vcl.Forms;'#13#10'type'#13#10 +
    '  TfrmKunden = class(TForm)'#13#10'  end;'#13#10'implementation'#13#10'{$R *.dfm}'#13#10'end.'#13#10;
  cKundenForm = 'object frmKunden: TfrmKunden'#13#10'end'#13#10;
  // .dpr: Kunden ohne Kommentar, Artikel und Lager mit altem Namen.
  cLaden = 'program Laden;'#13#10'uses'#13#10'  Vcl.Forms,'#13#10'  Kunden in ''Kunden.pas'','#13#10 +
    '  Artikel in ''Artikel.pas'' {frmAlt},'#13#10'  Lager in ''Lager.pas'' {frmLagerAlt};'#13#10 +
    '{$R *.res}'#13#10'begin'#13#10'end.'#13#10;
  // .dproj: Kunden und Artikel schon angeglichen (erster Lauf), Lager noch alt.
  cLadenProject = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#13#10 +
    '    <PropertyGroup>'#13#10'        <MainSource>Laden.dpr</MainSource>'#13#10'    </PropertyGroup>'#13#10 +
    '    <ItemGroup>'#13#10 +
    '        <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>'#13#10 +
    '        <DCCReference Include="Kunden.pas">'#13#10'            <Form>frmKunden</Form>'#13#10 +
    '        </DCCReference>'#13#10 +
    '        <DCCReference Include="Artikel.pas">'#13#10'            <Form>frmArtikel</Form>'#13#10 +
    '        </DCCReference>'#13#10 +
    '        <DCCReference Include="Lager.pas">'#13#10'            <Form>frmLagerAlt</Form>'#13#10 +
    '        </DCCReference>'#13#10'    </ItemGroup>'#13#10'</Project>'#13#10;

var
  Baseline: IRuleBaseline;

/// <summary>Text der Testdatei AFileName (U.pas, V.pas, sonst von der Platte); '' für jede andere.</summary>
function TextOf(const AFileName: string): string;
var
  mName: string;
begin
  mName := LowerCase(ExtractFileName(AFileName));
  Result := '';
  // Dateien auf der Platte (Formular-Kommentar): wie der Editor ohne offenen Puffer.
  if TFile.Exists(AFileName) then
  begin
    Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  end;
  if mName = 'u.pas' then
  begin
    Result := cAssignedFree;
  end;
  if mName = 'v.pas' then
  begin
    Result := cClean;
  end;
end;

/// <summary>Nur U.pas und V.pas sind lesbar.</summary>
function ReadText(const AFileName: string; out AText: string): Boolean;
begin
  AText := TextOf(AFileName);
  Result := AText <> '';
end;

/// <summary>Umfeld wie im Editor: eingebaute Regeln, Vorgaben, Pfad U.pas bzw. V.pas, Baseline.</summary>
function Contexts: TRuleContextProvider;
begin
  Result :=
    function(const AUri: string; out AContext: TRuleCheckContext): Boolean
    begin
      AContext := Default(TRuleCheckContext);
      AContext.Rules := BuiltinRules;
      AContext.Settings := TServerSettings.Default;
      AContext.RelativePath := ExtractFileName(TDocumentUris.PathOrSelf(AUri));
      AContext.Baseline := Baseline;
      Result := True;
    end;
end;

function Execute(const AArguments: string): TJSONObject;
var
  mFix: TLspBulkFix;
  mArguments: TJSONArray;
begin
  mFix := TLspBulkFix.Create(TTestLspRules.BulkFix(Contexts(), ReadText));
  mArguments := TJSONObject.ParseJSONValue(AArguments) as TJSONArray;
  try
    Result := mFix.Execute(mArguments) as TJSONObject;
  finally
    mArguments.Free;
    mFix.Free;
  end;
end;

type
  /// <summary>Sammelkorrektur, die für eine Datei einen Kreis meldet (#2612).</summary>
  TCycleFix = class(TInterfacedObject, ILspBulkFix)
    function Run(const AFileNames: TArray<string>; const AFixRules: TArray<string>; const AMinConfidence: string;
      AIgnoreBaseline: Boolean; out ARun: TLspBulkFixRun; out AError: string): Boolean;
  end;

function TCycleFix.Run(const AFileNames: TArray<string>; const AFixRules: TArray<string>;
  const AMinConfidence: string; AIgnoreBaseline: Boolean; out ARun: TLspBulkFixRun; out AError: string): Boolean;
begin
  ARun := Default(TLspBulkFixRun);
  ARun.Summary := 'Kreis in 1 Datei: a-rule ↔ b-rule (U.pas), nicht korrigiert';
  SetLength(ARun.Files, 1);
  ARun.Files[0].FileName := 'C:\P\U.pas';
  ARun.Files[0].OldText := 'foo';
  ARun.Files[0].NewText := 'foo';
  ARun.Files[0].Cycle := 'a-rule ↔ b-rule';
  AError := '';
  Result := True;
end;

{ TLspBulkFixTests }

procedure TLspBulkFixTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
end;

procedure TLspBulkFixTests.FormCommentAlsoChangesProject;
var
  mAnswer, mFile, mChanges: TJSONObject;
  mDpr, mDproj, mDiff: string;
begin
  Baseline := nil;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBulkFixForm' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
  mDpr := TPath.Combine(FFolder, 'Kasse.dpr');
  mDproj := TPath.Combine(FFolder, 'Kasse.dproj');
  TFile.WriteAllText(mDpr, cKasse);
  TFile.WriteAllText(mDproj, cKasseProject);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Kunden.pas'), cKunden);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Kunden.dfm'), cKundenForm);
  mAnswer := Execute('[{"rules": ["project-form-comment"], "files": ["' + mDpr.Replace('\', '\\') + '"]}]');
  try
    Assert.AreEqual(1, mAnswer.GetValue<TJSONArray>('files').Count, mAnswer.ToJSON);
    mFile := mAnswer.GetValue<TJSONArray>('files').Items[0] as TJSONObject;
    Assert.AreEqual(1, mFile.GetValue<Integer>('fixes'));
    mDiff := mFile.GetValue<string>('diff');
    Assert.IsTrue(Pos('+  Kunden in ''Kunden.pas'' {frmKunden};', mDiff) > 0, mDiff);
    Assert.IsTrue(Pos('+++ b/Kasse.dproj', mDiff) > 0, mDiff);
    Assert.IsTrue(Pos('<Form>frmKunden</Form>', mDiff) > 0, mDiff);
    mChanges := mFile.GetValue<TJSONObject>('edit').GetValue<TJSONObject>('changes');
    Assert.AreEqual(2, Integer(mChanges.Count));
    Assert.IsNotNull(mChanges.GetValue(TDocumentUris.FromPath(mDpr)));
    Assert.IsNotNull(mChanges.GetValue(TDocumentUris.FromPath(mDproj)));
  finally
    mAnswer.Free;
  end;
end;

/// <summary>Unit AName mit Formular frmAName in FFolder.</summary>
procedure WriteFormUnit(const AFolder, AName: string);
begin
  TFile.WriteAllText(TPath.Combine(AFolder, AName + '.pas'), 'unit ' + AName + ';'#13#10'interface'#13#10 +
    'uses Vcl.Forms;'#13#10'type'#13#10'  Tfrm' + AName + ' = class(TForm)'#13#10'  end;'#13#10'implementation' +
    #13#10'{$R *.dfm}'#13#10'end.'#13#10);
  TFile.WriteAllText(TPath.Combine(AFolder, AName + '.dfm'), 'object frm' + AName + ': Tfrm' + AName + #13#10 +
    'end'#13#10);
end;

procedure TLspBulkFixTests.FormCommentWithProjectAlreadyAligned;
var
  mAnswer, mFile: TJSONObject;
  mDpr, mDiff: string;
begin
  Baseline := nil;
  FFolder := TPath.Combine(TPath.GetTempPath, 'AtlasBulkFixAligned' + IntToStr(Random(MaxInt)));
  TDirectory.CreateDirectory(FFolder);
  mDpr := TPath.Combine(FFolder, 'Laden.dpr');
  TFile.WriteAllText(mDpr, cLaden);
  TFile.WriteAllText(TPath.Combine(FFolder, 'Laden.dproj'), cLadenProject);
  WriteFormUnit(FFolder, 'Kunden');
  WriteFormUnit(FFolder, 'Artikel');
  WriteFormUnit(FFolder, 'Lager');
  mAnswer := Execute('[{"rules": ["project-form-comment"], "files": ["' + mDpr.Replace('\', '\\') + '"]}]');
  try
    Assert.AreEqual(1, mAnswer.GetValue<TJSONArray>('files').Count, mAnswer.ToJSON);
    mFile := mAnswer.GetValue<TJSONArray>('files').Items[0] as TJSONObject;
    mDiff := mFile.GetValue<string>('diff');
    Assert.AreEqual(3, mFile.GetValue<Integer>('fixes'), mAnswer.ToJSON);
    Assert.IsTrue(Pos('+  Kunden in ''Kunden.pas'' {frmKunden},', mDiff) > 0, mDiff);
    Assert.IsTrue(Pos('+  Artikel in ''Artikel.pas'' {frmArtikel},', mDiff) > 0, mDiff);
    Assert.IsTrue(Pos('+  Lager in ''Lager.pas'' {frmLager};', mDiff) > 0, mDiff);
    Assert.IsTrue(Pos('<Form>frmLager</Form>', mDiff) > 0, mDiff);
    // Die Gegenrichtung: project-files-out-of-sync allein korrigiert Kunden nicht, nennt aber die Regel.
    mAnswer.Free;
    mAnswer := Execute('[{"rules": ["project-files-out-of-sync"], "files": ["' + mDpr.Replace('\', '\\') + '"]}]');
    Assert.Contains(mAnswer.GetValue<string>('summary'), 'korrigiert project-form-comment', mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBulkFixTests.AnswersWithDiffAndEdit;
var
  mAnswer, mFile: TJSONObject;
  mChanges, mRule: TJSONObject;
begin
  Baseline := nil;
  mAnswer := Execute('[{"rules": ["redundant-assigned-free"], "files": ["C:\\P\\U.pas"]}]');
  try
    Assert.StartsWith('Vorschau: 1 Korrekturen in 1 Dateien', mAnswer.GetValue<string>('summary'));
    Assert.AreEqual(1, mAnswer.GetValue<TJSONArray>('files').Count);
    mFile := mAnswer.GetValue<TJSONArray>('files').Items[0] as TJSONObject;
    Assert.AreEqual('C:\P\U.pas', mFile.GetValue<string>('file'));
    Assert.AreEqual(1, mFile.GetValue<Integer>('fixes'));
    Assert.IsFalse(mFile.GetValue<Boolean>('rejected'));
    mRule := mFile.GetValue<TJSONArray>('rules').Items[0] as TJSONObject;
    Assert.AreEqual('redundant-assigned-free', mRule.GetValue<string>('rule'));
    Assert.StartsWith('--- a/U.pas', mFile.GetValue<string>('diff'));
    Assert.IsTrue(Pos('-  if Assigned(AList) then', mFile.GetValue<string>('diff')) > 0);
    mChanges := mFile.GetValue<TJSONObject>('edit').GetValue<TJSONObject>('changes');
    Assert.AreEqual(1, Integer(mChanges.Count));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBulkFixTests.CycleFileIsListedWithItsRules;
var
  mFix: TLspBulkFix;
  mAnswer: TJSONObject;
  mFile: TJSONObject;
  mArguments: TJSONArray;
begin
  mFix := TLspBulkFix.Create(TCycleFix.Create);
  mArguments := TJSONObject.ParseJSONValue('[{"rules": ["all"], "files": ["C:\\P\\U.pas"]}]') as TJSONArray;
  try
    mAnswer := mFix.Execute(mArguments) as TJSONObject;
    try
      Assert.StartsWith('Kreis in 1 Datei', mAnswer.GetValue<string>('summary'));
      Assert.AreEqual(1, mAnswer.GetValue<TJSONArray>('files').Count);
      mFile := mAnswer.GetValue<TJSONArray>('files').Items[0] as TJSONObject;
      Assert.AreEqual('a-rule ↔ b-rule', mFile.GetValue<string>('cycle'));
      Assert.IsFalse(mFile.GetValue<Boolean>('rejected'));
      Assert.IsNull(mFile.GetValue('diff'));
      Assert.IsNull(mFile.GetValue('edit'));
    finally
      mAnswer.Free;
    end;
  finally
    mArguments.Free;
    mFix.Free;
  end;
end;

procedure TLspBulkFixTests.UnchangedAndUnreadableFilesAreLeftOut;
var
  mAnswer: TJSONObject;
begin
  Baseline := nil;
  mAnswer := Execute('[{"rules": ["all"], "files": ["V.pas", "Fehlt.pas"]}]');
  try
    Assert.AreEqual(0, mAnswer.GetValue<TJSONArray>('files').Count);
    Assert.StartsWith('Vorschau: 0 Korrekturen in 0 Dateien', mAnswer.GetValue<string>('summary'));
  finally
    mAnswer.Free;
  end;
end;

procedure TLspBulkFixTests.BaselineFindingsStay;
var
  mSource: TBaselineSource;
  mAnswer: TJSONObject;
begin
  // Was in der Baseline steht, korrigiert die Sammelkorrektur nicht (wie im Editor ausgeblendet).
  mSource.Path := 'U.pas';
  mSource.Text := cAssignedFree;
  mSource.Findings := TFileChecker.CheckText(BuiltinRules, TServerSettings.Default, 'U.pas', cAssignedFree);
  Baseline := TRuleBaseline.FromJson(TRuleBaseline.Build(TArray<TBaselineSource>.Create(mSource)));
  try
    mAnswer := Execute('[{"rules": ["redundant-assigned-free"], "files": ["U.pas"]}]');
    try
      Assert.AreEqual(0, mAnswer.GetValue<TJSONArray>('files').Count);
    finally
      mAnswer.Free;
    end;
  finally
    Baseline := nil;
  end;
end;

procedure TLspBulkFixTests.IgnoreBaselineFixesHiddenFindings;
var
  mSource: TBaselineSource;
  mAnswer: TJSONObject;
begin
  mSource.Path := 'U.pas';
  mSource.Text := cAssignedFree;
  mSource.Findings := TFileChecker.CheckText(BuiltinRules, TServerSettings.Default, 'U.pas', cAssignedFree);
  Baseline := TRuleBaseline.FromJson(TRuleBaseline.Build(TArray<TBaselineSource>.Create(mSource)));
  try
    mAnswer := Execute('[{"rules": ["redundant-assigned-free"], "files": ["U.pas"], "ignoreBaseline": true}]');
    try
      Assert.AreEqual(1, mAnswer.GetValue<TJSONArray>('files').Count);
      Assert.AreEqual(1, (mAnswer.GetValue<TJSONArray>('files').Items[0] as TJSONObject).GetValue<Integer>('fixes'));
    finally
      mAnswer.Free;
    end;
    // Ausdrücklich abgeschaltet gilt die Baseline wie vorher.
    mAnswer := Execute('[{"rules": ["redundant-assigned-free"], "files": ["U.pas"], "ignoreBaseline": false}]');
    try
      Assert.AreEqual(0, mAnswer.GetValue<TJSONArray>('files').Count);
    finally
      mAnswer.Free;
    end;
  finally
    Baseline := nil;
  end;
end;

procedure TLspBulkFixTests.RefusesMissingRulesAndLowerConfidence;
begin
  Baseline := nil;
  Assert.WillRaise(
    procedure
    begin
      Execute('[{"files": ["U.pas"]}]').Free;
    end, EJsonRpcError);
  Assert.WillRaise(
    procedure
    begin
      Execute('[{"rules": ["redundant-assigned-free"], "files": ["U.pas"], "minConfidence": "medium"}]').Free;
    end, EJsonRpcError);
  Assert.WillRaise(
    procedure
    begin
      Execute('[]').Free;
    end, EJsonRpcError);
end;

initialization
  TDUnitX.RegisterTestFixture(TLspBulkFixTests);

end.
