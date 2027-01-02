/// <summary>Liest den Fallenkatalog eines Projekts (#2618, compiler.trapCatalog) als JSON-Datei neben der
/// atlas.json.</summary>
/// <remarks>
/// Fallenkatalog eines Projekts (#2618, compiler.trapCatalog): zusätzliche Delphi-Fallen als JSON-Datei neben der
/// atlas.json. Die eingebauten Fallen stehen in Atlas.Common.Compiler.Pitfalls; dieser Katalog ergänzt sie um das, was
/// ein Team über seinen Compiler, seine Bibliotheken und seine Konventionen gesammelt hat. Format:
///
///   {"traps": [{"id": "fmx-style-missing", "codes": ["E2003"], "names": ["TStyleBook"], "line": ["StyleBook"],
///     "lineAlso": [], "lineNot": [], "rule": "uses-order-hides-type",
///     "title": {"de": "…", "en": "…"}, "reason": {"de": "…", "en": "…"}, "fix": {"de": "…", "en": "…"}}]}
///
/// codes sind die Nummern der Meldungen (E2003, W1000 …), names Namen in Hochkommas der Meldung (ein * am Ende: Anfang
/// des Namens), line Texte, von denen einer in der gemeldeten Zeile stehen muss, lineAlso und lineNot wie in den
/// eingebauten Fallen. Ohne names und line ist die Falle nur eine weitere mögliche Ursache. title, reason und fix sind
/// ein Text für beide Sprachen oder je einer unter de und en. Ein Fehler in der Datei (kein JSON, Eintrag ohne
/// Nummer oder Text) gibt nie eine Ausnahme: Der Eintrag fällt weg, und ein Hinweis in Notes sagt, warum.</remarks>
unit Atlas.Common.Compiler.TrapCatalog;

interface

uses
  System.SysUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Localization.Texts,
  Atlas.Common.Compiler.Pitfalls;

type
  /// <summary>Eine Falle des Projekts.</summary>
  TProjectTrap = record
    /// <summary>Kennung; eindeutig im Katalog.</summary>
    Id: string;
    Pattern: TPitfallPattern;
    /// <summary>Atlas-Regel, die die Falle beim Tippen meldet; '' = keine.</summary>
    Rule: string;
    Title: TAtlasText;
    Reason: TAtlasText;
    Fix: TAtlasText;
  end;

  /// <summary>Gelesener Katalog: die brauchbaren Fallen und die Hinweise zur Datei.</summary>
  TProjectTrapCatalog = record
    Traps: TArray<TProjectTrap>;
    /// <summary>Warum die Datei oder einzelne Einträge nicht gelten, in der Sprache des Servers.</summary>
    Notes: TArray<string>;
    /// <summary>Ergänzt den Katalog um die Fallen und Hinweise von AOther; eine Kennung, die schon da ist, nimmt er
    /// nicht noch einmal auf.</summary>
    procedure Append(const AOther: TProjectTrapCatalog);
  end;

  TProjectTrapCatalogs = class
  public const
    /// <summary>Höchstzahl der Einträge einer Datei; weitere fallen mit einem Hinweis weg.</summary>
    cMaxTraps = 500;
  public
    /// <summary>Katalog aus dem Text einer Datei; ASourceName (Dateiname) steht in den Hinweisen.</summary>
    class function Parse(const AText, ASourceName: string): TProjectTrapCatalog; static;
    /// <summary>Katalog der Datei AFileName über AReadText; eine nicht lesbare Datei gibt einen Hinweis. AFileName ''
    /// gibt einen leeren Katalog ohne Hinweis.</summary>
    class function Load(const AFileName: string; const AReadText: TDocumentReadText): TProjectTrapCatalog; static;
    /// <summary>Datei der Einstellung compiler.trapCatalog (ASetting) relativ zum Ordner der atlas.json
    /// (AConfigFolder) oder absolut; '' ohne Einstellung.</summary>
    class function PathOf(const ASetting, AConfigFolder: string): string; static;
    /// <summary>Load für die Einstellung compiler.trapCatalog: Katalog der Datei PathOf(ASetting, AConfigFolder);
    /// leer ohne Einstellung.</summary>
    class function LoadSetting(const ASetting, AConfigFolder: string; const AReadText: TDocumentReadText):
      TProjectTrapCatalog; static;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray und TJSONObject (H2443)
  System.StrUtils,
  System.IOUtils,
  Atlas.Text.Chars,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  TTrapText = (NotReadable, NotJson, NoTrapsList, TooMany, EntryNotObject, IdMissing, IdInvalid, IdDuplicate,
    CodesMissing, CodeInvalid, TitleMissing, ReasonMissing);

