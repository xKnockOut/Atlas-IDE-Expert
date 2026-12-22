/// <summary>Tests: Ursprung einer Zeile hinter einem Merge (#2588) mit aufgezeichneten Ausgaben von svn 1.14 und git
/// 2.43 und einem Prozessläufer-Ersatz.</summary>
unit Atlas.VersionControl.Repository.LineOrigin.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Core.VersionControl.TestSupport;

type
  /// <summary>Ausgabe von svn blame -g und die Aufrufe beider Umsetzungen von IAtlasVcsLineOrigin.</summary>
  [TestFixture]
  TAtlasVcsLineOriginTests = class
  private
    /// <summary>Prozessläufer-Ersatz; FRunnerRef hält ihn am Leben.</summary>
    FRunner: TVcsPartRunner;
    /// <summary>Referenz auf FRunner.</summary>
    FRunnerRef: IAtlasVcsRunner;
    /// <summary>Umsetzung für AKind mit FRunner.</summary>
    function OriginOf(AKind: TAtlasVcsKind): IAtlasVcsLineOrigin;
  public
    /// <summary>Frischer Prozessläufer-Ersatz.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt den Prozessläufer-Ersatz frei.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Zeile aus einem Branch: Revision, Autor, Zeit und Pfad dort, der Merge als Merge.</summary>
    [Test]
    procedure SvnOriginNamesBranchRevision;
    /// <summary>Zeile, die der Merge-Commit selbst geändert hat, und Zeile ohne Merge: kein Ursprung.</summary>
    [Test]
    procedure SvnOwnChangeHasNoOrigin;
    /// <summary>Zeile vor dem gefragten Bereich (leerer Eintrag), fehlende Zeile und fremde Ausgabe.</summary>
    [Test]
    procedure SvnMissingLineHasNoOrigin;
    /// <summary>SVN fragt blame -g nur für den Bereich ab der Revision davor und dann die Nachricht im Branch.</summary>
    [Test]
    procedure SvnProviderAsksBoundedBlameAndMessage;
    /// <summary>Erste Revision des Repositorys: Der Bereich beginnt bei 0.</summary>
    [Test]
    procedure SvnFirstRevisionStartsAtZero;
    /// <summary>Scheitert nur die Nachricht, gilt der Ursprung ohne sie.</summary>
    [Test]
    procedure SvnKeepsOriginWithoutMessage;
    /// <summary>Scheitert blame -g, gibt es keinen Ursprung.</summary>
    [Test]
    procedure SvnFailedBlameFails;
    /// <summary>Git: Der erste Commit der Hauptlinie nach der Änderung ist ihr Merge.</summary>
    [Test]
    procedure GitNamesMergeOfBranchCommit;
    /// <summary>Git: Eine Änderung direkt auf der Hauptlinie und die an der Spitze haben keinen Merge.</summary>
    [Test]
    procedure GitMainLineCommitHasNoMerge;
    /// <summary>Ungültige Revision, Zeile oder Datei startet keinen Prozess.</summary>
    [Test]
    procedure InvalidArgumentsStartNoProcess;
  end;

implementation

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Internals.SvnParser,
  Atlas.VersionControl.Repository.Providers.Git,
  Atlas.VersionControl.Repository.Providers.Svn;

