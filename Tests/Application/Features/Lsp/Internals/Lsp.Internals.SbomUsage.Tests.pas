unit Lsp.Internals.SbomUsage.Tests;

// Tests von Lsp.Internals.SbomUsage (#3618): Welche Units des Projekts eine Komponente einbinden. Die Quelltexte
// kommen aus einem Wörterbuch statt von der Platte; die Hülle ist von Hand gebaut.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TSbomUsageTests = class
  public
    /// <summary>Das Programm und die Units des Projekts nennen die Bibliothek: beide stehen bei ihr, sortiert.</summary>
    [Test]
    procedure ProgramAndProjectUnitsAreListedSorted;
    /// <summary>Nutzt eine Unit mehrere Units einer Bibliothek, steht sie nur einmal da.</summary>
    [Test]
    procedure UnitUsingSeveralUnitsOfALibraryCountsOnce;
    /// <summary>Installation und Package der Projektgruppe werden wie Bibliotheken zugeordnet.</summary>
    [Test]
    procedure InstallationAndGroupPackageAreMatchedToo;
    /// <summary>Units der Bibliotheken selbst und unbekannte Namen zählen nicht als Nutzer.</summary>
    [Test]
    procedure LibraryUnitsAndUnknownNamesAreNoUsers;
    /// <summary>Groß-/Kleinschreibung der Namen in der uses-Liste ist egal.</summary>
    [Test]
    procedure NamesAreMatchedIgnoringCase;
    /// <summary>Eine Datei, die sich nicht lesen lässt, wird übersprungen.</summary>
    [Test]
    procedure UnreadableFilesAreSkipped;
    /// <summary>Ohne Nutzer ist die Liste leer.</summary>
    [Test]
    procedure NobodyUsingGivesNothing;
    /// <summary>Mit den uses-Listen aus der Hülle (UsesKnown) dasselbe Ergebnis wie beim Lesen der Dateien, ohne die
    /// Units noch einmal zu lesen (#3618).</summary>
    [Test]
    procedure UsesFromTheHullGiveTheSameResultWithoutReading;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Sbom.Contract,
  Lsp.Internals.SbomUsage;

const
  cSpringRoot = 'C:\Lib\Spring';

function Component(AKind: TSbomComponentKind; const ARef, AName, AFolder: string): TSbomComponent;
begin
  Result := Default(TSbomComponent);
  Result.Kind := AKind;
  Result.Ref := ARef;
  Result.Name := AName;
  Result.Folder := AFolder;
end;

function UnitOf(const AName: string; AOrigin: TSbomUnitOrigin; const AFile: string): TSbomUnit;
begin
  Result := Default(TSbomUnit);
  Result.Name := AName;
  Result.Origin := AOrigin;
  Result.FileName := AFile;
end;

function SampleDocument: TSbomDocument;
var
  mUnit: TSbomUnit;
begin
  Result := Default(TSbomDocument);
  Result.Components := TArray<TSbomComponent>.Create(
    Component(TSbomComponentKind.Installation, 'install-vcl', 'Delphi VCL', ''),
    Component(TSbomComponentKind.Library_, 'lib-spring', 'Spring', cSpringRoot),
    Component(TSbomComponentKind.GroupPackage, 'package-core', 'Core', ''));
  // In den Einstellungen umbenannt: Die Gruppe zählt, nicht der Name.
  Result.Components[0].Name := 'Visuelle Komponenten';
  Result.Components[0].Group := 'Delphi VCL';
  mUnit := UnitOf('Vcl.Forms', TSbomUnitOrigin.Installation, 'C:\Delphi\Vcl.Forms.pas');
  mUnit.Group := 'Delphi VCL';
  Result.Units := TArray<TSbomUnit>.Create(mUnit,
    UnitOf('Spring.Collections', TSbomUnitOrigin.Library_, cSpringRoot + '\Spring.Collections.pas'),
    UnitOf('Spring.Base', TSbomUnitOrigin.Library_, cSpringRoot + '\Spring.Base.pas'),
    UnitOf('Common.Util', TSbomUnitOrigin.GroupProject, 'C:\P\Core\Common.Util.pas'),
    UnitOf('MainForm', TSbomUnitOrigin.Project, 'C:\P\MainForm.pas'),
    UnitOf('Orders', TSbomUnitOrigin.Project, 'C:\P\Orders.pas'));
  Result.Units[1].Root := cSpringRoot;
  Result.Units[2].Root := cSpringRoot;
  Result.Units[3].GroupProject := 'Core';
