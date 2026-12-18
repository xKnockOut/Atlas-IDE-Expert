/// <summary>Regel-Aktionen am Befund für Base: einstellen, unterdrücken, abschalten und Fehlalarm melden.</summary>
/// <remarks>
/// Regel-Aktionen am Befund (#909, #1755) für Base: „Regel einstellen…“, „Für
/// diese Zeile unterdrücken“ und „Regel abschalten“ setzt das Modul Prüfregeln
/// über IAtlasRuleActions um, „Fehlalarm melden …“ (#2604) über
/// IAtlasFalseAlarmReporter (Atlas.IDE.Base.Foundation.Rules). Fenster
/// „Atlas-Prüfung“, Befund-Hover, Statusleiste und Serverfenster rufen nur diese
/// Unit; sie fragt bei jedem Aufruf die laufenden Module (Regel 3: das Modul
/// kann inzwischen fort sein). Ohne Modul geschieht nichts, Available ist dann
/// False und die Einträge fehlen. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Core.Problems.RuleActions;

interface

uses
  Atlas.Plugin.Problems.Contract,
  Atlas.IDE.Base.Foundation.Rules;

type
  TAtlasRuleActions = class
  public
    /// <summary>Ein laufendes Modul bietet die Aktionen an.</summary>
    class function Available: Boolean; static;
    /// <summary>Öffnet die Einstellungen der Regel ARule; ohne Modul nichts.</summary>
    class procedure Configure(const ARule: string); static;
    /// <summary>Unterdrückt den Befund an der Stelle APlace für diese Zeile; ohne Modul nichts.</summary>
    class procedure Suppress(const APlace: TAtlasRuleFindingPlace); static;
    /// <summary>Schaltet die Regel ARule ab; ohne Modul nichts.</summary>
    class procedure Disable(const ARule: string); static;
    /// <summary>Ein laufendes Modul bietet „Fehlalarm melden …“ an und die Funktion ist eingeschaltet.</summary>
    class function CanReportFalseAlarm: Boolean; static;
    /// <summary>„Fehlalarm melden …“ (#2604) für den Befund an APlace.</summary>
    class procedure ReportFalseAlarm(const APlace: TAtlasRuleFindingPlace); static;
    /// <summary>Ort des Befunds AProblem in AFileName ('' = oberer Editor).</summary>
    class function Place(const AFileName: string; const AProblem: TAtlasProblem): TAtlasRuleFindingPlace; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Base.Core.Modules.Registry,
  Atlas.IDE.Base.Core.Modules.Contributions;

/// <summary>Aktionen des ersten laufenden Moduls; False ohne.</summary>
function Find(out AActions: IAtlasRuleActions): Boolean;
var
  mItem: IInterface;
begin
  AActions := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasRuleActions) do
  begin
    if Supports(mItem, IAtlasRuleActions, AActions) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Melder des ersten laufenden Moduls; False ohne.</summary>
function FindReporter(out AReporter: IAtlasFalseAlarmReporter): Boolean;
var
  mItem: IInterface;
begin
  AReporter := nil;
  for mItem in TAtlasModuleContributions.Active(AtlasModuleRegistry, IAtlasFalseAlarmReporter) do
  begin
    if Supports(mItem, IAtlasFalseAlarmReporter, AReporter) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TAtlasRuleActions }

class function TAtlasRuleActions.Available: Boolean;
var
  mActions: IAtlasRuleActions;
begin
  Result := Find(mActions);
end;

class procedure TAtlasRuleActions.Configure(const ARule: string);
var
  mActions: IAtlasRuleActions;
begin
  if Find(mActions) then
  begin
    mActions.Configure(ARule);
  end;
end;

class procedure TAtlasRuleActions.Suppress(const APlace: TAtlasRuleFindingPlace);
var
  mActions: IAtlasRuleActions;
begin
  if Find(mActions) then
  begin
    mActions.Suppress(APlace);
  end;
end;

class procedure TAtlasRuleActions.Disable(const ARule: string);
var
  mActions: IAtlasRuleActions;
begin
  if Find(mActions) then
  begin
    mActions.Disable(ARule);
  end;
end;

class function TAtlasRuleActions.CanReportFalseAlarm: Boolean;
var
  mReporter: IAtlasFalseAlarmReporter;
begin
  Result := FindReporter(mReporter) and mReporter.CanReport;
end;

class procedure TAtlasRuleActions.ReportFalseAlarm(const APlace: TAtlasRuleFindingPlace);
var
  mReporter: IAtlasFalseAlarmReporter;
begin
  if FindReporter(mReporter) and mReporter.CanReport then
  begin
    mReporter.Report(APlace);
  end;
end;

class function TAtlasRuleActions.Place(const AFileName: string; const AProblem: TAtlasProblem):
  TAtlasRuleFindingPlace;
begin
  Result := Default(TAtlasRuleFindingPlace);
  Result.FileName := AFileName;
  Result.Rule := AProblem.Code;
  Result.StartLine := AProblem.StartLine;
  Result.StartCharacter := AProblem.StartCharacter;
  Result.EndLine := AProblem.EndLine;
  Result.EndCharacter := AProblem.EndCharacter;
end;

end.
