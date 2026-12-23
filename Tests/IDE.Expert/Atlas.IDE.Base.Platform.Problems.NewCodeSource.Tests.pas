unit Atlas.IDE.Base.Platform.Problems.NewCodeSource.Tests;

// Tests für die Quelle der geänderten Zeilen von „Nur neuer Code“ (#2374) mit ersetztem Zugang zu Server,
// Arbeitskopie und Änderungsmarken: Schalter aus, ohne Versionsverwaltung, SVN mit Basis branch, Anfrage an
// atlas/changedLines und ihre Antwort, ungespeicherte Zeilen offener Puffer, Neufragen nach dem Speichern, ohne
// Server, Statuszeile in allen Zuständen und eine späte Antwort nach dem Ende der Quelle.

interface

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Problems.NewCodeSource;

type
  [TestFixture]
  [Category('Atlas.IDE.Base')]
  TAtlasNewCodeSourceTests = class
  private
    FSaved: TAtlasLanguage;
    FKind: TAtlasVcsKind;
    FRequests: Integer;
    FMethod: string;
    FParams: string;
    FDone: TProc<string>;
    FServer: Boolean;
    FAge: Int64;
    FChanges: TAtlasLineChangeList;
    FSource: TAtlasNewCodeSource;
    function Environment: TAtlasNewCodeEnvironment;
    function Settings(AEnabled: Boolean; const ABase: string): TAtlasNewCodeSettings;
    procedure Tick(const ABase: string; ANowMs: UInt64);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SwitchOffHasNoLines;
    [Test]
    procedure SwitchOffStillKnowsTheBlock;
    [Test]
    procedure WithoutVcsTheSwitchIsBlocked;
    [Test]
    procedure BranchUnderSvnIsBlocked;
    [Test]
    procedure DaysUnderSvnAsksTheServer;
    [Test]
    procedure AsksTheServerWithBase;
    [Test]
    procedure AnswerGivesTheLines;
    [Test]
    procedure UnsavedLinesCountBeforeTheAnswer;
    [Test]
    procedure SaveAsksAgain;
    [Test]
    procedure WithoutServerTheStatusSaysSo;
    [Test]
    procedure LateAnswerAfterFreeIsIgnored;
  end;

implementation

uses
  Atlas.IDE.Base.Platform.Problems.NewCodeStatus;

const
  cRoot = 'repo';

function MainFile: string;
begin
  Result := cRoot + PathDelim + 'Source' + PathDelim + 'Main.pas';
end;

/// <summary>Antwort des Servers: Main.pas mit den Zeilen 4 bis 6 gegenüber main.</summary>
function AnswerJson: string;
begin
  Result := '{"vcs":"Git","base":"branch","ref":"main","files":[{"uri":"' +
    StringReplace(MainFile, '\', '\\', [rfReplaceAll]) + '","spans":[[4,6]]}]}';
end;

{ TAtlasNewCodeSourceTests }

procedure TAtlasNewCodeSourceTests.Setup;
begin
  FSaved := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  FKind := TAtlasVcsKind.Git;
  FServer := True;
  // DUnitX legt die Testklasse nur einmal an: Zähler je Test auf null.
  FRequests := 0;
  FAge := 0;
  FSource := TAtlasNewCodeSource.Create(Environment);
end;

procedure TAtlasNewCodeSourceTests.TearDown;
begin
  FreeAndNil(FSource);
  FDone := nil;
  FMethod := '';
  FParams := '';
  FChanges := nil;
  TAtlasStrings.Language := FSaved;
end;

function TAtlasNewCodeSourceTests.Environment: TAtlasNewCodeEnvironment;
begin
  Result := Default(TAtlasNewCodeEnvironment);
  Result.Request :=
    function(const AMethod, AParamsJson: string; const ADone: TProc<string>): Boolean
    begin
      Result := FServer;
      if Result then
      begin
        Inc(FRequests);
        FMethod := AMethod;
        FParams := AParamsJson;
        FDone := ADone;
      end;
    end;
  Result.Snapshot :=
    function(const AFileName: string; out AChanges: TAtlasLineChangeList): Boolean
    begin
      AChanges := FChanges;
      Result := SameText(AFileName, MainFile);
    end;
  Result.Age :=
    function(APath: string): Int64
    begin
      // Nur die Datei im Editor hat eine Zeit; die Ablage bleibt unverändert.
      Result := 0;
      if SameText(APath, MainFile) then
      begin
        Result := FAge;
      end;
    end;
  Result.Detect :=
    function(const AFolder: string; AProvider: TAtlasVcsProvider): TAtlasVcsWorkingCopy
    begin
      Result.Kind := FKind;
      Result.Root := cRoot;
    end;
end;

function TAtlasNewCodeSourceTests.Settings(AEnabled: Boolean; const ABase: string): TAtlasNewCodeSettings;
begin
  Result.Enabled := AEnabled;
  Result.Base := ABase;
  Result.Days := 30;
  Result.Provider := 'auto';
end;

procedure TAtlasNewCodeSourceTests.Tick(const ABase: string; ANowMs: UInt64);
begin
  FSource.Update(Settings(True, ABase), MainFile, [MainFile], ANowMs);
end;

procedure TAtlasNewCodeSourceTests.SwitchOffHasNoLines;
begin
  FSource.Update(Settings(False, 'branch'), MainFile, [MainFile], 0);
  Assert.IsNull(FSource.Lines);
  Assert.AreEqual('', FSource.Status(1, 2));
  Assert.AreEqual(0, FRequests);
end;

procedure TAtlasNewCodeSourceTests.SwitchOffStillKnowsTheBlock;
begin
  FKind := TAtlasVcsKind.None;
  FSource.Update(Settings(False, 'branch'), MainFile, [MainFile], 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(FSource.Block));
  Assert.AreEqual('', FSource.Status(1, 2));
end;

procedure TAtlasNewCodeSourceTests.WithoutVcsTheSwitchIsBlocked;
begin
  FKind := TAtlasVcsKind.None;
  Tick('branch', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.NoVcs), Ord(FSource.Block));
  Assert.IsNull(FSource.Lines);
  Assert.AreEqual(TAtlasNewCodeStatus.Reason(TAtlasNewCodeBlock.NoVcs), FSource.Status(1, 2));
  Assert.AreEqual(0, FRequests);
