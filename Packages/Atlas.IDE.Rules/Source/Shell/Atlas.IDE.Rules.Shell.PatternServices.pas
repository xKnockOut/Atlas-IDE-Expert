/// <summary>Dienste für „Muster erkennen …“ (#2614) im Modul Prüfregeln.</summary>
/// <remarks>
/// Die Auswertung über AtlasServer (--suppression-patterns), der Dialog mit „Übernehmen“ (atlas.json des Projekts),
/// Zwischenablage und „Muster als Fehlalarm melden“. Features sehen einander nicht: Die Handgriffe an der Regeltabelle
/// des Regel-Editors (Option und Ausnahmen setzen) und der Dialog aus „Fehlalarm melden …“ (#2604) kommen erst hier
/// zusammen.</remarks>
unit Atlas.IDE.Rules.Shell.PatternServices;

interface

uses
  Atlas.IDE.Rules.FalseAlarm.Adapters.Reporter,
  Atlas.IDE.Rules.Patterns.Contract;

type
  TAtlasRulesPatternServices = class
  public
    /// <summary>AFalseAlarm: die Dienste von „Fehlalarm melden …“ (Dialog, Version, Webadresse, Einstellung); „Muster
    /// als Fehlalarm melden“ nutzt sie mit.</summary>
    class function Services(const AFalseAlarm: TAtlasFalseAlarmServices): TAtlasPatternServices; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Vcl.Clipbrd,
  Atlas.IDE.Base.Core.Host,
  Atlas.IDE.Rules.FalseAlarm.Contract,
  Atlas.IDE.Rules.RuleEditor.Contract,
  Atlas.IDE.Rules.RuleEditor.Providers.Table,
  Atlas.IDE.Rules.Patterns.Providers.Apply,
  Atlas.IDE.Rules.Patterns.Hosting.Dialog,
  Atlas.IDE.Rules.Shell.Services,
  Atlas.IDE.Rules.Shell.Settings;

function PatternsEnabled: Boolean;
begin
  Result := TAtlasRulesShellSettings.Current.RuleChecksSuppressionPatterns;
end;

function PatternsFetch(out AAnswer: string): string;
begin
  Result := TAtlasRulesServices.Maintenance.Patterns(AAnswer);
end;

procedure PatternsMessage(AText: string);
begin
  TAtlasIdeHost.Message(AText);
end;

procedure PatternsCopy(AText: string);
begin
  Clipboard.AsText := AText;
end;

/// <summary>Datei und Regeln des Projekts von der Shell, die Handgriffe an der Regeltabelle vom Regel-Editor.</summary>
function ApplyServices: TAtlasPatternApplyServices;
var
  mTable: IAtlasRuleTable;
begin
  Result := TAtlasRulesServices.PatternApply;
  mTable := TAtlasRuleTableProvider.Create;
  Result.SetOption :=
    function(const ARulesJson, AId, AOption, AValueJson: string): string
    begin
      Result := mTable.WithOption(ARulesJson, AId, AOption, AValueJson);
    end;
  Result.SetExclude :=
    function(const ARulesJson, AId: string; const AExclude: TArray<string>): string
    begin
      Result := mTable.WithExclude(ARulesJson, AId, AExclude);
    end;
  Result.Changes :=
    function(const AOldJson, ANewJson: string): TArray<TPair<string, string>>
    begin
      Result := mTable.Changes(AOldJson, ANewJson);
    end;
end;

/// <summary>„Muster als Fehlalarm melden“: der Dialog aus #2604 ohne Fall, mit den Merkmalen der Gruppe als Grund.
/// </summary>
procedure ReportPattern(const AFalseAlarm: TAtlasFalseAlarmServices; const AText: IAtlasPatternText;
  const AGroup: TAtlasPatternGroup);
var
  mSession: TAtlasFalseAlarmSession;
begin
  mSession := Default(TAtlasFalseAlarmSession);
  mSession.Rule := AGroup.Rule;
  mSession.Version := AFalseAlarm.Version();
  mSession.ReportUrl := AFalseAlarm.ReportUrl();
  mSession.Text := AFalseAlarm.Text;
  mSession.Pattern := True;
  mSession.Reason := AText.ReasonText(AGroup);
  AFalseAlarm.Show(mSession);
end;

/// <summary>Dialog mit Übernehmen (atlas.json des Projekts), Zwischenablage und Melden dieses Rechners.</summary>
procedure ShowPatterns(const AFalseAlarm: TAtlasFalseAlarmServices; const ASession: TAtlasPatternSession);
var
  mActions: TAtlasPatternActions;
  mFalseAlarm: TAtlasFalseAlarmServices;
  mApplier: IAtlasPatternApplier;
  mText: IAtlasPatternText;
begin
  mFalseAlarm := AFalseAlarm;
  mApplier := TAtlasPatternApplier.Create;
  mText := ASession.Text;
  mActions := Default(TAtlasPatternActions);
  mActions.Apply := mApplier.Action(ApplyServices);
  mActions.CopyText := PatternsCopy;
  // „Muster als Fehlalarm melden“ gibt es nur, wo auch „Fehlalarm melden …“ eingeschaltet ist.
  if Assigned(mFalseAlarm.Enabled) and mFalseAlarm.Enabled() and Assigned(mFalseAlarm.Show) and
    Assigned(mFalseAlarm.Version) and Assigned(mFalseAlarm.ReportUrl) then
  begin
    mActions.ReportFalseAlarm :=
      procedure(AGroup: TAtlasPatternGroup)
      begin
        ReportPattern(mFalseAlarm, mText, AGroup);
      end;
  end;
  TAtlasPatternDialog.Execute(ASession, mActions);
end;

{ TAtlasRulesPatternServices }

class function TAtlasRulesPatternServices.Services(const AFalseAlarm: TAtlasFalseAlarmServices)
  : TAtlasPatternServices;
var
  mFalseAlarm: TAtlasFalseAlarmServices;
begin
  mFalseAlarm := AFalseAlarm;
  Result := Default(TAtlasPatternServices);
  Result.Fetch := PatternsFetch;
  Result.Message := PatternsMessage;
  Result.Enabled := PatternsEnabled;
  Result.Show :=
    procedure(const ASession: TAtlasPatternSession)
    begin
      ShowPatterns(mFalseAlarm, ASession);
    end;
end;

end.