const
  cTexts: array[TTrapText] of TAtlasText = (
    (De: '%s: Die Datei ist nicht lesbar.'; En: '%s: The file cannot be read.'),
    (De: '%s: Kein gültiges JSON.'; En: '%s: Not valid JSON.'),
    (De: '%s: Das Objekt braucht eine Liste "traps".'; En: '%s: The object needs a list "traps".'),
    (De: '%s: Mehr als %d Fallen; der Rest gilt nicht.'; En: '%s: More than %d traps; the rest is ignored.'),
    (De: '%s: Eintrag %d ist kein Objekt.'; En: '%s: Entry %d is not an object.'),
    (De: '%s: Eintrag %d hat keine "id".'; En: '%s: Entry %d has no "id".'),
    (De: '%s: Eintrag %d: "id" darf nur Buchstaben, Ziffern, - und _ enthalten.';
     En: '%s: Entry %d: "id" may only contain letters, digits, - and _.'),
    (De: '%s: Die "id" %s kommt mehrfach vor; der erste Eintrag gilt.';
     En: '%s: The "id" %s occurs more than once; the first entry applies.'),
    (De: '%s: Falle %s hat keine "codes".'; En: '%s: Trap %s has no "codes".'),
    (De: '%s: Falle %s: "%s" ist keine Meldungsnummer wie E2003.';
     En: '%s: Trap %s: "%s" is not a message number like E2003.'),
    (De: '%s: Falle %s hat keinen "title".'; En: '%s: Trap %s has no "title".'),
    (De: '%s: Falle %s hat keinen "reason".'; En: '%s: Trap %s has no "reason".'));

  cCodeDigits = 4;
  cCodeLength = cCodeDigits + 1;

{$SCOPEDENUMS OFF}

{ TProjectTrapCatalog }

procedure TProjectTrapCatalog.Append(const AOther: TProjectTrapCatalog);
var
  mTrap: TProjectTrap;
  mKnown: TArray<string>;
begin
  mKnown := nil;
  for mTrap in Traps do
  begin
    mKnown := mKnown + [LowerCase(mTrap.Id)];
  end;
  for mTrap in AOther.Traps do
  begin
    if IndexStr(LowerCase(mTrap.Id), mKnown) < 0 then
    begin
      Traps := Traps + [mTrap];
    end;
  end;
  Notes := Notes + AOther.Notes;
end;

{ Lesen }

/// <summary>Text aus einer Zeichenkette (beide Sprachen) oder einem Objekt mit de und en; fehlt eine Sprache, gilt die
/// andere. '' in beiden = nicht angegeben.</summary>
function LocalizedTextOf(AObject: TJSONObject; const AName: string): TAtlasText;
var
  mValue: TJSONValue;
begin
  Result := Default(TAtlasText);
  mValue := TJsonRead.Value(AObject, AName);
  if TJsonRead.IsString(mValue) then
  begin
    Result.De := Trim(mValue.Value);
    Result.En := Result.De;
  end
  else if mValue is TJSONObject then
  begin
    Result.De := TJsonRead.TrimmedText(TJSONObject(mValue), 'de');
    Result.En := TJsonRead.TrimmedText(TJSONObject(mValue), 'en');
    if Result.De = '' then
    begin
      Result.De := Result.En;
    end;
    if Result.En = '' then
    begin
      Result.En := Result.De;
    end;
  end;
