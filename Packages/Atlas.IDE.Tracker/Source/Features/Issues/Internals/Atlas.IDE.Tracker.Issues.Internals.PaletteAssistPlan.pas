/// <summary>Vorschläge und Fehler in der Issue-Suche der Befehlspalette (#2438), ohne IDE prüfbar.</summary>
/// <remarks>
/// - Gefragt wird nur bei einer Textsuche, die einen Doppelpunkt enthält: Erst
///   dann ist der Text eine Abfrage („#State: Of“) und keine Volltextsuche.
/// - Ein Vorschlag wird ein eigener Eintrag vor den Treffern; er zeigt den
///   ergänzten Suchtext und setzt ihn beim Ausführen (TAtlasCommand.Rewrite).
///   Hinter einem fertigen Wort gibt es keine: Enter öffnet dort den ersten
///   Treffer.
/// - Die erste Stelle, die der Tracker nicht versteht, nennt die Statuszeile
///   der Gruppe. Das Wort, das gerade getippt wird, zählt erst, wenn es dafür
///   keinen Vorschlag gibt.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.PaletteAssistPlan;

interface

uses
  Atlas.Plugin.Commands.Palette,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Wann die Palette fragt und was sie aus der Antwort zeigt.</summary>
  TAtlasPaletteAssistPlan = class
  public const
    /// <summary>So viele Vorschläge stehen höchstens vor den Treffern.</summary>
    cMaxRows = 5;
  public
    /// <summary>Zerlegt die Eingabe APattern mit der erkannten Suche AQuery in den Auslöser APrefix („#“, „ATL-“) und
    /// den Text AText der Abfrage samt Leerzeichen am Ende; False, wenn es nichts zu fragen gibt.</summary>
    class function Split(const APattern: string; const AQuery: TAtlasIssueSearchQuery; out APrefix, AText: string):
      Boolean; static;
    /// <summary>Einträge zu den Vorschlägen von AAnswer hinter dem Auslöser APrefix; ohne die, die schon dastehen.
    /// Hinter einem fertigen Wort keine.</summary>
    class function Rows(const APrefix: string; const AAnswer: TAtlasQueryAnswer): TArray<TAtlasCommand>; static;
    /// <summary>Text der ersten Fehlerstelle von AAnswer; '' ohne.</summary>
    class function Misunderstood(const AAnswer: TAtlasQueryAnswer): string; static;
    /// <summary>Gruppe AGroup mit den Vorschlägen vor ihren Einträgen und der Fehlerstelle als Status.</summary>
    class function Extended(const AGroup: TAtlasPaletteGroup; const APrefix: string;
      const AAnswer: TAtlasQueryAnswer): TAtlasPaletteGroup; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Internals.PaletteAssistTexts;

/// <summary>Liegt die Einfügemarke ACaret in ARange oder an ihrem Rand?</summary>
function Touches(const ARange: TAtlasQueryRange; ACaret: Integer): Boolean;
begin
  Result := (ACaret >= ARange.Start) and (ACaret <= ARange.Finish);
end;

/// <summary>Eintrag, der den Suchtext AText setzt, mit der Erklärung ADescription.</summary>
function RowOf(const AText, ADescription: string): TAtlasCommand;
begin
  Result := Default(TAtlasCommand);
  Result.Caption := Trim(AText);
  Result.Path := ADescription;
  Result.Rewrite := AText;
end;

{ TAtlasPaletteAssistPlan }

class function TAtlasPaletteAssistPlan.Split(const APattern: string; const AQuery: TAtlasIssueSearchQuery;
  out APrefix, AText: string): Boolean;
var
  mLength: Integer;
begin
  APrefix := '';
  AText := '';
  Result := (AQuery.Kind = TAtlasIssueSearchKind.Text) and (Pos(':', AQuery.Text) > 0);
  if Result then
  begin
    // Die Suche kennt den Text ohne Leerzeichen am Rand; der Auslöser ist alles davor.
    mLength := Length(TrimRight(APattern)) - Length(AQuery.Text);
    APrefix := Copy(APattern, 1, mLength);
    AText := Copy(APattern, mLength + 1, MaxInt);
  end;
end;

class function TAtlasPaletteAssistPlan.Rows(const APrefix: string;
  const AAnswer: TAtlasQueryAnswer): TArray<TAtlasCommand>;
var
  mItem: TAtlasQuerySuggestion;
  mText: string;
  mCaret: Integer;
begin
  Result := nil;
  if not AAnswer.CompletesWord then
  begin
    Exit;
  end;
  for mItem in AAnswer.Suggestions do
  begin
    mText := mItem.ApplyTo(AAnswer.Text, mCaret);
    if (Length(Result) < cMaxRows) and not SameText(Trim(mText), Trim(AAnswer.Text)) then
    begin
      Result := Result + [RowOf(APrefix + mText, mItem.Description)];
    end;
  end;
end;

class function TAtlasPaletteAssistPlan.Misunderstood(const AAnswer: TAtlasQueryAnswer): string;
var
  mRange: TAtlasQueryRange;
begin
  Result := '';
  for mRange in AAnswer.Errors do
  begin
    if (Result = '') and ((Length(AAnswer.Suggestions) = 0) or not Touches(mRange, AAnswer.Caret)) then
    begin
      Result := Trim(Copy(AAnswer.Text, mRange.Start + 1, mRange.Length));
    end;
  end;
end;

class function TAtlasPaletteAssistPlan.Extended(const AGroup: TAtlasPaletteGroup; const APrefix: string;
  const AAnswer: TAtlasQueryAnswer): TAtlasPaletteGroup;
var
  mPlace: string;
begin
  Result := AGroup;
  Result.Items := Rows(APrefix, AAnswer) + AGroup.Items;
  mPlace := Misunderstood(AAnswer);
  if mPlace <> '' then
  begin
    Result.Status := TAtlasPaletteAssistStrings.NotUnderstood(mPlace);
  end;
end;

end.
