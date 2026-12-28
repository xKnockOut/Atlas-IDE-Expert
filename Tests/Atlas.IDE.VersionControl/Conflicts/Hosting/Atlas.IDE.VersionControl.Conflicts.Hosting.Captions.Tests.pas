/// <summary>Zusammengesetzte Texte der Merge-Konflikte (#1892): Statusfeld, Liste, Build-Sperre und Köpfe des
/// Vergleichs.</summary>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Captions.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  /// <summary>Tests von TAtlasConflictCaptions.</summary>
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasConflictCaptionsTests = class
  private
    /// <summary>Sprache vor dem Test.</summary>
    FLanguage: TAtlasLanguage;
  public
    /// <summary>Stellt Deutsch ein.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Stellt die Sprache zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Feld der Statusleiste: Zahl der Konflikte, danach die Dateien ohne Marken, sonst leer.</summary>
    [Test]
    procedure StatusCountsConflictsFirst;
    /// <summary>Zeile der Liste mit Name, Stand und Ordner.</summary>
    [Test]
    procedure EntryNamesFileStateAndFolder;
    /// <summary>Der Grund der Build-Sperre nennt die Zahl der Konflikte.</summary>
    [Test]
    procedure BuildReasonNamesTheCount;
    /// <summary>Spaltenkopf mit der Bezeichnung hinter der Marke, ohne sie nur der Name der Seite.</summary>
    [Test]
    procedure SideShowsTheLabel;
    /// <summary>Gezählt werden Zeilen, in denen eine der Fassungen abweicht.</summary>
    [Test]
    procedure SummaryCountsDifferingRows;
  end;

implementation

uses
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Captions;

/// <summary>Datei AFileName mit Blöcken ab den Zeilen ALines.</summary>
function FileWith(const AFileName: string; const ALines: TArray<Integer>): TAtlasConflictFile;
begin
  Result.FileName := AFileName;
  Result.Lines := ALines;
end;

{ TAtlasConflictCaptionsTests }

procedure TAtlasConflictCaptionsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
end;

procedure TAtlasConflictCaptionsTests.TearDown;
begin
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasConflictCaptionsTests.StatusCountsConflictsFirst;
var
  mSolved: TAtlasConflictFile;
begin
  mSolved := FileWith('B.pas', nil);
  Assert.AreEqual('', TAtlasConflictCaptions.Status(nil, 0));
  Assert.AreEqual('1 Konflikt', TAtlasConflictCaptions.Status([FileWith('A.pas', [3]), mSolved], 1));
  Assert.AreEqual('2 Konflikte', TAtlasConflictCaptions.Status([FileWith('A.pas', [3, 9])], 2));
  Assert.AreEqual('1 Datei noch nicht als gelöst markiert', TAtlasConflictCaptions.Status([mSolved], 0));
  Assert.AreEqual('2 Dateien noch nicht als gelöst markiert', TAtlasConflictCaptions.Status([mSolved, mSolved], 0));
end;

procedure TAtlasConflictCaptionsTests.EntryNamesFileStateAndFolder;
begin
  Assert.AreEqual('A.pas · 2 Konflikte · C:\p\Src', TAtlasConflictCaptions.Entry(FileWith('C:\p\Src\A.pas', [3, 9])));
  Assert.AreEqual('A.dfm · noch nicht als gelöst markiert · C:\p',
    TAtlasConflictCaptions.Entry(FileWith('C:\p\A.dfm', nil)));
end;

procedure TAtlasConflictCaptionsTests.BuildReasonNamesTheCount;
begin
  Assert.AreEqual('1 Konflikt im Projekt. Erst auflösen, dann kompilieren.', TAtlasConflictCaptions.BuildReason(1));
  Assert.AreEqual('3 Konflikte im Projekt. Erst auflösen, dann kompilieren.', TAtlasConflictCaptions.BuildReason(3));
end;

procedure TAtlasConflictCaptionsTests.SideShowsTheLabel;
var
  mBlock: TConflictBlock;
begin
  mBlock := Default(TConflictBlock);
  mBlock.MineLabel := 'HEAD';
  mBlock.TheirsLabel := 'feature/x';
  Assert.AreEqual('Meine · HEAD', TAtlasConflictCaptions.Side(TAtlasConflictPart.Mine, mBlock));
  Assert.AreEqual('Basis', TAtlasConflictCaptions.Side(TAtlasConflictPart.Base, mBlock));
  Assert.AreEqual('Andere · feature/x', TAtlasConflictCaptions.Side(TAtlasConflictPart.Theirs, mBlock));
  Assert.AreEqual('', TAtlasConflictCaptions.Side(TAtlasConflictPart.Marker, mBlock));
end;

procedure TAtlasConflictCaptionsTests.SummaryCountsDifferingRows;
var
  mRows: TArray<TAtlasConflictRow>;
begin
  SetLength(mRows, 3);
  mRows[0].Mine.Changed := True;
  mRows[0].Theirs.Changed := True;
  Assert.AreEqual('1 Zeile weicht ab.', TAtlasConflictCaptions.Summary(mRows));
  mRows[2].Theirs.Changed := True;
  Assert.AreEqual('2 Zeilen weichen ab.', TAtlasConflictCaptions.Summary(mRows));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConflictCaptionsTests);

end.
