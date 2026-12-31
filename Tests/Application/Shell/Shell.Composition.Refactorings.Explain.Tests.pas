unit Shell.Composition.Refactorings.Explain.Tests;

// „Erklären an der Stelle“ (#2618) über den Befehl des Servers mit den Diensten des Hosts: Der Teil meldet
// atlas.server.explainCompilerMessage an, liest den Quelltext über ReadText, nimmt den Fallenkatalog des Projekts
// aus dem Dienst TrapCatalogFor und die Delphi-Version aus DelphiVersionFor. Ohne Katalog antwortet er mit den
// eingebauten Fallen, ohne Datei nur mit der allgemeinen Erklärung.

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Compiler.TrapCatalog,
  Lsp.Adapters.Commands,
  Shell.Composition.Refactorings.Services,
  Shell.Composition.Refactorings,
  Atlas.Common.Semantics.Contract;

type
  [TestFixture]
  TShellExplainRefactoringsTests = class
  private
    FDocuments: IDocumentStore;
    FCommands: TLspCommands;
    FRefactorings: TShellRefactorings;
    FCatalog: TProjectTrapCatalog;
    /// <summary>Hängt am Quelltext, den ReadText liefert.</summary>
    FSuffix: string;
    function Run(const AArguments: string): TJSONObject;
    /// <summary>Quelltext cSource mit FSuffix für /tmp/Daten.pas.</summary>
    function ReadSource(const AFileName: string; out AText: string): Boolean;
    /// <summary>Antwort des Befehls für die Korrekturen über Dateien auf eine Meldung H2443.</summary>
    function BulkFixes: TJSONObject;
    function CatalogOf(const AFileName: string): TProjectTrapCatalog;
    function SettingsFor(const AUri: string): TRefactoringSettings;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure CommandIsRegisteredAndReadsTheSourceLine;
    [Test]
    procedure ProjectCatalogComesFromTheService;
    [Test]
    procedure NoActionsComeFromThePart;
    /// <summary>#2631: Der Befehl für die Korrekturen über Dateien steht neben dem Erklären und nutzt die Korrekturen
    /// des Editors.</summary>
    [Test]
    procedure BulkCommandUsesTheEditorFixes;
    /// <summary>In einer Datei mit Merge-Konflikt bietet der Befehl keine Korrektur an.</summary>
    [Test]
    procedure ConflictedFileHasNoFixes;
  end;

implementation

uses
  System.SysUtils,
  // Inline-Funktionen von TJSONArray und TJSONObject (H2443).
  System.Generics.Collections,
  Atlas.Common.Documents.Providers.DocumentStore,
  Lsp.Adapters.CompilerExplain,
  Lsp.Adapters.CompilerBulkFix,
  Shell.Composition.Refactorings.TestSupport;

const
  cUri = 'file:///tmp/Daten.pas';
  cSource = 'unit Daten; interface'#10#10'implementation uses System.SysUtils;'#10#10'procedure Warte;'#10'begin'#10'  Altlast.Load(A);'#10'end;'#10#10'end.'#10;
  cCatalog =
    '{"traps": [{"id": "altlast", "codes": ["E2003"], "names": ["Altlast"], "line": ["Altlast."],' +
    ' "title": "Altlast fehlt", "reason": "Die Unit Altlast fehlt in uses.", "fix": "Unit Altlast aufnehmen."}]}';

{ TShellExplainRefactoringsTests }

function TShellExplainRefactoringsTests.ReadSource(const AFileName: string; out AText: string): Boolean;
begin
  AText := cSource + FSuffix;
  Result := SameText(AFileName, '/tmp/Daten.pas');
end;

function TShellExplainRefactoringsTests.CatalogOf(const AFileName: string): TProjectTrapCatalog;
begin
  Result := FCatalog;
end;

function TShellExplainRefactoringsTests.SettingsFor(const AUri: string): TRefactoringSettings;
begin
  Result := Default(TRefactoringSettings);
end;

function TShellExplainRefactoringsTests.Run(const AArguments: string): TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue('[' + AArguments + ']') as TJSONArray;
  try
    Result := FCommands.Execute(TLspCompilerExplain.cCommand, mArguments) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

