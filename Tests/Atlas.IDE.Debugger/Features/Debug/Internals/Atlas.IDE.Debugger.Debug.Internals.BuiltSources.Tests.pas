unit Atlas.IDE.Debugger.Debug.Internals.BuiltSources.Tests;

// Tests für den Quelltext beim Start der Debug-Sitzung (#3927): gleich, seitdem geändert, seitdem gespeichert,
// beim Start noch ungespeichert, nie gespeichert. Den Zeitpunkt des Speicherns liest die Unit von der Platte; die Datei
// der Tests entsteht jetzt, die Sitzung beginnt davor oder danach.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Internals.BuiltSources;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBuiltSourcesTests = class
  private
    FSources: TAtlasBuiltSources;
    FFileName: string;
    /// <summary>Neue Sitzung, seit deren Beginn AMinutes vergangen sind; negativ: Sie beginnt erst noch.</summary>
    procedure StartAgo(AMinutes: Integer);
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    [Test]
    procedure SavedBeforeTheStart;
    [Test]
    procedure ModifiedSinceTheStart;
    [Test]
    procedure SavedSinceTheStart;
    [Test]
    procedure UnsavedAtTheStart;
    [Test]
    procedure NeverSaved;
    [Test]
    procedure NextSessionForgets;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.DateUtils;

const
  cText = 'if A > 0 then';

{ TAtlasBuiltSourcesTests }

procedure TAtlasBuiltSourcesTests.Setup;
begin
  FSources := TAtlasBuiltSources.Create;
  FFileName := TPath.GetTempFileName;
  TFile.WriteAllText(FFileName, cText);
end;

procedure TAtlasBuiltSourcesTests.TearDown;
begin
  FreeAndNil(FSources);
  DeleteFile(FFileName);
  FFileName := '';
end;

procedure TAtlasBuiltSourcesTests.StartAgo(AMinutes: Integer);
begin
  FSources.Start(IncMinute(Now, -AMinutes));
end;

procedure TAtlasBuiltSourcesTests.SavedBeforeTheStart;
begin
  StartAgo(-5);
  Assert.IsTrue(FSources.Unchanged(FFileName, cText, False));
end;

procedure TAtlasBuiltSourcesTests.ModifiedSinceTheStart;
begin
  StartAgo(-5);
  Assert.IsFalse(FSources.Unchanged(FFileName, cText, True));
end;

procedure TAtlasBuiltSourcesTests.SavedSinceTheStart;
begin
  StartAgo(5);
  Assert.IsFalse(FSources.Unchanged(FFileName, cText, False));
end;

procedure TAtlasBuiltSourcesTests.UnsavedAtTheStart;
begin
  // Die IDE baut aus dem Editor: Dieser Text ist der gebaute, gespeichert oder nicht.
  StartAgo(5);
  FSources.Add(FFileName.ToUpper, cText);
  Assert.IsTrue(FSources.Unchanged(FFileName, cText, True));
  Assert.IsTrue(FSources.Unchanged(FFileName, cText, False));
  Assert.IsFalse(FSources.Unchanged(FFileName, cText + ' // neu', True));
  Assert.IsFalse(FSources.Unchanged(FFileName, cText + ' // neu', False));
end;

procedure TAtlasBuiltSourcesTests.NeverSaved;
begin
  StartAgo(5);
  DeleteFile(FFileName);
  Assert.IsTrue(FSources.Unchanged(FFileName, cText, False));
  Assert.IsFalse(FSources.Unchanged(FFileName, cText, True));
end;

procedure TAtlasBuiltSourcesTests.NextSessionForgets;
begin
  StartAgo(5);
  FSources.Add(FFileName, cText);
  StartAgo(-5);
  Assert.IsFalse(FSources.Unchanged(FFileName, cText, True));
  Assert.IsTrue(FSources.Unchanged(FFileName, cText + ' // neu', False));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuiltSourcesTests);

end.
