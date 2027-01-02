/// <summary>Einstellungen des MCP-Servers: Abschnitt mcp von atlas.json mit Vorgaben, Leser und Schichtung.</summary>
/// <remarks>
/// Rolle Internals: abgeschaltete Werkzeuge, globale Einstellungen, Prompts, ihre Sprache und eigene Prompts
/// (customPrompts), Befunde nach schreibenden Werkzeugen (reportFindingsAfterEdit, #2603). Die Unit meldet den
/// Abschnitt bei TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.
/// mcp ist ein gemischtes Objekt (global und Projekt): Die Schichtung übernimmt nur die Glieder, die die Datei nennt
/// (#1357).</remarks>
unit Mcp.Internals.Settings;

interface

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Argument eines eigenen MCP-Prompts (mcp.customPrompts, #1357).</summary>
  TMcpCustomPromptArgument = record
    Name: string;
    Description: string;
    Required: Boolean;
  end;

  /// <summary>Eigener MCP-Prompt aus mcp.customPrompts (#1357): Text mit Platzhaltern {argument} und
  /// eingebettete Inhalte aus Include.</summary>
  TMcpCustomPrompt = record
    Name: string;
    Description: string;
    Arguments: TArray<TMcpCustomPromptArgument>;
    Text: string;
    /// <summary>Kennungen aus KnownIncludes, z. B. diagnostics oder metrics.</summary>
    Include: TArray<string>;
    /// <summary>Erlaubte Werte für include: outline, diagnostics, metrics, unused, todos, form, impact,
    /// dependencies, conventions, lastBuild.</summary>
    class function KnownIncludes: TArray<string>; static;
    /// <summary>True, wenn AName genau (mit Groß-/Kleinschreibung) einer der Werte aus KnownIncludes ist.</summary>
    class function IsKnownInclude(const AName: string): Boolean; static;
  end;

  /// <summary>Werte des Abschnitts mcp.</summary>
  TMcpSettings = record
    /// <summary>MCP-Werkzeuge, die der Server nicht anbietet (mcp.disabledTools, #99).</summary>
    DisabledTools: TArray<string>;
    /// <summary>MCP-Modus liest die globale settings.json (mcp.globalSettings); Vorgabe True.</summary>
    GlobalSettings: Boolean;
    /// <summary>Prompts und Ressourcenvorlagen anbieten (mcp.prompts, #1357); Vorgabe True.</summary>
    Prompts: Boolean;
    /// <summary>Werkzeugaufrufe je Sitzung zählen und lokal ablegen (mcp.statistics, #2611); Vorgabe True.</summary>
    Statistics: Boolean;
    /// <summary>Schreibende MCP-Werkzeuge melden neue und behobene Befunde der geänderten Dateien
    /// (mcp.reportFindingsAfterEdit, #2603); Vorgabe True.</summary>
    ReportFindingsAfterEdit: Boolean;
    /// <summary>Schreibende MCP-Werkzeuge fragen vor riskanten Schritten über den Client (elicitation) oder die IDE
    /// nach (mcp.confirm, #2620); Vorgabe True.</summary>
    Confirm: Boolean;
    /// <summary>get_notes liefert persönliche Notizen an den Assistenten (mcp.notes, #3335); Vorgabe False,
    /// Lesezeichen gibt es immer.</summary>
    Notes: Boolean;
    /// <summary>Sprache der Anleitungen in den Prompts (mcp.promptLanguage): de (Vorgabe) oder en.</summary>
    PromptLanguage: string;
    /// <summary>Projekt, das in keiner IDE offen ist, für debug_start und build_project öffnen
    /// (mcp.openProjects, #2895): ask (Vorgabe, Rückfrage), always oder never.</summary>
    OpenProjects: string;
    /// <summary>Eigene Prompts des Projekts (mcp.customPrompts).</summary>
    CustomPrompts: TArray<TMcpCustomPrompt>;
    /// <summary>Vorgaben, wie das Schema sie nennt.</summary>
    class function Defaults: TMcpSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TMcpSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
    /// <summary>PromptLanguage als Sprache der Texte; Deutsch, wenn nicht "en".</summary>
    function TextLanguage: TTextLanguage;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'mcp';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMcpSettingsText = (AnArgumentIsAnObject, NameOfAnArgumentLetter, ArgumentsMustBeAList, IncludeMustBeAList,
    PlaceholderHasNoArgument, NameOfAPromptLetter, APromptIsAnObject, McpCustomPromptsMustBeA,
    ThePromptAlreadyExists, DisabledToolsMustBeAList, McpPromptLanguageIsDeOr, UnknownSettingMcp,
    UnknownEntryInAnArgument, ArgumentWithoutName, UnknownEntryInAPrompt, PromptWithoutName, UnknownContentAllowed,
    McpOpenProjectsIsAskAlways, PromptWithoutText);

const
  cTexts: array[TMcpSettingsText] of TAtlasText = (
    (De: 'Ein Argument ist ein Objekt mit "name", "description" und "required"';
     En: 'An argument is an object with "name", "description" and "required"'),
    (De: 'Name eines Arguments: Buchstabe, dann Buchstaben, Ziffern, "_" oder "-"';
     En: 'Name of an argument: letter, then letters, digits, "_" or "-"'),
    (De: '"arguments" muss eine Liste von Argumenten sein'; En: '"arguments" must be a list of arguments'),
    (De: '"include" muss eine Liste sein, z. B. ["diagnostics", "metrics"]';
     En: '"include" must be a list, e.g. ["diagnostics", "metrics"]'),
    (De: 'Platzhalter "{%s}" hat kein Argument'; En: 'Placeholder "{%s}" has no argument'),
    (De: 'Name eines Prompts: Buchstabe, dann Buchstaben, Ziffern, "_" oder "-"';
     En: 'Name of a prompt: letter, then letters, digits, "_" or "-"'),
    (De: 'Ein Prompt ist ein Objekt mit "name", "description", "arguments", "text" und "include"';
     En: 'A prompt is an object with "name", "description", "arguments", "text" and "include"'),
    (De: '"mcp.customPrompts" muss eine Liste von Prompts sein'; En: '"mcp.customPrompts" must be a list of prompts'),
    (De: 'Den Prompt "%s" gibt es schon'; En: 'The prompt "%s" already exists'),
    (De: '"disabledTools" muss eine Liste von Werkzeugnamen sein';
     En: '"disabledTools" must be a list of tool names'),
    (De: '"mcp.promptLanguage" ist "de" oder "en"'; En: '"mcp.promptLanguage" is "de" or "en"'),
    (De: 'Unbekannte Einstellung "mcp.%s"'; En: 'Unknown setting "mcp.%s"'),
    (De: 'Unbekannte Angabe "%s" in einem Argument'; En: 'Unknown entry "%s" in an argument'),
    (De: 'Argument ohne "name"'; En: 'Argument without "name"'),
    (De: 'Unbekannte Angabe "%s" in einem Prompt'; En: 'Unknown entry "%s" in a prompt'),
    (De: 'Prompt ohne "name"'; En: 'Prompt without "name"'),
    (De: 'Unbekannter Inhalt "%s"; erlaubt: %s'; En: 'Unknown content "%s"; allowed: %s'),
    (De: '"mcp.openProjects" ist "ask", "always" oder "never"';
     En: '"mcp.openProjects" is "ask", "always" or "never"'),
    (De: 'Prompt ohne "text"'; En: 'Prompt without "text"'));

{$SCOPEDENUMS OFF}

{ TMcpCustomPrompt }

class function TMcpCustomPrompt.KnownIncludes: TArray<string>;
begin
  Result := TArray<string>.Create('outline', 'diagnostics', 'metrics', 'unused', 'todos', 'form', 'impact',
    'dependencies', 'conventions', 'lastBuild');
end;

class function TMcpCustomPrompt.IsKnownInclude(const AName: string): Boolean;
var
  mName: string;
begin
  for mName in KnownIncludes do
  begin
    if mName = AName then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TMcpSettings }

