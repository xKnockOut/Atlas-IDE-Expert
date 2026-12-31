/// <summary>Liest und prüft atlas.json: fehlerhafte Einträge mit Position melden und übergehen, Ebenen aus Editor,
/// global und Projekt zusammensetzen.</summary>
/// <remarks>
/// Fehlerhafte Einträge werden mit Position gemeldet und ignoriert; der Rest gilt trotzdem. Bei einem Syntaxfehler
/// gelten die Vorgaben.
///
/// ParseLayered führt Einstellungen aus dem Editor (z. B. VS-Code-Settings)
/// mit atlas.json zusammen: Jeder Schlüssel, den die Datei setzt, hat
/// Vorrang; Regeln werden je Regel-Id zusammengeführt.</remarks>
unit Atlas.Common.Configuration.Parser;

interface

uses
  System.SysUtils,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Severity.Contract;

type
  TConfigurationParser = class
  public
    /// <summary>Liest AText im Format von atlas.json über die Vorgaben; fehlerhafte Einträge stehen mit Position in
    /// AIssues und behalten ihre Vorgabe, bei einem Syntaxfehler gelten alle Vorgaben. Keine Ausnahme.</summary>
    class function Parse(const AText: string; out AIssues: TArray<TConfigurationIssue>): TServerSettings; static;
    /// <summary>Editor-Einstellungen (JSON, '' = keine) unter atlas.json (Text, '' = keine Datei).
    /// AIssues betreffen nur die Datei.</summary>
    class function ParseLayered(const AEditorText, AFileText: string;
      out AIssues: TArray<TConfigurationIssue>): TServerSettings; static;
    /// <summary>Führt zwei Ebenen im Format von atlas.json zu einem JSON-Text zusammen (#227: globale
    /// Benutzerdatei unter den Editor-Einstellungen). AUpper hat je Schlüssel Vorrang; Objekte (rules,
    /// format …) werden je Schlüssel zusammengeführt, Listen ersetzt (Ausnahmen sbom.components, #3614, und
    /// sbom.licenses.deny/review, #3615, sowie sbom.knownLibraries, #3616: beide verbunden, die obere vorn). Leerer oder ungültiger Text zählt als
    /// nicht da.</summary>
    class function MergeText(const ALower, AUpper: string): string; static;
    /// <summary>Schweregrad aus dem Text ("off", "hint", "info", "information", "warning", "error").</summary>
    class function TryParseSeverity(const AValue: string; out ASeverity: TRuleSeverity): Boolean; static;
    /// <summary>Konfidenz aus dem Text ("low", "medium", "high").</summary>
    class function TryParseConfidence(const AValue: string; out AConfidence: TRuleConfidence): Boolean; static;
  end;

implementation

uses
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.RuleAliases,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Configuration.Sections.General,
  Atlas.Common.Configuration.Sections.Rules,
  Atlas.Common.Configuration.Sections.Assistants,
  Atlas.Common.Configuration.Sections.Workflow,
  Atlas.Common.Configuration.Sections.Analysis,
  Atlas.Common.Configuration.Sections.Project,
  Atlas.Common.Configuration.Sections.TestList,
  Atlas.Common.Configuration.Internals.ScopeData,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TConfigurationParserText = (JSONError, UnknownSetting, ProfileExtendsTheUnknownProfile, TheConfigurationMustBeA,
    UnknownProfileBuiltInOtherwise, UnknownProfile);

const
  cTexts: array[TConfigurationParserText] of TAtlasText = (
    (De: 'JSON-Fehler: '; En: 'JSON error: '),
    (De: 'Unbekannte Einstellung "%s"'; En: 'Unknown setting "%s"'),
    (De: 'Profil "%s" erweitert das unbekannte Profil "%s"'; En: 'Profile "%s" extends the unknown profile "%s"'),
    (De: 'Die Konfiguration muss ein JSON-Objekt sein'; En: 'The configuration must be a JSON object'),
    (De: 'Unbekanntes Profil "%s"; eingebaut: %s, sonst unter "profiles" anlegen';
     En: 'Unknown profile "%s"; built in: %s, otherwise create it under "profiles"'),
    (De: 'Unbekanntes Profil "%s"'; En: 'Unknown profile "%s"'));

{$SCOPEDENUMS OFF}

/// <summary>Alle Abschnitte der obersten Ebene: eigene je Thema in einer Unit, dazu die der Features.</summary>
function AllSections: TArray<TConfigurationSection>;
begin
  Result := GeneralSections + RuleSections + AssistantSections + WorkflowSections + AnalysisSections +
    ProjectSections + TestListSections + TConfigurationSections.All;
end;

