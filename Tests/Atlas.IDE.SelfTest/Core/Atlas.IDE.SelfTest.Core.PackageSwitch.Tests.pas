unit Atlas.IDE.SelfTest.Core.PackageSwitch.Tests;

// Tests für das echte Entladen und Laden des Packages eines Moduls (#3926, zweite Stufe): Datei merken, prüfen, ob das
// Package wirklich weg ist, und beim Laden prüfen, ob sich das Modul wieder anmeldet.

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections,
  Atlas.IDE.SelfTest.Core.PackageSwitch;

type
  [TestFixture]
  [Category('Atlas.IDE.SelfTest')]
  TAtlasPackageSwitchTests = class
  private
    FCalls: TList<string>;
    FSystem: TAtlasPackageSystem;
    FSwitch: IAtlasPackageSwitch;
    /// <summary>Kennung des geladenen Packages; 0 = entladen.</summary>
    FHandle: NativeUInt;
    /// <summary>Das Package liegt im Speicher, auch ohne angemeldetes Modul (etwas anderes hält es fest).</summary>
    FHeld: Boolean;
    /// <summary>Nach dem Laden meldet sich das Modul nicht wieder an.</summary>
    FSilent: Boolean;
    /// <summary>Alle Aufrufe mit Komma.</summary>
    function CallText: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Entladen und Laden nehmen dieselbe Datei.</summary>
    [Test]
    procedure UnloadsAndLoadsTheSameFile;
    /// <summary>Ein Modul ohne geladenes Package nennt den Grund und fasst nichts an.</summary>
    [Test]
    procedure UnknownModuleIsRefused;
    /// <summary>Bleibt das Package im Speicher, scheitert das Entladen, und das Modul ist wieder da.</summary>
    [Test]
    procedure HeldPackageIsLoadedAgain;
    /// <summary>Laden ohne vorheriges Entladen scheitert mit Grund.</summary>
    [Test]
    procedure LoadNeedsAnUnloadedPackage;
    /// <summary>Lässt sich die Datei nicht laden, nennt der Grund die Meldung; ein zweiter Versuch ist möglich.
    /// </summary>
    [Test]
    procedure LoadErrorIsNamedAndCanBeRepeated;
    /// <summary>Wirft das Entladen selbst, lässt sich das Package danach trotzdem laden.</summary>
    [Test]
    procedure BrokenUnloadCanBeLoadedAgain;
    /// <summary>Meldet sich das Modul nach dem Laden nicht an, gilt das als Fehler.</summary>
    [Test]
    procedure ModuleHasToRegisterAgain;
    /// <summary>Ein zweiter Versuch danach nennt denselben Grund und lädt nicht noch einmal (#4345); hat sich das Modul
    /// inzwischen angemeldet, gelingt er.</summary>
    [Test]
    procedure SecondTryOnlyChecksTheRegistration;
  end;

implementation

uses
  System.SysUtils;

const
  cNotes = 'atlas.notes';
  cFile = 'C:\Atlas\Atlas.IDE.Notes.bpl';

{ TAtlasPackageSwitchTests }

procedure TAtlasPackageSwitchTests.Setup;
begin
  FCalls := TList<string>.Create;
  FHandle := 77;
  FHeld := False;
  FSilent := False;
  FSystem := Default(TAtlasPackageSystem);
  FSystem.HandleOf :=
    function(AModuleId: string): NativeUInt
    begin
      Result := 0;
      if AModuleId = cNotes then
      begin
        Result := FHandle;
      end;
    end;
  FSystem.FileOf :=
    function(AHandle: NativeUInt): string
    begin
      Result := cFile;
    end;
  FSystem.IsLoaded :=
    function(AFileName: string): Boolean
    begin
      Result := FHeld or (FHandle <> 0);
    end;
  FSystem.Unload :=
    procedure(AHandle: NativeUInt)
    begin
      FCalls.Add('unload ' + IntToStr(AHandle));
      FHandle := 0;
    end;
  FSystem.Load :=
    procedure(AFileName: string)
    begin
      FCalls.Add('load ' + AFileName);
      if not FSilent then
      begin
        FHandle := 78;
      end;
    end;
  FSwitch := TAtlasPackageSwitch.Create(FSystem);
end;

