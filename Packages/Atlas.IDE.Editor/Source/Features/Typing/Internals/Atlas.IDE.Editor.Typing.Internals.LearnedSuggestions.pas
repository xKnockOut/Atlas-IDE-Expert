/// <summary>Gelernte Vorschläge (#1890) ohne VCL und Open Tools API: Argumente für den Server, seine Antworten und die
/// Texte zum Vorschlag.</summary>
/// <remarks>
/// - Der Server liefert die Zeilen für die leere Zeile nach dem Auslöser samt Einrückung und die Stelle der
///   Schreibmarke danach (Lsp.LearnedSuggestions).
/// - Der Hinweis „gelernt aus N Stellen“ nennt bis zu drei Belege.</remarks>
unit Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Editor.Typing.Contract.Learned;

type
  /// <summary>Vorschlag für die leere Zeile Line (0-basiert).</summary>
  TAtlasLearnedSuggestion = record
    Pattern: TAtlasLearnedPattern;
    Line: Integer;
    /// <summary>Zeilen, die die leere Zeile ersetzen, mit Einrückung.</summary>
    Lines: TArray<string>;
    CursorLine: Integer;
    CursorCharacter: Integer;
  end;

  /// <summary>Anfrage an suggestNext.</summary>
  TAtlasLearnedRequest = record
    Uri: string;
    /// <summary>Die neue, leere Zeile (0-basiert).</summary>
    Line: Integer;
    TabSize: Integer;
    InsertSpaces: Boolean;
    MinCount: Integer;
    MinShare: Integer;
    Adjust: TArray<TAtlasLearnedAdjust>;
  end;

  /// <summary>Argumente, Antworten und Texte der gelernten Vorschläge.</summary>
  TAtlasLearnedSuggestions = class
  public const
    cSuggestCommand = 'atlas.server.suggestNext';
    /// <summary>Beim Tippen: lieber kein Vorschlag als ein später.</summary>
    cTimeoutMs = 1500;
    /// <summary>Belege im Hinweis.</summary>
    cHintEvidence = 3;
  public
    /// <summary>Argumente für suggestNext als JSON-Text.</summary>
    class function SuggestArguments(const ARequest: TAtlasLearnedRequest): string; static;
    /// <summary>Argumente für learnedPatterns als JSON-Text.</summary>
    class function ListArguments(const AUri: string): string; static;
    /// <summary>Antwort von suggestNext für die Zeile ALine; False bei null oder ungültiger Antwort.</summary>
    class function ReadSuggestion(const AValue: TJSONValue; ALine: Integer;
      out ASuggestion: TAtlasLearnedSuggestion): Boolean; static;
    /// <summary>Antwort von learnedPatterns; ungültige Einträge fallen weg.</summary>
    class function ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>; static;
    /// <summary>Feld im Statusfeld: „gelernt aus N Stellen“ bzw. „aus atlas.json“.</summary>
    class function StatusText(const APattern: TAtlasLearnedPattern): string; static;
    /// <summary>Hinweis mit Anteil und bis zu drei Belegen (Datei:Zeile, 1-basiert).</summary>
    class function HintText(const APattern: TAtlasLearnedPattern): string; static;
    /// <summary>Beleg als „Datei.pas:12“ (Zeile 1-basiert).</summary>
    class function EvidenceText(const AEvidence: TAtlasLearnedEvidence): string; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  System.Math,
  Atlas.Plugin.Lsp.Uris,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  TLearnedText = (StatusLearned, StatusTeam, HintShare, HintTeam, HintKeys);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TLearnedText] of TAtlasUiText = (
    (De: 'gelernt aus %d Stellen'; En: 'learned from %d places'),
    (De: 'Vorschlag aus atlas.json'; En: 'Suggestion from atlas.json'),
    (De: 'Folgt im Projekt an %d von %d Stellen (%d %%) auf „%s“.';
     En: 'At %d of %d places in the project (%d %%) this follows "%s".'),
    (De: 'Hausregel aus suggestions.patterns in atlas.json.';
     En: 'House rule from suggestions.patterns in atlas.json.'),
    (De: 'Tab übernimmt, Strg+→ wortweise, Esc verwirft. Klick: zu einem Beleg springen.';
     En: 'Tab accepts, Ctrl+→ word by word, Esc discards. Click: jump to an example.'));

{ TAtlasLearnedSuggestions }

class function TAtlasLearnedSuggestions.SuggestArguments(const ARequest: TAtlasLearnedRequest): string;
var
  mValues: TJSONArray;
  mEditor, mOptions, mAdjust: TJSONObject;
  mItem: TAtlasLearnedAdjust;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(ARequest.Uri);
    mValues.Add(ARequest.Line);
    mEditor := TJSONObject.Create;
    mEditor.AddPair('tabSize', TJSONNumber.Create(ARequest.TabSize));
    mEditor.AddPair('insertSpaces', TJSONBool.Create(ARequest.InsertSpaces));
    mValues.AddElement(mEditor);
    mOptions := TJSONObject.Create;
    mOptions.AddPair('minCount', TJSONNumber.Create(ARequest.MinCount));
    mOptions.AddPair('minShare', TJSONNumber.Create(ARequest.MinShare));
    mAdjust := TJSONObject.Create;
    for mItem in ARequest.Adjust do
    begin
      mAdjust.AddPair(mItem.Id, TJSONNumber.Create(mItem.By));
    end;
    mOptions.AddPair('adjust', mAdjust);
    mValues.AddElement(mOptions);
    Result := mValues.ToJSON([]);
  finally
    mValues.Free;
  end;