/// <summary>Abschnitt zum Schlüssel AKey; False, wenn es keinen gibt.</summary>
function FindSection(const ASections: TArray<TConfigurationSection>; const AKey: string;
  out ASection: TConfigurationSection): Boolean;
var
  mSection: TConfigurationSection;
begin
  for mSection in ASections do
  begin
    if mSection.Section = AKey then
    begin
      ASection := mSection;
      Exit(True);
    end;
  end;
  ASection := Default(TConfigurationSection);
  Result := False;
end;

/// <summary>Gibt es den Schlüssel AKey der obersten Ebene laut Schema? Der Abschnitt eines Features, das dieses
/// Programm nicht enthält, ist kein Tippfehler.</summary>
function IsSchemaKey(const AKey: string): Boolean;

  function Names(const APaths: array of string): Boolean;
  var
    mPath: string;
  begin
    for mPath in APaths do
    begin
      if (mPath = AKey) or mPath.StartsWith(AKey + '.') then
      begin
        Exit(True);
      end;
    end;
    Result := False;
  end;

begin
  Result := Names(cGlobalSettingPaths) or Names(cProjectSettingPaths);
end;

/// <summary>Wurzel oder nil nach gemeldetem Syntaxfehler.</summary>
function ParseRoot(AReader: TConfigurationReader): TJsonNode;
begin
  try
    Result := TJsonTree.Parse(AReader.Text);
  except
    on E: EJsonTreeError do
    begin
      AReader.Report(E.Offset, E.Offset + 1, cTexts[TConfigurationParserText.JSONError].Text + E.Message, True);
      Result := nil;
    end;
  end;
end;

/// <summary>Liest alle Schlüssel der Wurzel über ihre Abschnitte; unbekannte werden als Warnung gemeldet.</summary>
procedure ReadSections(AReader: TConfigurationReader; ARoot: TJsonNode; var ASettings: TServerSettings);
var
  mSections: TArray<TConfigurationSection>;
  mSection: TConfigurationSection;
  mIndex: Integer;
  mKey: string;
begin
  mSections := AllSections;
  for mIndex := 0 to ARoot.Count - 1 do
  begin
    mKey := ARoot.Keys[mIndex];
    if FindSection(mSections, mKey, mSection) then
    begin
      if Assigned(mSection.Read) then
      begin
        mSection.Read(AReader, ARoot[mIndex], ASettings);
      end;
    end
    else if not IsSchemaKey(mKey) then
    begin
      AReader.Report(ARoot.KeyStarts[mIndex], ARoot.KeyStarts[mIndex] + Length(mKey) + 2,
        cTexts[TConfigurationParserText.UnknownSetting].Fmt([mKey]), False);
    end;
  end;
end;

/// <summary>Profilnamen erst prüfen, wenn auch "profiles" gelesen ist.</summary>
procedure CheckProfiles(AReader: TConfigurationReader; ARoot: TJsonNode; var ASettings: TServerSettings);
var
  mName: string;
  mProfile: TRuleProfile;
  mTestNode: TJsonNode;
begin
  for mName in TArray<string>.Create(ASettings.Profile, ASettings.CliProfile) do
  begin
    if (AReader.ProfileNode <> nil) and not ASettings.IsKnownProfile(mName) then
    begin
      AReader.ReportNode(AReader.ProfileNode, cTexts[TConfigurationParserText.UnknownProfileBuiltInOtherwise].Fmt([
        mName, string.Join(', ', cBuiltinProfileNames)]));
    end;
  end;
  mTestNode := AReader.TestProfileNode;
  if (mTestNode <> nil) and ASettings.IsKnownProfile(mTestNode.Value) then
  begin
    ASettings.TestProfile := mTestNode.Value;
  end
  else if mTestNode <> nil then
  begin
    AReader.ReportNode(mTestNode, cTexts[TConfigurationParserText.UnknownProfile].Fmt([mTestNode.Value]));
  end;
  for mProfile in ASettings.Profiles do
  begin
    if not ASettings.IsKnownProfile(mProfile.Extends) then
    begin
      AReader.ReportNode(ARoot, cTexts[TConfigurationParserText.ProfileExtendsTheUnknownProfile].Fmt([mProfile.Name,
        mProfile.Extends]));
    end;
  end;
end;

/// <summary>Liest AText in ASettings; Meldungen sammelt AReader.</summary>
procedure ReadConfiguration(AReader: TConfigurationReader; var ASettings: TServerSettings);
var
  mRoot: TJsonNode;
begin
  mRoot := ParseRoot(AReader);
  if mRoot = nil then
  begin
    Exit;
  end;
  try
    if mRoot.Kind <> TJsonKind.Object_ then
    begin
      AReader.ReportNode(mRoot, cTexts[TConfigurationParserText.TheConfigurationMustBeA].Text);
      Exit;
    end;
    ReadSections(AReader, mRoot, ASettings);
    CheckProfiles(AReader, mRoot, ASettings);
  finally
    mRoot.Free;
  end;
