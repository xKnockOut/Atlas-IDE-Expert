unit Atlas.Plugin.Problems.Explanation;

// „Regel erklären“ (#909) im Fenster „Atlas-Prüfung“: Katalogtext einer Regel
// aus der Antwort von atlas.server.settingsCatalog ({"rules": [{"id": …,
// "name": …, "description": …, "bad": …, "good": …, "experimental": …}]}).
// Erklären bleibt in Base (#1755): Es braucht nur den Katalog des Servers,
// nicht die Regeltabelle des Moduls Prüfregeln.
// Compilermeldungen (#54) stehen in derselben Antwort unter "messages"
// ({"code": "E2003", "name", "description", "cause", "bad", "good", "docWiki"});
// Find sucht Regeln nach "id" und Meldungen nach "code". MessageCode liefert die
// Nummer einer Compiler- bzw. IDE-Meldung, Key den Schlüssel für Find.
// Erklären an der Stelle (#2618): atlas.server.explainCompilerMessage antwortet je Meldung mit der Erklärung des
// Katalogs, den Fallen (zuerst die mit Merkmal an der Zeile), den Atlas-Regeln, die die Meldung schon beim Tippen
// bringen, und einer sicheren Korrektur. FromLocation macht daraus dasselbe TAtlasRuleExplanation (die Felder
// Traps ... FixEdit kommen dazu), LocationArguments baut die Anfrage, FixPreviewAnswer die Antwort im Format der
// Sammelkorrektur für die Vorschau.

interface

uses
  System.JSON,
  Atlas.Plugin.Lsp.Contract;

type
  /// <summary>Eine Falle zu einer Compilermeldung (#2618), in der Sprache der Anfrage.</summary>
  TAtlasExplainTrap = record
    Id: string;
    Title: string;
    Reason: string;
    Fix: string;
    /// <summary>Atlas-Regel, die die Falle beim Tippen meldet; '' = keine.</summary>
    Rule: string;
    /// <summary>Was an der Zeile passt; '' bei einer weiteren möglichen Ursache.</summary>
    Evidence: string;
    /// <summary>Das Merkmal steht an der Stelle („Wahrscheinlich hier“), sonst „Weitere Ursachen“.</summary>
    Marked: Boolean;
    /// <summary>Die Falle steht im Katalog des Projekts (compiler.trapCatalog).</summary>
    FromProject: Boolean;
  end;

  /// <summary>Katalogtext einer Regel oder Compilermeldung (atlas.server.settingsCatalog).</summary>
  TAtlasRuleExplanation = record
    /// <summary>Regel-ID bzw. Meldungsnummer (E2003).</summary>
    Id: string;
    Name: string;
    Description: string;
    /// <summary>Typische Ursache einer Compilermeldung (#54); '' bei Regeln.</summary>
    Cause: string;
    Bad: string;
    Good: string;
    /// <summary>Link ins DocWiki (#54); '' bei Regeln.</summary>
    DocWiki: string;
    Experimental: Boolean;
    /// <summary>Erklären an der Stelle (#2618): Datei und Zeile (ab 1) der Meldung; '' / 0 ohne Stelle.</summary>
    FileName: string;
    Line: Integer;
    /// <summary>Codezeile an der Stelle ohne Leerraum am Rand; '' ohne.</summary>
    SourceLine: string;
    /// <summary>Nummer, von der die Meldung folgt (Folgefehler); '' = keine.</summary>
    FollowUpOf: string;
    /// <summary>Zeile, in die sich die Stelle seit dem Build verschoben hat; 0 = nicht verschoben.</summary>
    LineNow: Integer;
    /// <summary>Fallen: zuerst die mit Merkmal an der Zeile, dann die weiteren Ursachen.</summary>
    Traps: TArray<TAtlasExplainTrap>;
    /// <summary>Atlas-Regeln, die die Meldung schon beim Tippen bringen (Regel-IDs).</summary>
    Rules: TArray<string>;
    /// <summary>Hinweise zum Fallenkatalog des Projekts (Fehler in der Datei).</summary>
    Notes: TArray<string>;
    /// <summary>Sichere Korrektur: Titel, vereinigter Diff und WorkspaceEdit als JSON-Text; '' ohne Korrektur.</summary>
    FixTitle: string;
    FixDiff: string;
    FixEdit: string;
    /// <summary>Gibt es Fallen mit Merkmal an der Zeile?</summary>
    function HasMarked: Boolean;
    /// <summary>Gibt es eine sichere Korrektur?</summary>
    function HasFix: Boolean;
    /// <summary>Gibt es Angaben zur Stelle (Fallen, Regeln, Korrektur, Folgefehler, verschobene Zeile)?</summary>
    function HasLocation: Boolean;
    /// <summary>Erklärung der Meldung aus der Antwort von atlas.server.explainCompilerMessage (die erste Meldung);
    /// False ohne lesbare Meldung.</summary>
    class function FromLocation(AAnswer: TJSONValue; out AExplanation: TAtlasRuleExplanation): Boolean; static;
    /// <summary>Argumente für atlas.server.explainCompilerMessage als JSON-Text: Meldung des Problems in AFileName
    /// (Zeile und Spalte ab 1), Sprache ("de"/"en") und BDS-Version der IDE (darf leer sein).</summary>
    class function LocationArguments(const AProblem: TAtlasProblem; const AFileName, ALanguage,
      ADelphiVersion: string): string; static;
    /// <summary>Die sichere Korrektur im Format der Antwort von atlas.server.fixFindings, damit die Vorschau der
    /// Sammelkorrektur sie zeigen und anwenden kann; '' ohne Korrektur.</summary>
    function FixPreviewAnswer: string;
    /// <summary>Eintrag von AKey (Regel-ID oder Meldungsnummer, Groß-/Kleinschreibung egal) aus ACatalog (darf nil
    /// sein); False ohne ihn.</summary>
    class function Find(ACatalog: TJSONValue; const AKey: string; out AExplanation: TAtlasRuleExplanation): Boolean;
      static;
    /// <summary>Nummer einer Compiler- bzw. IDE-Meldung (E2003, W1036): Code, wenn er so aussieht, sonst aus dem
    /// Meldungstext; '' bei Regelbefunden und ohne Nummer.</summary>
    class function MessageCode(const AProblem: TAtlasProblem): string; static;
    /// <summary>Schlüssel für Find: Meldungsnummer, sonst die Regel-ID; '' ohne.</summary>
    class function Key(const AProblem: TAtlasProblem): string; static;
    /// <summary>Zeilen eines Beispiels (Bad, Good) für die Anzeige (#145): ohne Leerzeilen am Ende, Tabulatoren als
    /// zwei Leerzeichen; mehr als AMaxLines Zeilen gekürzt auf AMaxLines - 1 und „…“.</summary>
    class function ExampleLines(const ACode: string; AMaxLines: Integer): TArray<string>; static;
  end;

  /// <summary>Katalogtext einer Regel, im Hauptthread; Id = '' ohne Eintrag oder ohne Server (#145).</summary>
  TAtlasRuleExplanationEvent = reference to procedure(const AExplanation: TAtlasRuleExplanation);

