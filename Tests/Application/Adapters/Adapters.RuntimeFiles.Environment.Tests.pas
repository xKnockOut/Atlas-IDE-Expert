unit Adapters.RuntimeFiles.Environment.Tests;

// Tests der Suchordner für Laufzeitdateien (#573): Systemordner je Plattform (SysWOW64 für 32 Bit auf 64-Bit-Windows),
// PATH ohne leere Einträge und Anführungszeichen, ohne Windows-Ordner keine Systemordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRuntimeFilesEnvironmentTests = class
  public
    [Test]
    procedure Win32SeesSysWow64;
    [Test]
    procedure Win32WithoutSysWow64UsesSystem32;
    [Test]
    procedure Win64SeesSystem32;
    [Test]
    procedure PathWithoutEmptyAndQuotedEntries;
    [Test]
    procedure WithoutWindowsFolderNoSystemFolders;
    [Test]
    procedure ProcessEnvironmentDoesNotFail;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.RuntimeFiles.Contract,
  Adapters.RuntimeFiles.Environment;

function Exists(const AFolders: array of string): TFunc<string, Boolean>;
var
  mKnown: TArray<string>;
  mFolder: string;
begin
  mKnown := nil;
  for mFolder in AFolders do
  begin
    mKnown := mKnown + [LowerCase(mFolder)];
  end;
  Result :=
    function(AFolder: string): Boolean
    var
      mItem: string;
    begin
      Result := False;
      for mItem in mKnown do
      begin
        Result := Result or (mItem = LowerCase(AFolder));
      end;
    end;
end;

procedure TRuntimeFilesEnvironmentTests.Win32SeesSysWow64;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := TRuntimeFilesEnvironment.SearchOf('Win32', 'C:\Windows', '', Exists(['C:\Windows\SysWOW64']));
  Assert.AreEqual(2, Integer(Length(mSearch.SystemFolders)));
  Assert.AreEqual('C:\Windows\SysWOW64', mSearch.SystemFolders[0]);
  Assert.AreEqual('C:\Windows', mSearch.SystemFolders[1]);
end;

procedure TRuntimeFilesEnvironmentTests.Win32WithoutSysWow64UsesSystem32;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := TRuntimeFilesEnvironment.SearchOf('Win32', 'C:\Windows', '', Exists([]));
  Assert.AreEqual('C:\Windows\System32', mSearch.SystemFolders[0]);
end;

procedure TRuntimeFilesEnvironmentTests.Win64SeesSystem32;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := TRuntimeFilesEnvironment.SearchOf('Win64', 'C:\Windows', '', Exists(['C:\Windows\SysWOW64']));
  Assert.AreEqual('C:\Windows\System32', mSearch.SystemFolders[0]);
  Assert.AreEqual('C:\Windows', mSearch.SystemFolders[1]);
end;

procedure TRuntimeFilesEnvironmentTests.PathWithoutEmptyAndQuotedEntries;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := TRuntimeFilesEnvironment.SearchOf('Win64', 'C:\Windows', 'C:\A; "C:\B C" ;;C:\C;', Exists([]));
  Assert.AreEqual(3, Integer(Length(mSearch.PathFolders)));
  Assert.AreEqual('C:\A', mSearch.PathFolders[0]);
  Assert.AreEqual('C:\B C', mSearch.PathFolders[1]);
  Assert.AreEqual('C:\C', mSearch.PathFolders[2]);
end;

procedure TRuntimeFilesEnvironmentTests.WithoutWindowsFolderNoSystemFolders;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := TRuntimeFilesEnvironment.SearchOf('Win32', '', 'C:\A', Exists([]));
  Assert.AreEqual(0, Integer(Length(mSearch.SystemFolders)));
  Assert.AreEqual(1, Integer(Length(mSearch.PathFolders)));
end;

procedure TRuntimeFilesEnvironmentTests.ProcessEnvironmentDoesNotFail;
var
  mSearch: TRuntimeSearch;
begin
  mSearch := TRuntimeFilesEnvironment.Search('Win64');
  Assert.IsTrue(Length(mSearch.PathFolders) >= 0);
  mSearch.PathFolders := nil;
  mSearch.SystemFolders := nil;
end;

end.