end;

procedure TAtlasNewCodeSourceTests.BranchUnderSvnIsBlocked;
begin
  FKind := TAtlasVcsKind.Svn;
  Tick('branch', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.BranchNeedsGit), Ord(FSource.Block));
  Assert.AreEqual('SVN', FSource.Vcs);
  Assert.IsNull(FSource.Lines);
  Assert.AreEqual(0, FRequests);
end;

procedure TAtlasNewCodeSourceTests.DaysUnderSvnAsksTheServer;
begin
  FKind := TAtlasVcsKind.Svn;
  Tick('days', 0);
  Assert.AreEqual(Ord(TAtlasNewCodeBlock.None), Ord(FSource.Block));
  Assert.AreEqual(1, FRequests);
  Assert.Contains(FParams, '"days"');
end;

procedure TAtlasNewCodeSourceTests.AsksTheServerWithBase;
begin
  Tick('branch', 0);
  Tick('branch', 250);
  Assert.AreEqual(1, FRequests, 'eine Anfrage, solange sie läuft');
  Assert.AreEqual('atlas/changedLines', FMethod);
  Assert.Contains(FParams, '"branch"');
  Assert.AreEqual('0 neu · 3 gesamt · geänderte Zeilen werden ermittelt …', FSource.Status(0, 3));
end;

procedure TAtlasNewCodeSourceTests.AnswerGivesTheLines;
var
  mVersion: Integer;
begin
  Tick('branch', 0);
  mVersion := FSource.Version;
  FDone(AnswerJson);
  Tick('branch', 250);
  Assert.IsTrue(FSource.Version > mVersion);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 5, 5));
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 8, 8));
  Assert.AreEqual('2 neu · 9 gesamt · Basis: Abzweig von main', FSource.Status(2, 9));
end;

procedure TAtlasNewCodeSourceTests.UnsavedLinesCountBeforeTheAnswer;
var
  mChange: TAtlasLineChange;
begin
  mChange := Default(TAtlasLineChange);
  mChange.Kind := TAtlasLineChangeKind.Added;
  mChange.Line := 40;
  mChange.Count := 2;
  FChanges := [mChange];
  Tick('uncommitted', 0);
  Assert.IsTrue(FSource.Lines.Touches(MainFile, 41, 41));
  Assert.IsFalse(FSource.Lines.Touches(MainFile, 5, 5), 'noch keine Antwort');
end;

procedure TAtlasNewCodeSourceTests.SaveAsksAgain;
begin
  Tick('branch', 0);
  FDone(AnswerJson);
  Tick('branch', 250);
  Assert.AreEqual(1, FRequests);
  // Gespeichert: Die Datei hat eine neue Zeit.
  Inc(FAge);
  Tick('branch', 500);
  Assert.AreEqual(2, FRequests);
end;

procedure TAtlasNewCodeSourceTests.WithoutServerTheStatusSaysSo;
begin
  FServer := False;
  Tick('branch', 0);
  Assert.Contains(FSource.Status(0, 0), 'nicht ermittelt');
  Assert.IsNotNull(FSource.Lines, 'gefiltert bleibt gefiltert');
end;

procedure TAtlasNewCodeSourceTests.LateAnswerAfterFreeIsIgnored;
begin
  Tick('branch', 0);
  FreeAndNil(FSource);
  // Die späte Antwort fasst die freigegebene Quelle nicht an (sonst Zugriffsverletzung).
  FDone(AnswerJson);
  Assert.AreEqual(1, FRequests);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasNewCodeSourceTests);

end.
