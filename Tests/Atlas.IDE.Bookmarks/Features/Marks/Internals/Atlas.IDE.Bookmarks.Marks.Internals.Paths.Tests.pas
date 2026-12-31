unit Atlas.IDE.Bookmarks.Marks.Internals.Paths.Tests;

// Pfade der Notizen und Lesezeichen in der Anzeige (#3337): gekürzt mit sichtbarer Variablen, Grund einer unbekannten
// Variablen, unterscheidbare Dateinamen.

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Localization.Strings;

type
  [TestFixture]
  [Category('Atlas.IDE.Bookmarks')]
  TAtlasMarkPathsTests = class
  private
    FLanguage: TAtlasLanguage;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;
    /// <summary>Unter einer Wurzel der IDE steht die Variable vorn und bleibt beim Kürzen stehen.</summary>
    [Test]
    procedure ShortKeepsVariable;
    [Test]
    procedure ShortCutsLongPathsInTheMiddle;
    /// <summary>Ort: Pfad, Zeile ab 1 und Methode; ohne Methode nur Pfad und Zeile.</summary>
    [Test]
    procedure PlaceNamesLineAndMethod;
    [Test]
    procedure LostReasonNamesUnknownVariable;
    [Test]
    procedure VariablesWithoutTrailingSeparator;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.IDE.Bookmarks.Marks.Internals.Paths;

const
  cBds = 'C:\Program Files (x86)\Embarcadero\Studio\37.0';
  cEllipsis = #$2026;

procedure TAtlasMarkPathsTests.Setup;
begin
  FLanguage := TAtlasStrings.Language;
  TAtlasStrings.Language := TAtlasLanguage.German;
  TAtlasMarkPaths.Use([TPair<string, string>.Create('BDS', cBds + '\')]);
end;

procedure TAtlasMarkPathsTests.TearDown;
begin
  TAtlasMarkPaths.Use(nil);
  TAtlasStrings.Language := FLanguage;
end;

procedure TAtlasMarkPathsTests.ShortKeepsVariable;
begin
  Assert.AreEqual('$(BDS)\source\vcl\Vcl.Controls.pas', TAtlasMarkPaths.Short(cBds + '\source\vcl\Vcl.Controls.pas'));
  Assert.AreEqual('$(BDS)\' + cEllipsis + '\generics\System.Generics.Collections.pas',
    TAtlasMarkPaths.Short(cBds + '\source\rtl\common\weitere\noch.weitere.Ordner\generics\System.Generics.Collections.pas'));
end;

procedure TAtlasMarkPathsTests.ShortCutsLongPathsInTheMiddle;
begin
  Assert.AreEqual('C:\Projekte\' + cEllipsis + '\Source\Core\Atlas.Core.Notes.Store.pas',
    TAtlasMarkPaths.Short('C:\Projekte\Kunden\Atlas\Worktree\Packages\Source\Core\Atlas.Core.Notes.Store.pas'));
  Assert.AreEqual('C:\P\Kunde.pas', TAtlasMarkPaths.Short('C:\P\Kunde.pas'), 'kurz bleibt ganz');
end;

procedure TAtlasMarkPathsTests.PlaceNamesLineAndMethod;
begin
  Assert.AreEqual('$(BDS)\source\vcl\Vcl.Controls.pas:10305 › TWinControl.CreateWnd',
    TAtlasMarkPaths.Place(cBds + '\source\vcl\Vcl.Controls.pas', 10304, 'TWinControl.CreateWnd'));
  Assert.AreEqual('C:\P\Kunde.pas:1', TAtlasMarkPaths.Place('C:\P\Kunde.pas', 0, ''));
end;

procedure TAtlasMarkPathsTests.LostReasonNamesUnknownVariable;
begin
  Assert.AreEqual('Variable $(SPRING) unbekannt', TAtlasMarkPaths.LostReason('$(SPRING)\Source\Spring.pas'));
  Assert.AreEqual('', TAtlasMarkPaths.LostReason('$(BDS)\source\vcl\Vcl.Controls.pas'));
  Assert.AreEqual('', TAtlasMarkPaths.LostReason('C:\P\Kunde.pas'));
end;

procedure TAtlasMarkPathsTests.VariablesWithoutTrailingSeparator;
var
  mVariables: TArray<TPair<string, string>>;
begin
  mVariables := TAtlasMarkPaths.Variables;
  Assert.AreEqual(1, Integer(Length(mVariables)));
  Assert.AreEqual(cBds, mVariables[0].Value);
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasMarkPathsTests);

end.
