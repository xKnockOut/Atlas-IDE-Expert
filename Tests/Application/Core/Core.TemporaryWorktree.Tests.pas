/// <summary>Tests von Core.TemporaryWorktree: Worktree anlegen und bei der Freigabe entfernen.</summary>
/// <remarks>
/// git ist nachgestellt und merkt sich die Aufrufe; beim Anlegen entsteht ein echter Ordner im Temp-Ordner.</remarks>
unit Core.TemporaryWorktree.Tests;

interface

uses
  DUnitX.TestFramework,
  Core.GitCall;

type
  /// <summary>Tests der Klasse TTemporaryWorktree.</summary>
  [TestFixture]
  TTemporaryWorktreeTests = class
  private
    /// <summary>Ordner des Worktrees.</summary>
    FFolder: string;
    /// <summary>Bisherige Aufrufe von git: Ordner und Argumente.</summary>
    FCalls: TArray<string>;
    /// <summary>Anfang des Aufrufs, der scheitert; '' = keiner.</summary>
    FFailing: string;
    /// <summary>Nachgestelltes git.</summary>
    function Git: TGitCall;
  public
    /// <summary>Neuer Ordnername, keine Aufrufe.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Räumt den Ordner weg.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Jeder Ordnername ist neu, liegt im temporären Verzeichnis und besteht noch nicht.</summary>
    [Test]
    procedure NewFolderIsFresh;
    /// <summary>Anlegen auf dem Stand, Entfernen bei der Freigabe.</summary>
    [Test]
    procedure RemovesWorktreeWhenFreed;
    /// <summary>Scheitert das Anlegen, nennt AError die Ausgabe von git; was git dabei liegen ließ (etwa nach einem
    /// Zeitlimit), wird entfernt.</summary>
    [Test]
    procedure FailedAddCleansUp;
    /// <summary>Ohne Add gibt es nichts zu entfernen.</summary>
    [Test]
    procedure UnusedWorktreeCallsNothing;
    /// <summary>Wechsel des Stands im Worktree, ohne Hooks des Repositorys.</summary>
    [Test]
    procedure ChecksOutWithoutHooks;
    /// <summary>Ein Worktree mit demselben Namensanfang, den seit zwei Tagen niemand anfasst, verschwindet beim
    /// nächsten Anlegen; ein frischer und ein fremder Ordner bleiben.</summary>
    [Test]
    procedure RemovesForgottenWorktrees;
    /// <summary>Kann git den Ordner nicht entfernen, löscht ihn die Freigabe selbst und räumt die Liste auf.</summary>
    [Test]
    procedure DeletesFolderWhenGitCannot;
    /// <summary>Ein ignorierter Ordner und einer aus einem Submodul fehlen in jedem Worktree, ein gewöhnlicher
    /// nicht.</summary>
    [Test]
    [TestCase('Ignoriert', 'ignored,True')]
    [TestCase('Submodul', 'submodule,True')]
    [TestCase('Im Submodul', 'inside,True')]
    [TestCase('Versioniert', 'plain,False')]
    procedure LacksIgnoredAndSubmoduleFolders(const AKind: string; AExpected: Boolean);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Tests.FakeGit,
  Atlas.Tests.FakeWorktreeGit,
  Atlas.Tests.TempFolder,
  Core.TemporaryWorktree;

procedure TTemporaryWorktreeTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-worktree-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  FCalls := nil;
  FFailing := '';
end;

procedure TTemporaryWorktreeTests.TearDown;
begin
  TTestTempFolder.Remove(FFolder);
  FCalls := nil;
  FFailing := '';
end;

