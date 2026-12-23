/// <summary>Gibt das Ergebnis der Doku-Abdeckung als Markdown-Bericht oder als JSON für get_doc_coverage und
/// --doc-coverage aus.</summary>
/// <remarks>
/// Bericht zur Doku-Abdeckung (#2428) für get_doc_coverage und --doc-coverage.
///
/// Markdown: Überschrift mit Abdeckung gesamt, Tabelle je Ordner (bei nur einem Ordner je Unit), darunter die
/// Lücken nach Verwendungen mit Ort Datei:Zeile und „… N weitere“ über das Limit hinaus.
///
/// JSON (Format 1, Zeilen ab 1; visibility published, public, protected oder all, kind auch unit für den Unit-Kopf):
///   {"format": 1, "visibility": "public", "total": 3398, "documented": 2412, "percent": 71.0,
///    "folders": [{"name": "Index", "total": 120, "documented": 106, "percent": 88.3}],
///    "units": [{"name": "Atlas.Common.Index.Contract", …}],
///    "gapCount": 986,
///    "gaps": [{"name": "TIndexSymbol.QualifiedName", "kind": "method", "signature": "function QualifiedName: string",
///              "file": "Index/Atlas.Common.Index.Contract.pas", "line": 88, "references": 142}]}</remarks>
unit Atlas.Common.DocCoverage.Report;

interface

uses
  Atlas.Common.DocCoverage.Analysis;

type
  TDocCoverageReport = class
  public const
    cFormat = 1;
  public
    /// <summary>Markdown-Bericht; ATitle z. B. Package oder Ordner ('' = ohne).</summary>
    class function Markdown(const AResult: TDocCoverageResult; const ATitle: string;
      AVisibility: TDocCoverageVisibility): string; static;
    /// <summary>Daten wie im Kopf der Unit.</summary>
    class function Json(const AResult: TDocCoverageResult; AVisibility: TDocCoverageVisibility): string; static;
    /// <summary>Abdeckung als ganze Prozent, abgerundet (99,6 % bleibt 99 %).</summary>
    class function WholePercent(APercent: Double): Integer; static;
    /// <summary>Abdeckung in Prozent mit einer Nachkommastelle, abgerundet (99,96 % bleibt 99,9 %).</summary>
    class function TenthsPercent(APercent: Double): Double; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  System.JSON,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TDocCoverageReportText = (Heading, Folder, UnitName, Coverage, Documented, Members, GapsHeading, References, Name,
    Kind, Location, More, NoGaps, Of_);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TDocCoverageReportText] of TAtlasText = (
    (De: 'Doku-Abdeckung'; En: 'Documentation coverage'),
    (De: 'Ordner'; En: 'Folder'),
    (De: 'Unit'; En: 'Unit'),
    (De: 'Abdeckung'; En: 'Coverage'),
    (De: 'Dokumentiert'; En: 'Documented'),
    (De: 'Mitglieder'; En: 'Members'),
    (De: 'Wichtigste Lücken (nach Verwendungen)'; En: 'Most important gaps (by references)'),
    (De: 'Verwendungen'; En: 'References'),
    (De: 'Name'; En: 'Name'),
    (De: 'Art'; En: 'Kind'),
    (De: 'Ort'; En: 'Location'),
    (De: '… %d weitere'; En: '… %d more'),
    (De: 'Keine Lücken.'; En: 'No gaps.'),
    (De: 'von'; En: 'of'));

  cVisibilities: array[TDocCoverageVisibility] of string = ('published', 'public, published',
    'protected, public, published', 'all');
  /// <summary>Zuschlag vor dem Abrunden gegen Rundungsfehler (3 von 4 = 74,99999…).</summary>
  cRoundingSlack = 1E-9;

class function TDocCoverageReport.WholePercent(APercent: Double): Integer;
begin
  Result := Floor(APercent + cRoundingSlack);
end;

class function TDocCoverageReport.TenthsPercent(APercent: Double): Double;
begin
  Result := Floor(APercent * 10 + cRoundingSlack) / 10;
end;

function CountRow(const ACount: TDocCoverageCount): string;
begin
  Result := Format('| %s | %d %% | %d | %d |', [ACount.Name, TDocCoverageReport.WholePercent(ACount.Percent),
    ACount.Documented, ACount.Total]) + sLineBreak;
end;

function CountTable(const ACounts: TArray<TDocCoverageCount>; AFirstColumn: TDocCoverageReportText): string;
var
  mCount: TDocCoverageCount;
