/// <summary>Tests der Zuordnung erzeugter Dateien zu ihrem Skript (#3855).</summary>
unit Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Notice.Tests;

// Hinweis über erzeugten Dateien (#3855): Datei der Liste finden, Skript und Befehl nennen, gemischte und fremde
// Dateien auslassen.

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TAtlasGeneratedNotices.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasGeneratedNoticeTests = class
  public
    /// <summary>Zu einer erzeugten Datei gehört das Skript aus der Liste.</summary>
    [Test]
    procedure FindsTheScriptOfAGeneratedFile;
    /// <summary>Dateinamen unter Windows: andere Schreibung und "\" passen auch.</summary>
    [Test]
    procedure IgnoresCaseAndSeparators;
    /// <summary>Gemischte Dateien (README.md) sind von Hand gepflegt; Dateien außerhalb der Wurzel und eine
    /// ungültige Liste ergeben keinen Hinweis.</summary>
    [Test]
    procedure SkipsMixedAndForeignFiles;
    /// <summary>Der Aufruf nennt das Programm, das das Skript ausführt.</summary>
    [Test]
    procedure CommandNamesTheInterpreter;
    /// <summary>Die Liste liegt unter dem Stammordner des Repositorys.</summary>
    [Test]
    procedure TableLiesUnderTheRoot;
    /// <summary>Verwerfen (Akzeptanzkriterium): Der Puffer bekommt den Stand des Repositorys, seine Zeilenenden
    /// bleiben.</summary>
    [Test]
    procedure RestoreBringsBackTheOtherText;
    /// <summary>Nur andere Zeilenenden sind keine Änderung.</summary>
    [Test]
    procedure RestoreIsEmptyForTheSameLines;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Notice;

const
  cTable = '{"files":[{"path":"docs/Regeln.md","script":"Tools/Update-RuleCatalog.ps1"},' +
    '{"path":"Src/Data*.pas","script":"Tools/Update-ConfigDoc.ps1"}],' +
    '"mixed":[{"path":"README.md","script":"Tools/Update-RuleCatalog.ps1","numbersIn":["check rules"]}]}';

/// <summary>Pfad unter der Wurzel der Tests mit den Trennern der Plattform.</summary>
function Local(const APath: string): string;
begin
  Result := ('/repo/' + APath).Replace('/', PathDelim);
end;

/// <summary>Stammordner des gedachten Repositorys.</summary>
function Root: string;
begin
  Result := Local('').TrimRight([PathDelim]);
end;

{ TAtlasGeneratedNoticeTests }

procedure TAtlasGeneratedNoticeTests.FindsTheScriptOfAGeneratedFile;
var
  mNotice: TAtlasGeneratedNotice;
begin
  Assert.IsTrue(TAtlasGeneratedNotices.Find(cTable, Root, Local('docs/Regeln.md'), mNotice));
  Assert.AreEqual(Local('docs/Regeln.md'), mNotice.FileName);
  Assert.AreEqual(Root, mNotice.Root);
  Assert.AreEqual('docs/Regeln.md', mNotice.Path);
  Assert.AreEqual('Tools/Update-RuleCatalog.ps1', mNotice.Script);
  Assert.AreEqual(Local('Tools/Update-RuleCatalog.ps1'), mNotice.ScriptFile);
  // Wurzel mit Trenner am Ende, Eintrag mit Platzhalter.
  Assert.IsTrue(TAtlasGeneratedNotices.Find(cTable, Root + PathDelim, Local('Src/DataB.pas'), mNotice));
  Assert.AreEqual(Root, mNotice.Root);
  Assert.AreEqual('Tools/Update-ConfigDoc.ps1', mNotice.Script);
end;

procedure TAtlasGeneratedNoticeTests.IgnoresCaseAndSeparators;
var
  mNotice: TAtlasGeneratedNotice;
begin
  Assert.IsTrue(TAtlasGeneratedNotices.Find(cTable, Root.ToUpper, Local('Docs/regeln.md'), mNotice));
  Assert.AreEqual('Docs/regeln.md', mNotice.Path);
end;

procedure TAtlasGeneratedNoticeTests.SkipsMixedAndForeignFiles;
var
  mNotice: TAtlasGeneratedNotice;
begin
  Assert.IsFalse(TAtlasGeneratedNotices.Find(cTable, Root, Local('README.md'), mNotice));
  Assert.IsFalse(TAtlasGeneratedNotices.Find(cTable, Root, Local('docs/Andere.md'), mNotice));
  Assert.IsFalse(TAtlasGeneratedNotices.Find(cTable, Root + '2', Local('docs/Regeln.md'), mNotice));
  Assert.IsFalse(TAtlasGeneratedNotices.Find(cTable, '', 'docs/Regeln.md', mNotice));
  Assert.IsFalse(TAtlasGeneratedNotices.Find('{', Root, Local('docs/Regeln.md'), mNotice));
end;

procedure TAtlasGeneratedNoticeTests.CommandNamesTheInterpreter;
var
  mNotice: TAtlasGeneratedNotice;
begin
  mNotice := Default(TAtlasGeneratedNotice);
  mNotice.Script := 'Tools/Update-RuleCatalog.ps1';
  Assert.AreEqual('pwsh Tools/Update-RuleCatalog.ps1', mNotice.Command);
  mNotice.Script := 'Tools/Build Docs.PS1';
  Assert.AreEqual('pwsh "Tools/Build Docs.PS1"', mNotice.Command);
  mNotice.Script := 'Tools/gen.py';
  Assert.AreEqual('python Tools/gen.py', mNotice.Command);
  mNotice.Script := 'Tools/gen.sh';
  Assert.AreEqual('bash Tools/gen.sh', mNotice.Command);
  mNotice.Script := 'Tools/gen.cmd';
  Assert.AreEqual('Tools\gen.cmd', mNotice.Command);
end;

procedure TAtlasGeneratedNoticeTests.TableLiesUnderTheRoot;
begin
  Assert.AreEqual(Local('Tools/CI/generated-files.json'), TAtlasGeneratedNotices.TableFile(Root));
end;

procedure TAtlasGeneratedNoticeTests.RestoreBringsBackTheOtherText;
const
  cBuffer = 'eins'#13#10'von Hand'#13#10'drei'#13#10'mehr';
  cStored = 'eins'#10'zwei'#10'drei'#10;
var
  mEdit: TLspWorkspaceEdit;
begin
  mEdit := TAtlasGeneratedNotices.Restore('C:\repo\Regeln.md', cBuffer, cStored);
  Assert.AreEqual(1, mEdit.EditCount, 'ein Rückgängig-Schritt');
  Assert.AreEqual('C:\repo\Regeln.md', mEdit.Files[0].FileName);
  Assert.AreEqual('eins'#13#10'zwei'#13#10'drei'#13#10, TLspEdits.Apply(cBuffer, mEdit.Files[0].Edits));
end;

procedure TAtlasGeneratedNoticeTests.RestoreIsEmptyForTheSameLines;
begin
  Assert.IsTrue(TAtlasGeneratedNotices.Restore('a.md', 'eins'#13#10'zwei', 'eins'#10'zwei').IsEmpty);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasGeneratedNoticeTests);

end.