function TTemporaryWorktreeTests.Git: TGitCall;
begin
  Result := TFakeGit.Call(
    function(const ARoot: string; const AArgs: TArray<string>; out AOutput: string): Boolean
    var
      mCall: string;
    begin
      Assert.AreEqual('core.hooksPath=/dev/null', AArgs[1], 'Hooks laufen nicht');
      mCall := string.Join(' ', TFakeWorktreeGit.WithoutConfig(AArgs));
      FCalls := FCalls + [ARoot + '|' + mCall];
      AOutput := '';
      Result := (FFailing = '') or not mCall.StartsWith(FFailing);
      if not Result then
      begin
        AOutput := 'fatal: gesperrt'#10;
      end;
      // Auch ein scheiterndes Anlegen lässt Dateien liegen.
      if mCall.StartsWith('worktree add') then
      begin
        ForceDirectories(FFolder);
        TFile.WriteAllText(TPath.Combine(FFolder, 'A.pas'), 'unit A;');
      end
      else if Result and mCall.StartsWith('worktree remove') then
      begin
        TDirectory.Delete(AArgs[High(AArgs)], True);
      end;
    end);
end;

procedure TTemporaryWorktreeTests.NewFolderIsFresh;
var
  mFirst: string;
begin
  mFirst := TTemporaryWorktree.NewFolder('atlas-probe-');
  Assert.IsTrue(mFirst.StartsWith(TPath.Combine(TPath.GetTempPath, 'atlas-probe-')), mFirst);
  Assert.AreNotEqual(mFirst, TTemporaryWorktree.NewFolder('atlas-probe-'));
  Assert.IsFalse(DirectoryExists(mFirst));
end;

procedure TTemporaryWorktreeTests.RemovesWorktreeWhenFreed;
var
  mWorktree: TTemporaryWorktree;
  mError: string;
begin
  mWorktree := TTemporaryWorktree.Create(Git(), '/repo', FFolder);
  try
    Assert.IsTrue(mWorktree.Add('v1.0', mError));
    Assert.AreEqual('', mError);
    Assert.AreEqual(FFolder, mWorktree.Folder);
  finally
    mWorktree.Free;
  end;
  Assert.AreEqual(2, Integer(Length(FCalls)));
  Assert.AreEqual('/repo|worktree add --detach ' + FFolder + ' v1.0', FCalls[0]);
  Assert.AreEqual('/repo|worktree remove --force --force ' + FFolder, FCalls[1]);
end;

procedure TTemporaryWorktreeTests.FailedAddCleansUp;
var
  mWorktree: TTemporaryWorktree;
  mError: string;
begin
  FFailing := 'worktree add';
  mWorktree := TTemporaryWorktree.Create(Git(), '/repo', FFolder);
  try
    Assert.IsFalse(mWorktree.Add('v9', mError));
    Assert.AreEqual('Exit-Code 128: fatal: gesperrt', mError);
    Assert.IsTrue(DirectoryExists(FFolder), 'git ließ den Ordner liegen');
  finally
    mWorktree.Free;
  end;
  Assert.IsFalse(DirectoryExists(FFolder));
  Assert.AreEqual('/repo|worktree remove --force --force ' + FFolder, FCalls[High(FCalls)]);
end;

procedure TTemporaryWorktreeTests.UnusedWorktreeCallsNothing;
begin
  TTemporaryWorktree.Create(Git(), '/repo', FFolder).Free;
  Assert.AreEqual(0, Integer(Length(FCalls)));
end;

procedure TTemporaryWorktreeTests.ChecksOutWithoutHooks;
var
  mWorktree: TTemporaryWorktree;
  mError: string;
begin
  mWorktree := TTemporaryWorktree.Create(Git(), '/repo', FFolder);
  try
    Assert.IsTrue(mWorktree.Add('v1.0', mError));
    Assert.IsTrue(mWorktree.Checkout('c4', mError));
    Assert.AreEqual(FFolder + '|checkout --detach --force c4', FCalls[High(FCalls)]);
    FFailing := 'checkout';
    Assert.IsFalse(mWorktree.Checkout('c5', mError));
    Assert.AreEqual('Exit-Code 128: fatal: gesperrt', mError);
  finally
    mWorktree.Free;
  end;
end;

/// <summary>Neuer Ordner APath, zuletzt vor ADays Tagen geändert.</summary>
function FolderOfAge(const APath: string; ADays: Integer): string;
begin
  Result := APath;
  ForceDirectories(APath);
  TDirectory.SetLastWriteTime(APath, Now - ADays);