procedure TAtlasPackageSwitchTests.TearDown;
begin
  FSwitch := nil;
  FSystem := Default(TAtlasPackageSystem);
  FreeAndNil(FCalls);
end;

function TAtlasPackageSwitchTests.CallText: string;
begin
  Result := string.Join(',', FCalls.ToArray);
end;

procedure TAtlasPackageSwitchTests.UnloadsAndLoadsTheSameFile;
var
  mError: string;
begin
  Assert.IsTrue(FSwitch.Unload(cNotes, mError), mError);
  Assert.AreEqual('', mError);
  Assert.AreEqual('unload 77', CallText);
  Assert.IsTrue(FSwitch.Load(cNotes, mError), mError);
  Assert.AreEqual('', mError);
  Assert.AreEqual('unload 77,load ' + cFile, CallText);
end;

procedure TAtlasPackageSwitchTests.UnknownModuleIsRefused;
var
  mError: string;
begin
  Assert.IsFalse(FSwitch.Unload('atlas.nowhere', mError));
  Assert.Contains(mError, 'atlas.nowhere');
  Assert.AreEqual('', CallText);
end;

procedure TAtlasPackageSwitchTests.HeldPackageIsLoadedAgain;
var
  mError: string;
begin
  FHeld := True;
  Assert.IsFalse(FSwitch.Unload(cNotes, mError));
  Assert.Contains(mError, cNotes);
  Assert.AreEqual('unload 77,load ' + cFile, CallText);
  Assert.IsFalse(FSwitch.Load(cNotes, mError), 'nichts mehr zu laden');
end;

procedure TAtlasPackageSwitchTests.LoadNeedsAnUnloadedPackage;
var
  mError: string;
begin
  Assert.IsFalse(FSwitch.Load(cNotes, mError));
  Assert.Contains(mError, cNotes);
  Assert.AreEqual('', CallText);
end;

procedure TAtlasPackageSwitchTests.LoadErrorIsNamedAndCanBeRepeated;
var
  mError: string;
  mFail: Boolean;
begin
  mFail := True;
  FSystem.Load :=
    procedure(AFileName: string)
    begin
      if mFail then
      begin
        raise EInvalidOpException.Create('no such file');
      end;
      FHandle := 78;
    end;
  FSwitch := TAtlasPackageSwitch.Create(FSystem);
  Assert.IsTrue(FSwitch.Unload(cNotes, mError), mError);
  Assert.IsFalse(FSwitch.Load(cNotes, mError));
  Assert.Contains(mError, 'no such file');
  mFail := False;
  Assert.IsTrue(FSwitch.Load(cNotes, mError), mError);
end;

procedure TAtlasPackageSwitchTests.BrokenUnloadCanBeLoadedAgain;
var
  mError: string;
begin
  FSystem.Unload :=
    procedure(AHandle: NativeUInt)
    begin
      FHandle := 0;
      raise EInvalidOpException.Create('Finalisierung');
    end;
  FSwitch := TAtlasPackageSwitch.Create(FSystem);
  Assert.WillRaise(
    procedure
    begin
      FSwitch.Unload(cNotes, mError);
    end, EInvalidOpException);
  Assert.IsTrue(FSwitch.Load(cNotes, mError), mError);
  Assert.AreEqual('load ' + cFile, CallText);
end;

procedure TAtlasPackageSwitchTests.ModuleHasToRegisterAgain;
var
  mError: string;
begin
  FSilent := True;
  Assert.IsTrue(FSwitch.Unload(cNotes, mError), mError);
  Assert.IsFalse(FSwitch.Load(cNotes, mError));
  Assert.Contains(mError, cNotes);
end;

procedure TAtlasPackageSwitchTests.SecondTryOnlyChecksTheRegistration;
var
  mFirst, mSecond: string;
begin
  FSilent := True;
  Assert.IsTrue(FSwitch.Unload(cNotes, mFirst), mFirst);
  Assert.IsFalse(FSwitch.Load(cNotes, mFirst));
  FHeld := True;
  Assert.IsFalse(FSwitch.Load(cNotes, mSecond));
  Assert.AreEqual(mFirst, mSecond);
  FHandle := 78;
  Assert.IsTrue(FSwitch.Load(cNotes, mSecond), mSecond);
  Assert.AreEqual('unload 77,load ' + cFile, CallText);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasPackageSwitchTests);

end.
