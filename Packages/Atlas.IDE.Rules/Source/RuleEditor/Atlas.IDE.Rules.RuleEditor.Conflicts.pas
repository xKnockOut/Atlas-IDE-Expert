/// <summary>Bekannte Widersprüche zwischen Regeloptionen und Einstellungen des Plugins, ohne VCL und Open Tools
/// API.</summary>
/// <remarks>
/// Bekannte Widersprüche zwischen Regeloptionen und Einstellungen des Plugins (#2612), ohne VCL und Open Tools API.
/// Eine Tabelle hält je Eintrag die Regel mit ihrer Option und die Einstellung, mit der sie übereinstimmen muss;
/// Find prüft eine Zeile des Regel-Editors dagegen. Erster Eintrag: method-order.placement ↔
/// editor.methodPlacement. Die Klassenvervollständigung legt neue Rümpfe nach der Einstellung an; steht die Option
/// der Regel anders, meldet Atlas die Ordnung, die es selbst erzeugt hat, und die Korrektur „Rümpfe ordnen“ stellt sie
/// um, die nächste Vervollständigung wieder zurück. Ist die Option oder die Einstellung "off", gibt es nichts zu
/// vergleichen. Den Wert der Einstellung liest der Aufrufer (das Plugin kennt ihn, der Server nicht).</remarks>
unit Atlas.IDE.Rules.RuleEditor.Conflicts;

interface

uses
  System.SysUtils,
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  /// <summary>Liest die Einstellung AKey ("editor.methodPlacement") als Text; False ohne Wert.</summary>
  TAtlasRuleSettingReader = reference to function(const AKey: string; out AValue: string): Boolean;
  /// <summary>Ist der Widerspruch AId (Schlüssel der Tabelle) für diese Datei ignoriert?</summary>
  TAtlasRuleConflictIgnored = reference to function(const AId: string): Boolean;

  TAtlasRuleConflicts = class
  public
    /// <summary>Der Widerspruch der eingeschalteten Regel ARow mit einer Einstellung, den AIgnored nicht ausnimmt;
    /// ohne ist Present False.</summary>
    class function Find(const ARow: TAtlasRuleRow; const AReader: TAtlasRuleSettingReader;
      const AIgnored: TAtlasRuleConflictIgnored): TAtlasRuleConflict; static;
  end;

implementation

uses
  Atlas.Text.Json,
  Atlas.Plugin.Settings.Schema,
  Atlas.IDE.Rules.RuleEditor.Texts;

type
  /// <summary>Ein bekannter Widerspruch: Option der Regel und Einstellung müssen denselben Wert haben.</summary>
  TConflictEntry = record
    Id: string;
    RuleId: string;
    Option: string;
    SettingKey: string;
    /// <summary>Wert, der die Einstellung bzw. die Option abschaltet: Dann gibt es nichts zu vergleichen.</summary>
    OffValue: string;
  end;

const
  cEntries: array[0..0] of TConflictEntry = (
    (Id: 'method-order.placement'; RuleId: 'method-order'; Option: 'placement'; SettingKey: 'editor.methodPlacement';
     OffValue: 'off'));

/// <summary>Wert der Option AName von ARow: eingestellt, sonst Vorgabe; False ohne die Option.</summary>
function OptionValue(const ARow: TAtlasRuleRow; const AName: string; out AValue: string): Boolean;
var
  mOption: TAtlasRuleOption;
begin
  Result := False;
  for mOption in ARow.Options do
  begin
    if SameText(mOption.Name, AName) then
    begin
      AValue := TAtlasSettingsSchema.Display(mOption.DefaultJson);
      if mOption.ValueJson <> '' then
      begin
        AValue := TAtlasSettingsSchema.Display(mOption.ValueJson);
      end;
      Result := AValue <> '';
    end;
  end;
end;

/// <summary>Anzeige eines Werts der Einstellung (Platzierung der Rümpfe); sonst der Wert selbst.</summary>
function PlacementCaption(const AValue: string): string;
begin
  Result := AValue;
  if SameText(AValue, 'grouped') then
  begin
    Result := TAtlasRuleConflictStrings.Text(TAtlasRuleConflictTextId.PlacementGrouped);
  end
  else if SameText(AValue, 'declaration') then
  begin
    Result := TAtlasRuleConflictStrings.Text(TAtlasRuleConflictTextId.PlacementDeclaration);
  end
  else if SameText(AValue, 'alphabetical') then
  begin
    Result := TAtlasRuleConflictStrings.Text(TAtlasRuleConflictTextId.PlacementAlphabetical);
  end;
end;

/// <summary>Widerspruch zu AEntry: Option und Einstellung gesetzt, beide nicht aus und verschieden.</summary>
function ConflictOf(const AEntry: TConflictEntry; const ARow: TAtlasRuleRow;
  const AReader: TAtlasRuleSettingReader): TAtlasRuleConflict;
var
  mRule, mSetting: string;
begin
  Result := Default(TAtlasRuleConflict);
  if not OptionValue(ARow, AEntry.Option, mRule) or not AReader(AEntry.SettingKey, mSetting) or (mSetting = '') then
  begin
    Exit;
  end;
  if SameText(mRule, AEntry.OffValue) or SameText(mSetting, AEntry.OffValue) or SameText(mRule, mSetting) then
  begin
    Exit;
  end;
  Result.Id := AEntry.Id;
  Result.RuleId := AEntry.RuleId;
  Result.Option := AEntry.Option;
  Result.RuleValue := mRule;
  Result.SettingCaption := TAtlasRuleConflictStrings.Text(TAtlasRuleConflictTextId.MethodPlacementSetting);
  Result.SettingValue := PlacementCaption(mSetting);
  Result.Consequence := TAtlasRuleConflictStrings.Text(TAtlasRuleConflictTextId.MethodPlacementConsequence);
  Result.SuggestedText := mSetting;
  Result.SuggestedJson := TJsonText.Quote(mSetting);
end;

{ TAtlasRuleConflicts }

class function TAtlasRuleConflicts.Find(const ARow: TAtlasRuleRow; const AReader: TAtlasRuleSettingReader;
  const AIgnored: TAtlasRuleConflictIgnored): TAtlasRuleConflict;
var
  mEntry: TConflictEntry;
begin
  Result := Default(TAtlasRuleConflict);
  if not ARow.Enabled or not Assigned(AReader) then
  begin
    Exit;
  end;
  for mEntry in cEntries do
  begin
    if SameText(mEntry.RuleId, ARow.Id) and not (Assigned(AIgnored) and AIgnored(mEntry.Id)) then
    begin
      Result := ConflictOf(mEntry, ARow, AReader);
    end;
  end;
end;

end.
