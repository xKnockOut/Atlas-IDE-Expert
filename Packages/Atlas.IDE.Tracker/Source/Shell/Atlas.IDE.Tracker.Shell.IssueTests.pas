/// <summary>Verbindet die Checkliste im Fenster „Atlas-Issue“ und die Prüfung beim Beenden mit dem Modul Tests:
/// Testliste, Ende der Läufe, Kommen und Gehen des Moduls.</summary>
/// <remarks>
/// Tests zu den Punkten der Checkliste (#2644) und zur Prüfung beim Beenden (#2053), Shell des Moduls Issue-Tracker.
/// Das Modul Tests ist ein eigenes Package; der Tracker kennt nur dessen Vertrag IAtlasTestCatalog in Base und fragt
/// ihn jedes Mal neu (TAtlasModuleContributions). Kommt oder geht das Modul, zeigt das Fenster seine Marken neu
/// (Regel 2); ohne Modul gibt es keine Marken und kein Menü. Start nach „Meine Issues“, Stop davor.</remarks>
unit Atlas.IDE.Tracker.Shell.IssueTests;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Tracker.Issues.Contract.Session;

type
  /// <summary>Anmeldung der Tests zur Checkliste.</summary>
  TAtlasTrackerShellIssueTests = class
  public
    /// <summary>Tests der Projektgruppe aus dem Modul Tests; nil ohne das Modul.</summary>
    class function Catalog: IAtlasTestCatalog; static;
    /// <summary>ATests erfährt bis Stop vom Ende der Testläufe und vom Kommen und Gehen des Moduls Tests.</summary>
    class procedure Start(const AScope: IAtlasModuleScope; const ATests: IAtlasIssuesTests); static;
    /// <summary>Anmeldungen lösen; vor dem Ende von „Meine Issues“.</summary>
    class procedure Stop; static;
  end;

implementation

uses
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Tracker.Adapters.IssueTests;

var
  /// <summary>Hört auf das Kommen und Gehen der Testliste, solange „Meine Issues“ läuft.</summary>
  GWatch: TAtlasProvidedWatch;
  /// <summary>Hörer der Testläufe, solange „Meine Issues“ läuft.</summary>
  GListeners: TArray<IAtlasRegistration>;

{ TAtlasTrackerShellIssueTests }

class function TAtlasTrackerShellIssueTests.Catalog: IAtlasTestCatalog;
begin
  if not TAtlasModuleContributions.First(AtlasModuleRegistry, IAtlasTestCatalog, Result) then
  begin
    Result := nil;
  end;
end;

class procedure TAtlasTrackerShellIssueTests.Start(const AScope: IAtlasModuleScope; const ATests: IAtlasIssuesTests);
begin
  Stop;
  GListeners := TArray<IAtlasRegistration>.Create(
    AScope.Provide(IAtlasTestsListener, TAtlasIssueTestsListener.Create(
      procedure
      begin
        ATests.ChecklistFinished;
      end) as IAtlasTestsListener),
    AScope.Provide(IAtlasTestsListener, TAtlasIssueTestsListener.Create(
      procedure
      begin
        ATests.FinishCheckFinished;
      end) as IAtlasTestsListener));
  GWatch := TAtlasProvidedWatch.Create(AtlasModuleRegistry, IAtlasTestCatalog);
  GWatch.OnChanged :=
    procedure
    begin
      ATests.Refresh;
    end;
end;

class procedure TAtlasTrackerShellIssueTests.Stop;
var
  mIndex: Integer;
begin
  FreeAndNil(GWatch);
  for mIndex := High(GListeners) downto 0 do
  begin
    GListeners[mIndex].Revoke;
  end;
  GListeners := nil;
end;

end.
