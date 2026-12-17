/// <summary>Codeausschnitt um eine Zeile für Vorschauen (Lesezeichen, Notizen), ohne VCL und Open Tools API.</summary>
/// <remarks>
/// Codeausschnitt um eine Zeile für Vorschauen (#2560: Lesezeichen, Notizen,
/// später Rundgänge und Suchtreffer), ohne VCL und Open Tools API. Cut nimmt
/// cContext Zeilen vor und nach der Zeile (am Anfang und Ende der Datei
/// entsprechend weniger), ersetzt Tabs durch Leerzeichen bis zur nächsten
/// Tabulatorstelle, nimmt die gemeinsame Einrückung heraus und kürzt Zeilen
/// über cMaxColumns Zeichen mit „…“. Der Titel ist die Methode, in deren Rumpf
/// die Zeile steht (TAtlasMethodToggle.BodyAt), außerhalb jeder Methode leer.
/// FromAnchor zeigt für eine nicht mehr gefundene Stelle die gemerkten Zeilen
/// des Ankers (Inhalt und Nachbarn, ohne Einrückung) statt falschen Codes.
/// </remarks>
unit Atlas.Plugin.Editor.CodeSnippet;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.Contract.Anchors,
  Atlas.Plugin.Editor.MethodToggle;

type
  /// <summary>Liegt in Atlas.Plugin.Editor.Contract.</summary>
  TAtlasCodeSnippet = Atlas.Plugin.Editor.Contract.TAtlasCodeSnippet;

  TAtlasCodeSnippets = class
  public const
    /// <summary>Zeilen vor und nach der Zeile.</summary>
    cContext = 4;
    /// <summary>Abstand der Tabulatorstellen.</summary>
    cTabWidth = 4;
    /// <summary>Längere Zeilen werden gekürzt.</summary>
    cMaxColumns = 100;
    /// <summary>Zeichen am Ende einer gekürzten Zeile.</summary>
    cEllipsis = #$2026;
  public
    /// <summary>Tabs durch Leerzeichen bis zur nächsten Stelle (ATabWidth) ersetzen.</summary>
    class function ExpandTabs(const ALine: string; ATabWidth: Integer): string; static;
    /// <summary>Auf AMax Zeichen kürzen, das letzte ist dann cEllipsis; ohne Leerraum am Ende.</summary>
    class function Shorten(const ALine: string; AMax: Integer): string; static;
    /// <summary>Gemeinsame führende Leerzeichen aller nicht leeren Zeilen entfernen.</summary>
    class function Dedent(const ALines: TArray<string>): TArray<string>; static;
    /// <summary>Ausschnitt um ALine (0-basiert) aus ALines; APlaces für den Titel (darf leer sein). Leer, wenn
    /// ALine außerhalb des Textes liegt.</summary>
    class function Cut(const ALines: TArray<string>; const APlaces: TArray<TAtlasMethodPlace>;
      ALine: Integer): TAtlasCodeSnippet; overload; static;
    /// <summary>Wie oben aus einem ganzen Text; bestimmt die Methoden selbst.</summary>
    class function Cut(const AText: string; ALine: Integer): TAtlasCodeSnippet; overload; static;
    /// <summary>Die gemerkten Zeilen von AAnchor (Nachbarn davor, Zeile, Nachbarn danach) an ihrer letzten
    /// bekannten Stelle; leer ohne Inhalt.</summary>
    class function FromAnchor(const AAnchor: TAtlasLineAnchor): TAtlasCodeSnippet; static;
  end;

implementation

uses
  Atlas.Plugin.Editor.LineAnchor;

{ TAtlasCodeSnippets }

class function TAtlasCodeSnippets.ExpandTabs(const ALine: string; ATabWidth: Integer): string;
var
  mBuilder: TStringBuilder;
  mChar: Char;
