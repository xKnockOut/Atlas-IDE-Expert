/// <summary>Reihenfolge der Reiter im Editorfenster: Die IDE nennt nur die Beschriftungen (Dateiname ohne Pfad, mit
/// oder ohne Endung, ggf. mit Markierung wie „*“). Daraus ordnet TAtlasEditorTabOrder die Dateien der offenen Puffer;
/// genutzt von „Fortsetzen“ der Willkommensseite und vom IDE-Zustand für KI-Assistenten (#2050).</summary>
unit Atlas.ToolsApi.Editor.TabOrder;

interface

type
  TAtlasEditorTabOrder = class
  public
    /// <summary>Beschriftung eines Reiters ohne Markierungen (z. B. „*“ für geändert) und Leerraum.</summary>
    class function CaptionName(const ACaption: string): string; static;
    /// <summary>Dateien in der Reihenfolge der Reiterbeschriftungen ACaptions; nicht zuordenbare bleiben in ihrer
    /// Reihenfolge dahinter.</summary>
    class function Order(const AFiles, ACaptions: TArray<string>): TArray<string>; static;
    /// <summary>Die Datei zu jeder Beschriftung in ACaptions (gleiche Länge und Reihenfolge); '' ohne Zuordnung
    /// (#563). Gleich benannte Dateien in verschiedenen Ordnern vergibt sie wie Order der Reihe nach.</summary>
    class function Assign(const AFiles, ACaptions: TArray<string>): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Passt die Datei AFile zur Beschriftung AName (mit oder ohne Endung)?</summary>
function Matches(const AFile, AName: string): Boolean;
var
  mName: string;
begin
  // Pfade mit „\“ auch dort, wo die Tests nicht unter Windows laufen.
  mName := ExtractFileName(AFile.Replace('\', PathDelim).Replace('/', PathDelim));
  Result := SameText(mName, AName) or SameText(ChangeFileExt(mName, ''), AName);
end;

class function TAtlasEditorTabOrder.CaptionName(const ACaption: string): string;
begin
  Result := Trim(ACaption);
  while (Result <> '') and CharInSet(Result[Length(Result)], ['*', ' ']) do
  begin
    Delete(Result, Length(Result), 1);
  end;
  while (Result <> '') and CharInSet(Result[1], ['*', ' ', '&']) do
  begin
    Delete(Result, 1, 1);
  end;
end;

/// <summary>Index der Datei in AFiles zu jeder Beschriftung (gleiche Länge und Reihenfolge), -1 ohne Zuordnung.
/// Gleich benannte Dateien in verschiedenen Ordnern: die erste noch nicht vergebene.</summary>
function AssignedIndexes(const AFiles, ACaptions: TArray<string>; out AUsed: TArray<Boolean>): TArray<Integer>;
var
  mName: string;
  mCaption, mIndex: Integer;
begin
  SetLength(Result, Length(ACaptions));
  SetLength(AUsed, Length(AFiles));
  for mCaption := 0 to High(ACaptions) do
  begin
    Result[mCaption] := -1;
    mName := TAtlasEditorTabOrder.CaptionName(ACaptions[mCaption]);
    mIndex := 0;
    while (mName <> '') and (Result[mCaption] < 0) and (mIndex <= High(AFiles)) do
    begin
      if not AUsed[mIndex] and Matches(AFiles[mIndex], mName) then
      begin
        AUsed[mIndex] := True;
        Result[mCaption] := mIndex;
      end;
      Inc(mIndex);
    end;
  end;
end;

class function TAtlasEditorTabOrder.Order(const AFiles, ACaptions: TArray<string>): TArray<string>;
var
  mUsed: TArray<Boolean>;
  mAssigned: TArray<Integer>;
  mIndex: Integer;
begin
  Result := nil;
  mAssigned := AssignedIndexes(AFiles, ACaptions, mUsed);
  for mIndex in mAssigned do
  begin
    if mIndex >= 0 then
    begin
      Result := Result + [AFiles[mIndex]];
    end;
  end;
  for mIndex := 0 to High(AFiles) do
  begin
    if not mUsed[mIndex] then
    begin
      Result := Result + [AFiles[mIndex]];
    end;
  end;
end;

class function TAtlasEditorTabOrder.Assign(const AFiles, ACaptions: TArray<string>): TArray<string>;
var
  mUsed: TArray<Boolean>;
  mAssigned: TArray<Integer>;
  mCaption: Integer;
begin
  mAssigned := AssignedIndexes(AFiles, ACaptions, mUsed);
  SetLength(Result, Length(ACaptions));
  for mCaption := 0 to High(ACaptions) do
  begin
    Result[mCaption] := '';
    if mAssigned[mCaption] >= 0 then
    begin
      Result[mCaption] := AFiles[mAssigned[mCaption]];
    end;
  end;
end;

end.