begin
  Result := Format('| %s | %s | %s | %s |', [cTexts[AFirstColumn].Text,
    cTexts[TDocCoverageReportText.Coverage].Text, cTexts[TDocCoverageReportText.Documented].Text,
    cTexts[TDocCoverageReportText.Members].Text]) + sLineBreak + '|---|---:|---:|---:|' + sLineBreak;
  for mCount in ACounts do
  begin
    Result := Result + CountRow(mCount);
  end;
end;

function GapTable(const AResult: TDocCoverageResult): string;
var
  mGap: TDocGap;
begin
  if AResult.Gaps = nil then
  begin
    Exit(cTexts[TDocCoverageReportText.NoGaps].Text + sLineBreak);
  end;
  Result := Format('| %s | %s | %s | %s |', [cTexts[TDocCoverageReportText.References].Text,
    cTexts[TDocCoverageReportText.Name].Text, cTexts[TDocCoverageReportText.Kind].Text,
    cTexts[TDocCoverageReportText.Location].Text]) + sLineBreak + '|---:|---|---|---|' + sLineBreak;
  for mGap in AResult.Gaps do
  begin
    Result := Result + Format('| %d | `%s` | %s | %s:%d |', [mGap.References, mGap.Name, mGap.Kind, mGap.FileName,
      mGap.Line]) + sLineBreak;
  end;
  if AResult.GapCount > Length(AResult.Gaps) then
  begin
    Result := Result + sLineBreak + cTexts[TDocCoverageReportText.More].Fmt([AResult.GapCount -
      Length(AResult.Gaps)]) + sLineBreak;
  end;
end;

class function TDocCoverageReport.Markdown(const AResult: TDocCoverageResult; const ATitle: string;
  AVisibility: TDocCoverageVisibility): string;
var
  mTitle: string;
begin
  mTitle := cTexts[TDocCoverageReportText.Heading].Text;
  if ATitle <> '' then
  begin
    mTitle := mTitle + ' ' + ATitle;
  end;
  Result := Format('# %s (%s): %d %% (%d %s %d)', [mTitle, cVisibilities[AVisibility],
    WholePercent(AResult.Percent), AResult.Documented, cTexts[TDocCoverageReportText.Of_].Text, AResult.Total]) + sLineBreak +
    sLineBreak;
  if Length(AResult.Folders) > 1 then
  begin
    Result := Result + CountTable(AResult.Folders, TDocCoverageReportText.Folder);
  end
  else
  begin
    Result := Result + CountTable(AResult.Units, TDocCoverageReportText.UnitName);
  end;
  Result := Result + sLineBreak + '## ' + cTexts[TDocCoverageReportText.GapsHeading].Text + sLineBreak + sLineBreak +
    GapTable(AResult);
end;

function CountsJson(const ACounts: TArray<TDocCoverageCount>): TJSONArray;
var
  mCount: TDocCoverageCount;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mCount in ACounts do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('name', mCount.Name);
    mItem.AddPair('total', TJSONNumber.Create(mCount.Total));
    mItem.AddPair('documented', TJSONNumber.Create(mCount.Documented));
    mItem.AddPair('percent', TJSONNumber.Create(TDocCoverageReport.TenthsPercent(mCount.Percent)));
  end;
end;

function GapsJson(const AGaps: TArray<TDocGap>): TJSONArray;
var
  mGap: TDocGap;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mGap in AGaps do
  begin
    mItem := TJSONObject.Create;
    Result.AddElement(mItem);
    mItem.AddPair('name', mGap.Name);
    mItem.AddPair('kind', mGap.Kind);
    mItem.AddPair('signature', mGap.Signature);
    mItem.AddPair('file', mGap.FileName);
    mItem.AddPair('line', TJSONNumber.Create(mGap.Line));
    mItem.AddPair('references', TJSONNumber.Create(mGap.References));
  end;
end;

class function TDocCoverageReport.Json(const AResult: TDocCoverageResult;
  AVisibility: TDocCoverageVisibility): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('visibility', TDocCoverageOptions.VisibilityName(AVisibility));
    mRoot.AddPair('total', TJSONNumber.Create(AResult.Total));
    mRoot.AddPair('documented', TJSONNumber.Create(AResult.Documented));
    mRoot.AddPair('percent', TJSONNumber.Create(TenthsPercent(AResult.Percent)));
    mRoot.AddPair('folders', CountsJson(AResult.Folders));
    mRoot.AddPair('units', CountsJson(AResult.Units));
    mRoot.AddPair('gapCount', TJSONNumber.Create(AResult.GapCount));
    mRoot.AddPair('gaps', GapsJson(AResult.Gaps));
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.DocCoverage.Report', cTexts);

end.