begin
  if (Pos(#9, ALine) = 0) or (ATabWidth < 1) then
  begin
    Exit(ALine);
  end;
  mBuilder := TStringBuilder.Create;
  try
    for mChar in ALine do
    begin
      if mChar = #9 then
      begin
        mBuilder.Append(' ', ATabWidth - mBuilder.Length mod ATabWidth);
      end
      else
      begin
        mBuilder.Append(mChar);
      end;
    end;
    Result := mBuilder.ToString;
  finally
    mBuilder.Free;
  end;
end;

class function TAtlasCodeSnippets.Shorten(const ALine: string; AMax: Integer): string;
begin
  Result := ALine.TrimRight;
  if (AMax > 0) and (Length(Result) > AMax) then
  begin
    Result := Copy(Result, 1, AMax - 1).TrimRight + cEllipsis;
  end;
end;

function LeadingSpaces(const ALine: string): Integer;
begin
  Result := 0;
  while (Result < Length(ALine)) and (ALine[Result + 1] = ' ') do
  begin
    Inc(Result);
  end;
end;

class function TAtlasCodeSnippets.Dedent(const ALines: TArray<string>): TArray<string>;
var
  mIndex, mCommon, mSpaces: Integer;
begin
  mCommon := -1;
  for mIndex := 0 to High(ALines) do
  begin
    if ALines[mIndex].Trim = '' then
    begin
      Continue;
    end;
    mSpaces := LeadingSpaces(ALines[mIndex]);
    if (mCommon < 0) or (mSpaces < mCommon) then
    begin
      mCommon := mSpaces;
    end;
  end;
  Result := nil;
  SetLength(Result, Length(ALines));
  for mIndex := 0 to High(ALines) do
  begin
    if mCommon > 0 then
    begin
      Result[mIndex] := Copy(ALines[mIndex], mCommon + 1, MaxInt);
    end
    else
    begin
      Result[mIndex] := ALines[mIndex];
    end;
  end;
end;

class function TAtlasCodeSnippets.Cut(const ALines: TArray<string>; const APlaces: TArray<TAtlasMethodPlace>;
  ALine: Integer): TAtlasCodeSnippet;
var
  mFirst, mLast, mIndex: Integer;
  mPlace: TAtlasMethodPlace;
  mCut: TArray<string>;
begin
  Result := TAtlasCodeSnippet.None;
  if (ALine < 0) or (ALine > High(ALines)) then
  begin
    Exit;
  end;
  mFirst := ALine - cContext;
  if mFirst < 0 then
  begin
    mFirst := 0;
  end;
  mLast := ALine + cContext;
  if mLast > High(ALines) then
  begin
    mLast := High(ALines);
  end;
  mCut := nil;
  SetLength(mCut, mLast - mFirst + 1);
  for mIndex := mFirst to mLast do
  begin
    mCut[mIndex - mFirst] := ExpandTabs(ALines[mIndex], cTabWidth);
  end;
  mCut := Dedent(mCut);
  for mIndex := 0 to High(mCut) do
  begin
    mCut[mIndex] := Shorten(mCut[mIndex], cMaxColumns);
  end;
  Result.Lines := mCut;
  Result.FirstLine := mFirst + 1;
  Result.Marked := ALine - mFirst;
  if TAtlasMethodToggle.BodyAt(APlaces, ALine, mPlace) then
  begin
    Result.Title := mPlace.Name;
  end;
end;

class function TAtlasCodeSnippets.Cut(const AText: string; ALine: Integer): TAtlasCodeSnippet;
begin
  Result := Cut(TAtlasLineAnchors.Lines(AText), TAtlasMethodToggle.Places(AText), ALine);
end;

class function TAtlasCodeSnippets.FromAnchor(const AAnchor: TAtlasLineAnchor): TAtlasCodeSnippet;
var
  mIndex: Integer;
  mLines: TArray<string>;
begin
  Result := TAtlasCodeSnippet.None;
  if (AAnchor.Text = '') and (Length(AAnchor.Before) = 0) and (Length(AAnchor.After) = 0) then
  begin
    Exit;
  end;
  mLines := nil;
  // Before steht mit der nächsten Zeile zuerst.
  for mIndex := High(AAnchor.Before) downto 0 do
  begin
    mLines := mLines + [Shorten(AAnchor.Before[mIndex], cMaxColumns)];
  end;
  mLines := mLines + [Shorten(AAnchor.Text, cMaxColumns)];
  for mIndex := 0 to High(AAnchor.After) do
  begin
    mLines := mLines + [Shorten(AAnchor.After[mIndex], cMaxColumns)];
  end;
  Result.Lines := mLines;
  Result.Marked := Length(AAnchor.Before);
  Result.FirstLine := AAnchor.Line + 1 - Length(AAnchor.Before);
end;

end.
