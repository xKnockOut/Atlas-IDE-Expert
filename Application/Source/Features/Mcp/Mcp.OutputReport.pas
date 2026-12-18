/// <summary>MCP-Werkzeug find_output_source: eingefügte Ausgabe auf die Muster zurückführen, die sie erzeugt haben
/// können.</summary>
/// <remarks>
/// MCP-Werkzeug find_output_source (#2613): eingefügte Ausgabe (Logzeile, Meldung, Stapelauszug) auf die Muster
/// zurückführen, die sie erzeugt haben können. Sammeln, Merken und Abgleich macht TOutputSourceService
/// (Semantics.OutputSource) über alle Projekt-Units ohne Bibliotheken; hier Argumente und der Text je
/// Eingabezeile: Muster mit Datei:Zeile:Spalte, eingesetzte Werte und bei Texttabellen die andere Sprache.</remarks>
unit Mcp.OutputReport;

interface

uses
  System.JSON,
  Atlas.Common.Semantics.OutputSource;

type
  /// <summary>Argumente von find_output_source.</summary>
  TMcpOutputRequest = record
    /// <summary>Eingefügte Ausgabe, eine oder mehrere Zeilen.</summary>
    Text: string;
    /// <summary>Nur Units, deren Dateiname diesen Text enthält; '' = alle.</summary>
    UnitFilter: string;
    /// <summary>Höchstzahl der Muster je Zeile.</summary>
    Limit: Integer;
    /// <summary>Aus text, unit und limit (1–50, Vorgabe 5); EMcpToolError ohne text oder bei falschem limit.
    /// </summary>
    class function FromArguments(const AArguments: TJSONObject): TMcpOutputRequest; static;
  end;

  TMcpOutputReport = class
  public const
    cDefaultLimit = 5;
    cMaxLimit = 50;
    /// <summary>Höchstzahl der Eingabezeilen.</summary>
    cMaxLines = 50;
  public
    /// <summary>Muster je Eingabezeile; EMcpToolError ohne AService (kein Projekt).</summary>
    class function Report(AService: TOutputSourceService; const ARequest: TMcpOutputRequest): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Lines,
  Mcp.Server;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TOutputReportText = (LimitInvalid, LineHeader, Patterns, NoPattern, More, Partner, Values, Summary, Unavailable);

const
  cTexts: array[TOutputReportText] of TAtlasText = (
    (De: 'limit muss zwischen 1 und %d liegen.'; En: 'limit must be between 1 and %d.'),
    (De: 'Zeile %d: %s'; En: 'Line %d: %s'),
    (De: '%d Muster passen:'; En: '%d patterns match:'),
    (De: 'Kein Muster in %d Units des Projekts erzeugt diese Zeile.';
    En: 'No pattern in %d project units produces this line.'),
    (De: '… und %d weitere'; En: '… and %d more'),
    (De: 'andere Sprache: ''%s'''; En: 'other language: ''%s'''),
    (De: 'Werte: %s'; En: 'values: %s'),
    (De: '%d Muster aus %d Units geprüft.'; En: '%d patterns from %d units checked.'),
    (De: 'Die Suche nach der Stelle einer Ausgabe ist ohne Projekt nicht verfügbar.';
    En: 'Tracing output to its source is not available without a project.'));

class function TMcpOutputRequest.FromArguments(const AArguments: TJSONObject): TMcpOutputRequest;
begin
  Result := Default(TMcpOutputRequest);
  Result.Text := TMcpArgs.RequiredString(AArguments, 'text');
  Result.UnitFilter := Trim(TMcpArgs.OptionalString(AArguments, 'unit'));
  if not AArguments.TryGetValue<Integer>('limit', Result.Limit) then
  begin
    Result.Limit := TMcpOutputReport.cDefaultLimit;
  end;
  if (Result.Limit < 1) or (Result.Limit > TMcpOutputReport.cMaxLimit) then
  begin
    raise EMcpToolError.Create(cTexts[TOutputReportText.LimitInvalid].Fmt([TMcpOutputReport.cMaxLimit]));
  end;
end;

procedure AddMatch(ALines: TStrings; const AMatch: TOutputMatch);
var
  mLine: string;
begin
  mLine := Format('  %s:%d:%d: ''%s''', [AMatch.Pattern.FileName, AMatch.Pattern.Position.Line + 1,
    AMatch.Pattern.Position.Character + 1, AMatch.Pattern.Text]);
  if Length(AMatch.Values) > 0 then
  begin
    mLine := mLine + ' | ' + cTexts[TOutputReportText.Values].Fmt([AMatch.ValuesText]);
  end;
  if AMatch.Pattern.Partner <> '' then
  begin
    mLine := mLine + ' | ' + cTexts[TOutputReportText.Partner].Fmt([AMatch.Pattern.Partner]);
  end;
  ALines.Add(mLine);
end;

procedure AddLine(ALines: TStrings; const AFound: TArray<TOutputMatch>; AUnits, ALimit: Integer);
var
  mIndex: Integer;
begin
  if Length(AFound) = 0 then
  begin
    ALines.Add('  ' + cTexts[TOutputReportText.NoPattern].Fmt([AUnits]));
    Exit;
  end;
  ALines.Add('  ' + cTexts[TOutputReportText.Patterns].Fmt([Length(AFound)]));
  for mIndex := 0 to High(AFound) do
  begin
    if mIndex >= ALimit then
    begin
      ALines.Add('  ' + cTexts[TOutputReportText.More].Fmt([Length(AFound) - mIndex]));
      Break;
    end;
    AddMatch(ALines, AFound[mIndex]);
  end;
end;

/// <summary>Nicht leere Zeilen der Eingabe, getrimmt, höchstens cMaxLines.</summary>
function InputLines(const AText: string): TArray<string>;
var
  mLine: string;
begin
  Result := nil;
  for mLine in TTextLines.SplitLines(AText) do
  begin
    if (mLine.Trim <> '') and (Length(Result) < TMcpOutputReport.cMaxLines) then
    begin
      Result := Result + [mLine.Trim];
    end;
  end;
end;

class function TMcpOutputReport.Report(AService: TOutputSourceService; const ARequest: TMcpOutputRequest): string;
var
  mInput: TArray<string>;
  mFound: TArray<TArray<TOutputMatch>>;
  mLines: TStringList;
  mIndex, mUnits, mPatterns: Integer;
begin
  if AService = nil then
  begin
    raise EMcpToolError.Create(cTexts[TOutputReportText.Unavailable].Text);
  end;
  mInput := InputLines(ARequest.Text);
  mFound := AService.Find(mInput, ARequest.UnitFilter, mUnits, mPatterns);
  mLines := TStringList.Create;
  try
    for mIndex := 0 to High(mInput) do
    begin
      mLines.Add(cTexts[TOutputReportText.LineHeader].Fmt([mIndex + 1, mInput[mIndex]]));
      AddLine(mLines, mFound[mIndex], mUnits, ARequest.Limit);
    end;
    mLines.Add(cTexts[TOutputReportText.Summary].Fmt([mPatterns, mUnits]));
    Result := mLines.Text.TrimRight;
  finally
    mLines.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Mcp.OutputReport', cTexts);

end.
