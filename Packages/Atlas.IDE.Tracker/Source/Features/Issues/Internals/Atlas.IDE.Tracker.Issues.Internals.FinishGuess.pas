/// <summary>Anfrage der KI-Einschätzung beim Beenden und ihre Antwort: Welche Punkte der Checkliste belegt die
/// Änderung?</summary>
/// <remarks>
/// KI-Einschätzung beim Beenden eines Issues (#2053, Teil 2), ohne Netz, VCL und Open Tools API.
/// - Anfrage: die Punkte der Checkliste mit Nummern, dahinter der Auszug der Änderungen
///   (Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt). Die Anweisung verlangt je Punkt eine belegende Stelle oder
/// „nicht
///   erkennbar“; im Zweifel das zweite.
/// - Antwort: ein JSON-Objekt. Eine Stelle zählt nur, wenn Datei und Zeile im Auszug standen; alles andere hat das
///   Modell erfunden, und der Punkt gilt als nicht erkennbar. Das gilt auch für Punkte, die in der Antwort fehlen.
/// Aufbau und Wortlaut der Anfrage stammen aus einem Probelauf an abgeschlossenen Issues; wer sie ändert, probt neu.
/// Gefragt wird in Atlas.IDE.Tracker.Issues.Internals.FinishGuessRun, gezeigt als Vermutung im Fenster
/// „#1926 beenden“.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.FinishGuess;

interface

uses
  Atlas.IDE.Base.Foundation.AiText,
  Atlas.IDE.Tracker.Issues.Internals.FinishExcerpt,
  Atlas.IDE.Tracker.Issues.Contract.FinishCheck;

