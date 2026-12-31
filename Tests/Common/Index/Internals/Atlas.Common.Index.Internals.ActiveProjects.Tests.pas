unit Atlas.Common.Index.Internals.ActiveProjects.Tests;

// Tests der Projekte, die einen gemeinsamen Symbolindex füllen: Wem gehört eine Datei, wer benutzt einen
// Defines-Schlüssel?

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.Internals.ActiveProjects;

type
  [TestFixture]
  TIndexActiveProjectsTests = class
  private
    FProjects: IIndexActiveProjects;
    FFirst: TObject;
    FSecond: TObject;
    /// <summary>Meldet AOwner mit der Datei AFileName, dem Projekt-Define ADefine und der Installation C:\BDS
    /// (Define der Bibliothek: LIB) an.</summary>
    procedure Announce(AOwner: TObject; const AFileName, ADefine: string);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Dateien gehören nur dem Projekt, das sie nennt, ohne Groß-/Kleinschreibung.</summary>
    [Test]
    procedure FilesBelongToTheirProject;
    /// <summary>Ein Schlüssel gilt, solange ein Projekt ihn benutzt; AOwnersOnly verlangt zusätzlich die Datei.
    /// </summary>
    [Test]
    procedure KeyIsUsedByOwnersOrAnyProject;
    /// <summary>Dateien der Installation haben den Schlüssel der Bibliothek, nicht den des Projekts.</summary>
    [Test]
    procedure InstallationFilesUseLibraryKey;
    /// <summary>Eine neue Anmeldung ersetzt die frühere, Withdraw beendet sie; ohne Anmeldung keine Wirkung.</summary>
    [Test]
    procedure EnterReplacesAndLeaveEnds;
  end;

implementation

uses
  System.SysUtils;

{ TIndexActiveProjectsTests }

procedure TIndexActiveProjectsTests.Setup;
begin
  FProjects := TIndexActiveProjects.Create;
  FFirst := TObject.Create;
  FSecond := TObject.Create;
end;

procedure TIndexActiveProjectsTests.TearDown;
begin
  FProjects := nil;
  FreeAndNil(FFirst);
  FreeAndNil(FSecond);
end;

procedure TIndexActiveProjectsTests.Announce(AOwner: TObject; const AFileName, ADefine: string);
var
  mDefines: TIndexFileDefines;
begin
  mDefines := Default(TIndexFileDefines);
  mDefines.Project := TArray<string>.Create(ADefine);
  mDefines.LibraryDefines := TArray<string>.Create('Lib');
  mDefines.LibraryRoots := TArray<string>.Create('C:\BDS');
  FProjects.Announce(AOwner, TArray<string>.Create(AFileName), mDefines);
end;

procedure TIndexActiveProjectsTests.FilesBelongToTheirProject;
begin
  Announce(FFirst, 'C:\A\Kern.pas', 'WIN32');
  Announce(FSecond, 'C:\B\Kern.pas', 'WIN32');
  Assert.IsTrue(FProjects.Owns(FFirst, 'c:\a\KERN.pas'), 'eigene Datei');
  Assert.IsFalse(FProjects.Owns(FFirst, 'C:\B\Kern.pas'), 'Datei des anderen');
  Assert.IsTrue(FProjects.IsOwned('C:\b\kern.pas'), 'irgendeines');
  Assert.IsFalse(FProjects.IsOwned('C:\C\Kern.pas'), 'keines');
end;

procedure TIndexActiveProjectsTests.KeyIsUsedByOwnersOrAnyProject;
begin
  Announce(FFirst, 'C:\A\Kern.pas', 'Win32');
  Announce(FSecond, 'C:\B\Kern.pas', 'WIN64');
  Assert.IsTrue(FProjects.IsUsed('C:\A\Kern.pas', 'WIN32', True), 'Schlüssel des Besitzers');
  Assert.IsFalse(FProjects.IsUsed('C:\A\Kern.pas', 'WIN64', True), 'Schlüssel eines anderen Projekts');
  Assert.IsTrue(FProjects.IsUsed('C:\A\Kern.pas', 'WIN64', False), 'irgendein Projekt');
  Assert.IsFalse(FProjects.IsUsed('C:\A\Kern.pas', 'WINARM64', False), 'unbenutzt');
end;

procedure TIndexActiveProjectsTests.InstallationFilesUseLibraryKey;
begin
  Announce(FFirst, 'C:\A\Kern.pas', 'WIN32');
  Assert.IsTrue(FProjects.IsUsed('C:\BDS\source\System.pas', 'LIB', False));
  Assert.IsFalse(FProjects.IsUsed('C:\BDS\source\System.pas', 'WIN32', False));
  Assert.IsFalse(FProjects.IsUsed('C:\A\Kern.pas', 'LIB', False));
end;

procedure TIndexActiveProjectsTests.EnterReplacesAndLeaveEnds;
begin
  FProjects.Withdraw(FFirst);
  Announce(FFirst, 'C:\A\Kern.pas', 'WIN32');
  Announce(FFirst, 'C:\A\Neu.pas', 'WIN64');
  Assert.IsFalse(FProjects.Owns(FFirst, 'C:\A\Kern.pas'), 'frühere Dateien');
  Assert.IsTrue(FProjects.Owns(FFirst, 'C:\A\Neu.pas'));
  Assert.IsFalse(FProjects.IsUsed('C:\A\Neu.pas', 'WIN32', False), 'früherer Schlüssel');
  FProjects.Withdraw(FFirst);
  Assert.IsFalse(FProjects.IsOwned('C:\A\Neu.pas'), 'abgemeldet');
  Assert.IsFalse(FProjects.IsUsed('C:\A\Neu.pas', 'WIN64', False), 'Schlüssel abgemeldet');
end;

initialization
  TDUnitX.RegisterTestFixture(TIndexActiveProjectsTests);

end.
