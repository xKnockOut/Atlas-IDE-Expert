/// <summary>Fehler der IDE für Base: liest sie über den Beitrag des Moduls Prüfregeln, ohne das Modul zu
/// kennen.</summary>
/// <remarks>
/// Fehler der IDE (#1819, problems.ideErrors) für Base: Das Modul Prüfregeln
/// liest Error Insight über die Open Tools API und stellt IAtlasIdeErrors
/// bereit (Atlas.IDE.Base.Foundation.Rules). Der Problem-Controller ruft nach jeder
/// Prüfung einer Datei nur diese Unit; sie fragt bei jedem Aufruf die laufenden
/// Module (Regel 3: das Modul kann inzwischen fort sein) und rechnet die Werte
/// der IDE in Probleme um (Atlas.Plugin.Problems.IdeErrors). Ohne Modul gibt es
/// keine Fehler der IDE. Nur im Hauptthread verwenden.
/// Der Abruf lässt die IDE im Hauptthread kompilieren; dauert er einmal zu
/// lange (TAtlasIdeErrorPause), fragt Atlas in dieser Delphi-Version nicht mehr
/// nach, auch in späteren Sitzungen (problems.ideErrorsSlowIn), und sagt es
/// einmal über AReport (der Adapter schreibt ins Meldungsfenster). Wieder
/// einschalten von problems.ideErrors in den Optionen versucht es neu, ebenso
/// eine neue Delphi-Version oder ein Update der IDE (IdeVersion nennt auch die
/// Dateiversion der IDE).</remarks>
unit Atlas.IDE.Base.Core.Problems.IdeErrors;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.IdeErrors;

type
  TAtlasIdeErrorSource = class
  private class var
    FPause: TAtlasIdeErrorPause;
    FVersion: string;
  public
    /// <summary>Plugin und Probleme an und problems.ideErrors an (#1819).</summary>
    class function Enabled: Boolean; static;
    /// <summary>Fehler der IDE zu AFileName als Probleme mit Quelle "IDE"; False ohne Modul oder wenn die IDE die
    /// Datei nicht kennt (dann ist AProblems nil). Pausiert die Quelle wegen eines zu langen Abrufs, erhält
    /// AReport (falls gesetzt) einmal den Hinweis.</summary>
    class function Query(const AFileName: string; const AReport: TProc<string>;
      out AProblems: TArray<TAtlasProblem>): Boolean; static;
    /// <summary>Delphi-Version für problems.ideErrorsSlowIn: CompilerVersion des Plugins und Dateiversion der
    /// laufenden IDE (z. B. "37 37.0.57242.3601"), einmal je Sitzung gelesen.</summary>
    class function IdeVersion: string; static;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.Plugin.Settings.Values,
  Atlas.Plugin.Settings.Access,
  System.Diagnostics,
  Atlas.IDE.Base.Core.Modules.Contributions,
  Atlas.IDE.Base.Foundation.Rules,
  Atlas.IDE.Base.Platform.Problems.Texts,
  Atlas.WinBase.Files;

/// <summary>Quelle des ersten laufenden Moduls; False ohne.</summary>
function Find(out ASource: IAtlasIdeErrors): Boolean;
var
  mItem: IInterface;
begin
  ASource := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasIdeErrors) do
  begin
    if Supports(mItem, IAtlasIdeErrors, ASource) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Zu langsame Delphi-Version merken: Jeder IDE-Start kostete sonst einmal den ganzen Abruf. Eingereiht,
/// nicht mitten in der Prüfung: Speichern meldet die Änderung an alle Funktionen.</summary>
procedure RememberSlow;
begin
  TAtlasMainThread.ForceQueue(TAtlasFeature.Problems,
    procedure
    var
      mSettings: TAtlasPluginSettings;
    begin
      mSettings := TAtlasSettings.Stored;
      mSettings.ProblemsIdeErrorsSlowIn := TAtlasIdeErrorSource.IdeVersion;
      TAtlasSettings.Update(mSettings);
    end);
end;

{ TAtlasIdeErrorSource }

class function TAtlasIdeErrorSource.IdeVersion: string;
begin
  if FVersion = '' then
  begin
    FVersion := TAtlasIdeErrorPause.VersionKey(IntToStr(Trunc(CompilerVersion)), TAtlasFileVersion.Read(ParamStr(0)));
  end;
  Result := FVersion;
end;

class function TAtlasIdeErrorSource.Enabled: Boolean;
var
  mSettings: TAtlasPluginSettings;
begin
  mSettings := TAtlasSettings.Current;
  Result := mSettings.Enabled and mSettings.Problems and mSettings.ProblemsIdeErrors;
end;

class function TAtlasIdeErrorSource.Query(const AFileName: string; const AReport: TProc<string>;
  out AProblems: TArray<TAtlasProblem>): Boolean;
var
  mSource: IAtlasIdeErrors;
  mErrors: TArray<TAtlasIdeError>;
  mWatch: TStopwatch;
begin
  AProblems := nil;
  if FPause.PausedFor(TAtlasSettings.Current.ProblemsIdeErrorsSlowIn, IdeVersion) or not Find(mSource) then
  begin
    Exit(False);
  end;
  mWatch := TStopwatch.StartNew;
  Result := mSource.ErrorsOf(AFileName, mErrors);
  if FPause.Took(mWatch.ElapsedMilliseconds) then
  begin
    RememberSlow;
    if Assigned(AReport) then
    begin
      AReport(TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsIdeErrorsPaused,
        [mWatch.ElapsedMilliseconds]));
    end;
  end;
  if Result then
  begin
    AProblems := TAtlasIdeErrors.ToProblems(mErrors);
  end;
end;

end.
