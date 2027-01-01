/// <summary>Leisten der Suche ohne Editorfenster: Abläufe ohne Leiste und Einstellungen an einer Leiste.</summary>
/// <remarks>Das Testprogramm läuft außerhalb der IDE, Editorfenster fehlen.</remarks>
unit Atlas.IDE.Search.Find.Hosting.Bars.Tests;

interface

uses
  DUnitX.TestFramework,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Search.Find.Hosting.Session,
  Atlas.IDE.Search.Find.Hosting.Bars;

type
  /// <summary>Leisten der Suche mit ihrem Takt.</summary>
  [TestFixture]
  [Category('Atlas.IDE.Search')]
  TAtlasIdeSearchBarsTests = class
  private
    FSession: TAtlasIdeSearchSession;
    FBars: TAtlasIdeSearchBars;
    FPrevious: TAtlasSettingsSource;
    /// <summary>Wie oft eine neue Leiste verbunden wurde.</summary>
    FWired: Integer;
  public
    /// <summary>Legt Sitzung und Leisten an.</summary>
    [Setup]
    procedure Setup;
    /// <summary>Gibt Leisten und Sitzung frei und stellt die Einstellungen zurück.</summary>
    [TearDown]
    procedure TearDown;
    /// <summary>Ohne Editorfenster gibt es keine Leiste; Einstellungen, Thema und Freigabe laufen ins Leere.</summary>
    [Test]
    procedure WithoutEditorThereIsNoBar;
    /// <summary>Die Schaltfläche „Alle markieren“ folgt search.selectAll, Ersetzen folgt search.replace.</summary>
    [Test]
    procedure OptionsFollowTheSettings;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.IDE.Search.Find.Hosting.Bar,
  Atlas.IDE.Search.Find.Hosting.Services,
  Atlas.IDE.Search.Find.Providers.Logic,
  Atlas.IDE.Search.Find.Providers.RegexSnippets,
  Atlas.Tests.FixedSettings;

{ TAtlasIdeSearchBarsTests }

procedure TAtlasIdeSearchBarsTests.Setup;
var
  mServices: TAtlasFindServices;
begin
  // Die Leiste fragt Bereiche und Anordnung bei der Logik der Suche ab.
  mServices := Default(TAtlasFindServices);
  mServices.Logic := TAtlasFindLogic.Create(nil, nil);
  mServices.Snippets := TAtlasRegexSnippets.Create;
  UseFindServices(mServices);
  FPrevious := TAtlasSettings.Source;
  FWired := 0;
  FSession := TAtlasIdeSearchSession.Create(nil);
  FBars := TAtlasIdeSearchBars.Create(FSession,
    procedure(ABar: TAtlasSearchBar)
    begin
      Inc(FWired);
    end);
end;

procedure TAtlasIdeSearchBarsTests.TearDown;
begin
  FreeAndNil(FBars);
  FreeAndNil(FSession);
  UseFindServices(Default(TAtlasFindServices));
  TAtlasSettings.Use(FPrevious);
  FPrevious := Default(TAtlasSettingsSource);
end;

procedure TAtlasIdeSearchBarsTests.WithoutEditorThereIsNoBar;
begin
  Assert.IsTrue(FBars.BarFor(nil) = nil, 'Leiste ohne Editorfenster');
  FBars.ApplySettings;
  FBars.ApplyTheme;
  FBars.Enable;
  FBars.StopProbe;
  Assert.AreEqual(0, FWired);
end;

procedure TAtlasIdeSearchBarsTests.OptionsFollowTheSettings;
var
  mHost: TForm;
  mBar: TAtlasSearchBar;
  mSettings: TAtlasPluginSettings;
begin
  mHost := TForm.CreateNew(nil);
  try
    mBar := TAtlasSearchBar.Create(mHost);
    mBar.Parent := mHost;
    mBar.HandleNeeded;
    mSettings := TAtlasPluginSettings.Defaults;
    mSettings.SearchSelectAll := False;
    mSettings.SearchReplace := False;
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    TAtlasIdeSearchBars.ApplyOptions(mBar);
    Assert.IsFalse(mBar.Parts.SelectAllButton.Visible, '„Alle markieren“ aus');
    Assert.IsFalse(mBar.Features.Replace, 'Ersetzen aus');
    mSettings.SearchSelectAll := True;
    mSettings.SearchReplace := True;
    TAtlasSettings.Use(TTestSettings.Fixed(mSettings));
    TAtlasIdeSearchBars.ApplyOptions(mBar);
    Assert.IsTrue(mBar.Parts.SelectAllButton.Visible, '„Alle markieren“ an');
    Assert.IsTrue(mBar.Features.Replace, 'Ersetzen an');
  finally
    mHost.Free;
  end;
end;

end.
