unit Atlas.IDE.VersionControl.Sessions.Internals.Model.Tests;

// Tests für die Arbeitssitzung je Branch (#513): Ablageort je Projektgruppe und Branch, JSON hin und zurück.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.VersionControl')]
  TAtlasBranchSessionModelTests = class
  public
    /// <summary>Ablage unter <Datenordner>/Sessions, Name aus Projektgruppe und Branch, "/" kodiert.</summary>
    [Test]
    procedure FileForEncodesBranch;
    /// <summary>"a/b", "a_b" und "a%b" landen in verschiedenen Dateien.</summary>
    [Test]
    procedure FileForKeepsBranchesApart;
    /// <summary>Gleichnamige Projektgruppen verschiedener Ordner haben eigene Dateien, Groß-/Kleinschreibung zählt
    /// nicht.</summary>
    [Test]
    procedure FileForKeepsGroupsApart;
    /// <summary>Der zuletzt gesehene Branch hat eine eigene Datei und gilt nur für seine Projektgruppe.</summary>
    [Test]
    procedure LastBranchRoundTrip;
    /// <summary>Dateien, Reihenfolge, aktive Datei, Cursor, oberste Zeile und Faltungen überstehen JSON.</summary>
    [Test]
    procedure JsonRoundTrip;
    /// <summary>Kaputtes JSON, anderes Format, andere Projektgruppe oder anderer Branch: keine Sitzung.</summary>
    [Test]
    procedure ParseRejectsForeignOrBroken;
    /// <summary>Einträge ohne Dateinamen fallen weg.</summary>
    [Test]
    procedure ParseSkipsEntriesWithoutFile;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.IDE.VersionControl.Sessions.Internals.Model;

const
  cGroup = 'App.groupproj';

function SampleSession: TAtlasBranchSession;
var
  mFile: TAtlasBranchSessionFile;
begin
  Result := Default(TAtlasBranchSession);
  Result.ProjectGroup := cGroup;
  Result.Branch := 'main';
  mFile := Default(TAtlasBranchSessionFile);
  mFile.FileName := 'C:\Src\Main.pas';
  mFile.Line := 12;
  mFile.Column := 5;
  mFile.TopLine := 3;
  mFile.Folds := [20, 40];
  Result.Files := [mFile];
  mFile := Default(TAtlasBranchSessionFile);
  mFile.FileName := 'C:\Src\Other.pas';
  mFile.Line := 1;
  mFile.Column := 1;
  mFile.TopLine := 1;
  Result.Files := Result.Files + [mFile];
  Result.ActiveFile := 'C:\Src\Other.pas';
end;

{ TAtlasBranchSessionModelTests }

procedure TAtlasBranchSessionModelTests.FileForEncodesBranch;
var
  mFile: string;
begin
  mFile := TAtlasBranchSessions.FileFor(TPath.Combine('data', 'Atlas'), TPath.Combine('src', cGroup), 'feature/x');
  Assert.StartsWith('App-', ExtractFileName(mFile));
  Assert.EndsWith('@feature%2Fx.json', ExtractFileName(mFile));
  mFile := ExtractFileName(TAtlasBranchSessions.FileFor('data', 'C:\Src\App.groupproj', 'aäb'));
  Assert.StartsWith('App-', mFile, 'Windows-Pfad');
  Assert.EndsWith('@a%C3%A4b.json', mFile, 'UTF-8');
  mFile := TAtlasBranchSessions.FileFor(TPath.Combine('data', 'Atlas'), cGroup, 'main');
  Assert.AreEqual(TPath.Combine(TPath.Combine('data', 'Atlas'), 'Sessions'), ExtractFileDir(mFile));
end;

procedure TAtlasBranchSessionModelTests.FileForKeepsBranchesApart;
var
  mSlash, mUnderscore, mPercent: string;
begin
  mSlash := TAtlasBranchSessions.FileFor('data', cGroup, 'a/b');
  mUnderscore := TAtlasBranchSessions.FileFor('data', cGroup, 'a_b');
  mPercent := TAtlasBranchSessions.FileFor('data', cGroup, 'a%b');
  Assert.AreNotEqual(mSlash, mUnderscore);
  Assert.AreNotEqual(mSlash, mPercent);
  Assert.AreNotEqual(mUnderscore, mPercent);
  Assert.EndsWith('@a_b.json', ExtractFileName(mUnderscore));
end;

