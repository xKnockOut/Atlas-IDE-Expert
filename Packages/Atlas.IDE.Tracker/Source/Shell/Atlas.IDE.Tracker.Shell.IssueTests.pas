/// <summary>Verbindet die Checkliste im Fenster „Atlas-Issue“ mit dem Modul Tests: Testliste, Ende der Läufe, Kommen
/// und Gehen des Moduls.</summary>
/// <remarks>
/// Tests zu den Punkten der Checkliste (#2644), Shell des Moduls Issue-Tracker. Das Modul Tests ist ein eigenes
/// Package; der Tracker kennt nur dessen Vertrag IAtlasTestCatalog in Base und fragt ihn jedes Mal neu
/// (TAtlasModuleContributions). Kommt oder geht das Modul, zeigt das Fenster seine Marken neu (Regel 2); ohne Modul
/// gibt es keine Marken und kein Menü. Start nach „Meine Issues“, Stop davor.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueTests;

interface

uses
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.IssueTests;

type
  /// <summary>Anmeldung der Tests zur Checkliste.</summary>
  TAtlasTrackerShellIssueTests = class
  public
    /// <summary>Tests der Projektgruppe aus dem Modul Tests; nil ohne das Modul.</summary>
    class function Catalog: IAtlasTestCatalog; static;
    /// <summary>ATests hört auf das Ende der Testläufe und auf das Modul Tests, bis Stop.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; ATests: TAtlasIdeIssueTests); static;
    /// <summary>Anmeldungen lösen; vor dem Ende von „Meine Issues“.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Tracker.Adapters.IssueTests;

var
  /// <summary>Hört auf das Kommen und Gehen der Testliste, solange „Meine Issues“ läuft.</summary>
  GWatch: TAtlasProvidedWatch;
  /// <summary>Hörer der Testläufe, solange „Meine Issues“ läuft.</summary>
  GListener: IAtlasRegistration;

{ TAtlasTrackerShellIssueTests }

class function TAtlasTrackerShellIssueTests.Catalog: IAtlasTestCatalog;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestCatalog, Result) then
  begin
    Result := nil;
  end;
end;

class procedure TAtlasTrackerShellIssueTests.Start(const AScope: IAtlasModuleScope; ATests: TAtlasIdeIssueTests);
begin
  Stop;
  GListener := AScope.Provide(IAtlasTestsListener, TAtlasIssueTestsListener.Create(ATests.TestsFinished) as
    IAtlasTestsListener);
  GWatch := TAtlasProvidedWatch.Create(AtlasModuleRegistry, IAtlasTestCatalog);
  GWatch.OnChanged := ATests.Refresh;
end;

class procedure TAtlasTrackerShellIssueTests.Stop;
begin
  FreeAndNil(GWatch);
  if GListener <> nil then
  begin
    GListener.Revoke;
  end;
  GListener := nil;
end;

end.
