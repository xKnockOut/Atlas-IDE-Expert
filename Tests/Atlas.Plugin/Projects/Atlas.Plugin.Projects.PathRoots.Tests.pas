unit Atlas.Plugin.Projects.PathRoots.Tests;

// Wurzeln für übertragbare Pfade (#3337): Variablen, über die Einträge des Bibliothekspfads gesetzt sind.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasPathRootsTests = class
  public
    [Test]
    procedure IdeFoldersComeFirst;
    /// <summary>Nur Einträge, die mit einer Variablen beginnen, liefern eine Wurzel; jede einmal.</summary>
    [Test]
    procedure LibraryEntriesAddTheirVariable;
    /// <summary>Plattform, Konfiguration und unbekannte Namen sind keine Ordner; BDSLIB liegt schon unter BDS.
    /// </summary>
    [Test]
    procedure SkipsVariablesWithoutOwnFolder;
    /// <summary>Der Wert darf selbst Variablen enthalten.</summary>
    [Test]
    procedure ExpandsNestedValues;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Plugin.Projects.PathMacros,
  Atlas.Plugin.Projects.PathRoots;

const
  cBds = 'C:\Studio\37.0';

/// <summary>Werte der IDE für die Tests.</summary>
function Values: TAtlasPathVariable;
begin
  Result :=
    function(const AName: string): string
    begin
      Result := '';
      if SameText(AName, 'BDS') then
      begin
        Result := cBds;
      end
      else if SameText(AName, 'BDSLIB') then
      begin
        Result := cBds + '\lib';
      end
      else if SameText(AName, 'BDSUSERDIR') then
      begin
        Result := 'C:\Users\a\Studio';
      end
      else if SameText(AName, 'JVCL') then
      begin
        Result := 'D:\Libs\JVCL\';
      end
      else if SameText(AName, 'LIBS') then
      begin
        Result := '$(BDSUSERDIR)/Libs';
      end
      else if SameText(AName, 'Platform') then
      begin
        Result := 'Win64';
      end;
    end;
end;

function Text(const ARoots: TArray<TPair<string, string>>): string;
var
  mRoot: TPair<string, string>;
begin
  Result := '';
  for mRoot in ARoots do
  begin
    Result := Result + mRoot.Key + '=' + mRoot.Value + ';';
  end;
end;

{ TAtlasPathRootsTests }

procedure TAtlasPathRootsTests.IdeFoldersComeFirst;
begin
  Assert.AreEqual('BDS=C:\Studio\37.0;BDSUSERDIR=C:\Users\a\Studio;', Text(TAtlasPathRoots.FromLibrary(nil, Values())),
    'BDSCOMMONDIR ist nicht gesetzt');
end;

procedure TAtlasPathRootsTests.LibraryEntriesAddTheirVariable;
begin
  Assert.AreEqual('BDS=C:\Studio\37.0;BDSUSERDIR=C:\Users\a\Studio;JVCL=D:\Libs\JVCL;',
    Text(TAtlasPathRoots.FromLibrary(['$(JVCL)\run', 'C:\Fest\$(JVCL)', ' $(jvcl)\common ', '$(BDS)\source'],
    Values())));
end;

procedure TAtlasPathRootsTests.SkipsVariablesWithoutOwnFolder;
begin
  Assert.AreEqual('BDS=C:\Studio\37.0;BDSUSERDIR=C:\Users\a\Studio;',
    Text(TAtlasPathRoots.FromLibrary(['$(BDSLIB)\$(Platform)\release', '$(Platform)\x', '$(FEHLT)\y', '$(offen', ''],
    Values())));
end;

procedure TAtlasPathRootsTests.ExpandsNestedValues;
begin
  Assert.AreEqual('BDS=C:\Studio\37.0;BDSUSERDIR=C:\Users\a\Studio;LIBS=C:\Users\a\Studio\Libs;',
    Text(TAtlasPathRoots.FromLibrary(['$(LIBS)\Spring'], Values())));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPathRootsTests);

end.