procedure TAtlasBranchSessionModelTests.FileForKeepsGroupsApart;
var
  mFile: string;
begin
  mFile := TAtlasBranchSessions.FileFor('data', 'C:\Src\App.groupproj', 'main');
  Assert.AreNotEqual(mFile, TAtlasBranchSessions.FileFor('data', 'D:\Kopie\App.groupproj', 'main'));
  Assert.IsTrue(SameText(mFile, TAtlasBranchSessions.FileFor('data', 'c:\SRC\app.GROUPPROJ', 'main')));
end;

procedure TAtlasBranchSessionModelTests.LastBranchRoundTrip;
var
  mJson: string;
begin
  Assert.AreNotEqual(TAtlasBranchSessions.FileFor('data', cGroup, 'main'),
    TAtlasBranchSessions.LastBranchFileFor('data', cGroup));
  mJson := TAtlasBranchSessions.LastBranchJson(cGroup, 'feature/x');
  Assert.AreEqual('feature/x', TAtlasBranchSessions.ParseLastBranch(mJson, cGroup));
  Assert.AreEqual('', TAtlasBranchSessions.ParseLastBranch(mJson, 'Other.groupproj'), 'andere Projektgruppe');
  Assert.AreEqual('', TAtlasBranchSessions.ParseLastBranch('{kaputt', cGroup), 'kaputt');
end;

procedure TAtlasBranchSessionModelTests.JsonRoundTrip;
var
  mSession: TAtlasBranchSession;
begin
  Assert.IsTrue(TAtlasBranchSessions.Parse(TAtlasBranchSessions.ToJson(SampleSession), cGroup, 'main', mSession));
  Assert.AreEqual(cGroup, mSession.ProjectGroup);
  Assert.AreEqual('main', mSession.Branch);
  Assert.AreEqual('C:\Src\Other.pas', mSession.ActiveFile);
  Assert.AreEqual(2, Integer(Length(mSession.Files)));
  Assert.AreEqual('C:\Src\Main.pas', mSession.Files[0].FileName);
  Assert.AreEqual(12, mSession.Files[0].Line);
  Assert.AreEqual(5, mSession.Files[0].Column);
  Assert.AreEqual(3, mSession.Files[0].TopLine);
  Assert.AreEqual(2, Integer(Length(mSession.Files[0].Folds)));
  Assert.AreEqual(40, mSession.Files[0].Folds[1]);
  Assert.AreEqual('C:\Src\Other.pas', mSession.Files[1].FileName);
  Assert.AreEqual(0, Integer(Length(mSession.Files[1].Folds)));
end;

procedure TAtlasBranchSessionModelTests.ParseRejectsForeignOrBroken;
var
  mJson: string;
  mSession: TAtlasBranchSession;
begin
  mJson := TAtlasBranchSessions.ToJson(SampleSession);
  Assert.IsFalse(TAtlasBranchSessions.Parse('{kaputt', cGroup, 'main', mSession), 'kaputt');
  Assert.IsTrue(mJson.Contains('"format":1,'));
  Assert.IsFalse(TAtlasBranchSessions.Parse(mJson.Replace('"format":1,', '"format":99,'), cGroup, 'main', mSession),
    'Format');
  Assert.IsFalse(TAtlasBranchSessions.Parse(mJson, 'Other.groupproj', 'main', mSession), 'Projektgruppe');
  Assert.IsFalse(TAtlasBranchSessions.Parse(mJson, cGroup, 'feature/x', mSession), 'Branch');
  Assert.AreEqual(0, Integer(Length(mSession.Files)));
  Assert.IsTrue(TAtlasBranchSessions.Parse(mJson, 'app.GROUPPROJ', 'main', mSession), 'Groß-/Kleinschreibung');
end;

procedure TAtlasBranchSessionModelTests.ParseSkipsEntriesWithoutFile;
var
  mSession: TAtlasBranchSession;
begin
  Assert.IsTrue(TAtlasBranchSessions.Parse('{"format":1,"projectGroup":"App.groupproj","branch":"main",' +
    '"files":[{"line":4},{"file":"C:\\Src\\Main.pas","line":7}]}', cGroup, 'main', mSession));
  Assert.AreEqual(1, Integer(Length(mSession.Files)));
  Assert.AreEqual(7, mSession.Files[0].Line);
  Assert.AreEqual(1, mSession.Files[0].Column, 'fehlende Spalte: 1');
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBranchSessionModelTests);

end.