class function TMcpSettings.Defaults: TMcpSettings;
begin
  Result := Default(TMcpSettings);
  Result.GlobalSettings := True;
  Result.Prompts := True;
  Result.Statistics := True;
  Result.ReportFindingsAfterEdit := True;
  Result.Confirm := True;
  Result.PromptLanguage := 'de';
  Result.OpenProjects := 'ask';
end;

class function TMcpSettings.From(const ASettings: TServerSettings): TMcpSettings;
begin
  if not TConfigurationPart<TMcpSettings>.TryGet(ASettings, cSection, Result) then
  begin
    Result := Defaults;
  end;
end;

procedure TMcpSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TMcpSettings>.Put(ASettings, cSection, Self);
end;

function TMcpSettings.TextLanguage: TTextLanguage;
begin
  Result := TTextLanguage.German;
  if SameText(PromptLanguage, 'en') then
  begin
    Result := TTextLanguage.English;
  end;
end;

/// <summary>Name eines Prompts oder Arguments: Buchstabe, dann Buchstaben, Ziffern, "_" oder "-".</summary>
function IsPromptName(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (AName <> '') and CharInSet(AName[1], ['A'..'Z', 'a'..'z']);
  for mIndex := 2 to Length(AName) do
  begin
    if not CharInSet(AName[mIndex], ['A'..'Z', 'a'..'z', '0'..'9', '_', '-']) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Name aus ANode; meldet AMessage, wenn er kein gültiger Prompt-Name ist.</summary>
procedure ReadPromptName(AReader: TConfigurationReader; ANode: TJsonNode; const AMessage: string;
  out AName: string);
begin
  if AReader.ExpectString(ANode, 'name', AName) and not IsPromptName(AName) then
  begin
    AReader.ReportNode(ANode, AMessage);
  end;
end;

function ReadPromptArgument(AReader: TConfigurationReader; ANode: TJsonNode;
  out AArgument: TMcpCustomPromptArgument): Boolean;
var
  mIndex: Integer;
  mKey: string;
begin
  AArgument := Default(TMcpCustomPromptArgument);
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.AnArgumentIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    mKey := ANode.Keys[mIndex];
    if mKey = 'name' then
    begin
      ReadPromptName(AReader, ANode[mIndex], cTexts[TMcpSettingsText.NameOfAnArgumentLetter].Text,
        AArgument.Name);
    end
    else if mKey = 'description' then
    begin
      AReader.ExpectString(ANode[mIndex], mKey, AArgument.Description);
    end
    else if mKey = 'required' then
    begin
      AReader.ExpectBoolean(ANode[mIndex], mKey, AArgument.Required);
    end
    else
    begin
      AReader.Report(ANode.KeyStarts[mIndex], ANode.KeyStarts[mIndex] + Length(mKey) + 2,
        cTexts[TMcpSettingsText.UnknownEntryInAnArgument].Fmt([mKey]), False);
    end;
  end;
  Result := IsPromptName(AArgument.Name);
  if AArgument.Name = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.ArgumentWithoutName].Text);
  end;