end;

class function TAtlasLearnedSuggestions.ListArguments(const AUri: string): string;
var
  mValues: TJSONArray;
begin
  mValues := TJSONArray.Create;
  try
    mValues.Add(AUri);
    Result := mValues.ToJSON([]);
  finally
    mValues.Free;
  end;
end;

/// <summary>Gemeinsame Felder eines Musters; False ohne Kennung.</summary>
function ReadPattern(const AObject: TJSONObject; out APattern: TAtlasLearnedPattern): Boolean;
var
  mEvidence: TJSONArray;
  mItem: TJSONValue;
  mUri: string;
  mFound: TAtlasLearnedEvidence;
begin
  APattern := Default(TAtlasLearnedPattern);
  Result := AObject.TryGetValue<string>('id', APattern.Id) and (APattern.Id <> '');
  if not Result then
  begin
    Exit;
  end;
  AObject.TryGetValue<string>('trigger', APattern.Trigger);
  AObject.TryGetValue<string>('text', APattern.Text);
  AObject.TryGetValue<Integer>('count', APattern.Count);
  AObject.TryGetValue<Integer>('total', APattern.Total);
  AObject.TryGetValue<Integer>('share', APattern.Share);
  AObject.TryGetValue<Boolean>('team', APattern.Team);
  if AObject.TryGetValue<TJSONArray>('evidence', mEvidence) then
  begin
    for mItem in mEvidence do
    begin
      mFound := Default(TAtlasLearnedEvidence);
      if (mItem is TJSONObject) and mItem.TryGetValue<string>('uri', mUri) and
        mItem.TryGetValue<Integer>('line', mFound.Line) then
      begin
        mFound.FileName := TLspUris.ToPath(mUri);
        APattern.Evidence := APattern.Evidence + [mFound];
      end;
    end;
  end;
end;

class function TAtlasLearnedSuggestions.ReadSuggestion(const AValue: TJSONValue; ALine: Integer;
  out ASuggestion: TAtlasLearnedSuggestion): Boolean;
var
  mLines: TJSONArray;
  mCursor: TJSONObject;
  mItem: TJSONValue;
begin
  ASuggestion := Default(TAtlasLearnedSuggestion);
  ASuggestion.Line := ALine;
  Result := (AValue is TJSONObject) and ReadPattern(TJSONObject(AValue), ASuggestion.Pattern) and
    AValue.TryGetValue<TJSONArray>('lines', mLines) and (mLines.Count > 0) and
    AValue.TryGetValue<TJSONObject>('cursor', mCursor) and
    mCursor.TryGetValue<Integer>('line', ASuggestion.CursorLine) and
    mCursor.TryGetValue<Integer>('character', ASuggestion.CursorCharacter);
  if not Result then
  begin
    Exit;
  end;
  for mItem in mLines do
  begin
    ASuggestion.Lines := ASuggestion.Lines + [mItem.Value];
  end;
  // Die Schreibmarke gehört in den eingefügten Block.
  Result := (ASuggestion.CursorLine >= ALine) and (ASuggestion.CursorLine < ALine + Length(ASuggestion.Lines)) and
    (ASuggestion.CursorCharacter >= 0);
end;

class function TAtlasLearnedSuggestions.ReadList(const AValue: TJSONValue): TArray<TAtlasLearnedPattern>;
var
  mItem: TJSONValue;
  mPattern: TAtlasLearnedPattern;
begin
  Result := nil;
  if not (AValue is TJSONArray) then
  begin
    Exit;
  end;
  for mItem in TJSONArray(AValue) do
  begin
    if (mItem is TJSONObject) and ReadPattern(TJSONObject(mItem), mPattern) then
    begin
      Result := Result + [mPattern];
    end;
  end;
end;

class function TAtlasLearnedSuggestions.StatusText(const APattern: TAtlasLearnedPattern): string;
begin
  if APattern.Team then
  begin
    Result := cTexts[TLearnedText.StatusTeam].Text;
  end
  else
  begin
    Result := cTexts[TLearnedText.StatusLearned].Fmt([APattern.Count]);
  end;
end;

class function TAtlasLearnedSuggestions.HintText(const APattern: TAtlasLearnedPattern): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  if APattern.Team then
  begin
    mLines := [cTexts[TLearnedText.HintTeam].Text];
  end
  else
  begin
    mLines := [cTexts[TLearnedText.HintShare].Fmt([APattern.Count, APattern.Total, APattern.Share,
      APattern.Trigger])];
  end;
  for mIndex := 0 to Min(Length(APattern.Evidence), cHintEvidence) - 1 do
  begin
    mLines := mLines + ['  ' + EvidenceText(APattern.Evidence[mIndex])];
  end;
  mLines := mLines + [cTexts[TLearnedText.HintKeys].Text];
  Result := string.Join(sLineBreak, mLines);
end;

class function TAtlasLearnedSuggestions.EvidenceText(const AEvidence: TAtlasLearnedEvidence): string;
begin
  Result := Format('%s:%d', [ExtractFileName(AEvidence.FileName), AEvidence.Line + 1]);
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Editor.Typing.Internals.LearnedSuggestions', cTexts);

end.