end;

type
  /// <summary>Hält das Wörterbuch der Quelltexte, solange die Methodenreferenz lebt; gibt es danach frei.</summary>
  TTextStore = class(TInterfacedObject)
  public
    Texts: TDictionary<string, string>;
    constructor Create;
    destructor Destroy; override;
  end;

constructor TTextStore.Create;
begin
  inherited Create;
  Texts := TDictionary<string, string>.Create;
end;

destructor TTextStore.Destroy;
begin
  Texts.Free;
  inherited Destroy;
end;

function Files(const AEntries: TArray<string>): TSbomTextReader;
var
  mStore: IInterface;
  mTexts: TDictionary<string, string>;
  mIndex: Integer;
begin
  // Das Wörterbuch gehört der Schnittstelle mStore, die die Methodenreferenz mitträgt: Mit ihr verschwindet es.
  mStore := TTextStore.Create;
  mTexts := TTextStore(mStore as TObject).Texts;
  mIndex := 0;
  while mIndex < Length(AEntries) do
  begin
    mTexts.Add(AEntries[mIndex], AEntries[mIndex + 1]);
    Inc(mIndex, 2);
  end;
  Result :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Result := (mStore <> nil) and mTexts.TryGetValue(AFileName, AText);
    end;
end;

function UsersOf(const AUses: TArray<TSbomComponentUse>; const ARef: string): TArray<string>;
var
  mUse: TSbomComponentUse;
begin
  Result := nil;
  for mUse in AUses do
  begin
    if mUse.Ref = ARef then
    begin
      Result := mUse.Units;
    end;
  end;
end;

function Joined(const AUnits: TArray<string>): string;
begin
  Result := string.Join(',', AUnits);
end;

{ TSbomUsageTests }

procedure TSbomUsageTests.ProgramAndProjectUnitsAreListedSorted;
var
  mUses: TArray<TSbomComponentUse>;
begin
  mUses := TSbomUsage.Find(SampleDocument, 'C:\P\Kasse.dpr', Files(TArray<string>.Create(
    'C:\P\Kasse.dpr', 'program Kasse; uses Spring.Collections, MainForm in ''MainForm.pas''; begin end.',
    'C:\P\MainForm.pas', 'unit MainForm; interface uses Orders; implementation uses Spring.Base; end.',
    'C:\P\Orders.pas', 'unit Orders; interface implementation end.')));
  Assert.AreEqual('Kasse,MainForm', Joined(UsersOf(mUses, 'lib-spring')));
  Assert.AreEqual('lib-spring', mUses[0].Ref, 'nur Komponenten mit Nutzern');
  Assert.AreEqual(1, Integer(Length(mUses)));
end;

procedure TSbomUsageTests.UnitUsingSeveralUnitsOfALibraryCountsOnce;
begin
  Assert.AreEqual('MainForm', Joined(UsersOf(TSbomUsage.Find(SampleDocument, '', Files(TArray<string>.Create(
    'C:\P\MainForm.pas', 'unit MainForm; interface uses Spring.Base, Spring.Collections; implementation end.'))),
    'lib-spring')));
end;

procedure TSbomUsageTests.InstallationAndGroupPackageAreMatchedToo;
var
  mUses: TArray<TSbomComponentUse>;
begin
  mUses := TSbomUsage.Find(SampleDocument, '', Files(TArray<string>.Create(
    'C:\P\MainForm.pas', 'unit MainForm; interface uses Vcl.Forms, Common.Util; implementation end.',
    'C:\P\Orders.pas', 'unit Orders; interface uses Vcl.Forms; implementation end.')));
  Assert.AreEqual('MainForm,Orders', Joined(UsersOf(mUses, 'install-vcl')));
  Assert.AreEqual('MainForm', Joined(UsersOf(mUses, 'package-core')));