type
  /// <summary>Anfrage und Antwort der KI-Einschätzung.</summary>
  TAtlasFinishGuessing = class
  public const
    /// <summary>Höchstens so viele Zeichen für Punkte und Auszug zusammen.</summary>
    cMaxInput = 48000;
    /// <summary>Höchstens so viele Punkte je Anfrage: Mehr passen nicht in eine Antwort, die jedes Modell ganz
    /// liefert.</summary>
    cMaxItems = 45;
    /// <summary>Höchstens so viele Zeichen je Punkt und je Grund.</summary>
    cMaxItem = 300;
    cMaxReason = 160;
    /// <summary>Tokens der Antwort: Grundbetrag und je Punkt.</summary>
    cBaseTokens = 300;
    cItemTokens = 80;
  private
    /// <summary>Die Punkte AItems mit Nummern ab 1, als Anfang der Anfrage.</summary>
    class function ItemsText(const AItems: TArray<string>): string; static;
  public
    /// <summary>So viele Zeichen darf der Auszug haben, damit er mit AItems in eine Anfrage passt. Aus jedem Thread.
    /// </summary>
    class function RoomFor(const AItems: TArray<string>): Integer; static;
    /// <summary>Anfrage zu den Punkten AItems (höchstens cMaxItems) mit dem Auszug AExcerpt; die Gründe kommen in der
    /// Sprache der Oberfläche.</summary>
    class function Request(const AItems: TArray<string>; const AExcerpt: TAtlasFinishExcerpt): TAtlasAiTextRequest;
      static;
    /// <summary>Antwort AText lesen: je Punkt aus AItems eine Vermutung, in deren Reihenfolge. False (AGuesses leer),
    /// wenn sie nicht lesbar ist.</summary>
    class function TryParse(const AText: string; const AItems: TArray<string>; const AExcerpt: TAtlasFinishExcerpt;
      out AGuesses: TArray<TAtlasFinishGuess>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Text.Lines,
  Atlas.Plugin.Localization.Language;

const
  /// <summary>Sprache der Gründe je Oberfläche.</summary>
  cAnswerLanguages: TAtlasUiText = (De: 'German'; En: 'English');
  // Texte an den KI-Anbieter, nicht für die Oberfläche: immer englisch, die Sprache der Gründe steht in %s.
  cInstructions =
    'You check, for a Delphi developer who is about to close an issue, which items of the issue''s checklist are ' +
    'backed by the change on the branch.' + sLineBreak +
    'You get the checklist items, the changed files with the methods that contain changes, and a shortened excerpt ' +
    'of the new and changed lines. Reply with exactly one JSON object and nothing else:' + sLineBreak +
    '{"items": [{"n": 1, "covered": true, "file": "Unit.pas", "line": 212, "why": "..."}]}' + sLineBreak +
    '- One entry for every checklist item, in order; n is its number.' + sLineBreak +
    '- covered: true only if a specific changed place shows that this item was done. false whenever you are not ' +
    'sure, when the excerpt does not show it, or when it cannot be seen in code (manual tests, builds, reviews, ' +
    'things done in other systems).' + sLineBreak +
    '- file and line: the one changed place that shows it best, exactly as listed; "" and 0 if covered is false.' +
    sLineBreak +
    '- why: at most 12 words, in %s; "" if covered is false.' + sLineBreak +
    'A wrong "true" is worse than a "false". Do not guess and do not invent files.';
  cItemsHead = 'Checklist items:'#10;

{ TAtlasFinishGuessing }

class function TAtlasFinishGuessing.ItemsText(const AItems: TArray<string>): string;
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  mLines := nil;
  SetLength(mLines, Length(AItems));
  for mIndex := 0 to High(AItems) do
  begin
    mLines[mIndex] := Format('%d. %s'#10, [mIndex + 1, TTextLines.ShortLine(AItems[mIndex], cMaxItem)]);
  end;
  Result := cItemsHead + string.Join('', mLines) + #10;
end;

class function TAtlasFinishGuessing.RoomFor(const AItems: TArray<string>): Integer;
begin
  Result := cMaxInput - Length(ItemsText(AItems));
end;

class function TAtlasFinishGuessing.Request(const AItems: TArray<string>; const AExcerpt: TAtlasFinishExcerpt):
  TAtlasAiTextRequest;
begin
  Result := Default(TAtlasAiTextRequest);
  Result.Instructions := Format(cInstructions, [cAnswerLanguages.Text]);
  Result.Task := ItemsText(AItems) + AExcerpt.Text;
  Result.MaxTokens := cBaseTokens + Length(AItems) * cItemTokens;
end;

/// <summary>Vermutung AEntry der Antwort in AGuess übernehmen, wenn ihre Stelle in AExcerpt steht.</summary>
procedure ReadGuess(AEntry: TJSONObject; const AExcerpt: TAtlasFinishExcerpt; var AGuess: TAtlasFinishGuess);
var
  mFileName: string;
  mLine: Integer;
begin
  AGuess := TAtlasFinishGuess.Create(AGuess.Item);
  mLine := TJsonRead.Int(AEntry, 'line');
  if TJsonRead.Flag(AEntry, 'covered') and AExcerpt.Locate(TJsonRead.TrimmedText(AEntry, 'file'), mLine, mFileName) then
  begin
    AGuess.FileName := mFileName;
    AGuess.Line := mLine;
    AGuess.Why := TTextLines.ShortLine(TJsonRead.Text(AEntry, 'why'), TAtlasFinishGuessing.cMaxReason);
  end;
end;

class function TAtlasFinishGuessing.TryParse(const AText: string; const AItems: TArray<string>;
  const AExcerpt: TAtlasFinishExcerpt; out AGuesses: TArray<TAtlasFinishGuess>): Boolean;
var
  mRoot, mEntry: TJSONObject;
  mIndex: Integer;
begin
  AGuesses := nil;
  mRoot := TJsonRead.ParseObjectWithin(AText);
  try
    Result := TJsonRead.Items(mRoot, 'items') <> nil;
    if not Result then
    begin
      Exit;
    end;
    SetLength(AGuesses, Length(AItems));
    for mIndex := 0 to High(AItems) do
    begin
      AGuesses[mIndex] := TAtlasFinishGuess.Create(AItems[mIndex]);
    end;
    for mEntry in TJsonRead.Objects(mRoot, 'items') do
    begin
      mIndex := TJsonRead.Int(mEntry, 'n') - 1;
      if (mIndex >= 0) and (mIndex <= High(AGuesses)) then
      begin
        ReadGuess(mEntry, AExcerpt, AGuesses[mIndex]);
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

end.