const
  // svn blame -g --xml -r 5:BASE A.pas@BASE: r6 übernimmt r4 aus dem Branch und ändert Zeile 1 selbst.
  cSvnBlame =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 + '<blame>'#10 + '<target'#10 + '   path="A.pas">'#10 +
    '<entry'#10 + '   line-number="1">'#10 + '<commit'#10 + '   revision="6">'#10 + '<author>anna</author>'#10 +
    '<date>2026-12-22T09:16:05.013178Z</date>'#10 + '</commit>'#10 + '<merged'#10 + '   path="/trunk/A.pas">'#10 +
    '<commit'#10 + '   revision="6">'#10 + '<author>anna</author>'#10 +
    '<date>2026-12-22T09:16:05.013178Z</date>'#10 + '</commit>'#10 + '</merged>'#10 + '</entry>'#10 +
    '<entry'#10 + '   line-number="2">'#10 + '<commit'#10 + '   revision="6">'#10 + '<author>anna</author>'#10 +
    '<date>2026-12-22T09:16:05.013178Z</date>'#10 + '</commit>'#10 + '<merged'#10 +
    '   path="/branches/b/A.pas">'#10 + '<commit'#10 + '   revision="4">'#10 + '<author>bernd</author>'#10 +
    '<date>2026-12-21T10:30:04.932777Z</date>'#10 + '</commit>'#10 + '</merged>'#10 + '</entry>'#10 +
    '<entry'#10 + '   line-number="3">'#10 + '</entry>'#10 + '</target>'#10 + '</blame>'#10;
  // svn log --xml -c 4 ^/branches/b/A.pas@4
  cSvnLog =
    '<?xml version="1.0" encoding="UTF-8"?>'#10 + '<log>'#10 + '<logentry'#10 + '   revision="4">'#10 +
    '<author>bernd</author>'#10 + '<date>2026-12-21T10:30:04.932777Z</date>'#10 +
    '<msg>ATL-7 Beleg je Drucker'#10#10'Zweite Zeile</msg>'#10 + '</logentry>'#10 + '</log>'#10;
  cHashBranch = '8d10d4043522f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashMerge = '66dfddceaa12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashMain = '11aa22bbcc12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';
  cHashLater = '99ff88eedd12f3b7c5a1e9d0f2b4c6a8e0d1f3b5';

{ TAtlasVcsLineOriginTests }

procedure TAtlasVcsLineOriginTests.Setup;
begin
  FRunner := TVcsPartRunner.Create;
  FRunnerRef := FRunner;
end;

procedure TAtlasVcsLineOriginTests.TearDown;
begin
  FRunner := nil;
  FRunnerRef := nil;
end;

function TAtlasVcsLineOriginTests.OriginOf(AKind: TAtlasVcsKind): IAtlasVcsLineOrigin;
var
  mVcs: IAtlasVersionControl;
begin
  if AKind = TAtlasVcsKind.Git then
  begin
    mVcs := TAtlasGitVersionControl.Create(Root, FRunnerRef, 'git.exe', 5000);
  end
  else
  begin
    mVcs := TAtlasSvnVersionControl.Create(Root, FRunnerRef, 'svn.exe', 5000, '');
  end;
  Assert.IsTrue(Supports(mVcs, IAtlasVcsLineOrigin, Result), 'bietet IAtlasVcsLineOrigin');
end;

procedure TAtlasVcsLineOriginTests.SvnOriginNamesBranchRevision;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  Assert.IsTrue(TAtlasSvnParser.ParseOrigin(cSvnBlame, 2, mOrigin));
  Assert.AreEqual('4', mOrigin.Revision);
  Assert.AreEqual('bernd', mOrigin.Author);
  Assert.AreEqual('/branches/b/A.pas', mOrigin.Path);
  Assert.AreEqual('6', mOrigin.Merge);
  Assert.AreEqual('2026-12-21 10:30', FormatDateTime('yyyy-mm-dd hh:nn', mOrigin.Date));
  Assert.AreEqual('', mOrigin.Message);
end;

procedure TAtlasVcsLineOriginTests.SvnOwnChangeHasNoOrigin;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  Assert.IsFalse(TAtlasSvnParser.ParseOrigin(cSvnBlame, 1, mOrigin));
  Assert.AreEqual('', mOrigin.Revision);
  Assert.AreEqual('', mOrigin.Merge);
end;

procedure TAtlasVcsLineOriginTests.SvnMissingLineHasNoOrigin;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  Assert.IsFalse(TAtlasSvnParser.ParseOrigin(cSvnBlame, 3, mOrigin), 'älter als der Bereich');
  Assert.IsFalse(TAtlasSvnParser.ParseOrigin(cSvnBlame, 4, mOrigin), 'gibt es nicht');
  Assert.IsFalse(TAtlasSvnParser.ParseOrigin('', 1, mOrigin), 'leer');
  Assert.AreEqual('', mOrigin.Merge);