end;

procedure TSbomUsageTests.LibraryUnitsAndUnknownNamesAreNoUsers;
var
  mUses: TArray<TSbomComponentUse>;
begin
  mUses := TSbomUsage.Find(SampleDocument, '', Files(TArray<string>.Create(
    cSpringRoot + '\Spring.Collections.pas', 'unit Spring.Collections; interface uses Spring.Base; implementation end.',
    'C:\P\MainForm.pas', 'unit MainForm; interface uses Nirgendwo.Unit1; implementation end.')));
  Assert.AreEqual(0, Integer(Length(mUses)));
end;

procedure TSbomUsageTests.NamesAreMatchedIgnoringCase;
begin
  Assert.AreEqual('MainForm', Joined(UsersOf(TSbomUsage.Find(SampleDocument, '', Files(TArray<string>.Create(
    'C:\P\MainForm.pas', 'unit MainForm; interface uses SPRING.collections; implementation end.'))), 'lib-spring')));
end;

procedure TSbomUsageTests.UnreadableFilesAreSkipped;
begin
  Assert.AreEqual(0, Integer(Length(TSbomUsage.Find(SampleDocument, 'C:\P\Kasse.dpr',
    Files(TArray<string>.Create('C:\P\Anderes.pas', 'unit Anderes; end.'))))));
end;

procedure TSbomUsageTests.NobodyUsingGivesNothing;
begin
  Assert.AreEqual(0, Integer(Length(TSbomUsage.Find(Default(TSbomDocument), '', Files(nil)))));
end;

/// <summary>Ergebnis als Text: je Komponente Kennung=Units.</summary>
function UsesText(const AUses: TArray<TSbomComponentUse>): string;
var
  mUse: TSbomComponentUse;
begin
  Result := '';
  for mUse in AUses do
  begin
    Result := Result + mUse.Ref + '=' + Joined(mUse.Units) + ';';
  end;
end;

procedure TSbomUsageTests.UsesFromTheHullGiveTheSameResultWithoutReading;
var
  mDocument: TSbomDocument;
  mRead, mKnown: string;
  mReads: Integer;
  mProgramOnly: TSbomTextReader;
begin
  mDocument := SampleDocument;
  mRead := UsesText(TSbomUsage.Find(mDocument, 'C:\P\Kasse.dpr', Files(TArray<string>.Create(
    'C:\P\Kasse.dpr', 'program Kasse; uses Vcl.Forms, MainForm in ''MainForm.pas''; begin end.',
    'C:\P\MainForm.pas', 'unit MainForm; interface uses Orders, Spring.Base; implementation uses Common.Util; end.',
    'C:\P\Orders.pas', 'unit Orders; interface uses Vcl.Forms, SPRING.Collections; implementation end.'))));
  // Common.Util (Gruppenprojekt) ist ebenfalls Projekt-Unit: ohne eigene uses, aber bekannt.
  mDocument.Units[3].UsesKnown := True;
  mDocument.Units[4].UsedUnits := TArray<string>.Create('Orders', 'Spring.Base', 'Common.Util');
  mDocument.Units[4].UsesKnown := True;
  mDocument.Units[5].UsedUnits := TArray<string>.Create('Vcl.Forms', 'SPRING.Collections');
  mDocument.Units[5].UsesKnown := True;
  mReads := 0;
  mProgramOnly :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      Inc(mReads);
      AText := 'program Kasse; uses Vcl.Forms, MainForm in ''MainForm.pas''; begin end.';
      Result := SameText(AFileName, 'C:\P\Kasse.dpr');
    end;
  mKnown := UsesText(TSbomUsage.Find(mDocument, 'C:\P\Kasse.dpr', mProgramOnly));
  Assert.AreEqual('install-vcl=Kasse,Orders;lib-spring=MainForm,Orders;package-core=MainForm;', mRead);
  Assert.AreEqual(mRead, mKnown, 'gleiches Ergebnis');
  Assert.AreEqual(1, mReads, 'nur das Programm wird gelesen');
end;

initialization
  TDUnitX.RegisterTestFixture(TSbomUsageTests);

end.
