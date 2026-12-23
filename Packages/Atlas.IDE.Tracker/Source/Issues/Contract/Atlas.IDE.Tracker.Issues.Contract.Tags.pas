/// <summary>Tag eines Issues (YouTrack) bzw. Label (GitHub) mit den Farben des Trackers (#3803).</summary>
/// <remarks>
/// Nur Daten: Die Fähigkeit des Anbieters steht in
/// Atlas.IDE.Tracker.Issues.Contract.TagAccess. Farben kommen als „#rrggbb“; YouTrack
/// schreibt auch „#fff“, GitHub lässt „#“ weg. Unbekannte Farben sind leer, dann
/// nimmt die Oberfläche die Farben des Fensters. Was die Tag-Zeile im Fenster „Atlas-Issue“ von der Steuerung
/// will, steht in TAtlasIssueTagRequest.</remarks>
unit Atlas.IDE.Tracker.Issues.Contract.Tags;

interface

type
  /// <summary>Ein Tag.</summary>
  TAtlasIssueTag = record
  public const
    /// <summary>Höchstens so viele Tags je Issue werden gelesen und gespeichert.</summary>
    cMaxTags = 30;
    /// <summary>Höchstens so viele Tags in der Auswahl; so viele heißt: Der Tracker kann mehr haben.</summary>
    cMaxChoices = 1000;
  public
    /// <summary>YouTrack: Kennung („6-5“); GitHub: voller Name des Labels.</summary>
    Id: string;
    /// <summary>Name für die Anzeige.</summary>
    Name: string;
    /// <summary>Hintergrund als „#rrggbb“; '' ohne.</summary>
    Back: string;
    /// <summary>Schriftfarbe als „#rrggbb“; '' ohne (GitHub nennt keine).</summary>
    Fore: string;
    /// <summary>YouTrack: Anmeldename des Besitzers; GitHub: Beschreibung des Labels. Nur in der Auswahlliste.
    /// </summary>
    Note: string;
    /// <summary>Das Tag gehört dem angemeldeten Benutzer (YouTrack). Nur in der Auswahlliste.</summary>
    Mine: Boolean;
    /// <summary>Tag mit Kennung, Namen und den Farben ABack und AFore wie vom Tracker (siehe WebColor).</summary>
    class function Create(const AId, AName, ABack, AFore: string): TAtlasIssueTag; static;
    /// <summary>AText als „#rrggbb“ in Kleinbuchstaben; auch ohne „#“ und mit drei Stellen; '' für anderes.</summary>
    class function WebColor(const AText: string): string; static;
    /// <summary>Stelle des Tags mit der Kennung AId in ATags; -1 ohne.</summary>
    class function IndexOf(const ATags: TArray<TAtlasIssueTag>; const AId: string): Integer; static;
    /// <summary>ATags mit ATag am Ende; unverändert, wenn es schon dabei ist.</summary>
    class function Added(const ATags: TArray<TAtlasIssueTag>;
      const ATag: TAtlasIssueTag): TArray<TAtlasIssueTag>; static;
    /// <summary>ATags ohne das Tag mit der Kennung AId.</summary>
    class function Without(const ATags: TArray<TAtlasIssueTag>; const AId: string): TArray<TAtlasIssueTag>; static;
    /// <summary>Auswahlliste: AAll ohne die gesetzten ASet, nur Namen mit AFilter (ohne Groß-/Kleinschreibung),
    /// nach Name geordnet.</summary>
    class function Choices(const AAll, ASet: TArray<TAtlasIssueTag>;
      const AFilter: string): TArray<TAtlasIssueTag>; static;
    /// <summary>Namen der Tags in ihrer Reihenfolge.</summary>
    class function Names(const ATags: TArray<TAtlasIssueTag>): TArray<string>; static;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Wunsch aus der Tag-Zeile: Issues mit diesem Tag zeigen, Tag entfernen, ein Tag aussuchen und setzen.
  /// </summary>
  TAtlasIssueTagWish = (Filter, Remove, Choose);
{$SCOPEDENUMS OFF}

  /// <summary>Ein Klick in der Tag-Zeile.</summary>
  TAtlasIssueTagRequest = record
    /// <summary>Was geschehen soll.</summary>
    Wish: TAtlasIssueTagWish;
    /// <summary>Das angeklickte Tag; leer bei Choose.</summary>
    Tag: TAtlasIssueTag;
    /// <summary>Wunsch AWish zum Tag ATag.</summary>
    class function Create(AWish: TAtlasIssueTagWish; const ATag: TAtlasIssueTag): TAtlasIssueTagRequest; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.Generics.Defaults;

