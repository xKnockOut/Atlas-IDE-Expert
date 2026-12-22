unit Atlas.Common.Projects.UnitListings.Tests;

// Tests für die Ordnerlisten der Unit-Suche (#1016, #2624): .pas und .dcu ohne Groß- und Kleinschreibung, jede Unit
// nur einmal, jeder Ordner nur einmal gelesen, Ordner mit offenem Makro bleiben leer. Das
// Dateisystem ist gefälscht.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Projects.UnitListings;

type
  [TestFixture]
  TUnitListingsTests = class
  private
    FReads: Integer;
    FListings: TUnitFolderListings;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure ContainsIgnoresCaseOfFolderAndName;
    [Test]
    procedure OnlySourceAndCompiledFilesCount;
    [Test]
    procedure FilesNameBothVersionsOfAUnit;
    [Test]
    procedure NamesListEveryUnitOnce;
    [Test]
    procedure FolderIsReadOnce;
    [Test]
    procedure OpenMacroFolderStaysEmptyAndUnread;
    [Test]
    procedure WithoutListerEveryFolderIsEmpty;
    /// <summary>Ein langsamer Ordner (Netzlaufwerk) hält Fragen nach anderen Ordnern nicht auf (#4019).</summary>
    [Test]
    procedure SlowFolderDoesNotBlockOthers;
    [Test]
    procedure HasOpenMacroLooksForDollarAndParenthesis;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.SyncObjs,
  System.Generics.Collections;

{ TUnitListingsTests }

procedure TUnitListingsTests.Setup;
begin
  FReads := 0;
  FListings := TUnitFolderListings.Create(
    function(AFolder: string): TArray<string>
    begin
      Inc(FReads);
      Result := nil;
      if SameText(AFolder, 'C:\A') then
      begin
        Result := TArray<string>.Create('C:\A\Foo.pas', 'C:\A\foo.dcu', 'C:\A\Bar.dcu', 'C:\A\readme.txt');
      end;
    end);
end;

procedure TUnitListingsTests.TearDown;
begin
  FListings.Free;
end;

procedure TUnitListingsTests.ContainsIgnoresCaseOfFolderAndName;
begin
  Assert.IsTrue(FListings.Contains('C:\A', 'Foo'));
  Assert.IsTrue(FListings.Contains('c:\a', 'FOO'));
  Assert.IsTrue(FListings.Contains('C:\A', 'bar'), 'nur als .dcu');
  Assert.IsFalse(FListings.Contains('C:\B', 'Foo'), 'anderer Ordner');
end;

procedure TUnitListingsTests.OnlySourceAndCompiledFilesCount;
begin
  Assert.IsFalse(FListings.Contains('C:\A', 'readme'));
  Assert.IsFalse(FListings.Contains('C:\A', 'Nope'));
end;

procedure TUnitListingsTests.FilesNameBothVersionsOfAUnit;
var
  mFiles: TUnitListedFiles;
begin
  Assert.IsTrue(FListings.Files('C:\A', 'FOO', mFiles));
  Assert.AreEqual('C:\A\Foo.pas', mFiles.Source);
  Assert.AreEqual('C:\A\foo.dcu', mFiles.Compiled);
  Assert.IsTrue(FListings.Files('C:\A', 'Bar', mFiles));
  Assert.AreEqual('', mFiles.Source, 'ohne .pas');
  Assert.AreEqual('C:\A\Bar.dcu', mFiles.Compiled);
  Assert.IsFalse(FListings.Files('C:\A', 'Nope', mFiles));
end;

procedure TUnitListingsTests.NamesListEveryUnitOnce;
var
  mNames: TArray<string>;
begin
  mNames := FListings.Names('C:\A');
  TArray.Sort<string>(mNames);
  Assert.AreEqual('bar|foo', LowerCase(string.Join('|', mNames)), 'Foo.pas und foo.dcu sind eine Unit');
  Assert.AreEqual(0, Integer(Length(FListings.Names('C:\B'))));
end;

procedure TUnitListingsTests.FolderIsReadOnce;
begin
  FListings.Contains('C:\A', 'Foo');
  FListings.Contains('C:\A', 'Bar');
  FListings.Names('C:\A');
  Assert.AreEqual(1, FReads);
end;

procedure TUnitListingsTests.OpenMacroFolderStaysEmptyAndUnread;
begin
  Assert.IsFalse(FListings.Contains('$(Lib)\Src', 'Foo'));
  Assert.AreEqual(0, FReads, 'ein Ordner mit offenem Makro wird nicht gelesen');
end;

procedure TUnitListingsTests.WithoutListerEveryFolderIsEmpty;
var
  mEmpty: TUnitFolderListings;
begin
  mEmpty := TUnitFolderListings.Create(nil);
  try
    Assert.IsFalse(mEmpty.Contains('C:\A', 'Foo'));
    Assert.AreEqual(0, Integer(Length(mEmpty.Names('C:\A'))));
  finally
    mEmpty.Free;
  end;
end;

procedure TUnitListingsTests.SlowFolderDoesNotBlockOthers;
var
  mListings: TUnitFolderListings;
  mEntered, mLeave: TEvent;
  mReleased: TWaitResult;
  mReader: TThread;
begin
  mReleased := wrError;
  mEntered := TEvent.Create(nil, True, False, '');
  mLeave := TEvent.Create(nil, True, False, '');
  mListings := TUnitFolderListings.Create(
    function(AFolder: string): TArray<string>
    begin
      Result := TArray<string>.Create(AFolder + '\Foo.pas');
      if SameText(AFolder, 'N:\Netz') then
      begin
        mEntered.SetEvent;
        // Ohne die Korrektur kommt die Freigabe nie: Der Hauptthread wartet auf die Sperre.
        mReleased := mLeave.WaitFor(3000);
      end;
    end);
  mReader := TThread.CreateAnonymousThread(
    procedure
    begin
      mListings.Names('N:\Netz');
    end);
  try
    mReader.FreeOnTerminate := False;
    mReader.Start;
    mEntered.WaitFor(3000);
    Assert.IsTrue(mListings.Contains('C:\A', 'Foo'));
    mLeave.SetEvent;
    mReader.WaitFor;
    Assert.IsTrue(mReleased = wrSignaled, 'Antwort erst nach dem langsamen Ordner');
    Assert.IsTrue(mListings.Contains('N:\Netz', 'Foo'));
  finally
    mReader.Free;
    mListings.Free;
    mLeave.Free;
    mEntered.Free;
  end;
end;

procedure TUnitListingsTests.HasOpenMacroLooksForDollarAndParenthesis;
begin
  Assert.IsTrue(HasOpenMacro('$(BDS)\lib'));
  Assert.IsTrue(HasOpenMacro('C:\x\$(Platform)'));
  Assert.IsFalse(HasOpenMacro('C:\Kosten $5'));
  Assert.IsFalse(HasOpenMacro(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TUnitListingsTests);

end.
