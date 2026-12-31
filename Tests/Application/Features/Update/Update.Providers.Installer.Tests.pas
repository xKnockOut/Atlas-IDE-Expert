unit Update.Providers.Installer.Tests;

// Tests für TUpdateInstaller (#1519): Dialog der Erstinstallation mit Attrappen des Update-Systems und der Konsole.

interface

uses
  DUnitX.TestFramework,
  Atlas.Text.UpdateRun,
  Atlas.Tests.UpdateFakes,
  Update.Contract;

type
  [TestFixture]
  TUpdateInstallerTests = class
  private
    FFakes: TFakeUpdateSystem;
    FConsole: IUpdateConsole;
    FArgs: TUpdateArguments;
    /// <summary>Pfad von AtlasUpdate.exe im entpackten Paket.</summary>
    function ProgramFile: string;
    /// <summary>Legt AName im Ordner des Pakets an.</summary>
    procedure AddToPackage(const AName: string);
    /// <summary>Führt den Dialog mit den Eingaben AAnswers; danach liefert die Konsole leere Eingaben.</summary>
    function Run(const AAnswers: TArray<string>): Integer;
    /// <summary>Alles, was die Konsole ausgegeben hat, eine Zeile je Ausgabe bzw. Frage.</summary>
    function Shown: string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure PackageMustBeUnpacked;
    [Test]
    procedure NoIdeStopsBeforeAskingForTarget;
    [Test]
    procedure TargetWithoutWriteAccessIsRefused;
    /// <summary>Ohne ausdrückliches Ja wird nichts aus dem Quelltext gebaut.</summary>
    [Test]
    procedure EmptyAnswerDoesNotBuildFromSource;
    [Test]
    procedure PackageIsInstalledWithAllModules;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Updates.Contract,
  Update.Providers.Installer;

const
  cTarget = 'C:\Atlas';
  cBpl = 'Win32\Atlas.IDE.Base370.bpl';
  cProfile = 'Software\Embarcadero\BDS\37.0';

type
  /// <summary>Konsole mit vorgegebenen Eingaben, die alles mitschreibt.</summary>
  TFakeConsole = class(TInterfacedObject, IUpdateConsole)
  private
    FAnswers: TArray<string>;
    FNext: Integer;
    FShown: string;
  public
    procedure Say(const AText: string);
    function Ask(const APrompt: string): string;
  end;

{ TFakeConsole }

procedure TFakeConsole.Say(const AText: string);
begin
  FShown := FShown + AText + #10;
end;

function TFakeConsole.Ask(const APrompt: string): string;
begin
  Say(APrompt);
  Result := '';
  if FNext < Length(FAnswers) then
  begin
    Result := FAnswers[FNext];
  end;
  Inc(FNext);
end;

{ TUpdateInstallerTests }

procedure TUpdateInstallerTests.Setup;
begin
  FFakes := TFakeUpdateSystem.Create;
  FConsole := TFakeConsole.Create;
  FArgs := Default(TUpdateArguments);
  FArgs.Ide := '37.0';
  FArgs.Platform := 'Win32';
  FArgs.RegistryKey := cProfile;
  FArgs.Target := cTarget;
end;

procedure TUpdateInstallerTests.TearDown;
begin
  FConsole := nil;
  FArgs := Default(TUpdateArguments);
  FreeAndNil(FFakes);
end;

function TUpdateInstallerTests.ProgramFile: string;
begin
  Result := 'Paket' + PathDelim + 'AtlasUpdate.exe';
end;

procedure TUpdateInstallerTests.AddToPackage(const AName: string);
begin
  FFakes.Files.WriteText(TUpdateLayout.Join('Paket', AName), AName);
end;

function TUpdateInstallerTests.Run(const AAnswers: TArray<string>): Integer;
var
  mHost: TUpdateHostAccess;
  mInstaller: IUpdateInstaller;
begin
  (FConsole as TFakeConsole).FAnswers := AAnswers;
  mHost.NewSystem :=
    function(const ALogFile: string): TUpdateSystem
    begin
      Result := FFakes.System;
    end;
  mHost.Console := FConsole;
  mHost.ProgramFile := ProgramFile;
  mInstaller := TUpdateInstaller.Create(FArgs, mHost);
  Result := mInstaller.Run;
end;

function TUpdateInstallerTests.Shown: string;
begin
  Result := (FConsole as TFakeConsole).FShown;
end;

procedure TUpdateInstallerTests.PackageMustBeUnpacked;
begin
  Assert.AreEqual(1, Run(nil));
  Assert.IsTrue(Shown.Contains('ganz entpacken'), Shown);
end;

procedure TUpdateInstallerTests.NoIdeStopsBeforeAskingForTarget;
begin
  AddToPackage(TUpdateLayout.cServerExe);
  FArgs.Ide := '';
  FArgs.Target := '';
  Assert.AreEqual(1, Run(nil));
  Assert.IsTrue(Shown.Contains('Keine unterstützte Delphi-Version'), Shown);
  Assert.IsFalse(Shown.Contains('Zielordner'), Shown);
end;

procedure TUpdateInstallerTests.TargetWithoutWriteAccessIsRefused;
begin
  AddToPackage(TUpdateLayout.cServerExe);
  FFakes.Files.DenyWrite(cTarget);
  Assert.AreEqual(1, Run(nil));
  Assert.IsTrue(Shown.Contains('darf AtlasUpdate nicht schreiben'), Shown);
end;

procedure TUpdateInstallerTests.EmptyAnswerDoesNotBuildFromSource;
begin
  AddToPackage(TUpdateLayout.cServerExe);
  Assert.AreEqual(1, Run(nil));
  Assert.IsTrue(Shown.Contains('Aus dem Quelltext bauen?'), Shown);
  Assert.AreEqual(0, Integer(Length(FFakes.Builder.Projects)));
end;

procedure TUpdateInstallerTests.PackageIsInstalledWithAllModules;
var
  mExitCode: Integer;
begin
  AddToPackage(TUpdateLayout.cServerExe);
  AddToPackage(cBpl);
  mExitCode := Run(nil);
  Assert.AreEqual(0, mExitCode, Shown);
  Assert.IsTrue(FFakes.Files.FileExists(TUpdateLayout.Join(cTarget, cBpl)), Shown);
  Assert.IsTrue(FFakes.Registry.Has(cProfile + '\Known Packages', TUpdateLayout.Join(cTarget, cBpl)),
    FFakes.Registry.Dump(cProfile + '\Known Packages'));
end;

initialization
  TDUnitX.RegisterTestFixture(TUpdateInstallerTests);

end.
