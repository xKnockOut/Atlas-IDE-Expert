unit Atlas.Tests.Lists;

// Testhilfe: kleine Abfragen auf Listen von Texten, die viele Fakes und Tests brauchen (Aufrufe merken, Namen
// suchen).

interface

type
  TTestLists = record
  public
    /// <summary>True, wenn AList den Text AName enthält (Groß-/Kleinschreibung zählt).</summary>
    class function Contains(const AList: TArray<string>; const AName: string): Boolean; static;
    /// <summary>True, wenn AList den Text AName enthält (Groß-/Kleinschreibung egal).</summary>
    class function ContainsText(const AList: TArray<string>; const AName: string): Boolean; static;
    /// <summary>Kopie der Texte AItems als dynamisches Array (etwa für eine anonyme Methode).</summary>
    class function Copied(const AItems: array of string): TArray<string>; static;
    /// <summary>Hängt AEntry an AText an, mit ASeparator, wenn AText nicht leer ist.</summary>
    class procedure Append(var AText: string; const AEntry, ASeparator: string); static;
  end;

implementation

uses
  System.SysUtils;

{ TTestLists }

class function TTestLists.Contains(const AList: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in AList do
  begin
    if mName = AName then
    begin
      Exit(True);
    end;
  end;
end;

class function TTestLists.ContainsText(const AList: TArray<string>; const AName: string): Boolean;
var
  mName: string;
begin
  Result := False;
  for mName in AList do
  begin
    if SameText(mName, AName) then
    begin
      Exit(True);
    end;
  end;
end;

class function TTestLists.Copied(const AItems: array of string): TArray<string>;
var
  mItem: string;
begin
  Result := nil;
  for mItem in AItems do
  begin
    Result := Result + [mItem];
  end;
end;

class procedure TTestLists.Append(var AText: string; const AEntry, ASeparator: string);
begin
  if AText <> '' then
  begin
    AText := AText + ASeparator;
  end;
  AText := AText + AEntry;
end;

end.
