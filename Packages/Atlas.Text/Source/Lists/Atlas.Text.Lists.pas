/// <summary>Listen in einem Eingabefeld: mit Komma, Semikolon oder Zeilenumbruch getrennte Einträge.</summary>
unit Atlas.Text.Lists;

interface

type
  /// <summary>Liest und schreibt Listen als Text eines Eingabefelds.</summary>
  TTextLists = class sealed
  public
    /// <summary>Liste aus Text (Komma, Semikolon oder Zeilenumbruch); leere und doppelte Einträge (ohne Groß- und
    /// Kleinschreibung) entfallen.</summary>
    class function Parse(const AText: string): TArray<string>; static;
    /// <summary>AItems als Text für ein Eingabefeld, mit Komma getrennt.</summary>
    class function Join(const AItems: TArray<string>): string; static;
  end;

implementation

uses
  System.SysUtils;

{ TTextLists }

class function TTextLists.Parse(const AText: string): TArray<string>;
var
  mText, mPart, mItem: string;
  mFound: Boolean;
begin
  Result := nil;
  // Zeilenumbrüche wie Kommas: erst das Paar, dann die einzelnen Zeichen.
  mText := StringReplace(StringReplace(AText, ';', ',', [rfReplaceAll]), #13#10, ',', [rfReplaceAll]);
  mText := StringReplace(StringReplace(mText, #13, ',', [rfReplaceAll]), #10, ',', [rfReplaceAll]);
  for mPart in mText.Split([',']) do
  begin
    if Trim(mPart) = '' then
    begin
      Continue;
    end;
    mFound := False;
    for mItem in Result do
    begin
      if SameText(mItem, Trim(mPart)) then
      begin
        mFound := True;
      end;
    end;
    if not mFound then
    begin
      Result := Result + [Trim(mPart)];
    end;
  end;
end;

class function TTextLists.Join(const AItems: TArray<string>): string;
begin
  Result := string.Join(', ', AItems);
end;

end.