end;

procedure TTemporaryWorktreeTests.RemovesForgottenWorktrees;
const
  /// <summary>Ende der Ordnernamen.</summary>
  cGuid = '-1111-1111-1111-111111111111';
var
  mWorktree: TTemporaryWorktree;
  mError, mBase, mOld, mFresh, mForeign: string;
begin
  mBase := FFolder;
  FFolder := TPath.Combine(mBase, 'suche-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  mOld := FolderOfAge(TPath.Combine(mBase, 'suche-00000001' + cGuid), 2);
  mFresh := FolderOfAge(TPath.Combine(mBase, 'suche-00000002' + cGuid), 0);
  mForeign := FolderOfAge(TPath.Combine(mBase, 'suche-von-hand'), 2);
  mWorktree := TTemporaryWorktree.Create(Git(), '/repo', FFolder);
  try
    Assert.IsTrue(mWorktree.Add('v1.0', mError));
    Assert.IsFalse(DirectoryExists(mOld));
    Assert.IsTrue(DirectoryExists(mFresh), 'eine andere Suche könnte noch laufen');
    Assert.IsTrue(DirectoryExists(mForeign));
  finally
    mWorktree.Free;
  end;
  FFolder := mBase;
end;

procedure TTemporaryWorktreeTests.DeletesFolderWhenGitCannot;
var
  mCalls: TArray<string>;
  mWorktree: TTemporaryWorktree;
  mError: string;
begin
  FFailing := 'worktree remove';
  mWorktree := TTemporaryWorktree.Create(Git(), '/repo', FFolder);
  try
    Assert.IsTrue(mWorktree.Add('HEAD', mError));
    Assert.IsTrue(DirectoryExists(FFolder));
  finally
    mWorktree.Free;
  end;
  Assert.IsFalse(DirectoryExists(FFolder));
  mCalls := string.Join(#10, FCalls).Split([' --force --force ']);
  Assert.AreEqual(3, Integer(Length(mCalls)), 'nach dem Löschen des Ordners noch einmal für den Eintrag');
  Assert.IsFalse(string.Join(' ', FCalls).Contains('prune'), 'vergisst auch Worktrees des Benutzers');
end;

procedure TTemporaryWorktreeTests.LacksIgnoredAndSubmoduleFolders(const AKind: string; AExpected: Boolean);
var
  mGit: TGitCall;
begin
  // Antworten wie von git: check-ignore endet mit 1 für „nicht ignoriert“ und scheitert in einem Submodul, ls-files
  // nennt nur das Submodul selbst.
  mGit :=
    function(const AFolder: string; const AArgs: TArray<string>): TToolResult
    begin
      Assert.AreEqual('/repo', AFolder);
      Assert.AreEqual('/repo/vendor', AArgs[High(AArgs)]);
      if AArgs[0] = 'ls-files' then
      begin
        Result := TFakeGit.Ended(0, '');
        if AKind = 'submodule' then
        begin
          Result := TFakeGit.Ended(0, '160000 3b18e512dba79e4c8300dd08aeb37f8e728b8dad 0'#9'vendor'#10);
        end
        else if AKind = 'plain' then
        begin
          Result := TFakeGit.Ended(0, '100644 3b18e512dba79e4c8300dd08aeb37f8e728b8dad 0'#9'vendor/A.pas'#10);
        end;
      end
      else if AKind = 'ignored' then
      begin
        Result := TFakeGit.Ended(0, '');
      end
      else if AKind = 'inside' then
      begin
        Result := TFakeGit.Ended(TGitCalls.cFatal, 'fatal: Pathspec ''vendor'' is in submodule ''libs''');
      end
      else
      begin
        Result := TFakeGit.Ended(1, '');
      end;
    end;
  Assert.AreEqual(AExpected, TTemporaryWorktree.Lacks(mGit, '/repo', '/repo/vendor'));
end;

initialization
  TDUnitX.RegisterTestFixture(TTemporaryWorktreeTests);

end.
