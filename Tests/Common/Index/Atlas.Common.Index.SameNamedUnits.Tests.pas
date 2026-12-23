unit Atlas.Common.Index.SameNamedUnits.Tests;

// Tests der Wahl unter gleichnamigen Units: Projekt vor Nähe, Bibliothek für Projektdateien, Reihenfolge egal.

interface

uses
  DUnitX.TestFramework,
  Atlas.Common.Index.SameNamedUnits;

type
  [TestFixture]
  TSameNamedUnitsTests = class
  private
    FUnits: TSameNamedUnits;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Ein Name mit einer Datei braucht keine Wahl; ein Programm gleichen Namens ändert daran nichts.
    /// </summary>
    [Test]
    procedure UniqueNamesNeedNoChoice;
    /// <summary>Ohne Projekt gewinnt die Datei mit den meisten gemeinsamen Ordnern, dann die weiter oben, dann die
    /// nach Pfad erste; Schreibweise und Reihenfolge zählen nicht.</summary>
    [Test]
    procedure NearestFileWins;
    /// <summary>Teilt eine Datei ein Projekt mit der fragenden, gewinnt sie gegen eine nähere.</summary>
    [Test]
    procedure ProjectBeatsNearness;
    /// <summary>Neben einer Unit des Suchpfads meinen Projektdateien und Bibliotheks-Units diese, Dateien ohne Projekt
    /// die des Ziels.</summary>
    [Test]
    procedure LibraryIsForProjects;
  end;

implementation

uses
  System.SysUtils;

const
  cFirst = 1;
  cSecond = 2;

/// <summary>Projekt 1 enthält C:\P\App und C:\P\Gemein\Main.pas, Projekt 2 C:\P\Two.</summary>
function ProjectsOf(const AFileName: string): TArray<Integer>;
begin
  Result := nil;
  if AFileName.StartsWith('C:\P\App\Teil') or (AFileName = 'C:\P\Gemein\Main.pas') then
  begin
    Result := TArray<Integer>.Create(cFirst);
  end;
  if AFileName.StartsWith('C:\P\Two\') then
  begin
    Result := TArray<Integer>.Create(cSecond);
  end;
end;

procedure TSameNamedUnitsTests.Setup;
begin
  FUnits := TSameNamedUnits.Create(ProjectsOf);
end;

procedure TSameNamedUnitsTests.TearDown;
begin
  FreeAndNil(FUnits);
end;

procedure TSameNamedUnitsTests.UniqueNamesNeedNoChoice;
begin
  FUnits.Add('Main', 'C:\P\App\Main.pas');
  FUnits.Add('Main', 'C:\P\Two\Main.dpr');
  FUnits.Add('Andere', 'C:\P\Two\Andere.pas');
  Assert.IsFalse(FUnits.Any);
  Assert.IsFalse(Assigned(FUnits.Choice()));
  Assert.AreEqual('', FUnits.Choose('Main', 'C:\P\Two\Andere.pas'));
  Assert.AreEqual('', FUnits.Choose('Fehlt', 'C:\P\Two\Andere.pas'));
end;

procedure TSameNamedUnitsTests.NearestFileWins;
const
  cFiles: array[0..3] of string = ('C:\Q\Tief\Alt\Main.pas', 'C:\Q\Eins\Main.pas', 'C:/Q/Zwei/Main.pas',
    'C:\Q\Tief\Main.pas');
var
  mUnits: TSameNamedUnits;
  mTurn, mIndex: Integer;
begin
  for mTurn := 0 to High(cFiles) do
  begin
    mUnits := TSameNamedUnits.Create(nil);
    try
      for mIndex := 0 to High(cFiles) do
      begin
        mUnits.Add('Main', cFiles[(mIndex + mTurn) mod Length(cFiles)]);
      end;
      mUnits.Add('Rest', 'C:\Q\Rest.pas');
      mUnits.Add('Wo', 'C:\Q\ZWEI\Sub\Wo.pas');
      mUnits.Add('Da', 'C:\Q\Tief\Da.pas');
      mUnits.Add('Dort', 'C:\Q\Tief\Alt\Neu\Dort.pas');
      Assert.IsTrue(mUnits.Any);
      Assert.AreEqual('C:/Q/Zwei/Main.pas', mUnits.Choose('main', 'C:\Q\ZWEI\Sub\Wo.pas'));
      Assert.AreEqual('C:\Q\Tief\Main.pas', mUnits.Choose('Main', 'C:\Q\Tief\Da.pas'), 'die obere');
      Assert.AreEqual('C:\Q\Tief\Alt\Main.pas', mUnits.Choose('Main', 'C:\Q\Tief\Alt\Neu\Dort.pas'));
      Assert.AreEqual('C:\Q\Eins\Main.pas', mUnits.Choose('Main', 'C:\Q\Rest.pas'), 'nach Pfad');
      Assert.AreEqual('C:\Q\Eins\Main.pas', mUnits.Choose('Main', ''), 'ohne fragende Datei');
    finally
      mUnits.Free;
    end;
  end;
end;

procedure TSameNamedUnitsTests.ProjectBeatsNearness;
begin
  FUnits.Add('Main', 'C:\P\App\Teil.Alt\Lose\Main.pas');
  FUnits.Add('Main', 'C:\P\Two\Main.pas');
  FUnits.Add('Main', 'C:\P\Gemein\Main.pas');
  FUnits.Add('Main', 'C:\P\App\Main.pas');
  FUnits.Add('Teil', 'C:\P\App\Teil.pas');
  FUnits.Add('Zwei', 'C:\P\Two\Sub\Zwei.pas');
  FUnits.Add('Lose', 'C:\P\App\Lose.pas');
  Assert.AreEqual('C:\P\App\Teil.Alt\Lose\Main.pas', FUnits.Choose('Main', 'C:\P\App\Teil.pas'));
  Assert.AreEqual('C:\P\Two\Main.pas', FUnits.Choose('Main', 'C:\P\Two\Sub\Zwei.pas'));
  Assert.AreEqual('C:\P\App\Main.pas', FUnits.Choose('Main', 'C:\P\App\Lose.pas'), 'in keinem Projekt');
end;

procedure TSameNamedUnitsTests.LibraryIsForProjects;
var
  mChoice: string;
begin
  FUnits.Add('System.SysUtils', 'C:\P\Ersatz\System.SysUtils.pas');
  FUnits.Add('Teil', 'C:\P\App\Teil.pas');
  FUnits.Add('Lose', 'C:\P\App\Lose.pas');
  FUnits.AddLibrary('System.SysUtils', 'C:\Lib\System.SysUtils.pas');
  Assert.IsTrue(FUnits.Any);
  mChoice := FUnits.Choice()('system.sysutils', 'C:\P\App\Teil.pas');
  Assert.AreEqual('C:\Lib\System.SysUtils.pas', mChoice, 'Projekt');
  Assert.AreEqual('C:\Lib\System.SysUtils.pas', FUnits.Choose('System.SysUtils', 'C:\Lib\System.Classes.pas'));
  Assert.AreEqual('C:\P\Ersatz\System.SysUtils.pas', FUnits.Choose('System.SysUtils', 'C:\P\App\Lose.pas'));
end;

initialization
  TDUnitX.RegisterTestFixture(TSameNamedUnitsTests);

end.
