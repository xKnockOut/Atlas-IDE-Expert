unit Atlas.IDE.Debugger.Debug.Internals.ConsoleLocations.Tests;

// Tests der Fundstellen in der Konsolenausgabe (#581): Erkennen in einer Zeile und die Datei dazu im Arbeits- bzw.
// Projektordner.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasConsoleLocationsTests = class
  private
    FFolder: string;
    /// <summary>Legt eine leere Datei AName im Testordner an und gibt ihren Pfad zurück.</summary>
    function NewFile(const AName: string): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure LocationsInLines;
    [Test]
    procedure NoLocationInPlainText;
    /// <summary>Der erste Ordner mit der Datei gewinnt, leere Ordner zählen nicht.</summary>
    [Test]
    procedure ResolveTakesFirstFolderWithFile;
    /// <summary>Eine vorhandene Datei mit Pfad bleibt, wie sie ist.</summary>
    [Test]
    procedure ResolveKeepsExistingPath;
    /// <summary>Ohne Treffer bleibt der Name, mit den Trennzeichen des Systems.</summary>
    [Test]
    procedure ResolveKeepsUnknownName;
  end;

implementation

uses
  System.IOUtils,
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.Console,
  Atlas.IDE.Debugger.Debug.Internals.ConsoleLocations;

procedure TAtlasConsoleLocationsTests.Setup;
begin
  FFolder := TPath.Combine(TPath.GetTempPath, 'atlas-locations-' + TGUID.NewGuid.ToString.Trim(['{', '}']));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Arbeit'));
  TDirectory.CreateDirectory(TPath.Combine(FFolder, 'Projekt'));
end;

procedure TAtlasConsoleLocationsTests.TearDown;
begin
  TDirectory.Delete(FFolder, True);
  FFolder := '';
end;

function TAtlasConsoleLocationsTests.NewFile(const AName: string): string;
begin
  Result := TPath.Combine(FFolder, AName.Replace('/', PathDelim));
  TFile.WriteAllText(Result, '');
end;

procedure TAtlasConsoleLocationsTests.LocationsInLines;
var
  mLocation: TAtlasConsoleLocation;
begin
  Assert.IsTrue(TAtlasConsoleLocations.Find('Fehler in Main.pas(12): x', mLocation));
  Assert.AreEqual('Main.pas', mLocation.FileName);
  Assert.AreEqual(12, mLocation.Line);
  Assert.AreEqual(0, mLocation.Column);
  Assert.AreEqual(11, mLocation.Start);
  Assert.AreEqual(12, mLocation.Length);
  Assert.IsTrue(TAtlasConsoleLocations.Find('C:\Projekt\Src\Unit1.pas(7,3) Hinweis', mLocation));
  Assert.AreEqual('C:\Projekt\Src\Unit1.pas', mLocation.FileName);
  Assert.AreEqual(7, mLocation.Line);
  Assert.AreEqual(3, mLocation.Column);
  Assert.AreEqual(1, mLocation.Start);
  Assert.IsTrue(TAtlasConsoleLocations.Find('at D:\a\b.dpr:40:2', mLocation));
  Assert.AreEqual('D:\a\b.dpr', mLocation.FileName);
  Assert.AreEqual(40, mLocation.Line);
  Assert.AreEqual(2, mLocation.Column);
  Assert.AreEqual(4, mLocation.Start);
  Assert.IsTrue(TAtlasConsoleLocations.Find('src/util.inc:9: Warnung', mLocation));
  Assert.AreEqual('src/util.inc', mLocation.FileName);
  Assert.AreEqual(9, mLocation.Line);
  Assert.AreEqual(0, mLocation.Column);
  Assert.AreEqual(14, mLocation.Length);
  Assert.IsFalse(TAtlasConsoleLocations.Find('"Test.pas"(5)', mLocation), 'Anführungszeichen trennen');
  Assert.IsTrue(TAtlasConsoleLocations.Find('Test.pas(5:8)', mLocation));
  Assert.AreEqual(8, mLocation.Column);
end;

procedure TAtlasConsoleLocationsTests.NoLocationInPlainText;
var
  mLocation: TAtlasConsoleLocation;
begin
  Assert.IsFalse(TAtlasConsoleLocations.Find('', mLocation));
  Assert.IsFalse(TAtlasConsoleLocations.Find('Uhrzeit 12:30', mLocation));
  Assert.IsFalse(TAtlasConsoleLocations.Find('Version 1.2:3', mLocation), 'Endung braucht Buchstaben');
  Assert.IsFalse(TAtlasConsoleLocations.Find('Main.pas(x)', mLocation));
  Assert.IsFalse(TAtlasConsoleLocations.Find('Main.pas(12', mLocation), 'Klammer fehlt');
  Assert.IsFalse(TAtlasConsoleLocations.Find('http://example.com:8080/', mLocation));
  Assert.IsFalse(TAtlasConsoleLocations.Find('Main.pas(0)', mLocation), 'Zeile 0 gibt es nicht');
  Assert.AreEqual('', mLocation.FileName);
end;

procedure TAtlasConsoleLocationsTests.ResolveTakesFirstFolderWithFile;
var
  mFolders: TArray<string>;
  mProjectFile, mWorkFile: string;
begin
  mFolders := TArray<string>.Create('', TPath.Combine(FFolder, 'Arbeit'), TPath.Combine(FFolder, 'Projekt'));
  mProjectFile := NewFile('Projekt/Kunden581.pas');
  Assert.AreEqual(mProjectFile, TAtlasConsoleLocations.Resolve('Kunden581.pas', mFolders));
  mWorkFile := NewFile('Arbeit/Kunden581.pas');
  Assert.AreEqual(mWorkFile, TAtlasConsoleLocations.Resolve('Kunden581.pas', mFolders));
end;

procedure TAtlasConsoleLocationsTests.ResolveKeepsExistingPath;
var
  mFile: string;
begin
  mFile := NewFile('Projekt/Kunden581.pas');
  Assert.AreEqual(mFile, TAtlasConsoleLocations.Resolve(mFile, TArray<string>.Create(FFolder)));
end;

procedure TAtlasConsoleLocationsTests.ResolveKeepsUnknownName;
begin
  Assert.AreEqual('Src' + PathDelim + 'Fehlt581.pas',
    TAtlasConsoleLocations.Resolve('Src/Fehlt581.pas', TArray<string>.Create(FFolder)));
  Assert.AreEqual('Fehlt581.pas', TAtlasConsoleLocations.Resolve('Fehlt581.pas', nil));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasConsoleLocationsTests);

end.
