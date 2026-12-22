unit Atlas.IDE.Debugger.Debug.Hosting.BuiltSources.Tests;

// Tests für den Quelltext beim Start der Debug-Sitzung (#3927): gleich, seitdem geändert, seitdem gespeichert,
// beim Start noch ungespeichert.

interface

uses
  DUnitX.TestFramework,
  Atlas.IDE.Debugger.Debug.Hosting.BuiltSources;

type
  [TestFixture]
  [Category('Atlas.IDE.Debugger')]
  TAtlasBuiltSourcesTests = class
  private
    FSources: TAtlasBuiltSources;
    /// <summary>Gilt AText noch als gebaut? AMinutes ist der Zeitpunkt des Speicherns nach dem Start.</summary>
    function Unchanged(const AText: string; AModified: Boolean; AMinutes: Integer): Boolean;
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
    procedure NextSessionForgets;
  end;

implementation

uses
  System.SysUtils,
  System.DateUtils;

const
  cFile = 'C:\Src\Kunden.pas';
  cText = 'if A > 0 then';

{ TAtlasBuiltSourcesTests }

procedure TAtlasBuiltSourcesTests.Setup;
begin
  FSources := TAtlasBuiltSources.Create;
  FSources.Start(EncodeDate(2026, 12, 1));
end;

procedure TAtlasBuiltSourcesTests.TearDown;
begin
  FreeAndNil(FSources);
end;

function TAtlasBuiltSourcesTests.Unchanged(const AText: string; AModified: Boolean; AMinutes: Integer): Boolean;
begin
  Result := FSources.Unchanged(cFile, AText, AModified, IncMinute(EncodeDate(2026, 12, 1), AMinutes));
end;

procedure TAtlasBuiltSourcesTests.SavedBeforeTheStart;
begin
  Assert.IsTrue(Unchanged(cText, False, -5));
end;

procedure TAtlasBuiltSourcesTests.ModifiedSinceTheStart;
begin
  Assert.IsFalse(Unchanged(cText, True, -5));
end;

procedure TAtlasBuiltSourcesTests.SavedSinceTheStart;
begin
  Assert.IsFalse(Unchanged(cText, False, 5));
end;

procedure TAtlasBuiltSourcesTests.UnsavedAtTheStart;
begin
  // Die IDE baut aus dem Editor: Dieser Text ist der gebaute, gespeichert oder nicht.
  FSources.Add('c:\src\KUNDEN.pas', cText);
  Assert.IsTrue(Unchanged(cText, True, -5));
  Assert.IsTrue(Unchanged(cText, False, 5));
  Assert.IsFalse(Unchanged(cText + ' // neu', True, -5));
  Assert.IsFalse(Unchanged(cText + ' // neu', False, -5));
end;

procedure TAtlasBuiltSourcesTests.NextSessionForgets;
begin
  FSources.Add(cFile, cText);
  FSources.Start(IncMinute(EncodeDate(2026, 12, 1), 10));
  Assert.IsFalse(Unchanged(cText, True, -5));
  Assert.IsTrue(Unchanged(cText + ' // neu', False, 5));
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasBuiltSourcesTests);

end.
