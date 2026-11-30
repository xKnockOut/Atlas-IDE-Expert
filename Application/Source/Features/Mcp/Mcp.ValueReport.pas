unit Mcp.ValueReport;

// MCP-Werkzeug find_value (#2607): Fundstellen eines Werts in den Units des Projekts, gleich wie er geschrieben
// ist (dezimal, $hex, %binär, #Zeichen, RGB(…), benannte Farbe, Konstante, konstanter Ausdruck). Die Suche selbst
// macht TValueSearch; hier nur Argumente, Auswahl der Units (ohne Bibliotheken, wahlweise nach Dateiname) und der
// Text je Fundstelle mit Datei:Zeile:Spalte, Schreibweise und Quelltextzeile.

interface

uses
  System.JSON,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.References;

type
  /// <summary>Argumente von find_value.</summary>
  TMcpValueRequest = record
    /// <summary>Gesuchter Wert, wie eingegeben.</summary>
    Value: string;
    /// <summary>Auch Systemfarben (clBtnFace …) mit diesem Standardwert.</summary>
    SystemColors: Boolean;
    /// <summary>Nur Units, deren Dateiname diesen Text enthält; '' = alle.</summary>
    UnitFilter: string;
    /// <summary>Aus value, systemColors und unit; EMcpToolError ohne value.</summary>
    class function FromArguments(const AArguments: TJSONObject): TMcpValueRequest; static;
  end;

  TMcpValueReport = class
  public const
    /// <summary>Höchstzahl der gezeigten Fundstellen.</summary>
    cMaxHits = 200;
  public
    /// <summary>Fundstellen von ARequest in den Projekt-Units von AIndex, gelesen über AReadText;
    /// EMcpToolError, wenn der Wert nicht lesbar ist.</summary>
    class function Report(const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
      const ARequest: TMcpValueRequest): string; static;
    /// <summary>"15790320 ($00F0F0F0)": Wert dezimal und hexadezimal, negative 32-Bit-Werte mit 8 Stellen.
    /// </summary>
    class function ValueText(AValue: Int64): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Common.Semantics.ValueSearch,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Mcp.Server,
  Mcp.ReferenceReport;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TValueReportText = (Invalid, Hits, NoHits, More);

const
  cTexts: array[TValueReportText] of TAtlasText = (
    (De: 'Kein Wert in "%s": %s'; En: 'No value in "%s": %s'),
    (De: '%d Fundstellen für %s in %d Units:'; En: '%d occurrences of %s in %d units:'),
    (De: 'Keine Fundstellen für %s in %d Units des Projekts.'; En: 'No occurrences of %s in %d project units.'),
    (De: '… und %d weitere; mit unit eingrenzen.'; En: '… and %d more; narrow down with unit.'));

  cLow32 = -2147483648;
  cMask32 = $FFFFFFFF;

class function TMcpValueRequest.FromArguments(const AArguments: TJSONObject): TMcpValueRequest;
begin
  Result := Default(TMcpValueRequest);
  Result.Value := TMcpArgs.RequiredString(AArguments, 'value');
  Result.UnitFilter := Trim(TMcpArgs.OptionalString(AArguments, 'unit'));
  if not AArguments.TryGetValue<Boolean>('systemColors', Result.SystemColors) then
  begin
    Result.SystemColors := False;
  end;
end;

class function TMcpValueReport.ValueText(AValue: Int64): string;
begin
  if (AValue < 0) and (AValue >= cLow32) then
  begin
    Result := Format('%d ($%s)', [AValue, IntToHex(AValue and cMask32, 8)]);
  end
  else
  begin
    Result := Format('%d ($%s)', [AValue, IntToHex(AValue, 1)]);
  end;
end;

/// <summary>Projekt-Units (ohne Bibliotheken), deren Dateiname zu AFilter passt, nach Dateiname.</summary>
function ProjectFiles(const AIndex: ISymbolIndex; const AFilter: string): TArray<string>;
var
  mUnit: TUnitIndex;
  mFiles: TList<string>;
begin
  mFiles := TList<string>.Create;
  try
    for mUnit in AIndex.Units do
    begin
      if not mUnit.Library_ and TMcpReferenceReport.UnitMatches(mUnit.FileName, AFilter) then
      begin
        mFiles.Add(mUnit.FileName);
      end;
    end;
    mFiles.Sort(TComparer<string>.Construct(
      function(const A, B: string): Integer
      begin
        Result := CompareText(A, B);
        if Result = 0 then
        begin
          Result := CompareStr(A, B);
        end;
      end));
    Result := mFiles.ToArray;
  finally
    mFiles.Free;
  end;
end;

/// <summary>Zeile je Fundstelle in ALines, bis cMaxHits Zeilen; liefert die Zahl der Fundstellen.</summary>
function AddHits(ALines: TStrings; const AFileName, AText: string; const AHits: TArray<TValueHit>): Integer;
var
  mHit: TValueHit;
  mSource: TArray<string>;
begin
  Result := Length(AHits);
  if Result = 0 then
  begin
    Exit;
  end;
  mSource := TTextLines.SplitAtLineFeed(AText);
  for mHit in AHits do
  begin
    if ALines.Count > TMcpValueReport.cMaxHits then
    begin
      Break;
    end;
    ALines.Add(Format('%s:%d:%d: %s (%s) | %s', [AFileName, mHit.Range.StartPos.Line + 1,
      mHit.Range.StartPos.Character + 1, mHit.Text, TValueSearch.FormName(mHit), Trim(TTextLines.LineAt(mSource, mHit.Range.StartPos.Line))]));
  end;
end;

class function TMcpValueReport.Report(const AIndex: ISymbolIndex; const AReadText: TReferenceReadText;
  const ARequest: TMcpValueRequest): string;
var
  mConstants: TValueConstants;
  mQuery: TValueQuery;
  mError, mFile, mText: string;
  mFiles: TArray<string>;
  mLines: TStringList;
  mCount, mUnits, mFound: Integer;
begin
  mLines := nil;
  mConstants := TValueConstants.Create(AIndex);
  try
    if not TValueQuery.TryParse(ARequest.Value, mConstants, mQuery, mError) then
    begin
      raise EMcpToolError.Create(cTexts[TValueReportText.Invalid].Fmt([ARequest.Value.Trim, mError]));
    end;
    mQuery.SystemColors := ARequest.SystemColors;
    mLines := TStringList.Create;
    mFiles := ProjectFiles(AIndex, ARequest.UnitFilter);
    mCount := 0;
    mUnits := 0;
    for mFile in mFiles do
    begin
      if AReadText(mFile, mText) then
      begin
        mFound := AddHits(mLines, mFile, mText, TValueSearch.Find(mText, mQuery, mConstants));
        Inc(mCount, mFound);
        if mFound > 0 then
        begin
          Inc(mUnits);
        end;
      end;
    end;
    if mCount = 0 then
    begin
      Exit(cTexts[TValueReportText.NoHits].Fmt([ValueText(mQuery.Value), Length(mFiles)]));
    end;
    while mLines.Count > cMaxHits do
    begin
      mLines.Delete(mLines.Count - 1);
    end;
    if mCount > mLines.Count then
    begin
      mLines.Add(cTexts[TValueReportText.More].Fmt([mCount - mLines.Count]));
    end;
    mLines.Insert(0, cTexts[TValueReportText.Hits].Fmt([mCount, ValueText(mQuery.Value), mUnits]));
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
    mConstants.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.ValueReport', cTexts);

end.
