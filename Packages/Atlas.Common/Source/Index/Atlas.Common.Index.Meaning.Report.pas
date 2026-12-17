/// <summary>Gibt die Treffer der Suche nach Bedeutung (#2294) als Text für das Sprachmodell oder als JSON
/// aus.</summary>
/// <remarks>
/// Ausgabe der Suche nach Bedeutung (#2294) für search_meaning: Text für das Sprachmodell oder JSON.
///
/// Text: Kopfzeile (Frage, Treffer, Dokumente, Units), Wörter mit Synonymen, dann je Treffer Rang, Name, Art,
/// Datei:Zeile (relativ zum Projekt) und Grund („Name: nachlass ≈ rabatt; Kommentar: preis“).
/// JSON: {"query", "documents", "units", "words": [{"word", "variants": [...]}], "hits": [{"name", "kind",
/// "unit", "file", "line", "score", "reasons": [{"word", "term", "synonym", "fields": [...]}]}]}; line ab 1.</remarks>
unit Atlas.Common.Index.Meaning.Report;

interface

uses
  Atlas.Common.Index.Meaning,
  Atlas.Common.Index.Meaning.Service;

type
  TMeaningReport = class
  public
    /// <summary>Ergebnis als Text für das Sprachmodell: Kopfzeile, Wörter mit Synonymen und je Treffer Rang, Name, Art,
    /// Datei:Zeile (relativ zu ARoot) und Grund.</summary>
    class function Text(const AResult: TMeaningResult; const ARoot: string): string; static;
    /// <summary>Ergebnis als JSON-Text mit query, documents, units, words und hits (Pfade relativ zu ARoot, line ab
    /// 1).</summary>
    class function Json(const AResult: TMeaningResult; const ARoot: string): string; static;
    /// <summary>Grund eines Treffers in einer Zeile; Synonyme als Wörter aus AWords (Shown) statt als Stämme.
    /// </summary>
    class function Reason(const AHit: TMeaningHit; const AWords: TArray<TMeaningQueryWord>): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Names,
  Atlas.Common.Localization.Texts;

type
{$SCOPEDENUMS ON}
  TMeaningText = (Header, NoWords, NoHits, WordsLine, Routine, TypeKind, FieldName, FieldDoc, FieldComment,
    FieldText, FieldContext);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TMeaningText] of TAtlasText = (
    (De: 'Suche nach Bedeutung „%s“ · %d Treffer · %d Dokumente in %d Units · ohne KI';
    En: 'Search by meaning "%s" · %d matches · %d documents in %d units · without AI'),
    (De: 'Die Frage enthält keine Wörter mit Inhalt.'; En: 'The question contains no words with content.'),
    (De: 'Keine Treffer. Andere Wörter versuchen oder Synonyme in navigation.meaningSynonyms eintragen.';
    En: 'No matches. Try other words or add synonyms in navigation.meaningSynonyms.'),
    (De: 'Wörter: %s'; En: 'Words: %s'),
    (De: 'Routine'; En: 'routine'),
    (De: 'Typ'; En: 'type'),
    (De: 'Name'; En: 'name'),
    (De: 'Doku'; En: 'doc'),
    (De: 'Kommentar'; En: 'comment'),
    (De: 'Text'; En: 'string'),
    (De: 'Zusammenhang'; En: 'context'));

  cFieldNames: array[TMeaningField] of string = ('name', 'doc', 'comment', 'text', 'context');

function FieldLabel(AField: TMeaningField): string;
begin
  case AField of
    TMeaningField.Name:
      Result := cTexts[TMeaningText.FieldName].Text;
    TMeaningField.Doc:
      Result := cTexts[TMeaningText.FieldDoc].Text;
    TMeaningField.Comment:
      Result := cTexts[TMeaningText.FieldComment].Text;
    TMeaningField.Text:
      Result := cTexts[TMeaningText.FieldText].Text;
  else
    Result := cTexts[TMeaningText.FieldContext].Text;
  end;
end;

function KindLabel(AKind: TMeaningKind): string;
begin
  if AKind = TMeaningKind.Routine then
  begin
    Result := cTexts[TMeaningText.Routine].Text;
  end
  else
  begin
    Result := cTexts[TMeaningText.TypeKind].Text;
  end;
end;

/// <summary>Erstes Feld (in der Reihenfolge Name, Doku, Kommentar, Text, Zusammenhang) von AFields.</summary>
function FirstField(AFields: TMeaningFields): TMeaningField;
var
  mField: TMeaningField;
begin
  for mField := Low(TMeaningField) to High(TMeaningField) do
  begin
    if mField in AFields then
    begin
      Exit(mField);
    end;
  end;
  Result := TMeaningField.Context;
end;

/// <summary>Varianten von AWord zum Anzeigen: Shown, wenn gleich lang, sonst die Terme.</summary>
function ShownOf(const AWord: TMeaningQueryWord): TArray<string>;
begin
  Result := AWord.Variants;
  if Length(AWord.Shown) = Length(AWord.Variants) then
  begin
    Result := AWord.Shown;
  end;
end;

/// <summary>Anzeigeform des Terms ATerm, den das Wort AWord getroffen hat; ATerm, wenn unbekannt.</summary>
function ShownTerm(const AWords: TArray<TMeaningQueryWord>; const AWord, ATerm: string): string;
var
  mEntry: TMeaningQueryWord;
  mShown: TArray<string>;
  mIndex: Integer;
begin
  for mEntry in AWords do
  begin
    if mEntry.Word <> AWord then
    begin
      Continue;
    end;
    mShown := ShownOf(mEntry);
    for mIndex := 0 to High(mEntry.Variants) do
    begin
      if mEntry.Variants[mIndex] = ATerm then
      begin
        Exit(mShown[mIndex]);
      end;
    end;
  end;
  Result := ATerm;
