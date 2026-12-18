/// <summary>Hinweis „Widerspruch mit einer Einstellung“: Verbindung zwischen Regel-Editor, Tabelle der Widersprüche und
/// Plugin.</summary>
/// <remarks>
/// Hinweis „Widerspruch mit einer Einstellung“ im Regel-Editor der Einstellungsdateien (#2612), Verbindung zwischen
/// dem Editor (Atlas.IDE.Rules.RuleEditor.Hosting.Editor), der Tabelle der Widersprüche
/// (Atlas.IDE.Rules.RuleEditor.Conflicts) und dem Plugin: Die Einstellung liest TAtlasSettings.Current, die ignorierten
/// Widersprüche liegen je Einstellungsdatei lokal (Atlas.IDE.Rules.RuleEditor.Ignored). Die bearbeitete Datei nennt
/// der Dialog (die globale oder die Projektdatei).</remarks>
unit Atlas.IDE.Rules.Shell.RuleConflicts;

interface

uses
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  TAtlasRuleConflictHost = class
  public
    /// <summary>Widerspruch der Regel ARow mit einer Einstellung in der bearbeiteten Datei AConfigFile; ohne
    /// Widerspruch oder wenn er für die Datei ignoriert ist, ist Present False.</summary>
    class function Find(const ARow: TAtlasRuleRow; const AConfigFile: string): TAtlasRuleConflict; static;
    /// <summary>„Ignorieren“: AConflict gilt für die bearbeitete Datei AConfigFile nicht mehr; False, wenn es sich
    /// nicht merken lässt.</summary>
    class function Ignore(const AConflict: TAtlasRuleConflict; const AConfigFile: string): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Settings.Access,
  Atlas.IDE.Rules.RuleEditor.Conflicts,
  Atlas.IDE.Rules.RuleEditor.Ignored;

const
  cPlacementKey = 'editor.methodPlacement';

/// <summary>Wert der Einstellung AKey des Plugins; False für eine unbekannte Einstellung.</summary>
function ReadSetting(const AKey: string; out AValue: string): Boolean;
begin
  Result := SameText(AKey, cPlacementKey);
  if Result then
  begin
    AValue := TAtlasSettings.Current.MethodPlacement;
  end;
end;

{ TAtlasRuleConflictHost }

class function TAtlasRuleConflictHost.Find(const ARow: TAtlasRuleRow; const AConfigFile: string): TAtlasRuleConflict;
var
  mIgnored: TArray<string>;
begin
  mIgnored := TAtlasIgnoredConflicts.Load(TAtlasIgnoredConflicts.Folder, AConfigFile);
  Result := TAtlasRuleConflicts.Find(ARow, ReadSetting,
    function(const AId: string): Boolean
    begin
      Result := TAtlasIgnoredConflicts.Contains(mIgnored, AId);
    end);
end;

class function TAtlasRuleConflictHost.Ignore(const AConflict: TAtlasRuleConflict; const AConfigFile: string): Boolean;
begin
  Result := TAtlasIgnoredConflicts.Add(TAtlasIgnoredConflicts.Folder, AConfigFile, AConflict.Id);
end;

end.
