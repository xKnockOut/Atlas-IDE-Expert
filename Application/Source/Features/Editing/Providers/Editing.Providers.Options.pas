/// <summary>Umsetzung von IEditingOptions über die Leser der Abschnitte slashCommands, memberOrder und
/// classCompletion.</summary>
unit Editing.Providers.Options;

interface

uses
  Atlas.Common.Configuration.Contract,
  Editing.Contract.CodeActions,
  Editing.Contract.Options;

type
  /// <summary>Liest die Werte je Aufruf aus den übergebenen Einstellungen.</summary>
  TEditingOptionsProvider = class(TInterfacedObject, IEditingOptions)
  public
    /// <inheritdoc/>
    function SlashCommands(const ASettings: TServerSettings; out ADisabled: TArray<string>): Boolean;
    /// <inheritdoc/>
    function SlashSetting(const ASettings: TServerSettings; const AName: string): string;
    /// <inheritdoc/>
    function HeaderTemplate(const ASettings: TServerSettings): string;
    /// <inheritdoc/>
    function MemberOrder(const ASettings: TServerSettings): TMemberOrderSettings;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Completion.Contract,
  Atlas.Common.Completion.Settings,
  Atlas.Common.Semantics.ClassCompletion.Settings,
  Atlas.Common.Semantics.Contract,
  Editing.Contract,
  Editing.Internals.MemberOrder.Settings,
  Editing.Internals.SlashCommands.Settings;

/// <summary>Abschnitt für neue Interface-Methoden als Text der Schnellbefehle.</summary>
function InterfaceSectionText(ASection: TCompletionInterfaceSection): string;
begin
  case ASection of
    TCompletionInterfaceSection.Private:
      Result := 'private';
    TCompletionInterfaceSection.Protected:
      Result := 'protected';
  else
    Result := 'public';
  end;
end;

/// <summary>Einstellung AName aus classCompletion (#1834) als Text; leer, wenn es sie nicht gibt.</summary>
function ClassCompletionValue(const ASettings: TClassCompletionSettings; const AName: string): string;
begin
  Result := '';
  if AName = TSlashSettings.cTypeComment then
  begin
    Result := ASettings.TypeComment;
  end
  else if AName = TSlashSettings.cBodyStubs then
  begin
    Result := LowerCase(BoolToStr(ASettings.BodyStubs, True));
  end
  else if AName = TSlashSettings.cLifecycleFirst then
  begin
    Result := LowerCase(BoolToStr(ASettings.LifecycleFirst, True));
  end
  else if AName = TSlashSettings.cBlankLines then
  begin
    Result := LowerCase(BoolToStr(ASettings.BlankLines, True));
  end;
end;

/// <summary>Einstellung AName der Schnellbefehle als Text; leer, wenn es sie nicht gibt.</summary>
function SlashSettingValue(const ASettings: TServerSettings; const AName: string): string;
var
  mSlashCommand: TSlashCommandSettings;
begin
  mSlashCommand := TSlashCommandSettings.From(ASettings);
  Result := '';
  if AName = TSlashSettings.cLogCall then
  begin
    Result := mSlashCommand.LogCall;
  end
  else if AName = TSlashSettings.cTodoOwner then
  begin
    Result := mSlashCommand.TodoOwner;
  end
  else if AName = TSlashSettings.cTodoCategory then
  begin
    Result := mSlashCommand.TodoCategory;
  end
  else if AName = TSlashSettings.cSortUsesRemoveUnused then
  begin
    Result := LowerCase(BoolToStr(mSlashCommand.SortUsesRemoveUnused, True));
  end
  else if AName = TSlashSettings.cSortUsesOrder then
  begin
    Result := mSlashCommand.SortUsesOrder;
  end
  else if AName = TSlashSettings.cUsesGroupStyle then
  begin
    Result := ASettings.UsesGroupStyle;
  end
  else if AName = TSlashSettings.cMaxLineLength then
  begin
    Result := IntToStr(ASettings.Formatting.MaxLineLength);
  end
  else if AName = TSlashSettings.cEnumHelper then
  begin
    Result := LowerCase(BoolToStr(mSlashCommand.EnumHelper, True));
  end
  else if AName = TSlashSettings.cSetHelper then
  begin
    Result := LowerCase(BoolToStr(mSlashCommand.SetHelper, True));
  end
  else if AName = TSlashSettings.cComponentPalette then
  begin
    Result := mSlashCommand.ComponentPalette;
  end
  else if AName = TSlashSettings.cInterfaceSection then
  begin
    Result := InterfaceSectionText(TCompletionSettings.From(ASettings).InterfaceSection);
  end
  else
  begin
    Result := ClassCompletionValue(TClassCompletionSection.From(ASettings), AName);
  end;
end;

{ TEditingOptionsProvider }

function TEditingOptionsProvider.SlashCommands(const ASettings: TServerSettings;
  out ADisabled: TArray<string>): Boolean;
var
  mSlash: TSlashCommandSettings;
begin
  mSlash := TSlashCommandSettings.From(ASettings);
  Result := mSlash.Enabled;
  ADisabled := mSlash.Disabled;
  if not ASettings.UsesCommand then
  begin
    ADisabled := ADisabled + ['uses'];
  end;
end;

function TEditingOptionsProvider.SlashSetting(const ASettings: TServerSettings; const AName: string): string;
begin
  Result := SlashSettingValue(ASettings, AName);
end;

function TEditingOptionsProvider.HeaderTemplate(const ASettings: TServerSettings): string;
begin
  Result := TSlashCommandSettings.From(ASettings).HeaderTemplate;
end;

function TEditingOptionsProvider.MemberOrder(const ASettings: TServerSettings): TMemberOrderSettings;
begin
  Result := TMemberOrderSection.From(ASettings);
end;

end.
