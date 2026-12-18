/// <summary>Leser des Abschnitts mcp von atlas.json: Werkzeuge, Prompts und ihre Sprache, eigene Prompts.</summary>
/// <remarks>
/// Abschnitt "mcp" von atlas.json: abgeschaltete Werkzeuge, globale
/// Einstellungen, Prompts, ihre Sprache und eigene Prompts (customPrompts).
/// mcp ist ein gemischtes Objekt (global und Projekt): Die Schichtung übernimmt
/// nur die Glieder, die die Datei nennt (#1357). reportFindingsAfterEdit (#2603): Befunde nach schreibenden
/// Werkzeugen melden.
/// Abschnitt "assistants": Dateien, die KI-Assistenten nicht ändern dürfen (protected, #2608; nur im Projekt),
/// Anweisungsdateien für KI-Assistenten und ihre Pflichtprüfungen (instructions.file/.checks, #2615).</remarks>
unit Atlas.Common.Configuration.Internals.McpOptions;

interface

uses
  Atlas.Common.Configuration.Internals.Reader;

/// <summary>Abschnitte dieser Unit.</summary>
function McpSections: TArray<TConfigurationSection>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.Internals.JsonTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TMcpOptionsText = (AnArgumentIsAnObject, NameOfAnArgumentLetter, ArgumentsMustBeAList, IncludeMustBeAList,
    PlaceholderHasNoArgument, NameOfAPromptLetter, APromptIsAnObject, McpCustomPromptsMustBeA, ThePromptAlreadyExists,
    DisabledToolsMustBeAList, McpPromptLanguageIsDeOr, UnknownSettingMcp, UnknownEntryInAnArgument,
    ArgumentWithoutName, UnknownEntryInAPrompt, PromptWithoutName, UnknownContentAllowed, ProtectedMustBeAList,
    AProtectedFileIsAnObject, UnknownEntryInAProtectedFile, ProtectedFileWithoutPath, UnknownSettingAssistants,
    InstructionFilesMustBeAList, InstructionChecksMustBeAList, McpOpenProjectsIsAskAlways);

const
  cTexts: array[TMcpOptionsText] of TAtlasText = (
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
    (De: '"assistants.protected" muss eine Liste geschützter Dateien sein';
     En: '"assistants.protected" must be a list of protected files'),
    (De: 'Eine geschützte Datei ist ein Objekt mit "path", "reason" und "use"';
     En: 'A protected file is an object with "path", "reason" and "use"'),
    (De: 'Unbekannte Angabe "%s" in einer geschützten Datei'; En: 'Unknown entry "%s" in a protected file'),
    (De: 'Geschützte Datei ohne "path"'; En: 'Protected file without "path"'),
    (De: 'Unbekannte Einstellung "assistants.%s"'; En: 'Unknown setting "assistants.%s"'),
    (De: '"assistants.instructions.file" muss eine Liste von Dateinamen sein';
     En: '"assistants.instructions.file" must be a list of file names'),
    (De: '"assistants.instructions.checks" muss eine Liste von Befehlen sein';
     En: '"assistants.instructions.checks" must be a list of commands'),
    (De: '"mcp.openProjects" ist "ask", "always" oder "never"'; En: '"mcp.openProjects" is "ask", "always" or "never"'));

{$SCOPEDENUMS OFF}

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
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.AnArgumentIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    mKey := ANode.Keys[mIndex];
    if mKey = 'name' then
    begin
      ReadPromptName(AReader, ANode[mIndex], cTexts[TMcpOptionsText.NameOfAnArgumentLetter].Text,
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
        cTexts[TMcpOptionsText.UnknownEntryInAnArgument].Fmt([mKey]), False);
    end;
  end;
  Result := IsPromptName(AArgument.Name);
  if AArgument.Name = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.ArgumentWithoutName].Text);
  end;
end;

procedure ReadPromptArguments(AReader: TConfigurationReader; ANode: TJsonNode; var APrompt: TMcpCustomPrompt);
var
  mItem: Integer;
  mArgument: TMcpCustomPromptArgument;