const
  /// <summary>Ziffern einer Farbe.</summary>
  cHexDigits = ['0'..'9', 'a'..'f'];
  /// <summary>Stellen einer Farbe in kurzer und voller Schreibweise.</summary>
  cShortColor = 3;
  cFullColor = 6;

/// <summary>Nach Name, bei gleichem Namen nach Kennung (Sort ist nicht stabil).</summary>
function CompareTags(const ALeft, ARight: TAtlasIssueTag): Integer;
begin
  Result := AnsiCompareText(ALeft.Name, ARight.Name);
  if Result = 0 then
  begin
    Result := CompareStr(ALeft.Id, ARight.Id);
  end;
end;

/// <summary>Besteht AText nur aus Ziffern einer Farbe (klein geschrieben)?</summary>
function IsHex(const AText: string): Boolean;
var
  mChar: Char;
begin
  Result := True;
  for mChar in AText do
  begin
    Result := Result and CharInSet(mChar, cHexDigits);
  end;
end;

{ TAtlasIssueTag }

class function TAtlasIssueTag.Create(const AId, AName, ABack, AFore: string): TAtlasIssueTag;
begin
  Result.Id := AId;
  Result.Name := AName;
  Result.Back := WebColor(ABack);
  Result.Fore := WebColor(AFore);
  Result.Note := '';
  Result.Mine := False;
end;

/// <summary>Kurze Schreibweise AText („abc“) mit verdoppelten Stellen („aabbcc“).</summary>
function Doubled(const AText: string): string;
var
  mChar: Char;
begin
  Result := '';
  for mChar in AText do
  begin
    Result := Result + mChar + mChar;
  end;
end;

class function TAtlasIssueTag.WebColor(const AText: string): string;
var
  mText: string;
begin
  mText := LowerCase(Trim(AText));
  if mText.StartsWith('#') then
  begin
    Delete(mText, 1, 1);
  end;
  if Length(mText) = cShortColor then
  begin
    mText := Doubled(mText);
  end;
  Result := '';
  if (Length(mText) = cFullColor) and IsHex(mText) then
  begin
    Result := '#' + mText;
  end;
end;

class function TAtlasIssueTag.IndexOf(const ATags: TArray<TAtlasIssueTag>; const AId: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := High(ATags) downto 0 do
  begin
    if ATags[mIndex].Id = AId then
    begin
      Result := mIndex;
    end;
  end;
end;

class function TAtlasIssueTag.Added(const ATags: TArray<TAtlasIssueTag>;
  const ATag: TAtlasIssueTag): TArray<TAtlasIssueTag>;
begin
  Result := Copy(ATags);
  if IndexOf(ATags, ATag.Id) < 0 then
  begin
    Result := Result + [ATag];
  end;
end;

class function TAtlasIssueTag.Without(const ATags: TArray<TAtlasIssueTag>;
  const AId: string): TArray<TAtlasIssueTag>;
var
  mTag: TAtlasIssueTag;
begin
  Result := nil;
  for mTag in ATags do
  begin
    if mTag.Id <> AId then
    begin
      Result := Result + [mTag];
    end;
  end;
end;

class function TAtlasIssueTag.Choices(const AAll, ASet: TArray<TAtlasIssueTag>;
  const AFilter: string): TArray<TAtlasIssueTag>;
var
  mTag: TAtlasIssueTag;
  mFilter: string;
begin
  Result := nil;
  mFilter := AnsiLowerCase(Trim(AFilter));
  for mTag in AAll do
  begin
    if (IndexOf(ASet, mTag.Id) < 0) and
      ((mFilter = '') or (Pos(mFilter, AnsiLowerCase(mTag.Name)) > 0)) then
    begin
      Result := Result + [mTag];
    end;
  end;
  TArray.Sort<TAtlasIssueTag>(Result, TComparer<TAtlasIssueTag>.Construct(CompareTags));
end;

class function TAtlasIssueTag.Names(const ATags: TArray<TAtlasIssueTag>): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ATags));
  for mIndex := 0 to High(ATags) do
  begin
    Result[mIndex] := ATags[mIndex].Name;
  end;
end;

{ TAtlasIssueTagRequest }

class function TAtlasIssueTagRequest.Create(AWish: TAtlasIssueTagWish;
  const ATag: TAtlasIssueTag): TAtlasIssueTagRequest;
begin
  Result.Wish := AWish;
  Result.Tag := ATag;
end;

end.