end;

{ TConfigurationParser }

class function TConfigurationParser.Parse(const AText: string;
  out AIssues: TArray<TConfigurationIssue>): TServerSettings;
var
  mReader: TConfigurationReader;
begin
  Result := TServerSettings.Default;
  mReader := TConfigurationReader.Create(AText);
  try
    ReadConfiguration(mReader, Result);
    AIssues := mReader.Issues;
  finally
    mReader.Free;
  end;
end;

class function TConfigurationParser.TryParseSeverity(const AValue: string; out ASeverity: TRuleSeverity): Boolean;
begin
  Result := TryParseRuleSeverity(AValue, ASeverity);
end;

// Schlüssel der obersten Ebene; leer bei Syntaxfehler.
function RootKeys(const AText: string): TArray<string>;
var
  mRoot: TJsonNode;
  mIndex: Integer;
begin
  Result := nil;
  try
    mRoot := TJsonTree.Parse(AText);
  except
    on EJsonTreeError do
      Exit;
  end;
  try
    if mRoot.Kind = TJsonKind.Object_ then
    begin
      for mIndex := 0 to mRoot.Count - 1 do
      begin
        Result := Result + [mRoot.Keys[mIndex]];
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function NodeText(const AText: string; ANode: TJsonNode): string;
begin
  Result := Copy(AText, ANode.Start + 1, ANode.Stop - ANode.Start);
end;

const
  cRulesPath = 'rules.';
  cProfilesPath = 'profiles.';

/// <summary>Sind die Schlüssel unter APath (mit Punkt am Ende) Regelkennungen? Das gilt für "rules" an der Wurzel und
/// in einem Profil.</summary>
function HoldsRules(const APath: string): Boolean;
begin
  Result := (APath = cRulesPath) or (APath.StartsWith(cProfilesPath) and APath.EndsWith('.' + cRulesPath));
end;

/// <summary>Meinen die Schlüssel A und B unter APath dasselbe? Regelkennungen gelten ohne Groß- und Kleinschreibung
/// und auch unter ihrem früheren Namen.</summary>
function SameKey(const APath, A, B: string): Boolean;
begin
  Result := (A = B) or (HoldsRules(APath) and SameText(TRuleIdAliases.Current(A), TRuleIdAliases.Current(B)));
end;

/// <summary>Letzter Index des Schlüssels AKey in ANode, dessen Glieder unter APath stehen; -1, wenn es ihn nicht
/// gibt.</summary>
function LastKeyIndex(ANode: TJsonNode; const AKey, APath: string): Integer;
begin
  Result := ANode.Count - 1;
  while (Result >= 0) and not SameKey(APath, ANode.Keys[Result], AKey) do
  begin
    Dec(Result);
  end;
end;

/// <summary>Schlüssel der unteren Ebene, die die obere nicht setzt, mit ihrem Text.</summary>
function LowerOnlyParts(const ALowerText: string; ALower, AUpper: TJsonNode; const APath: string): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := 0 to ALower.Count - 1 do
  begin
    if LastKeyIndex(AUpper, ALower.Keys[mIndex], APath) < 0 then
    begin
      Result := Result + [TJsonText.Quote(ALower.Keys[mIndex]) + ': ' + NodeText(ALowerText, ALower[mIndex])];
    end;
  end;
end;

const
  /// <summary>Listen, die beim Zusammensetzen der Ebenen verbunden statt ersetzt werden (Pfad ab der Wurzel, mit
  /// Punkten); die Einträge der oberen Ebene stehen vorn. sbom.components (#3614): Angaben zu einer Bibliothek im
  /// Projekt sollen die globalen nicht verdrängen; bei gleicher Maske gewinnt der erste Eintrag. sbom.licenses
  /// (#3615): Was global verboten ist, darf ein Projekt nicht wieder erlauben.</summary>
  cJoinedLists: array[0..3] of string = ('sbom.components', 'sbom.licenses.deny', 'sbom.licenses.review',
    'sbom.knownLibraries');

function IsJoinedList(const APath: string): Boolean;
var
  mName: string;
begin
  for mName in cJoinedLists do
  begin
    if mName = APath then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

/// <summary>Beide Listen hintereinander, die obere zuerst.</summary>
function JoinLists(const ALowerText: string; ALower: TJsonNode; const AUpperText: string; AUpper: TJsonNode): string;
var
  mIndex: Integer;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mIndex := 0 to AUpper.Count - 1 do
  begin
    mParts := mParts + [NodeText(AUpperText, AUpper[mIndex])];
  end;
  for mIndex := 0 to ALower.Count - 1 do
  begin
    mParts := mParts + [NodeText(ALowerText, ALower[mIndex])];
  end;
  Result := '[' + string.Join(', ', mParts) + ']';
