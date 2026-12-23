/// <summary>Darstellung der Karten im Board: Kürzel, Stufe der Priorität und Karten einer Spalte, ohne Fenster
/// prüfbar.</summary>
/// <remarks>
/// Darstellung der Karten im Board: Kürzel, Stufe der Priorität, Karten einer Spalte (ohne Fenster prüfbar).</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.BoardCards;

interface

uses
  System.SysUtils,
  Atlas.IDE.Tracker.Issues.Contract.Board;

type
  TAtlasBoardCards = class
  public const
    /// <summary>Schmaler als so viele Pixel (bei 96 dpi): Spalten untereinander als einklappbare Gruppen.</summary>
    cNarrowWidth = 360;
    /// <summary>Rand der Karte links (samt Farbbalken der Priorität) und rechts bis zum Text, Pixel.</summary>
    cTextLeft = 10;
    cTextRight = 6;
    /// <summary>Stufen von PriorityLevel; 0 ist unbekannt.</summary>
    cPriorityLow = 1;
    cPriorityNormal = 2;
    cPriorityHigh = 3;
    cPriorityCritical = 4;
  public
    /// <summary>Kürzel aus einem Namen: Anfangsbuchstaben der ersten beiden Wörter ("Marco Bähring" → "MB"),
    /// bei einem Wort die ersten zwei Buchstaben ("anna" → "AN"); '' ohne Namen.</summary>
    class function Initials(const AName: string): string; static;
    /// <summary>Stufe der Priorität aus dem Namen: 4 kritisch, 3 hoch, 2 normal, 1 niedrig, 0 unbekannt (deutsche
    /// und englische Werte von YouTrack und GitHub).</summary>
    class function PriorityLevel(const APriority: string): Integer; static;
    /// <summary>Aus AVisible die Karten der Spalte AColumn (-1 = ohne Spalte).</summary>
    class function ColumnCards(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>;
      AColumn: Integer): TArray<Integer>; static;
  end;

implementation

uses
  System.Character,
  System.StrUtils;

function IsLetter(AChar: Char): Boolean;
begin
  Result := AChar.IsLetterOrDigit;
end;

{ TAtlasBoardCards }

class function TAtlasBoardCards.Initials(const AName: string): string;
var
  mWords: TArray<string>;
  mWord, mText: string;
  mIndex: Integer;
begin
  Result := '';
  mText := Trim(AName);
  // "Marco B. (mb)": nur der Name; Anmeldenamen mit Punkt oder Unterstrich als Wörter.
  mIndex := Pos('(', mText);
  if mIndex > 1 then
  begin
    mText := Trim(Copy(mText, 1, mIndex - 1));
  end;
  mText := StringReplace(StringReplace(StringReplace(mText, '.', ' ', [rfReplaceAll]), '_', ' ', [rfReplaceAll]), '-',
    ' ', [rfReplaceAll]);
  mWords := nil;
  for mWord in mText.Split([' ', #9]) do
  begin
    if (mWord <> '') and IsLetter(mWord[1]) then
    begin
      mWords := mWords + [mWord];
    end;
  end;
  if Length(mWords) = 0 then
  begin
    Exit;
  end;
  if Length(mWords) = 1 then
  begin
    Result := mWords[0][1];
    if (Length(mWords[0]) > 1) and IsLetter(mWords[0][2]) then
    begin
      Result := Result + mWords[0][2];
    end;
  end
  else
  begin
    Result := mWords[0][1] + mWords[1][1];
  end;
  Result := UpperCase(Result);
end;

class function TAtlasBoardCards.PriorityLevel(const APriority: string): Integer;
var
  mName: string;
begin
  mName := Trim(APriority);
  // GitHub-Projekte: "P0" … "P3"; Labels "priority:high".
  if Pos(':', mName) > 0 then
  begin
    mName := Trim(Copy(mName, Pos(':', mName) + 1, MaxInt));
  end;
  if MatchText(mName, ['Show-stopper', 'Critical', 'Kritisch', 'Blocker', 'Urgent', 'Dringend', 'P0']) then
  begin
    Result := cPriorityCritical;
  end
  else if MatchText(mName, ['Major', 'High', 'Hoch', 'Wichtig', 'P1']) then
  begin
    Result := cPriorityHigh;
  end
  else if MatchText(mName, ['Normal', 'Medium', 'Mittel', 'P2']) then
  begin
    Result := cPriorityNormal;
  end
  else if MatchText(mName, ['Minor', 'Low', 'Niedrig', 'Gering', 'Trivial', 'P3', 'P4']) then
  begin
    Result := cPriorityLow;
  end
  else
  begin
    Result := 0;
  end;
end;

class function TAtlasBoardCards.ColumnCards(const ASnapshot: TAtlasBoardSnapshot; const AVisible: TArray<Integer>;
  AColumn: Integer): TArray<Integer>;
var
  mCard: Integer;
begin
  Result := nil;
  for mCard in AVisible do
  begin
    if ASnapshot.CardColumn(mCard) = AColumn then
    begin
      Result := Result + [mCard];
    end;
  end;
end;

end.
