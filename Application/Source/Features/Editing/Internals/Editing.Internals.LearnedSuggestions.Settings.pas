/// <summary>Einstellungen der gelernten Vorschläge: Abschnitt suggestions von atlas.json.</summary>
/// <remarks>
/// Rolle Internals: Typ, Vorgaben, Leser und Schichtung des Abschnitts. Die Unit meldet ihn bei
/// TConfigurationSections an; die Konfiguration kennt ihn sonst nicht.</remarks>
unit Editing.Internals.LearnedSuggestions.Settings;

interface

uses
  Atlas.Common.Configuration.Contract;

type
  /// <summary>Eigenes Muster für die gelernten Vorschläge ("suggestions.patterns", #1890), etwa eine Hausregel
  /// für das Logging.</summary>
  TSuggestionPattern = record
    /// <summary>Auslöser: "$S.Enter" (Methode an beliebigem Subjekt), "Log.Enter" (genau dieser Aufruf),
    /// "$S := $T.Create" oder "EnterCriticalSection($A)".</summary>
    After: string;
    /// <summary>Folgende Zeilen; je zwei Leerzeichen am Anfang eine Ebene, "$|" für die Schreibmarke, $S und $A für
    /// Subjekt und Argument des Auslösers.</summary>
    Insert: TArray<string>;
  end;

  /// <summary>Gelernte Vorschläge ("suggestions", #1890); die Schalter liegen im Plugin.</summary>
  TSuggestionSettings = record
    /// <summary>Eigene Muster des Projekts (suggestions.patterns).</summary>
    Patterns: TArray<TSuggestionPattern>;
    /// <summary>Vorgabe: keine eigenen Muster.</summary>
    class function Default: TSuggestionSettings; static;
    /// <summary>Gelesene Werte aus ASettings; die Vorgaben, wenn keine Ebene den Abschnitt nennt.</summary>
    class function From(const ASettings: TServerSettings): TSuggestionSettings; static;
    /// <summary>Legt die Werte in ASettings ab; Kopien von ASettings behalten ihre.</summary>
    procedure StoreIn(var ASettings: TServerSettings);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Configuration.JsonTree,
  Atlas.Common.Configuration.Reader,
  Atlas.Common.Configuration.Sections,
  Atlas.Common.Localization.Texts;

const
  /// <summary>Schlüssel des Abschnitts in atlas.json.</summary>
  cSection = 'suggestions';

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TSuggestionSettingsText = (PatternsMustBeAList, PatternMustBeAnObject, AfterMustBeAText, InsertMustBeAList);

const
  cTexts: array[TSuggestionSettingsText] of TAtlasText = (
    (De: '"suggestions.patterns" muss eine Liste sein'; En: '"suggestions.patterns" must be a list'),
    (De: 'Ein Muster in "suggestions.patterns" braucht "after" und mindestens eine Zeile in "insert"';
     En: 'A pattern in "suggestions.patterns" needs "after" and at least one line in "insert"'),
    (De: '"after" muss ein nicht leerer Text sein'; En: '"after" must be a non-empty text'),
    (De: '"insert" muss eine Liste von Zeilen sein'; En: '"insert" must be a list of lines'));

{$SCOPEDENUMS OFF}

const
  cPatternsKey = 'suggestions.patterns';

{ TSuggestionSettings }

class function TSuggestionSettings.Default: TSuggestionSettings;
begin
  Result.Patterns := nil;
end;

class function TSuggestionSettings.From(const ASettings: TServerSettings): TSuggestionSettings;
begin
  Result := TConfigurationPart<TSuggestionSettings>.Get(ASettings, cSection, TSuggestionSettings.Default);
end;

procedure TSuggestionSettings.StoreIn(var ASettings: TServerSettings);
begin
  TConfigurationPart<TSuggestionSettings>.Put(ASettings, cSection, Self);
end;

/// <summary>Liest ein Muster; False (mit Meldung), wenn es nicht taugt.</summary>
function ReadPattern(AReader: TConfigurationReader; ANode: TJsonNode; out APattern: TSuggestionPattern): Boolean;
var
  mIndex: Integer;
  mValue: TJsonNode;
begin
  APattern := Default(TSuggestionPattern);
  if ANode.Kind = TJsonKind.Object_ then
  begin
    for mIndex := 0 to ANode.Count - 1 do
    begin
      mValue := ANode[mIndex];
      if ANode.Keys[mIndex] = 'after' then
      begin
        if (mValue.Kind = TJsonKind.String_) and (Trim(mValue.Value) <> '') then
        begin
          APattern.After := Trim(mValue.Value);
        end
        else
        begin
          AReader.ReportNode(mValue, cTexts[TSuggestionSettingsText.AfterMustBeAText].Text);
        end;
      end
      else if ANode.Keys[mIndex] = 'insert' then
      begin
        AReader.ExpectStrings(mValue, 'insert', cTexts[TSuggestionSettingsText.InsertMustBeAList].Text,
          APattern.Insert);
      end
      else
      begin
        AReader.ReportUnknown(ANode, mIndex, cPatternsKey);
      end;
    end;
  end;
  Result := (APattern.After <> '') and (Length(APattern.Insert) > 0);
  if not Result then
  begin
    AReader.ReportNode(ANode, cTexts[TSuggestionSettingsText.PatternMustBeAnObject].Text);
  end;
end;

/// <summary>Glied "patterns": eigene Muster; ungültige meldet es und lässt sie weg.</summary>
procedure ReadPatterns(AReader: TConfigurationReader; AValue: TJsonNode; const AKey: string;
  var AValues: TSuggestionSettings);
var
  mIndex: Integer;
  mPattern: TSuggestionPattern;
  mPatterns: TArray<TSuggestionPattern>;
begin
  if AValue.Kind <> TJsonKind.Array_ then
  begin
    AReader.ReportNode(AValue, cTexts[TSuggestionSettingsText.PatternsMustBeAList].Text);
    Exit;
  end;
  mPatterns := nil;
  for mIndex := 0 to AValue.Count - 1 do
  begin
    if ReadPattern(AReader, AValue[mIndex], mPattern) then
    begin
      mPatterns := mPatterns + [mPattern];
    end;
  end;
  AValues.Patterns := mPatterns;
end;

/// <summary>Leser des Abschnitts.</summary>
procedure ReadSuggestions(AReader: TConfigurationReader; ANode: TJsonNode; var ASettings: TServerSettings);
var
  mValues: TSuggestionSettings;
begin
  mValues := TSuggestionSettings.From(ASettings);
  TConfigurationPart<TSuggestionSettings>.Read(AReader, ANode, cSection,
    [],
    [], [TConfigurationMember<TSuggestionSettings>.Create('patterns', ReadPatterns)], mValues);
  mValues.StoreIn(ASettings);
end;

/// <summary>Übernahme des Abschnitts bei der Schichtung: Die Datei ersetzt ihn ganz.</summary>
procedure TakeSuggestions(const ASource: TServerSettings; const AFileText: string; var ATarget: TServerSettings);
begin
  TSuggestionSettings.From(ASource).StoreIn(ATarget);
end;

const
  cRegistration: TConfigurationSection = (Section: 'suggestions'; Read: ReadSuggestions; Take: TakeSuggestions);

initialization
  TAtlasTextTables.Add('Editing.Internals.LearnedSuggestions.Settings', cTexts);
  TConfigurationSections.Add(cRegistration);

end.
