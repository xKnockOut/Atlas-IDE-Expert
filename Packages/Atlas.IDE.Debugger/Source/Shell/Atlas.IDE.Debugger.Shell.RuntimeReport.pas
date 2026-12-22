/// <summary>Absturz- und Leckberichte im Modul Debugger: Befehle und das Register „Atlas-Laufzeitbericht“ der
/// Meldungsansicht.</summary>
/// <remarks>
/// Absturz- und Leckberichte im Modul Debugger (#74), eigene Unit neben Atlas.IDE.Debugger.Shell.Run: die Befehle
/// „Absturz- oder Leckbericht einfügen …“ und „Markierungen entfernen“ und die Zeile „Issue anlegen …“ im Register der
/// Meldungsansicht (#2643). Sie folgt der Änderungsmeldung der Registry (Modulregel 2): Kommt oder geht der Anbieter
/// von IAtlasIssueDrafts, schreibt das Hosting das Register sofort neu. Beides hängt am Scope des Moduls; beim Abmelden
/// endet zuerst das Zuhören, dann verschwindet das Register (Regel 3 und 4).</remarks>
unit Atlas.IDE.Debugger.Shell.RuntimeReport;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules;

/// <summary>Leck- oder Absturzbericht aus der Zwischenablage (#74); AScope liefert den Scope des Moduls.</summary>
function PasteRuntimeReport(const AScope: TFunc<IAtlasModuleScope>): TProc;
/// <summary>Markierungen des letzten Berichts entfernen; AScope liefert den Scope des Moduls.</summary>
function ClearRuntimeReport(const AScope: TFunc<IAtlasModuleScope>): TProc;
/// <summary>Register der Meldungsansicht und das Zuhören an der Registry an AScope hängen.</summary>
procedure ProvideRuntimeReport(const AScope: IAtlasModuleScope);
/// <summary>issues.create.fromCrash im gezeigten Bericht nachführen.</summary>
procedure ApplyRuntimeReportSettings;

implementation

uses
  Atlas.Plugin.Registration,
  Atlas.Plugin.Registration.Contract,
  Atlas.IDE.Base.Foundation.IssueDrafts,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Watch,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReport,
  Atlas.IDE.Debugger.Debug.Hosting.RuntimeReportView;

type
  /// <summary>Register der Meldungsansicht als Anmeldung: Lösen entfernt es.</summary>
  TReportTab = class(TAtlasRegistration)
  protected
    procedure DoRevoke; override;
  end;

{ TReportTab }

procedure TReportTab.DoRevoke;
begin
  TAtlasIdeRuntimeReportView.Release;
end;

function PasteRuntimeReport(const AScope: TFunc<IAtlasModuleScope>): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeRuntimeReport.Paste(AScope());
    end;
end;

function ClearRuntimeReport(const AScope: TFunc<IAtlasModuleScope>): TProc;
begin
  Result :=
    procedure
    begin
      TAtlasIdeRuntimeReport.Clear(AScope());
    end;
end;

/// <summary>Anbieter von IAtlasIssueDrafts kam oder ging.</summary>
procedure RegistryChanged(const AChange: TAtlasRegistryChange);
begin
  if TAtlasRegistryWatch.Touches(AChange, IAtlasIssueDrafts) then
  begin
    TAtlasIdeRuntimeReportView.Refresh;
  end;
end;

procedure ProvideRuntimeReport(const AScope: IAtlasModuleScope);
begin
  // Rückwärts gelöst: zuerst das Zuhören, dann das Register.
  AScope.Own(TReportTab.Create as IAtlasRegistration);
  AScope.Own(TAtlasRegistryWatch.Subscribe(AtlasModuleRegistry, RegistryChanged));
end;

procedure ApplyRuntimeReportSettings;
begin
  TAtlasIdeRuntimeReportView.Refresh;
end;

end.
