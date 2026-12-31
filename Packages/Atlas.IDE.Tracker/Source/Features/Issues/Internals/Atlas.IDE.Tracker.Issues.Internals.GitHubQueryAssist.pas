/// <summary>Vorschläge zu einer Abfrage von GitHub, ohne Netz (#2438).</summary>
/// <remarks>
/// GitHub hat keine Schnittstelle, die Abfragen prüft. Vorgeschlagen werden
/// die Qualifizierer der Issue-Suche (is:, label:, assignee: …) und ihre festen
/// Werte. Suchbegriffe sind bei GitHub in jeder Sprache Englisch. Fehlerstellen
/// gibt es nicht.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.GitHubQueryAssist;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.QueryAssist;

type
  /// <summary>Feste Vorschläge für die Issue-Suche von GitHub.</summary>
  TAtlasGitHubQueryAssist = class
  public
    /// <summary>Vorschläge zum Wort vor der Einfügemarke ACaret (ab 0) in AText: Qualifizierer bzw. hinter dem
    /// Doppelpunkt deren Werte. Was schon ganz da steht, wird nicht vorgeschlagen.</summary>
    class function Answer(const AText: string; ACaret: Integer): TAtlasQueryAnswer; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math;

const
  /// <summary>Qualifizierer in der Reihenfolge der Liste, je mit ihren festen Werten.</summary>
  cQualifiers: array[0..17] of string = ('is:open,closed,issue', 'assignee:@me', 'label:', 'author:@me',
    'milestone:', 'state:open,closed', 'mentions:@me', 'involves:@me', 'commenter:@me',
    'no:label,assignee,milestone,project', 'type:', 'reason:completed,"not planned"', 'linked:pr', 'in:title,body,comments',
    'created:>', 'updated:>', 'comments:>', 'sort:updated-desc,created-desc,comments-desc,reactions-desc');

/// <summary>Anfang des Worts, das an AEnd (hinter dem letzten Zeichen, ab 0) endet; Leerraum in Anführungszeichen
/// trennt nicht.</summary>
function WordStart(const AText: string; AEnd: Integer): Integer;
var
  mIndex: Integer;
  mQuoted: Boolean;
begin
  Result := 0;
  mQuoted := False;
  for mIndex := 1 to AEnd do
  begin
    if AText[mIndex] = '"' then
    begin
      mQuoted := not mQuoted;
    end
    else if (AText[mIndex] = ' ') and not mQuoted then
    begin
      Result := mIndex;
    end;
  end;
end;

/// <summary>Nimmt AOption an der Stelle APlace auf, wenn sie mit ATyped beginnt und mehr ist.</summary>
procedure Offer(var AAnswer: TAtlasQueryAnswer; const AOption, ATyped: string; const APlace: TAtlasQueryRange);
begin
  if StartsText(ATyped, AOption) and not SameText(ATyped, AOption) then
  begin
    AAnswer.Suggestions := AAnswer.Suggestions + [TAtlasQuerySuggestion.Create(AOption, '', APlace)];
  end;
end;

{ TAtlasGitHubQueryAssist }

class function TAtlasGitHubQueryAssist.Answer(const AText: string; ACaret: Integer): TAtlasQueryAnswer;
var
  mCaret, mStart, mColon: Integer;
  mWord, mKey, mTyped, mEntry, mValue: string;
begin
  mCaret := EnsureRange(ACaret, 0, Length(AText));
  Result := TAtlasQueryAnswer.None(AText, mCaret);
  mStart := WordStart(AText, mCaret);
  mWord := Copy(AText, mStart + 1, mCaret - mStart);
  if mWord.StartsWith('-') then
  begin
    // „-label:bug“ schließt aus; das Minus bleibt stehen.
    Inc(mStart);
    Delete(mWord, 1, 1);
  end;
  mColon := Pos(':', mWord);
  mKey := Copy(mWord, 1, mColon);
  mTyped := Copy(mWord, mColon + 1, MaxInt);
  for mEntry in cQualifiers do
  begin
    if mColon = 0 then
    begin
      Offer(Result, Copy(mEntry, 1, Pos(':', mEntry)), mTyped, TAtlasQueryRange.Create(mStart, Length(mTyped)));
    end
    else if StartsText(mKey, mEntry) then
    begin
      for mValue in Copy(mEntry, mColon + 1, MaxInt).Split([',']) do
      begin
        Offer(Result, mValue, mTyped, TAtlasQueryRange.Create(mStart + mColon, Length(mTyped)));
      end;
    end;
  end;
end;

end.
