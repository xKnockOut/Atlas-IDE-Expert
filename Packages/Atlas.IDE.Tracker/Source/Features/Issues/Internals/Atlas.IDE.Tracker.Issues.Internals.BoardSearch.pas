/// <summary>Suchtext des Boards: Wörter und „tag:“ mit dem Namen eines Tags (#3803).</summary>
/// <remarks>
/// tag:"Needs review" und tag:Bug treffen genau das Tag dieses Namens, jedes übrige Wort irgendeine Stelle der Karte;
/// alles muss passen, Groß- und Kleinschreibung zählen nicht. Ein Anführungszeichen im Namen steht doppelt. Fehlt das
/// schließende, tippt der Benutzer noch: Dann genügt ein Teil des Namens. „tag:“ ohne Namen schränkt nichts ein.
/// Der Klick auf einen Chip schreibt den Text (TagTerm), den die Suche liest (Parse); deshalb steht beides hier.
/// Das Fenster bekommt ihn über IAtlasBoardRules.</remarks>
unit Atlas.IDE.Tracker.Issues.Internals.BoardSearch;

interface

uses
  Atlas.IDE.Tracker.Issues.Contract.Tags;

type
  /// <summary>Gelesener Suchtext.</summary>
  TAtlasBoardSearch = record
    /// <summary>Wörter in Kleinbuchstaben.</summary>
    Words: TArray<string>;
    /// <summary>Namen gesuchter Tags in Kleinbuchstaben.</summary>
    TagNames: TArray<string>;
    /// <summary>Teil eines Namens, dessen schließendes Anführungszeichen fehlt, in Kleinbuchstaben; '' ohne.
    /// </summary>
    TagPart: string;
    /// <summary>AText in Wörter und Tags zerlegt.</summary>
    class function Parse(const AText: string): TAtlasBoardSearch; static;
    /// <summary>Suchtext für genau das Tag AName, immer in Anführungszeichen.</summary>
    class function TagTerm(const AName: string): string; static;
    /// <summary>Passt eine Karte mit dem Text AText und den Tags ATags? Wörter finden auch Namen der Tags.</summary>
    function Fits(const AText: string; const ATags: TArray<TAtlasIssueTag>): Boolean;
  end;

implementation

uses
  System.SysUtils;

const
  /// <summary>Davor steht der Name eines Tags.</summary>
  cTagPrefix = 'tag:';
  /// <summary>Umschließt einen Namen; im Namen steht es doppelt.</summary>
  cQuote = '"';
  /// <summary>Trennt Wörter, wie jedes Zeichen davor (Tabulator).</summary>
  cSpace = ' ';
  /// <summary>Steht zwischen den Teilen einer Karte und kommt in keiner Suche vor: Ein gesuchter Text reicht so nie
  /// von einem Teil in den nächsten.</summary>
  cPartEnd = #10;

/// <summary>Zeichen bis zum nächsten Zwischenraum ab APos; APos steht danach dahinter.</summary>
function TakeWord(const AText: string; var APos: Integer): string;
var
  mStart: Integer;
begin
  mStart := APos;
  while (APos <= Length(AText)) and (AText[APos] > cSpace) do
  begin
    Inc(APos);
  end;
  Result := Copy(AText, mStart, APos - mStart);
end;

/// <summary>Name ab APos, gleich hinter dem öffnenden Anführungszeichen; APos steht danach hinter dem schließenden.
/// AClosed ist False, wenn es bis zum Ende fehlt.</summary>
function TakeQuoted(const AText: string; var APos: Integer; out AClosed: Boolean): string;
begin
  Result := '';
  AClosed := False;
  while not AClosed and (APos <= Length(AText)) do
  begin
    if AText[APos] <> cQuote then
    begin
      Result := Result + AText[APos];
    end
    else if Copy(AText, APos + 1, 1) = cQuote then
    begin
      Result := Result + cQuote;
      Inc(APos);
    end
    else
    begin
      AClosed := True;
    end;
    Inc(APos);
  end;
end;

/// <summary>Name eines Tags ab APos, gleich hinter „tag:“, in ASearch eintragen; ohne Namen nichts.</summary>
procedure TakeTag(const AText: string; var APos: Integer; var ASearch: TAtlasBoardSearch);
var
  mName: string;
  mClosed: Boolean;
begin
  mClosed := True;
  if Copy(AText, APos, 1) = cQuote then
  begin
    Inc(APos);
    mName := TakeQuoted(AText, APos, mClosed);
  end
  else
  begin
    mName := TakeWord(AText, APos);
  end;
  mName := AnsiLowerCase(Trim(mName));
  if not mClosed then
  begin
    ASearch.TagPart := mName;
  end
  else if mName <> '' then
  begin
    ASearch.TagNames := ASearch.TagNames + [mName];
  end;
end;

/// <summary>Steht der ganze Name AName (in Kleinbuchstaben) in ATags?</summary>
function HasTag(const ATags: TArray<TAtlasIssueTag>; const AName: string): Boolean;
var
  mTag: TAtlasIssueTag;
begin
  Result := False;
  for mTag in ATags do
  begin
    Result := Result or (AnsiLowerCase(Trim(mTag.Name)) = AName);
  end;
end;

{ TAtlasBoardSearch }

class function TAtlasBoardSearch.Parse(const AText: string): TAtlasBoardSearch;
var
  mPos: Integer;
begin
  Result := Default(TAtlasBoardSearch);
  mPos := 1;
  while mPos <= Length(AText) do
  begin
    if AText[mPos] <= cSpace then
    begin
      Inc(mPos);
    end
    else if SameText(Copy(AText, mPos, Length(cTagPrefix)), cTagPrefix) then
    begin
      Inc(mPos, Length(cTagPrefix));
      TakeTag(AText, mPos, Result);
    end
    else
    begin
      Result.Words := Result.Words + [AnsiLowerCase(TakeWord(AText, mPos))];
    end;
  end;
end;

class function TAtlasBoardSearch.TagTerm(const AName: string): string;
begin
  Result := cTagPrefix + AnsiQuotedStr(AName, cQuote);
end;

function TAtlasBoardSearch.Fits(const AText: string; const ATags: TArray<TAtlasIssueTag>): Boolean;
var
  mItem, mNames, mText: string;
begin
  mNames := AnsiLowerCase(string.Join(cPartEnd, TAtlasIssueTag.Names(ATags)));
  Result := (TagPart = '') or (Pos(TagPart, mNames) > 0);
  for mItem in TagNames do
  begin
    Result := Result and HasTag(ATags, mItem);
  end;
  mText := AnsiLowerCase(AText) + cPartEnd + mNames;
  for mItem in Words do
  begin
    Result := Result and (Pos(mItem, mText) > 0);
  end;
end;

end.