end;

function WordsLine(const AWords: TArray<TMeaningQueryWord>): string;
var
  mWord: TMeaningQueryWord;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mWord in AWords do
  begin
    mPart := mWord.Word;
    if Length(mWord.Variants) > 1 then
    begin
      mPart := mPart + ' (≈ ' + string.Join(', ', Copy(ShownOf(mWord), 1, MaxInt)) + ')';
    end;
    mParts := mParts + [mPart];
  end;
  Result := cTexts[TMeaningText.WordsLine].Fmt([string.Join(', ', mParts)]);
end;

class function TMeaningReport.Reason(const AHit: TMeaningHit; const AWords: TArray<TMeaningQueryWord>): string;
var
  mMatch: TMeaningMatch;
  mParts: TArray<string>;
  mPart: string;
begin
  mParts := nil;
  for mMatch in AHit.Matches do
  begin
    mPart := FieldLabel(FirstField(mMatch.Fields)) + ': ';
    if mMatch.Synonym then
    begin
      mPart := mPart + ShownTerm(AWords, mMatch.Word, mMatch.Term) + ' ≈ ' + mMatch.Word;
    end
    else
    begin
      mPart := mPart + mMatch.Word;
    end;
    mParts := mParts + [mPart];
  end;
  Result := string.Join('; ', mParts);
end;

function FileOf(const ARoot, AFileName: string): string;
begin
  Result := AFileName;
  if ARoot <> '' then
  begin
    Result := TTextNames.RelativeTo(ARoot, AFileName);
  end;
end;

class function TMeaningReport.Text(const AResult: TMeaningResult; const ARoot: string): string;
var
  mLines: TStringList;
  mIndex: Integer;
  mHit: TMeaningHit;
begin
  if Length(AResult.Words) = 0 then
  begin
    Exit(cTexts[TMeaningText.NoWords].Text);
  end;
  mLines := TStringList.Create;
  try
    mLines.Add(cTexts[TMeaningText.Header].Fmt([AResult.Query, Length(AResult.Hits), AResult.Documents,
      AResult.Units]));
    mLines.Add(WordsLine(AResult.Words));
    mLines.Add('');
    if Length(AResult.Hits) = 0 then
    begin
      mLines.Add(cTexts[TMeaningText.NoHits].Text);
    end;
    for mIndex := 0 to High(AResult.Hits) do
    begin
      mHit := AResult.Hits[mIndex];
      mLines.Add(Format('%d. %s (%s) – %s:%d – %s', [mIndex + 1, mHit.Document.Name, KindLabel(mHit.Document.Kind),
        FileOf(ARoot, mHit.Document.FileName), mHit.Document.Line + 1, Reason(mHit, AResult.Words)]));
    end;
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

function FieldsJson(AFields: TMeaningFields): TJSONArray;
var
  mField: TMeaningField;
begin
  Result := TJSONArray.Create;
  for mField := Low(TMeaningField) to High(TMeaningField) do
  begin
    if mField in AFields then
    begin
      Result.Add(cFieldNames[mField]);
    end;
  end;
end;

function HitJson(const AHit: TMeaningHit; const ARoot: string): TJSONObject;
var
  mReasons: TJSONArray;
  mReason: TJSONObject;
  mMatch: TMeaningMatch;
begin
  Result := TJSONObject.Create;
  Result.AddPair('name', AHit.Document.Name);
  if AHit.Document.Kind = TMeaningKind.Routine then
  begin
    Result.AddPair('kind', 'routine');
  end
  else
  begin
    Result.AddPair('kind', 'type');
  end;
  Result.AddPair('unit', AHit.Document.UnitName);
  Result.AddPair('file', FileOf(ARoot, AHit.Document.FileName));
  Result.AddPair('line', TJSONNumber.Create(AHit.Document.Line + 1));
  Result.AddPair('score', TJSONNumber.Create(Round(AHit.Score * 1000) / 1000));
  mReasons := TJSONArray.Create;
  Result.AddPair('reasons', mReasons);
  for mMatch in AHit.Matches do
  begin
    mReason := TJSONObject.Create;
    mReasons.AddElement(mReason);
    mReason.AddPair('word', mMatch.Word);
    mReason.AddPair('term', mMatch.Term);
    mReason.AddPair('synonym', TJSONBool.Create(mMatch.Synonym));
    mReason.AddPair('fields', FieldsJson(mMatch.Fields));
  end;
end;

class function TMeaningReport.Json(const AResult: TMeaningResult; const ARoot: string): string;
var
  mRoot, mWord: TJSONObject;
  mWords, mHits: TJSONArray;
  mEntry: TMeaningQueryWord;
  mHit: TMeaningHit;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('query', AResult.Query);
    mRoot.AddPair('documents', TJSONNumber.Create(AResult.Documents));
    mRoot.AddPair('units', TJSONNumber.Create(AResult.Units));
    mWords := TJSONArray.Create;
    mRoot.AddPair('words', mWords);
    for mEntry in AResult.Words do
    begin
      mWord := TJSONObject.Create;
      mWords.AddElement(mWord);
      mWord.AddPair('word', mEntry.Word);
      mWord.AddPair('variants', TJsonBuild.Strings(mEntry.Variants));
    end;
    mHits := TJSONArray.Create;
    mRoot.AddPair('hits', mHits);
    for mHit in AResult.Hits do
    begin
      mHits.AddElement(HitJson(mHit, ARoot));
    end;
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Index.Meaning.Report', cTexts);

end.
