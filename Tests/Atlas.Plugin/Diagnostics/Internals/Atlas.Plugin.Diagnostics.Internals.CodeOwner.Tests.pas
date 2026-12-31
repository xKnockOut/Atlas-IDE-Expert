unit Atlas.Plugin.Diagnostics.Internals.CodeOwner.Tests;

// Wem der Code hinter einer Methodenreferenz gehört: Modul des Programms,
// Name der umgebenden Methode aus dem Klassennamen, Name eines Packages ohne
// Versionsziffern. Ohne Referenz jeweils nichts.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasCodeOwnerTests = class
  public
    [Test]
    procedure CodeOfAReferenceLiesInItsModule;
    [Test]
    procedure WithoutReferenceNothing;
    [Test]
    procedure SameRoutineSameCode;
    [Test]
    procedure EntryNameIsTheEnclosingRoutine;
    [Test]
    procedure RoutineNameDropsTheCompilerPart;
    [Test]
    procedure PackageNameDropsFolderExtensionAndVersion;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.Internals.CodeOwner;

/// <summary>Anonyme Methode, die in dieser Routine entsteht und AText übernimmt.</summary>
function Captured(const AText: string): TFunc<string>;
var
  mText: string;
begin
  mText := AText;
  Result :=
    function: string
    begin
      Result := mText;
    end;
end;

{ TAtlasCodeOwnerTests }

procedure TAtlasCodeOwnerTests.CodeOfAReferenceLiesInItsModule;
var
  mReference: TFunc<string>;
begin
  mReference := Captured('a');
  Assert.AreNotEqual<NativeUInt>(0, TAtlasCodeOwner.CodeOf(mReference));
  Assert.AreEqual<NativeUInt>(NativeUInt(FindHInstance(@Captured)), TAtlasCodeOwner.ModuleOf(mReference));
end;

procedure TAtlasCodeOwnerTests.WithoutReferenceNothing;
var
  mReference: TFunc<string>;
begin
  mReference := nil;
  Assert.AreEqual<NativeUInt>(0, TAtlasCodeOwner.CodeOf(mReference));
  Assert.AreEqual<NativeUInt>(0, TAtlasCodeOwner.ModuleOf(mReference));
  Assert.AreEqual('', TAtlasCodeOwner.EntryName(mReference));
end;

procedure TAtlasCodeOwnerTests.SameRoutineSameCode;
var
  mFirst, mSecond: TFunc<string>;
begin
  // Zwei Aufrufe legen zwei Objekte an; der Code ist derselbe, ein Merkzettel je Codeadresse trifft also.
  mFirst := Captured('a');
  mSecond := Captured('b');
  Assert.AreEqual<NativeUInt>(TAtlasCodeOwner.CodeOf(mFirst), TAtlasCodeOwner.CodeOf(mSecond));
end;

procedure TAtlasCodeOwnerTests.EntryNameIsTheEnclosingRoutine;
var
  mReference: TFunc<string>;
begin
  mReference := Captured('a');
{$IFDEF FPC}
  // FPC nennt die Klasse ohne die Routine; geprüft wird nur, dass der Name ohne den Teil des Compilers kommt.
  Assert.AreEqual(0, Pos('$', TAtlasCodeOwner.EntryName(mReference)));
{$ELSE}
  Assert.Contains(TAtlasCodeOwner.EntryName(mReference), 'Captured');
  Assert.AreEqual(0, Pos('$', TAtlasCodeOwner.EntryName(mReference)));
{$ENDIF}
end;

procedure TAtlasCodeOwnerTests.RoutineNameDropsTheCompilerPart;
begin
  Assert.AreEqual('TAtlasMinimap.Tick', TAtlasCodeOwner.RoutineName('TAtlasMinimap.Tick$12$ActRec'));
  Assert.AreEqual('TAtlasMinimap.Tick', TAtlasCodeOwner.RoutineName('TAtlasMinimap.Tick$ActRec'));
  Assert.AreEqual('TAtlasModule', TAtlasCodeOwner.RoutineName('TAtlasModule'), 'eigene Klasse');
  Assert.AreEqual('', TAtlasCodeOwner.RoutineName('$Capturer1'), 'ohne Namen');
  Assert.AreEqual('', TAtlasCodeOwner.RoutineName(''));
end;

procedure TAtlasCodeOwnerTests.PackageNameDropsFolderExtensionAndVersion;
begin
  Assert.AreEqual('Atlas.IDE.Editor', TAtlasCodeOwner.PackageName('Atlas.IDE.Editor370.bpl'));
  Assert.AreEqual('Atlas.IDE.Editor',
    TAtlasCodeOwner.PackageName(IncludeTrailingPathDelimiter('Ordner290') + 'Atlas.IDE.Editor.bpl'));
  Assert.AreEqual('1', TAtlasCodeOwner.PackageName('12.bpl'), 'ein Name bleibt stehen');
  Assert.AreEqual('', TAtlasCodeOwner.PackageName(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasCodeOwnerTests);

end.