begin
  if ANode.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.ArgumentsMustBeAList].Text);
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
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.IncludeMustBeAList].Text);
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
      AReader.ReportNode(ANode[mItem], cTexts[TMcpOptionsText.UnknownContentAllowed].Fmt([mValue, string.Join(', ',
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
      AReader.Report(ATextNode.Start, ATextNode.Stop, cTexts[TMcpOptionsText.PlaceholderHasNoArgument].Fmt([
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
    ReadPromptName(AReader, ANode[AIndex], cTexts[TMcpOptionsText.NameOfAPromptLetter].Text,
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
      cTexts[TMcpOptionsText.UnknownEntryInAPrompt].Fmt([mKey]), False);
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
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.APromptIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadPromptMember(AReader, ANode, mIndex, APrompt, mTextNode);
  end;
  if APrompt.Name = '' then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.PromptWithoutName].Text);
  end;
  if Trim(APrompt.Text) = '' then
  begin
    AReader.ReportNode(ANode, 'Prompt ohne "text"');
  end;
  if mTextNode <> nil then
  begin
    CheckPlaceholders(AReader, mTextNode, APrompt);
  end;
  Result := IsPromptName(APrompt.Name) and (Trim(APrompt.Text) <> '');
end;

procedure ReadCustomPrompts(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mIndex: Integer;
  mPrompt: TMcpCustomPrompt;
  mNames: TArray<string>;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TMcpOptionsText.McpCustomPromptsMustBeA].Text);
    Exit;
  end;
  ASettings.McpCustomPrompts := nil;
  mNames := nil;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if not ReadCustomPrompt(AReader, AValue[mIndex], mPrompt) then
    begin
      Continue;
    end;
    if IndexStr(LowerCase(mPrompt.Name), mNames) >= 0 then
    begin
      AReader.ReportNode(AValue[mIndex], cTexts[TMcpOptionsText.ThePromptAlreadyExists].Fmt([mPrompt.Name]));
    end
    else
    begin
      mNames := mNames + [LowerCase(mPrompt.Name)];
      ASettings.McpCustomPrompts := ASettings.McpCustomPrompts + [mPrompt];
    end;
  end;
end;

procedure ReadDisabledTools(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TMcpOptionsText.DisabledToolsMustBeAList].Text, mItems) then
  begin
    ASettings.McpDisabledTools := mItems;
  end;
end;

procedure ReadPromptLanguage(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mValue: string;
begin
  if not AReader.ExpectString(AValue, AKey, mValue) then
  begin
    Exit;
  end;
  if MatchStr(mValue, ['de', 'en']) then
  begin
    ASettings.McpPromptLanguage := mValue;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TMcpOptionsText.McpPromptLanguageIsDeOr].Text);
  end;
end;

procedure ReadOpenProjects(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mValue: string;
begin
  if not AReader.ExpectString(AValue, AKey, mValue) then
  begin
    Exit;
  end;
  if MatchStr(mValue, ['ask', 'always', 'never']) then
  begin
    ASettings.McpOpenProjects := mValue;
  end
  else
  begin
    AReader.ReportNode(AValue, cTexts[TMcpOptionsText.McpOpenProjectsIsAskAlways].Text);
  end;
end;

const
  cMcpMembers: array[0..3] of TMemberOption = ((Key: 'disabledTools'; Read: ReadDisabledTools),
    (Key: 'promptLanguage'; Read: ReadPromptLanguage), (Key: 'customPrompts'; Read: ReadCustomPrompts),
    (Key: 'openProjects'; Read: ReadOpenProjects));

procedure ReadMcp(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mIndex: Integer;
  mFlags: TArray<TFlagOption>;
begin
  if not AReader.ExpectObject(ANode, 'mcp') then
  begin
    Exit;
  end;
  mFlags := [TFlagOption.Create('globalSettings', ASettings.McpGlobalSettings),
    TFlagOption.Create('prompts', ASettings.McpPrompts), TFlagOption.Create('statistics', ASettings.McpStatistics),
    TFlagOption.Create('reportFindingsAfterEdit', ASettings.McpReportFindingsAfterEdit),
    TFlagOption.Create('confirm', ASettings.McpConfirm), TFlagOption.Create('notes', ASettings.McpNotes)];
  for mIndex := 0 to ANode.Count - 1 do
  begin
    // Unbekanntes ist hier ein Fehler am Wert, nicht eine Warnung am Schlüssel.
    if not AReader.ReadFlag(ANode, mIndex, mFlags) and
      not AReader.ReadMember(ANode, mIndex, cMcpMembers, ASettings) then
    begin
      AReader.ReportNode(ANode[mIndex], cTexts[TMcpOptionsText.UnknownSettingMcp].Fmt([ANode.Keys[mIndex]]));
    end;
  end;
end;

/// <summary>Übernimmt das Glied AMember von mcp.</summary>
procedure TakeMcpMember(const ASource: TServerSettings; const AMember: string; var ATarget: TServerSettings);
begin
  if AMember = 'disabledTools' then
  begin
    ATarget.McpDisabledTools := ASource.McpDisabledTools;
  end
  else if AMember = 'globalSettings' then
  begin
    ATarget.McpGlobalSettings := ASource.McpGlobalSettings;
  end
  else if AMember = 'prompts' then
  begin
    ATarget.McpPrompts := ASource.McpPrompts;
  end
  else if AMember = 'statistics' then
  begin
    ATarget.McpStatistics := ASource.McpStatistics;
  end
  else if AMember = 'reportFindingsAfterEdit' then
  begin
    ATarget.McpReportFindingsAfterEdit := ASource.McpReportFindingsAfterEdit;
  end
  else if AMember = 'confirm' then
  begin
    ATarget.McpConfirm := ASource.McpConfirm;
  end
  else if AMember = 'notes' then
  begin
    ATarget.McpNotes := ASource.McpNotes;
  end
  else if AMember = 'promptLanguage' then
  begin
    ATarget.McpPromptLanguage := ASource.McpPromptLanguage;
  end
  else if AMember = 'openProjects' then
  begin
    ATarget.McpOpenProjects := ASource.McpOpenProjects;
  end
  else if AMember = 'customPrompts' then
  begin
    ATarget.McpCustomPrompts := ASource.McpCustomPrompts;
  end;
end;

procedure TakeMcp(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
var
  mMember: string;
begin
  // Gemischtes Objekt (global und Projekt): nur die Glieder, die die Datei nennt, sonst überschriebe etwa
  // mcp.customPrompts aus atlas.json das globale mcp.prompts mit der Vorgabe (#1357).
  for mMember in ObjectMemberKeys(AFileText, 'mcp') do
  begin
    TakeMcpMember(ASource, mMember, ATarget);
  end;
end;

procedure ReadInstructionFiles(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TMcpOptionsText.InstructionFilesMustBeAList].Text, mItems) then
  begin
    ASettings.AssistantsInstructionFiles := mItems;
  end;
end;

procedure ReadInstructionChecks(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TMcpOptionsText.InstructionChecksMustBeAList].Text, mItems) then
  begin
    ASettings.AssistantsInstructionChecks := mItems;
  end;
end;

const
  cInstructionMembers: array[0..1] of TMemberOption = ((Key: 'file'; Read: ReadInstructionFiles),
    (Key: 'checks'; Read: ReadInstructionChecks));

procedure ReadInstructions(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TServerSettings);
begin
  AReader.ReadObject(AValue, 'assistants.instructions', [], cInstructionMembers, ASettings);
end;

/// <summary>Glied AIndex einer geschützten Datei.</summary>
procedure ReadProtectedMember(AReader: TConfigurationReader; ANode: TJsonNode; AIndex: Integer;
  var AEntry: TProtectedPath);
var
  mKey: string;
begin
  mKey := ANode.Keys[AIndex];
  if mKey = 'path' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Path);
  end
  else if mKey = 'reason' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Reason);
  end
  else if mKey = 'use' then
  begin
    AReader.ExpectString(ANode[AIndex], mKey, AEntry.Use);
  end
  else
  begin
    AReader.Report(ANode.KeyStarts[AIndex], ANode.KeyStarts[AIndex] + Length(mKey) + 2,
      cTexts[TMcpOptionsText.UnknownEntryInAProtectedFile].Fmt([mKey]), False);
  end;
end;

function ReadProtectedPath(AReader: TConfigurationReader; ANode: TJsonNode; out AEntry: TProtectedPath): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TProtectedPath);
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.AProtectedFileIsAnObject].Text);
    Exit(False);
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    ReadProtectedMember(AReader, ANode, mIndex, AEntry);
  end;
  AEntry.Path := Trim(AEntry.Path);
  Result := AEntry.Path <> '';
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TMcpOptionsText.ProtectedFileWithoutPath].Text);
  end;
