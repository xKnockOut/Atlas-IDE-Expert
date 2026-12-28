/// <summary>Leser des Abschnitts assistants von atlas.json: geschützte Dateien und Anweisungsdateien.</summary>
/// <remarks>
/// Abschnitt "assistants": Dateien, die KI-Assistenten nicht ändern dürfen (protected, #2608; nur im Projekt),
/// Anweisungsdateien für KI-Assistenten und ihre Pflichtprüfungen (instructions.file/.checks, #2615).</remarks>
unit Atlas.Common.Configuration.Sections.Assistants;

interface

uses
  Atlas.Common.Configuration.Reader;

/// <summary>Abschnitte dieser Unit.</summary>
function AssistantSections: TArray<TConfigurationSection>;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TAssistantOptionsText = (ProtectedMustBeAList, AProtectedFileIsAnObject, UnknownEntryInAProtectedFile,
    ProtectedFileWithoutPath, UnknownSettingAssistants, InstructionFilesMustBeAList, InstructionChecksMustBeAList);

const
  cTexts: array[TAssistantOptionsText] of TAtlasText = (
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
     En: '"assistants.instructions.checks" must be a list of commands'));

{$SCOPEDENUMS OFF}

procedure ReadInstructionFiles(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TAssistantOptionsText.InstructionFilesMustBeAList].Text, mItems) then
  begin
    ASettings.AssistantsInstructionFiles := mItems;
  end;
end;

procedure ReadInstructionChecks(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var ASettings: TServerSettings);
var
  mItems: TArray<string>;
begin
  if AReader.ExpectStrings(AValue, AKey, cTexts[TAssistantOptionsText.InstructionChecksMustBeAList].Text, mItems) then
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
      cTexts[TAssistantOptionsText.UnknownEntryInAProtectedFile].Fmt([mKey]), False);
  end;
end;

function ReadProtectedPath(AReader: TConfigurationReader; ANode: TJsonNode; out AEntry: TProtectedPath): Boolean;
var
  mIndex: Integer;
begin
  AEntry := Default(TProtectedPath);
  if ANode.Kind <> TJsonKind.Object_ then
  begin
    AReader.ReportNode(ANode, cTexts[TAssistantOptionsText.AProtectedFileIsAnObject].Text);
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
    AReader.ReportNode(ANode, cTexts[TAssistantOptionsText.ProtectedFileWithoutPath].Text);
  end;
end;

procedure ReadProtected(AReader: TConfigurationReader; AValue: TJsonNode; var ASettings: TServerSettings);
var
  mIndex: Integer;
  mEntry: TProtectedPath;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TAssistantOptionsText.ProtectedMustBeAList].Text);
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
      AReader.ReportNode(ANode[mIndex], cTexts[TAssistantOptionsText.UnknownSettingAssistants].Fmt([ANode.Keys[mIndex]]));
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
  cSections: array[0..0] of TConfigurationSection = (
    (Section: 'assistants'; Read: ReadAssistants; Take: TakeAssistants)
  );

function AssistantSections: TArray<TConfigurationSection>;
begin
  Result := SectionList(cSections);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Sections.Assistants', cTexts);

end.