end;

function Joined(const AItems: TArray<string>): string;
begin
  Result := string.Join('|', AItems);
end;

/// <summary>Ist ACode eine Meldungsnummer wie E2003?</summary>
function IsMessageCode(const ACode: string): Boolean;
var
  mIndex: Integer;
begin
  Result := (Length(ACode) = cCodeLength) and CharInSet(UpCase(ACode[1]), ['E', 'W', 'H', 'F', 'X']);
  for mIndex := 2 to Length(ACode) do
  begin
    Result := Result and CharInSet(ACode[mIndex], ['0'..'9']);
  end;
end;

function IsIdentifier(const AId: string): Boolean;
var
  mChar: Char;
begin
  Result := AId <> '';
  for mChar in AId do
  begin
    Result := Result and (TTextChars.IsAsciiIdentChar(mChar) or (mChar = '-'));
  end;
end;

/// <summary>Nummern von AObject, großgeschrieben; AWrong erhält die erste, die keine Nummer ist ('' = alle in
/// Ordnung).</summary>
function CodesOf(AObject: TJSONObject; out AWrong: string): TArray<string>;
var
  mCode: string;
begin
  Result := nil;
  AWrong := '';
  for mCode in TJsonRead.TrimmedStrings(AObject, 'codes') do
  begin
    if IsMessageCode(UpperCase(mCode)) then
    begin
      Result := Result + [UpperCase(mCode)];
    end
    else if AWrong = '' then
    begin
      AWrong := mCode;
    end;
  end;
end;

procedure Note(var ACatalog: TProjectTrapCatalog; const AText: string);
begin
  ACatalog.Notes := ACatalog.Notes + [AText];
end;

/// <summary>Die Falle aus dem Eintrag AObject (Nummer AIndex ab 1); False mit einem Hinweis, wenn er nicht gilt.
/// </summary>
function TrapOf(AObject: TJSONObject; AIndex: Integer; const ASource: string; var ACatalog: TProjectTrapCatalog;
  out ATrap: TProjectTrap): Boolean;
var
  mCodes: TArray<string>;
  mWrong: string;
begin
  ATrap := Default(TProjectTrap);
  Result := False;
  ATrap.Id := TJsonRead.TrimmedText(AObject, 'id');
  if ATrap.Id = '' then
  begin
    Note(ACatalog, cTexts[TTrapText.IdMissing].Fmt([ASource, AIndex]));
    Exit;
  end;
  if not IsIdentifier(ATrap.Id) then
  begin
    Note(ACatalog, cTexts[TTrapText.IdInvalid].Fmt([ASource, AIndex]));
    Exit;
  end;
  mCodes := CodesOf(AObject, mWrong);
  if mWrong <> '' then
  begin
    Note(ACatalog, cTexts[TTrapText.CodeInvalid].Fmt([ASource, ATrap.Id, mWrong]));
    Exit;
  end;
  if mCodes = nil then
  begin
    Note(ACatalog, cTexts[TTrapText.CodesMissing].Fmt([ASource, ATrap.Id]));
    Exit;
  end;
  ATrap.Title := LocalizedTextOf(AObject, 'title');
  ATrap.Reason := LocalizedTextOf(AObject, 'reason');
  ATrap.Fix := LocalizedTextOf(AObject, 'fix');
  if (ATrap.Title.De = '') or (ATrap.Reason.De = '') then
  begin
    if ATrap.Title.De = '' then
    begin
      Note(ACatalog, cTexts[TTrapText.TitleMissing].Fmt([ASource, ATrap.Id]));
    end
    else
    begin
      Note(ACatalog, cTexts[TTrapText.ReasonMissing].Fmt([ASource, ATrap.Id]));
    end;
    Exit;
  end;
  ATrap.Rule := TJsonRead.TrimmedText(AObject, 'rule');
  ATrap.Pattern.Codes := Joined(mCodes);
  ATrap.Pattern.Names := Joined(TJsonRead.TrimmedStrings(AObject, 'names'));
  ATrap.Pattern.Line := Joined(TJsonRead.TrimmedStrings(AObject, 'line'));
  ATrap.Pattern.LineAlso := Joined(TJsonRead.TrimmedStrings(AObject, 'lineAlso'));
  ATrap.Pattern.LineNot := Joined(TJsonRead.TrimmedStrings(AObject, 'lineNot'));
  Result := True;