end;

function MergeObjects(const ALowerText: string; ALower: TJsonNode; const AUpperText: string; AUpper: TJsonNode;
  const APath: string): string; forward;

/// <summary>Wert des Schlüssels AIndex der oberen Ebene, mit dem der unteren (AOther) verbunden: Objekte je
/// Schlüssel zusammengeführt, die Listen aus cJoinedLists verbunden, sonst der obere.</summary>
function MergedValue(const ALowerText: string; ALower: TJsonNode; const AUpperText: string; AUpper: TJsonNode;
  AIndex, AOther: Integer; const APath: string): string;
var
  mPath: string;
begin
  mPath := APath + AUpper.Keys[AIndex];
  if (AOther >= 0) and (ALower[AOther].Kind = TJsonKind.Object_) and (AUpper[AIndex].Kind = TJsonKind.Object_) then
  begin
    Result := MergeObjects(ALowerText, ALower[AOther], AUpperText, AUpper[AIndex], mPath + '.');
  end
  else if (AOther >= 0) and (ALower[AOther].Kind = TJsonKind.Array_) and (AUpper[AIndex].Kind = TJsonKind.Array_)
    and IsJoinedList(mPath) then
  begin
    Result := JoinLists(ALowerText, ALower[AOther], AUpperText, AUpper[AIndex]);
  end
  else
  begin
    Result := NodeText(AUpperText, AUpper[AIndex]);
  end;
end;

function MergeObjects(const ALowerText: string; ALower: TJsonNode; const AUpperText: string;
  AUpper: TJsonNode; const APath: string): string;
var
  mIndex: Integer;
  mParts: TArray<string>;
begin
  mParts := LowerOnlyParts(ALowerText, ALower, AUpper, APath);
  for mIndex := 0 to AUpper.Count - 1 do
  begin
    mParts := mParts + [TJsonText.Quote(AUpper.Keys[mIndex]) + ': ' +
      MergedValue(ALowerText, ALower, AUpperText, AUpper, mIndex, LastKeyIndex(ALower, AUpper.Keys[mIndex], APath),
      APath)];
  end;
  Result := '{' + string.Join(', ', mParts) + '}';
end;

function ParseObject(const AText: string): TJsonNode;
begin
  Result := nil;
  if Trim(AText) = '' then
  begin
    Exit;
  end;
  try
    Result := TJsonTree.Parse(AText);
  except
    on EJsonTreeError do
      Exit(nil);
  end;
  if Result.Kind <> TJsonKind.Object_ then
  begin
    FreeAndNil(Result);
  end;
end;

class function TConfigurationParser.ParseLayered(const AEditorText, AFileText: string;
  out AIssues: TArray<TConfigurationIssue>): TServerSettings;
var
  mFileSettings: TServerSettings;
  mIgnored: TArray<TConfigurationIssue>;
  mSections: TArray<TConfigurationSection>;
  mSection: TConfigurationSection;
  mKey: string;
begin
  AIssues := nil;
  mFileSettings := TServerSettings.Default;
  if AFileText <> '' then
  begin
    mFileSettings := Parse(AFileText, AIssues);
  end;
  if Trim(AEditorText) = '' then
  begin
    Exit(mFileSettings);
  end;
  // Unbekannte Schlüssel wie serverPath gehören dem Editor; ihre Meldungen entfallen.
  Result := Parse(AEditorText, mIgnored);
  mSections := AllSections;
  // Jeder Abschnitt, den die Datei setzt, hat Vorrang; wie, weiß der Abschnitt (rules je Regel-Id).
  for mKey in RootKeys(AFileText) do
  begin
    if FindSection(mSections, mKey, mSection) and Assigned(mSection.Take) then
    begin
      mSection.Take(mFileSettings, AFileText, Result);
    end;
  end;
end;

class function TConfigurationParser.MergeText(const ALower, AUpper: string): string;
var
  mLower, mUpper: TJsonNode;
begin
  mLower := ParseObject(ALower);
  mUpper := ParseObject(AUpper);
  try
    if mLower = nil then
    begin
      if mUpper = nil then
      begin
        Exit('');
      end;
      Exit(AUpper);
    end;
    if mUpper = nil then
    begin
      Exit(ALower);
    end;
    Result := MergeObjects(ALower, mLower, AUpper, mUpper, '');
  finally
    mLower.Free;
    mUpper.Free;
  end;
end;

class function TConfigurationParser.TryParseConfidence(const AValue: string;
  out AConfidence: TRuleConfidence): Boolean;
begin
  Result := TryParseRuleConfidence(AValue, AConfidence);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Configuration.Parser', cTexts);

end.