end;

procedure ReadPromptArguments(AReader: TConfigurationReader; ANode: TJsonNode; var APrompt: TMcpCustomPrompt);
var
  mItem: Integer;
  mArgument: TMcpCustomPromptArgument;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.ArgumentsMustBeAList].Text);
    Exit;
  end;
  for mItem := 0 to ANode.Count - 1 do
  begin
    if ReadPromptArgument(AReader, ANode[mItem], mArgument) then
    begin
      APrompt.Arguments := APrompt.Arguments + [mArgument];
    end;
  end;
end;

procedure ReadPromptIncludes(AReader: TConfigurationReader; ANode: TJsonNode; var APrompt: TMcpCustomPrompt);
var
  mItem: Integer;
  mValue: string;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.IncludeMustBeAList].Text);
    Exit;
  end;
  for mItem := 0 to ANode.Count - 1 do
  begin
    if not AReader.ExpectString(ANode[mItem], 'include', mValue) then
    begin
      Continue;
    end;
    if TMcpCustomPrompt.IsKnownInclude(mValue) then
    begin
      APrompt.Include := APrompt.Include + [mValue];
    end
    else
    begin
      AReader.ReportNode(ANode[mItem], cTexts[TMcpSettingsText.UnknownContentAllowed].Fmt([mValue, string.Join(', ',
        TMcpCustomPrompt.KnownIncludes)]));
    end;
  end;
end;

function HasArgument(const APrompt: TMcpCustomPrompt; const AName: string): Boolean;
var
  mArgument: TMcpCustomPromptArgument;
begin
  for mArgument in APrompt.Arguments do
  begin
    if mArgument.Name = AName then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Platzhalter ohne passendes Argument bleiben stehen; ein Hinweis, damit der Tippfehler auffällt.</summary>
procedure CheckPlaceholders(AReader: TConfigurationReader; ATextNode: TJsonNode; const APrompt: TMcpCustomPrompt);
var
  mStart, mStop: Integer;
  mPlaceholder: string;
begin
  mStart := Pos('{', APrompt.Text);
  while mStart > 0 do
  begin
    mStop := Pos('}', APrompt.Text, mStart + 1);
    if mStop = 0 then
    begin
      Break;
    end;
    mPlaceholder := Copy(APrompt.Text, mStart + 1, mStop - mStart - 1);
    if IsPromptName(mPlaceholder) and not HasArgument(APrompt, mPlaceholder) then
    begin
      AReader.Report(ATextNode.Start, ATextNode.Stop, cTexts[TMcpSettingsText.PlaceholderHasNoArgument].Fmt([
        mPlaceholder]), False);
    end;
    mStart := Pos('{', APrompt.Text, mStop + 1);
  end;