end;

{ TProjectTrapCatalogs }

class function TProjectTrapCatalogs.Parse(const AText, ASourceName: string): TProjectTrapCatalog;
var
  mRoot: TJSONValue;
  mList: TJSONArray;
  mItem: TJSONValue;
  mTrap: TProjectTrap;
  mIds: TArray<string>;
  mIndex: Integer;
begin
  Result := Default(TProjectTrapCatalog);
  mRoot := TJsonRead.Parse(AText);
  try
    if not (mRoot is TJSONObject) then
    begin
      Note(Result, cTexts[TTrapText.NotJson].Fmt([ASourceName]));
      Exit;
    end;
    mList := TJsonRead.Items(TJSONObject(mRoot), 'traps');
    if mList = nil then
    begin
      Note(Result, cTexts[TTrapText.NoTrapsList].Fmt([ASourceName]));
      Exit;
    end;
    mIds := nil;
    for mIndex := 0 to mList.Count - 1 do
    begin
      if mIndex >= cMaxTraps then
      begin
        Note(Result, cTexts[TTrapText.TooMany].Fmt([ASourceName, cMaxTraps]));
        Break;
      end;
      mItem := mList.Items[mIndex];
      if not (mItem is TJSONObject) then
      begin
        Note(Result, cTexts[TTrapText.EntryNotObject].Fmt([ASourceName, mIndex + 1]));
      end
      else if TrapOf(TJSONObject(mItem), mIndex + 1, ASourceName, Result, mTrap) then
      begin
        if IndexStr(LowerCase(mTrap.Id), mIds) >= 0 then
        begin
          Note(Result, cTexts[TTrapText.IdDuplicate].Fmt([ASourceName, mTrap.Id]));
        end
        else
        begin
          mIds := mIds + [LowerCase(mTrap.Id)];
          Result.Traps := Result.Traps + [mTrap];
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TProjectTrapCatalogs.Load(const AFileName: string; const AReadText: TDocumentReadText):
  TProjectTrapCatalog;
var
  mText: string;
begin
  Result := Default(TProjectTrapCatalog);
  if AFileName = '' then
  begin
    Exit;
  end;
  if not Assigned(AReadText) or not AReadText(AFileName, mText) then
  begin
    Note(Result, cTexts[TTrapText.NotReadable].Fmt([ExtractFileName(AFileName)]));
    Exit;
  end;
  Result := Parse(mText, ExtractFileName(AFileName));
end;

class function TProjectTrapCatalogs.PathOf(const ASetting, AConfigFolder: string): string;
begin
  Result := Trim(ASetting);
  if (Result = '') or (AConfigFolder = '') or TPath.IsPathRooted(Result) then
  begin
    Exit;
  end;
  Result := TPath.Combine(AConfigFolder, Result);
end;

class function TProjectTrapCatalogs.LoadSetting(const ASetting, AConfigFolder: string;
  const AReadText: TDocumentReadText): TProjectTrapCatalog;
begin
  Result := Load(PathOf(ASetting, AConfigFolder), AReadText);
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Compiler.TrapCatalog', cTexts);

end.