implementation

uses
  System.SysUtils,
  System.Generics.Collections;

const
  /// <summary>Vorrang der Falle in der Antwort ist ihre Reihenfolge; hier nur die Felder lesen.</summary>
  cTrapsField = 'pitfalls';

/// <summary>Eintrag mit AField = AKey in der Liste AList von ACatalog; nil ohne.</summary>
function CatalogItem(ACatalog: TJSONValue; const AList, AField, AKey: string): TJSONObject;
var
  mItems, mItem: TJSONValue;
begin
  Result := nil;
  if not (ACatalog is TJSONObject) then
  begin
    Exit;
  end;
  mItems := TJSONObject(ACatalog).GetValue(AList);
  if not (mItems is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(mItems) do
  begin
    if (mItem is TJSONObject) and SameText(TJSONObject(mItem).GetValue<string>(AField, ''), AKey) then
    begin
      Exit(TJSONObject(mItem));
    end;
  end;
end;

const
  /// <summary>Ziffern einer Meldungsnummer (E2003) bzw. ihre ganze Länge.</summary>
  cCodeDigits = 4;
  cCodeLength = cCodeDigits + 1;

/// <summary>Steht ab AStart in AText eine Nummer wie E2003 (Buchstabe E, W, H oder F und vier Ziffern) als
/// eigenes Wort?</summary>
function IsCodeAt(const AText: string; AStart: Integer): Boolean;
var
  mIndex: Integer;
begin
  Result := (AStart + cCodeDigits <= Length(AText)) and CharInSet(UpCase(AText[AStart]), ['E', 'W', 'H', 'F']) and
    ((AStart = 1) or not CharInSet(AText[AStart - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']));
  if not Result then
  begin
    Exit;
  end;
  for mIndex := AStart + 1 to AStart + cCodeDigits do
  begin
    if not CharInSet(AText[mIndex], ['0'..'9']) then
    begin
      Exit(False);
    end;
  end;
  Result := (AStart + cCodeLength > Length(AText)) or
    not CharInSet(AText[AStart + cCodeLength], ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

/// <summary>Erste Nummer in AText; '' ohne.</summary>
function FirstCode(const AText: string): string;
var
  mStart: Integer;
begin
  for mStart := 1 to Length(AText) do
  begin
    if IsCodeAt(AText, mStart) then
    begin
      Exit(UpperCase(Copy(AText, mStart, cCodeLength)));
    end;
  end;
  Result := '';
end;

{ TAtlasRuleExplanation }

class function TAtlasRuleExplanation.Find(ACatalog: TJSONValue; const AKey: string;
  out AExplanation: TAtlasRuleExplanation): Boolean;
var
  mItem: TJSONObject;
begin
  AExplanation := Default(TAtlasRuleExplanation);
  mItem := nil;
  if AKey <> '' then
  begin
    mItem := CatalogItem(ACatalog, 'rules', 'id', AKey);
    if mItem = nil then
    begin
      mItem := CatalogItem(ACatalog, 'messages', 'code', AKey);
    end;
  end;
  Result := mItem <> nil;
  if not Result then
  begin
    Exit;
  end;
  AExplanation.Id := mItem.GetValue<string>('id', mItem.GetValue<string>('code', ''));
  AExplanation.Name := mItem.GetValue<string>('name', '');
  AExplanation.Description := mItem.GetValue<string>('description', '');
  AExplanation.Cause := mItem.GetValue<string>('cause', '');
  AExplanation.Bad := mItem.GetValue<string>('bad', '');
  AExplanation.Good := mItem.GetValue<string>('good', '');
  AExplanation.DocWiki := mItem.GetValue<string>('docWiki', '');
  AExplanation.Experimental := mItem.GetValue<Boolean>('experimental', False);
end;

function TAtlasRuleExplanation.HasMarked: Boolean;
var
  mTrap: TAtlasExplainTrap;
begin
  for mTrap in Traps do
  begin
    if mTrap.Marked then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasRuleExplanation.HasFix: Boolean;
begin
  Result := (FixEdit <> '') and (FixDiff <> '');
end;

function TAtlasRuleExplanation.HasLocation: Boolean;
begin
  Result := (Traps <> nil) or (Rules <> nil) or HasFix or (FollowUpOf <> '') or (LineNow > 0);
end;

/// <summary>Texte der Liste AName in AObject; leer ohne.</summary>
function StringsOf(AObject: TJSONObject; const AName: string): TArray<string>;
var
  mList: TJSONArray;
  mItem: TJSONValue;
begin
  Result := nil;
  if not AObject.TryGetValue<TJSONArray>(AName, mList) then
  begin
    Exit;
  end;
  for mItem in mList do
  begin
    Result := Result + [mItem.Value];
  end;
end;

function TrapOf(AObject: TJSONObject): TAtlasExplainTrap;
begin
  Result := Default(TAtlasExplainTrap);
  Result.Id := AObject.GetValue<string>('id', '');
  Result.Title := AObject.GetValue<string>('title', '');
  Result.Reason := AObject.GetValue<string>('reason', '');
  Result.Fix := AObject.GetValue<string>('fix', '');
  Result.Rule := AObject.GetValue<string>('rule', '');
  Result.Evidence := AObject.GetValue<string>('evidence', '');
  Result.Marked := AObject.GetValue<Boolean>('marked', False);
  Result.FromProject := AObject.GetValue<Boolean>('project', False);
end;

/// <summary>Fallen, Regeln und Korrektur aus dem Eintrag AItem der Antwort.</summary>
procedure ReadLocation(AItem: TJSONObject; var AExplanation: TAtlasRuleExplanation);
var
  mTraps: TJSONArray;
  mTrap: TJSONValue;
  mFix: TJSONObject;
begin
  AExplanation.FileName := AItem.GetValue<string>('file', '');
  AExplanation.Line := AItem.GetValue<Integer>('line', 0);
  AExplanation.SourceLine := AItem.GetValue<string>('sourceLine', '');
  AExplanation.FollowUpOf := AItem.GetValue<string>('followUpOf', '');
  AExplanation.LineNow := AItem.GetValue<Integer>('lineNow', 0);
  AExplanation.Rules := StringsOf(AItem, 'rules');
  if AItem.TryGetValue<TJSONArray>(cTrapsField, mTraps) then
  begin
    for mTrap in mTraps do
    begin
      if mTrap is TJSONObject then
      begin
        AExplanation.Traps := AExplanation.Traps + [TrapOf(TJSONObject(mTrap))];
      end;
    end;
  end;
  if AItem.TryGetValue<TJSONObject>('fix', mFix) and (mFix.GetValue('edit') <> nil) then
  begin
    AExplanation.FixTitle := mFix.GetValue<string>('title', '');
    AExplanation.FixDiff := mFix.GetValue<string>('diff', '');
    AExplanation.FixEdit := mFix.GetValue('edit').ToJSON;
  end;
end;

class function TAtlasRuleExplanation.FromLocation(AAnswer: TJSONValue; out AExplanation: TAtlasRuleExplanation):
  Boolean;
var
  mItems: TJSONArray;
  mItem: TJSONObject;
begin
  AExplanation := Default(TAtlasRuleExplanation);
  Result := (AAnswer is TJSONObject) and TJSONObject(AAnswer).TryGetValue<TJSONArray>('messages', mItems) and
    (mItems.Count > 0) and (mItems.Items[0] is TJSONObject);
  if not Result then
  begin
    Exit;
  end;
  mItem := TJSONObject(mItems.Items[0]);
  AExplanation.Id := mItem.GetValue<string>('code', '');
  AExplanation.Name := mItem.GetValue<string>('name', '');
  AExplanation.Description := mItem.GetValue<string>('description', '');
  AExplanation.Cause := mItem.GetValue<string>('cause', '');
  AExplanation.Bad := mItem.GetValue<string>('bad', '');
  AExplanation.Good := mItem.GetValue<string>('good', '');
  AExplanation.DocWiki := mItem.GetValue<string>('docWiki', '');
  AExplanation.Notes := StringsOf(TJSONObject(AAnswer), 'notes');
  ReadLocation(mItem, AExplanation);
end;

class function TAtlasRuleExplanation.LocationArguments(const AProblem: TAtlasProblem; const AFileName, ALanguage,
  ADelphiVersion: string): string;
var
  mArguments: TJSONArray;
  mOptions, mMessage: TJSONObject;
  mMessages: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mOptions := TJSONObject.Create;
    mArguments.AddElement(mOptions);
    mMessages := TJSONArray.Create;
    mOptions.AddPair('messages', mMessages);
    mMessage := TJSONObject.Create;
    mMessages.AddElement(mMessage);
    mMessage.AddPair('code', MessageCode(AProblem));
    mMessage.AddPair('message', AProblem.Message);
    mMessage.AddPair('file', AFileName);
    mMessage.AddPair('line', TJSONNumber.Create(AProblem.StartLine + 1));
    mMessage.AddPair('column', TJSONNumber.Create(AProblem.StartCharacter + 1));
    mOptions.AddPair('language', ALanguage);
    if ADelphiVersion <> '' then
    begin
      mOptions.AddPair('delphiVersion', ADelphiVersion);
    end;
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

function TAtlasRuleExplanation.FixPreviewAnswer: string;
var
  mAnswer, mFile: TJSONObject;
  mFiles: TJSONArray;
  mEdit: TJSONValue;
begin
  Result := '';
  if not HasFix then
  begin
    Exit;
  end;
  mEdit := TJSONObject.ParseJSONValue(FixEdit);
  if mEdit = nil then
  begin
    Exit;
  end;
  mAnswer := TJSONObject.Create;
  try
    mAnswer.AddPair('summary', FixTitle);
    mFiles := TJSONArray.Create;
    mAnswer.AddPair('files', mFiles);
    mFile := TJSONObject.Create;
    mFiles.AddElement(mFile);
    mFile.AddPair('file', FileName);
    mFile.AddPair('fixes', TJSONNumber.Create(1));
    mFile.AddPair('rejected', TJSONBool.Create(False));
    mFile.AddPair('diff', FixDiff);
    mFile.AddPair('edit', mEdit);
    Result := mAnswer.ToJSON;
  finally
    mAnswer.Free;
  end;
end;

class function TAtlasRuleExplanation.MessageCode(const AProblem: TAtlasProblem): string;
begin
  Result := '';
  if not AProblem.IsCompiler and not AProblem.IsIde then
  begin
    Exit;
  end;
  if (Length(AProblem.Code) = cCodeLength) and IsCodeAt(AProblem.Code, 1) then
  begin
    Exit(UpperCase(AProblem.Code));
  end;
  Result := FirstCode(AProblem.Message);
end;

class function TAtlasRuleExplanation.Key(const AProblem: TAtlasProblem): string;
begin
  Result := MessageCode(AProblem);
  if (Result = '') and not AProblem.IsCompiler and not AProblem.IsIde then
  begin
    Result := AProblem.Code;
  end;
end;

class function TAtlasRuleExplanation.ExampleLines(const ACode: string; AMaxLines: Integer): TArray<string>;
var
  mLines: TArray<string>;
  mCount, mShown, mLine: Integer;
begin
  mLines := ACode.Replace(#13, '').Replace(#9, '  ').Split([#10]);
  mCount := Length(mLines);
  while (mCount > 0) and (Trim(mLines[mCount - 1]) = '') do
  begin
    Dec(mCount);
  end;
  mShown := mCount;
  if (AMaxLines > 0) and (mCount > AMaxLines) then
  begin
    mShown := AMaxLines;
  end;
  SetLength(Result, mShown);
  for mLine := 0 to mShown - 1 do
  begin
    Result[mLine] := mLines[mLine];
  end;
  if mShown < mCount then
  begin
    Result[mShown - 1] := '…';
  end;
end;

end.
