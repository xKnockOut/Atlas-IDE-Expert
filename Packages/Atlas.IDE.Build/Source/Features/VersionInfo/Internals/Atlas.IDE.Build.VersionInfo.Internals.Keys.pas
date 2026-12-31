/// <summary>Die Schlüsselliste der Versionsinformation (VerInfo_Keys), ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Die Schlüsselliste der Versionsinformation (#790), ohne VCL und Open Tools API: Die Option VerInfo_Keys der
/// Projektdatei ist eine Liste „Name=Wert;Name=Wert“ (CompanyName, FileDescription, FileVersion, …). Die Liste wird
/// zerlegt, ein Eintrag gesetzt oder entfernt und wieder zusammengesetzt; Reihenfolge und unbekannte Einträge
/// bleiben erhalten. Die Liste ist unveränderlich: Jede Änderung liefert eine neue Liste.</remarks>
unit Atlas.IDE.Build.VersionInfo.Internals.Keys;

interface

type
  TAtlasVersionKeyList = record
  public
    Names: TArray<string>;
    Values: TArray<string>;
    /// <summary>Zerlegt „Name=Wert;Name=Wert“ am ersten „=“ je Eintrag; leere Einträge entfallen; ein Eintrag ohne
    /// „=“ hat den leeren Wert.</summary>
    class function Parse(const AText: string): TAtlasVersionKeyList; static;
    /// <summary>Setzt die Liste wieder zusammen: „Name=Wert“ mit „;“ getrennt.</summary>
    function Compose: string;
    /// <summary>Zahl der Einträge.</summary>
    function Count: Integer;
    /// <summary>Stelle des Eintrags (Groß-/Kleinschreibung gleich); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Wert des Eintrags AName in AValue; False ohne.</summary>
    function TryGet(const AName: string; out AValue: string): Boolean;
    /// <summary>Neue Liste mit dem Eintrag: ein vorhandener behält seine Stelle und seine Schreibweise, ein neuer
    /// kommt ans Ende.</summary>
    function WithValue(const AName, AValue: string): TAtlasVersionKeyList;
    /// <summary>Neue Liste ohne den Eintrag.</summary>
    function Without(const AName: string): TAtlasVersionKeyList;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasVersionKeyList }

class function TAtlasVersionKeyList.Parse(const AText: string): TAtlasVersionKeyList;
var
  mParts: TArray<string>;
  mPart: string;
  mEqual: Integer;
begin
  Result := Default(TAtlasVersionKeyList);
  mParts := AText.Split([';']);
  for mPart in mParts do
  begin
    if Trim(mPart) = '' then
    begin
      Continue;
    end;
    mEqual := Pos('=', mPart);
    SetLength(Result.Names, Length(Result.Names) + 1);
    SetLength(Result.Values, Length(Result.Values) + 1);
    if mEqual > 0 then
    begin
      Result.Names[High(Result.Names)] := Trim(Copy(mPart, 1, mEqual - 1));
      Result.Values[High(Result.Values)] := Copy(mPart, mEqual + 1, MaxInt);
    end
    else
    begin
      Result.Names[High(Result.Names)] := Trim(mPart);
      Result.Values[High(Result.Values)] := '';
    end;
  end;
end;

function TAtlasVersionKeyList.Compose: string;
var
  mIndex: Integer;
begin
  Result := '';
  for mIndex := 0 to High(Names) do
  begin
    if mIndex > 0 then
    begin
      Result := Result + ';';
    end;
    Result := Result + Names[mIndex] + '=' + Values[mIndex];
  end;
end;

function TAtlasVersionKeyList.Count: Integer;
begin
  Result := Length(Names);
end;

function TAtlasVersionKeyList.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  Result := -1;
  for mIndex := 0 to High(Names) do
  begin
    if SameText(Names[mIndex], AName) then
    begin
      Exit(mIndex);
    end;
  end;
end;

function TAtlasVersionKeyList.TryGet(const AName: string; out AValue: string): Boolean;
var
  mIndex: Integer;
begin
  AValue := '';
  mIndex := IndexOf(AName);
  Result := mIndex >= 0;
  if Result then
  begin
    AValue := Values[mIndex];
  end;
end;

function TAtlasVersionKeyList.WithValue(const AName, AValue: string): TAtlasVersionKeyList;
var
  mList: TAtlasVersionKeyList;
  mIndex: Integer;
begin
  // Über eine lokale Liste, weil Result bei „L := L.WithValue(…)“ dieselbe Variable sein kann.
  mList.Names := Copy(Names);
  mList.Values := Copy(Values);
  mIndex := IndexOf(AName);
  if mIndex >= 0 then
  begin
    mList.Values[mIndex] := AValue;
  end
  else
  begin
    SetLength(mList.Names, Length(mList.Names) + 1);
    SetLength(mList.Values, Length(mList.Values) + 1);
    mList.Names[High(mList.Names)] := AName;
    mList.Values[High(mList.Values)] := AValue;
  end;
  Result := mList;
end;

function TAtlasVersionKeyList.Without(const AName: string): TAtlasVersionKeyList;
var
  mList: TAtlasVersionKeyList;
  mIndex: Integer;
begin
  mList := Default(TAtlasVersionKeyList);
  for mIndex := 0 to High(Names) do
  begin
    if not SameText(Names[mIndex], AName) then
    begin
      SetLength(mList.Names, Length(mList.Names) + 1);
      SetLength(mList.Values, Length(mList.Values) + 1);
      mList.Names[High(mList.Names)] := Names[mIndex];
      mList.Values[High(mList.Values)] := Values[mIndex];
    end;
  end;
  Result := mList;
end;

end.