procedure TShellExplainRefactoringsTests.Setup;
var
  mServices: TShellRefactoringServices;
begin
  FCatalog := Default(TProjectTrapCatalog);
  FDocuments := TDocumentStore.Create;
  mServices := NewRefactoringServices(FDocuments, SettingsFor);
  mServices.ReadText := ReadSource;
  mServices.TrapCatalogFor := CatalogOf;
  FRefactorings := TShellRefactorings.Create(mServices);
  FCommands := TLspCommands.Create;
  FRefactorings.Register(FCommands);
end;

procedure TShellExplainRefactoringsTests.TearDown;
begin
  FreeAndNil(FCommands);
  FreeAndNil(FRefactorings);
  FDocuments := nil;
  FSuffix := '';
  FCatalog := Default(TProjectTrapCatalog);
end;

procedure TShellExplainRefactoringsTests.CommandIsRegisteredAndReadsTheSourceLine;
var
  mAnswer: TJSONObject;
  mMessage: TJSONObject;
begin
  mAnswer := Run('{"code": "E2003", "message": "Undeclared identifier: ''Altlast''", "file": "/tmp/Daten.pas",' +
    ' "line": 7, "language": "en"}');
  try
    mMessage := (mAnswer.GetValue('messages') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual('E2003', mMessage.GetValue<string>('code'));
    Assert.AreEqual('Altlast.Load(A);', mMessage.GetValue<string>('sourceLine'));
  finally
    mAnswer.Free;
  end;
end;

procedure TShellExplainRefactoringsTests.ProjectCatalogComesFromTheService;
var
  mAnswer: TJSONObject;
begin
  FCatalog := TProjectTrapCatalogs.Parse(cCatalog, 'atlas-traps.json');
  mAnswer := Run('{"code": "E2003", "message": "Undeclared identifier: ''Altlast''", "file": "/tmp/Daten.pas",' +
    ' "line": 7, "language": "de"}');
  try
    Assert.IsTrue(Pos('altlast', LowerCase(mAnswer.ToJSON)) > 0, mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

function TShellExplainRefactoringsTests.BulkFixes: TJSONObject;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONObject.ParseJSONValue('[{"messages": [{"code": "H2443", "message": "Inline function ' +
    '''Altlast.Load'' not expanded, unit ''System.Generics.Collections'' missing", "file": "/tmp/Daten.pas", ' +
    '"line": 7}], "language": "en"}]') as TJSONArray;
  try
    Result := FCommands.Execute(TLspCompilerBulkFix.cCommand, mArguments) as TJSONObject;
  finally
    mArguments.Free;
  end;
end;

procedure TShellExplainRefactoringsTests.BulkCommandUsesTheEditorFixes;
var
  mAnswer: TJSONObject;
  mFile: TJSONObject;
begin
  mAnswer := BulkFixes;
  try
    Assert.AreEqual(1, (mAnswer.GetValue('safe') as TJSONArray).Count, mAnswer.ToJSON);
    mFile := (mAnswer.GetValue('files') as TJSONArray).Items[0] as TJSONObject;
    Assert.AreEqual(1, mFile.GetValue<Integer>('fixes'));
    Assert.IsTrue(mFile.GetValue<string>('diff').Contains('System.Generics.Collections'), mFile.GetValue<string>('diff'));
  finally
    mAnswer.Free;
  end;
end;

procedure TShellExplainRefactoringsTests.ConflictedFileHasNoFixes;
var
  mAnswer: TJSONObject;
begin
  FSuffix := '<<<<<<< HEAD'#10'======='#10'>>>>>>> x'#10;
  mAnswer := BulkFixes;
  try
    Assert.AreEqual(0, (mAnswer.GetValue('files') as TJSONArray).Count, mAnswer.ToJSON);
  finally
    mAnswer.Free;
  end;
end;

procedure TShellExplainRefactoringsTests.NoActionsComeFromThePart;
var
  mRange: TTextRange;
begin
  mRange := Default(TTextRange);
  Assert.AreEqual(0, Integer(Length(FRefactorings.Actions(cUri, mRange))));
end;

end.