end;

/// <summary>Glied AIndex eines Prompts; ATextNode wird der Knoten von "text".</summary>
procedure ReadPromptMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var APrompt: TMcpCustomPrompt; var ATextNode: TJsonNode);
var
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  if mKey = 'name' then
  begin
    ReadPromptName(AReader, ANode[AIndex], cTexts[TMcpSettingsText.NameOfAPromptLetter].Text,
      APrompt.Name);
  end
  else if mKey = 'description' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, APrompt.Description);
  end
  else if mKey = 'text' then
  begin
    if AReader.ExpectString(ANode[AIndex], mKey, APrompt.Text) then
    begin
      ATextNode := ANode[AIndex];
    end;
  end
  else if mKey = 'arguments' then
  begin
    ReadPromptArguments(AReader, ANode[AIndex], APrompt);
  end
  else if mKey = 'include' then
  begin
    ReadPromptIncludes(AReader, ANode[AIndex], APrompt);
  end
  else
  begin
    AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(mKey) + 2,
      cTexts[TMcpSettingsText.UnknownEntryInAPrompt].Fmt([mKey]), False);
  end;
end;

function ReadCustomPrompt(AReader: TConfigurationReader; ANode: TJsonNode; out APrompt: TMcpCustomPrompt): Boolean;
var
  mIndex: Integer;
  mTextNode: TJsonNode;
begin
  APrompt := Default(TMcpCustomPrompt);
  mTextNode := nil;
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.APromptIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadPromptMember(AReader, ANode, mIndex, APrompt, mTextNode);
  end;
  if APrompt.Name = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.PromptWithoutName].Text);
  end;
  if Trim(APrompt.Text) = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpSettingsText.PromptWithoutText].Text);
  end;
  if mTextNode <> nil then
  begin
    CheckPlaceholders(AReader, mTextNode, APrompt);
  end;
  Result := IsPromptName(APrompt.Name) and (Trim(APrompt.Text) <> '');
end;

/// <summary>Eigene Prompts aus "customPrompts"; ungültige und doppelte meldet es und lässt sie weg.</summary>
procedure ReadCustomPrompts(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TMcpSettings);
var
  mIndex: Integer;
  mPrompt: TMcpCustomPrompt;
  mNames: TArray<string>;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TMcpSettingsText.McpCustomPromptsMustBeA].Text);
    Exit;
  end;
  ASettings.CustomPrompts := nil;
  mNames := nil;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if not ReadCustomPrompt(AReader, AValue[mIndex], mPrompt) then
    begin
      Continue;
    end;
    if IndexStr(LowerCase(mPrompt.Name), mNames) >= 0 then
    begin
      AReader.ReportNode(AValue[mIndex], cTexts[TMcpSettingsText.ThePromptAlreadyExists].Fmt([mPrompt.Name]));
    end
    else
    begin
      mNames := mNames + [LowerCase(mPrompt.Name)];
      ASettings.CustomPrompts := ASettings.CustomPrompts + [mPrompt];
    end;
  end;
end;

/// <summary>Namen aus "disabledTools".</summary>
procedure ReadDisabledTools(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TMcpSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, 'disabledTools', cTexts[TMcpSettingsText.DisabledToolsMustBeAList].Text, mItems) then
  begin
    ASettings.DisabledTools := mItems;
  end;
end;

/// <summary>"promptLanguage": de oder en.</summary>
procedure ReadPromptLanguage(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TMcpSettings);
var
  mValue: string;
begin
  if not AReader.ExpectString(AValue, 'promptLanguage', mValue) then
  begin
    Exit;
  end;
  if MatchStr(mValue, ['de', 'en']) then
  begin
    ASettings.PromptLanguage := mValue;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TMcpSettingsText.McpPromptLanguageIsDeOr].Text);
  end;
end;

/// <summary>"openProjects": ask, always oder never.</summary>
procedure ReadOpenProjects(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TMcpSettings);
var
  mValue: string;
begin
  if not AReader.ExpectString(AValue, 'openProjects', mValue) then
  begin
    Exit;
  end;
  if MatchStr(mValue, ['ask', 'always', 'never']) then
  begin
    ASettings.OpenProjects := mValue;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TMcpSettingsText.McpOpenProjectsIsAskAlways].Text);
  end;
end;

