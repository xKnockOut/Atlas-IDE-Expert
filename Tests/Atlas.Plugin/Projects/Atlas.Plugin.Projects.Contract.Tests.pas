unit Atlas.Plugin.Projects.Contract.Tests;

// Tests für den Projektkontext des Plugins (#396).

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Projects.Contract;

type
  [TestFixture]
  TAtlasProjectContextTests = class
  public
    [Test]
    procedure KeyChangesWithEveryField;
    [Test]
    procedure DescribesForTheLog;
  end;

/// <summary>Kontext eines Projekts mit einem Wert je Feld, auch für die Tests des JSON-Texts.</summary>
function SampleProjectContext: TAtlasProjectContext;

implementation

uses
  System.SysUtils;

function SampleProjectContext: TAtlasProjectContext;
begin
  Result := Default(TAtlasProjectContext);
  Result.Project := 'C:\P\A.dproj';
  Result.Configuration := 'Debug';
  Result.Platform := 'Win32';
  Result.BdsVersion := '23.0';
  Result.Defines := ['DEBUG'];
  Result.SearchPaths := ['..\Lib'];
  Result.Namespaces := ['System', 'Vcl'];
end;

{ TAtlasProjectContextTests }

procedure TAtlasProjectContextTests.KeyChangesWithEveryField;
var
  mBase, mChanged: TAtlasProjectContext;
begin
  mBase := SampleProjectContext;
  mChanged := SampleProjectContext;
  Assert.AreEqual(mBase.Key, mChanged.Key);
  mChanged.Configuration := 'Release';
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  mChanged := SampleProjectContext;
  mChanged.Platform := 'Win64';
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  mChanged := SampleProjectContext;
  mChanged.Defines := ['DEBUG', 'TRACE'];
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  mChanged := SampleProjectContext;
  mChanged.SearchPaths := nil;
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  mChanged := SampleProjectContext;
  mChanged.LibraryPaths := ['$(BDSLIB)\$(Platform)\release'];
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  // Präfix-Vorgabe der Projektdatei (#452), auch eine leere.
  mChanged := SampleProjectContext;
  mChanged.HasNaming[TAtlasProjectNamingKind.Field] := True;
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  mBase := mChanged;
  mChanged.Naming[TAtlasProjectNamingKind.Field] := 'F';
  Assert.AreNotEqual(mBase.Key, mChanged.Key);
  // Wechsel des aktiven Projekts (#46).
  mChanged := SampleProjectContext;
  mChanged.Active := True;
  Assert.AreNotEqual(SampleProjectContext.Key, mChanged.Key);
  // Eigene Formatroutine der Projektdatei (#451).
  mChanged := SampleProjectContext;
  SetLength(mChanged.FormatFunctions, 1);
  mChanged.FormatFunctions[0].Name := 'Log';
  mChanged.FormatFunctions[0].FormatIndex := 0;
  Assert.AreNotEqual(SampleProjectContext.Key, mChanged.Key);
end;

procedure TAtlasProjectContextTests.DescribesForTheLog;
var
  mContext: TAtlasProjectContext;
begin
  mContext := SampleProjectContext;
  mContext.Source := TAtlasProjectContext.cSourceConfiguration;
  Assert.AreEqual('A.dproj Debug/Win32 (Konfiguration, BDS 23.0): Defines DEBUG; 1 Suchpfade, 2 Namespaces, ' +
    '0 Bibliothekspfade', mContext.Describe);
  // Die Herkunft gehört nur ins Protokoll: Der Server bekommt deshalb nichts Neues.
  Assert.AreEqual(SampleProjectContext.Key, mContext.Key);
  mContext.Active := True;
  Assert.IsTrue(mContext.Describe.EndsWith(', aktiv'), mContext.Describe);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasProjectContextTests);

end.