end;

procedure TAtlasVcsLineOriginTests.SvnProviderAsksBoundedBlameAndMessage;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('blame', cSvnBlame);
  FRunner.Answer('log', cSvnLog);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 2, '6', mOrigin));
  Assert.AreEqual(2, Integer(Length(FRunner.Calls)));
  Assert.AreEqual('blame -g --xml -r 5:BASE A.pas@BASE --non-interactive', FRunner.Calls[0]);
  Assert.AreEqual('log --xml -c 4 ^/branches/b/A.pas@4 --non-interactive', FRunner.Calls[1]);
  Assert.AreEqual('4', mOrigin.Revision);
  Assert.AreEqual('6', mOrigin.Merge);
  Assert.AreEqual('ATL-7 Beleg je Drucker'#10#10'Zweite Zeile', mOrigin.Message);
  // Vom Merge selbst geändert: keine Frage nach der Nachricht.
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 1, '6', mOrigin));
  Assert.AreEqual(3, Integer(Length(FRunner.Calls)));
  Assert.AreEqual('', mOrigin.Merge);
end;

procedure TAtlasVcsLineOriginTests.SvnFirstRevisionStartsAtZero;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('blame', cSvnBlame);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 3, '1', mOrigin));
  Assert.AreEqual('blame -g --xml -r 0:BASE A.pas@BASE --non-interactive', FRunner.Calls[0]);
end;

procedure TAtlasVcsLineOriginTests.SvnKeepsOriginWithoutMessage;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('blame', cSvnBlame);
  FRunner.Fail('log');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 2, '6', mOrigin));
  Assert.AreEqual('4', mOrigin.Revision);
  Assert.AreEqual('', mOrigin.Message);
end;

procedure TAtlasVcsLineOriginTests.SvnFailedBlameFails;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Fail('blame');
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 2, '6', mOrigin));
  Assert.AreEqual('', mOrigin.Merge);
end;

procedure TAtlasVcsLineOriginTests.GitNamesMergeOfBranchCommit;
const
  cPrefix = '--no-optional-locks -c core.quotepath=off -c color.ui=false ';
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('log', cHashMerge + ' ' + cHashMain + ' ' + cHashBranch + #10 + cHashLater + ' ' + cHashMerge + #10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('src/A.pas'), 2, cHashBranch, mOrigin));
  Assert.AreEqual(cPrefix + 'log --first-parent --ancestry-path --reverse --format=%H %P ' + cHashBranch +
    '..HEAD --', FRunner.Calls[0]);
  Assert.AreEqual(cHashMerge, mOrigin.Merge);
  Assert.AreEqual('', mOrigin.Revision, 'blame nennt den Commit schon');
end;

procedure TAtlasVcsLineOriginTests.GitMainLineCommitHasNoMerge;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  FRunner.Answer('log', cHashLater + ' ' + cHashMain + #10);
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('src/A.pas'), 2, cHashMain, mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'direkt auf der Hauptlinie');
  FRunner := TVcsPartRunner.Create;
  FRunnerRef := FRunner;
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Ok,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('src/A.pas'), 2, cHashMain, mOrigin));
  Assert.AreEqual('', mOrigin.Merge, 'Spitze: keine Ausgabe');
end;

procedure TAtlasVcsLineOriginTests.InvalidArgumentsStartNoProcess;
var
  mOrigin: TAtlasVcsLineOrigin;
begin
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Git).LineOrigin(Under('A.pas'), 2, '--all', mOrigin));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 2, '-r', mOrigin));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin(Under('A.pas'), 0, '6', mOrigin));
  Assert.AreEqual<TAtlasVcsOutcome>(TAtlasVcsOutcome.Failed,
    OriginOf(TAtlasVcsKind.Svn).LineOrigin('/anderswo/A.pas', 2, '6', mOrigin));
  Assert.AreEqual(0, Integer(Length(FRunner.Calls)));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasVcsLineOriginTests);

end.