/// <summary>Liest das Glied AIndex von ANode, wenn es kein Schalter ist; False bei unbekanntem Schlüssel.</summary>
function ReadMcpMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var ASettings: TMcpSettings): Boolean;
begin
  Result := True;
  case IndexStr(ANode.Keys[AIndex], ['disabledTools', 'promptLanguage', 'customPrompts', 'openProjects']) of
    0: ReadDisabledTools(AReader, ANode[AIndex], ASettings);
    1: ReadPromptLanguage(AReader, ANode[AIndex], ASettings);
    2: ReadCustomPrompts(AReader, ANode[AIndex], ASettings);
    3: ReadOpenProjects(AReader, ANode[AIndex], ASettings);
  else
    Result := False;
  end;
end;

/// <summary>Leser des Abschnitts "mcp".</summary>
procedure ReadMcp(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mIndex: Integer;
  mFlags: TArray<TFlagOption>;
  mMcp: TMcpSettings;
begin
  if not AReader.ExpectObject(ANode, cSection) then
  begin
    Exit;
  end;
  mMcp := TMcpSettings.From(ASettings);
  mFlags := [TFlagOption.Create('globalSettings', mMcp.GlobalSettings), TFlagOption.Create('prompts', mMcp.Prompts),
    TFlagOption.Create('statistics', mMcp.Statistics),
    TFlagOption.Create('reportFindingsAfterEdit', mMcp.ReportFindingsAfterEdit),
    TFlagOption.Create('confirm', mMcp.Confirm), TFlagOption.Create('notes', mMcp.Notes)];
  for mIndex := 0 to ANode.Count - 1 do
  begin
    // Unbekanntes ist hier ein Fehler am Wert, nicht eine Warnung am Schlüssel.
    if not AReader.ReadFlag(ANode, mIndex, mFlags) and not ReadMcpMember(AReader, ANode, mIndex, mMcp) then
    begin
      AReader.ReportNode(ANode[mIndex], cTexts[TMcpSettingsText.UnknownSettingMcp].Fmt([ANode.Keys[mIndex]]));
    end;
  end;
  mMcp.StoreIn(ASettings);
end;

/// <summary>Übernimmt das Glied AMember von mcp.</summary>
procedure TakeMcpMember(const ASource: TMcpSettings; const AMember: string; var ATarget: TMcpSettings);
begin
  if AMember = 'disabledTools' then
  begin
    ATarget.DisabledTools := ASource.DisabledTools;
  end
  else if AMember = 'globalSettings' then
  begin
    ATarget.GlobalSettings := ASource.GlobalSettings;
  end
  else if AMember = 'prompts' then
  begin
    ATarget.Prompts := ASource.Prompts;
  end
  else if AMember = 'statistics' then
  begin
    ATarget.Statistics := ASource.Statistics;
  end
  else if AMember = 'reportFindingsAfterEdit' then
  begin
    ATarget.ReportFindingsAfterEdit := ASource.ReportFindingsAfterEdit;
  end
  else if AMember = 'confirm' then
  begin
    ATarget.Confirm := ASource.Confirm;
  end
  else if AMember = 'notes' then
  begin
    ATarget.Notes := ASource.Notes;
  end
  else if AMember = 'promptLanguage' then
  begin
    ATarget.PromptLanguage := ASource.PromptLanguage;
  end
  else if AMember = 'openProjects' then
  begin
    ATarget.OpenProjects := ASource.OpenProjects;
  end
  else if AMember = 'customPrompts' then
  begin
    ATarget.CustomPrompts := ASource.CustomPrompts;
  end;
end;

/// <summary>Übernahme des Abschnitts "mcp" bei der Schichtung.</summary>
procedure TakeMcp(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
var
  mMember: string;
  mSource, mTarget: TMcpSettings;
begin
  mSource := TMcpSettings.From(ASource);
  mTarget := TMcpSettings.From(ATarget);
  // Gemischtes Objekt (global und Projekt): nur die Glieder, die die Datei nennt, sonst überschriebe etwa
  // mcp.customPrompts aus atlas.json das globale mcp.prompts mit der Vorgabe (#1357).
  for mMember in ObjectMemberKeys(AFileText, cSection) do
  begin
    TakeMcpMember(mSource, mMember, mTarget);
  end;
  mTarget.StoreIn(ATarget);
end;

const
  cSections: array[0..0] of TConfigurationSection = ((Section: 'mcp'; Read: ReadMcp; Take: TakeMcp));

initialization
  TAtlasTextTables.Add('Mcp.Internals.Settings', cTexts);
  TConfigurationSections.Add(cSections[0]);

end.