end;

procedure ReadProtected(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TServerSettings);
var
  mIndex: Integer;
  mEntry: TProtectedPath;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TMcpOptionsText.ProtectedMustBeAList].Text);
    Exit;
  end;
  ASettings.AssistantProtected := nil;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if ReadProtectedPath(AReader, AValue[mIndex], mEntry) then
    begin
      ASettings.AssistantProtected := ASettings.AssistantProtected + [mEntry];
    end;
  end;
end;

procedure ReadAssistants(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mIndex: Integer;
begin
  if not AReader.ExpectObject(ANode, 'assistants') then
  begin
    Exit;
  end;
  for mIndex := 0 to ANode.Count - 1 do
  begin
    if ANode.Keys[mIndex] = 'protected' then
    begin
      ReadProtected(AReader, ANode[mIndex], ASettings);
    end
    else if ANode.Keys[mIndex] = 'instructions' then
    begin
      ReadInstructions(AReader, ANode[mIndex], ASettings);
    end
    else
    begin
      AReader.ReportNode(ANode[mIndex], cTexts[TMcpOptionsText.UnknownSettingAssistants].Fmt([ANode.Keys[mIndex]]));
    end;
  end;
end;

procedure TakeAssistants(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  ATarget.AssistantProtected := ASource.AssistantProtected;
  ATarget.AssistantsInstructionFiles := ASource.AssistantsInstructionFiles;
  ATarget.AssistantsInstructionChecks := ASource.AssistantsInstructionChecks;
end;

const
  cSections: array[0..1] of TConfigurationSection = (
    (Section: 'mcp'; Read: ReadMcp; Take: TakeMcp),
    (Section: 'assistants'; Read: ReadAssistants; Take: TakeAssistants)
  );

function McpSections: TArray<TConfigurationSection>;
begin
  Result := SectionList(cSections);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Internals.McpOptions', cTexts);

end.
