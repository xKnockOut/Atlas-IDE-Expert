/// <summary>Bericht zur Auflösungsgüte als Markdown und JSON.</summary>
/// <remarks>
/// Bericht zur Auflösungsgüte (#3958) für get_index_coverage section=resolution.
///
/// Markdown: Überschrift mit dem Anteil eindeutig aufgelöster Verwendungen, Zahl unsicher und unaufgelöst, Tabelle
/// der Gründe (häufigste zuerst), Tabelle der Units mit der geringsten Auflösung und Hinweise (fehlende Units stehen
/// in section=gaps; vor rename_symbol diese Units nachsehen).
///
/// JSON (Format 1):
///   {"format": 1, "section": "resolution", "generation": 7, "unitCount": 3, "unreadable": 0,
///    "total": {"usages": 1000, "sure": 960, "uncertain": 10, "unresolved": 30, "sharePermille": 960,
///              "reasons": {"unknownType": 0, "with": 21, ...}},
///    "units": [{"unit": "UKasseDruck", "file": "C:\\P\\UKasseDruck.pas", "usages": 100, ..., "reasons": {...},
///               "topReasons": ["with", "missingUnit"]}]}
/// Gründe: unknownType, with, ambiguous, generic, inactiveBranch, missingUnit, unknownName. sharePermille ist
/// abgerundet (999 heißt: nicht alle eindeutig).</remarks>
unit Atlas.Common.Semantics.ResolutionCoverage.Report;

interface

uses
  Atlas.Common.Semantics.ResolutionCoverage;

type
  TResolutionCoverageReport = class
  public const
    cFormat = 1;
    /// <summary>Höchstzahl der Units in der Tabelle, wenn der Aufrufer nichts vorgibt.</summary>
    cDefaultLimit = 50;
    /// <summary>Gründe je Unit in der Tabelle und in topReasons.</summary>
    cTopReasons = 2;
  public
    /// <summary>Markdown; ALimit = 0: cDefaultLimit Units, negativ: alle.</summary>
    class function Markdown(const AResult: TResolutionCoverage; ALimit: Integer): string; static;
    /// <summary>JSON mit allen Zahlen; ALimit wie bei Markdown.</summary>
    class function Json(const AResult: TResolutionCoverage; ALimit: Integer): string; static;
    /// <summary>Kennung des Grundes für JSON: unknownType, with, ambiguous, generic, inactiveBranch, missingUnit,
    /// unknownName.</summary>
    class function ReasonName(AReason: TResolutionReason): string; static;
    /// <summary>Grund in der Sprache des Prozesses.</summary>
    class function ReasonText(AReason: TResolutionReason): string; static;
    /// <summary>Anteil eindeutig aufgelöster Verwendungen mit einer Nachkommastelle, abgerundet: „96,2 %“.</summary>
    class function PercentText(const AUnit: TUnitResolution): string; static;
    /// <summary>Anteil in Promille, abgerundet; 1000 ohne Verwendungen.</summary>
    class function SharePermille(const AUnit: TUnitResolution): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TResolutionReportText = (Heading, HeadingNone, Counts, ReasonColumn, UsagesColumn, UnitsHeading, UnitColumn,
    ShareColumn, UncertainColumn, UnresolvedColumn, MainReasonsColumn, More, Unreadable, HintGaps, HintRename,
    DecimalSeparator, ReasonUnknownType, ReasonWith, ReasonAmbiguous, ReasonGeneric, ReasonInactive, ReasonMissing,
    ReasonUnknownName);

{$SCOPEDENUMS OFF}

const
  cPermille = 1000;
  cPermillePerPercent = 10;

  cTexts: array[TResolutionReportText] of TAtlasText = (
    (De: 'Auflösung: %s von %d Verwendungen eindeutig (%d Units)';
     En: 'Resolution: %s of %d usages resolved uniquely (%d units)'),
    (De: 'Auflösung: keine Verwendungen gezählt'; En: 'Resolution: no usages counted'),
    (De: 'Unsicher: %d, unaufgelöst: %d'; En: 'Uncertain: %d, unresolved: %d'),
    (De: 'Grund'; En: 'Reason'),
    (De: 'Verwendungen'; En: 'Usages'),
    (De: 'Units mit der geringsten Auflösung'; En: 'Units with the lowest resolution'),
    (De: 'Unit'; En: 'Unit'),
    (De: 'Anteil'; En: 'Share'),
    (De: 'Unsicher'; En: 'Uncertain'),
    (De: 'Unaufgelöst'; En: 'Unresolved'),
    (De: 'Hauptgründe'; En: 'Main reasons'),
    (De: '… %d weitere'; En: '… %d more'),
    (De: '%d Units konnten nicht gelesen werden.'; En: '%d units could not be read.'),
    (De: 'Hinweis: Welche Units fehlen und warum, zeigt get_index_coverage mit section "gaps".';
     En: 'Hint: Which units are missing and why is shown by get_index_coverage with section "gaps".'),
    (De: 'Hinweis: Vor rename_symbol in diesen Units die Liste „Nicht geändert, bitte prüfen“ ansehen.';
     En: 'Hint: Before rename_symbol in these units, look at the list "Not changed, please check".'),
    (De: ','; En: '.'),
    (De: 'unbekannter Ausdruckstyp (Variant, untypisierter Zeiger, Ergebnis eines Aufrufs)';
     En: 'unknown expression type (Variant, untyped pointer, result of a call)'),
    (De: 'with-Anweisung'; En: '`with` statement'),
    (De: 'unklare Überladung'; En: 'ambiguous overload'),
    (De: 'Mitglied eines Typparameters (Generika)'; En: 'member of a type parameter (generics)'),
    (De: 'inaktiver {$IFDEF}-Zweig'; En: 'inactive {$IFDEF} branch'),
    (De: 'fehlende Unit'; En: 'missing unit'),
    (De: 'unbekannter Bezeichner'; En: 'unknown identifier'));

  cReasonNames: array[TResolutionReason] of string = ('unknownType', 'with', 'ambiguous', 'generic',
    'inactiveBranch', 'missingUnit', 'unknownName');
  cReasonTexts: array[TResolutionReason] of TResolutionReportText = (TResolutionReportText.ReasonUnknownType,
    TResolutionReportText.ReasonWith, TResolutionReportText.ReasonAmbiguous, TResolutionReportText.ReasonGeneric,
    TResolutionReportText.ReasonInactive, TResolutionReportText.ReasonMissing,
    TResolutionReportText.ReasonUnknownName);

function Limited(ACount, ALimit: Integer): Integer;
begin
  Result := ALimit;
  if ALimit = 0 then
  begin
    Result := TResolutionCoverageReport.cDefaultLimit;
  end;
  if (Result < 0) or (Result > ACount) then
  begin
    Result := ACount;
  end;
end;

{ TResolutionCoverageReport }

class function TResolutionCoverageReport.ReasonName(AReason: TResolutionReason): string;
begin
  Result := cReasonNames[AReason];
end;

class function TResolutionCoverageReport.ReasonText(AReason: TResolutionReason): string;
begin
  Result := cTexts[cReasonTexts[AReason]].Text;
end;

class function TResolutionCoverageReport.SharePermille(const AUnit: TUnitResolution): Integer;
begin
  if AUnit.Usages = 0 then
  begin
    Exit(cPermille);
  end;
  Result := Integer((Int64(AUnit.Sure) * cPermille) div AUnit.Usages);
end;

class function TResolutionCoverageReport.PercentText(const AUnit: TUnitResolution): string;
var
  mPermille: Integer;
begin
  mPermille := SharePermille(AUnit);
  Result := IntToStr(mPermille div cPermillePerPercent) + cTexts[TResolutionReportText.DecimalSeparator].Text +
    IntToStr(mPermille mod cPermillePerPercent) + ' %';
end;

function MainReasons(const AUnit: TUnitResolution): string;
var
  mReason: TResolutionReason;
begin
  Result := '';
  for mReason in AUnit.TopReasons(TResolutionCoverageReport.cTopReasons) do
  begin
    if Result <> '' then
    begin
      Result := Result + ', ';
    end;
    Result := Result + Format('%s (%d)', [TResolutionCoverageReport.ReasonText(mReason), AUnit.Reasons[mReason]]);
  end;
end;

function ReasonTable(const ATotal: TUnitResolution): string;
var
  mReason: TResolutionReason;
begin
  Result := '';
  for mReason in ATotal.TopReasons(Ord(High(TResolutionReason)) + 1) do
  begin
    Result := Result + Format('| %s | %d |', [TResolutionCoverageReport.ReasonText(mReason),
      ATotal.Reasons[mReason]]) + sLineBreak;
  end;
  if Result <> '' then
  begin
    Result := Format('| %s | %s |', [cTexts[TResolutionReportText.ReasonColumn].Text,
      cTexts[TResolutionReportText.UsagesColumn].Text]) + sLineBreak + '|---|---:|' + sLineBreak + Result;
  end;
end;

function UnitTable(const AUnits: TArray<TUnitResolution>; ALimit: Integer): string;
var
  mIndex, mCount: Integer;
  mUnit: TUnitResolution;
begin
  mCount := Limited(Length(AUnits), ALimit);
  Result := '## ' + cTexts[TResolutionReportText.UnitsHeading].Text + sLineBreak + sLineBreak +
    Format('| %s | %s | %s | %s | %s | %s |', [cTexts[TResolutionReportText.UnitColumn].Text,
    cTexts[TResolutionReportText.UsagesColumn].Text, cTexts[TResolutionReportText.ShareColumn].Text,
    cTexts[TResolutionReportText.UncertainColumn].Text, cTexts[TResolutionReportText.UnresolvedColumn].Text,
    cTexts[TResolutionReportText.MainReasonsColumn].Text]) + sLineBreak + '|---|---:|---:|---:|---:|---|' +
    sLineBreak;
  for mIndex := 0 to mCount - 1 do
  begin
    mUnit := AUnits[mIndex];
    Result := Result + Format('| `%s` | %d | %s | %d | %d | %s |', [mUnit.UnitName, mUnit.Usages,
      TResolutionCoverageReport.PercentText(mUnit), mUnit.Uncertain, mUnit.Unresolved, MainReasons(mUnit)]) +
      sLineBreak;
  end;
  if mCount < Length(AUnits) then
  begin
    Result := Result + sLineBreak + cTexts[TResolutionReportText.More].Fmt([Length(AUnits) - mCount]) + sLineBreak;
  end;
end;

function HintLines(const AResult: TResolutionCoverage): string;
begin
  Result := '';
  if AResult.Unreadable > 0 then
  begin
    Result := Result + cTexts[TResolutionReportText.Unreadable].Fmt([AResult.Unreadable]) + sLineBreak + sLineBreak;
  end;
  if AResult.Total.Reasons[TResolutionReason.MissingUnit] > 0 then
  begin
    Result := Result + cTexts[TResolutionReportText.HintGaps].Text + sLineBreak + sLineBreak;
  end;
  if AResult.Total.Uncertain + AResult.Total.Unresolved > 0 then
  begin
    Result := Result + cTexts[TResolutionReportText.HintRename].Text + sLineBreak;
  end;
end;

class function TResolutionCoverageReport.Markdown(const AResult: TResolutionCoverage; ALimit: Integer): string;
var
  mReasons: string;
begin
  if AResult.Total.Usages = 0 then
  begin
    Result := '# ' + cTexts[TResolutionReportText.HeadingNone].Text + sLineBreak + sLineBreak + HintLines(AResult);
    Exit(TrimRight(Result) + sLineBreak);
  end;
  Result := '# ' + cTexts[TResolutionReportText.Heading].Fmt([PercentText(AResult.Total), AResult.Total.Usages,
    Length(AResult.Units)]) + sLineBreak + sLineBreak + cTexts[TResolutionReportText.Counts].Fmt(
    [AResult.Total.Uncertain, AResult.Total.Unresolved]) + sLineBreak + sLineBreak;
  mReasons := ReasonTable(AResult.Total);
  if mReasons <> '' then
  begin
    Result := Result + mReasons + sLineBreak;
  end;
  Result := Result + UnitTable(AResult.Units, ALimit) + sLineBreak + HintLines(AResult);
  Result := TrimRight(Result) + sLineBreak;
end;

/// <summary>AValue als Feld AName in AObject, auch 0: Format 1 nennt jeden Zähler, damit ein Skript ihn ohne Prüfung
/// lesen kann.</summary>
procedure AddCounter(AObject: TJSONObject; const AName: string; AValue: Int64);
begin
  AObject.AddPair(AName, TJSONNumber.Create(AValue));
end;

function ReasonsJson(const AUnit: TUnitResolution): TJSONObject;
var
  mReason: TResolutionReason;
begin
  Result := TJSONObject.Create;
  for mReason := Low(TResolutionReason) to High(TResolutionReason) do
  begin
    AddCounter(Result, cReasonNames[mReason], AUnit.Reasons[mReason]);
  end;
end;

function CountsJson(const AUnit: TUnitResolution): TJSONObject;
begin
  Result := TJSONObject.Create;
  if AUnit.UnitName <> '' then
  begin
    TJsonBuild.AddText(Result, 'unit', AUnit.UnitName);
    TJsonBuild.AddText(Result, 'file', AUnit.FileName);
  end;
  AddCounter(Result, 'usages', AUnit.Usages);
  AddCounter(Result, 'sure', AUnit.Sure);
  AddCounter(Result, 'uncertain', AUnit.Uncertain);
  AddCounter(Result, 'unresolved', AUnit.Unresolved);
  AddCounter(Result, 'sharePermille', TResolutionCoverageReport.SharePermille(AUnit));
  Result.AddPair('reasons', ReasonsJson(AUnit));
end;

function TopReasonsJson(const AUnit: TUnitResolution): TJSONArray;
var
  mReason: TResolutionReason;
begin
  Result := TJSONArray.Create;
  for mReason in AUnit.TopReasons(TResolutionCoverageReport.cTopReasons) do
  begin
    Result.Add(cReasonNames[mReason]);
  end;
end;

function UnitsJson(const AUnits: TArray<TUnitResolution>; ALimit: Integer): TJSONArray;
var
  mIndex: Integer;
  mItem: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mIndex := 0 to Limited(Length(AUnits), ALimit) - 1 do
  begin
    mItem := CountsJson(AUnits[mIndex]);
    mItem.AddPair('topReasons', TopReasonsJson(AUnits[mIndex]));
    Result.AddElement(mItem);
  end;
end;

class function TResolutionCoverageReport.Json(const AResult: TResolutionCoverage; ALimit: Integer): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    AddCounter(mRoot, 'format', cFormat);
    TJsonBuild.AddText(mRoot, 'section', 'resolution');
    AddCounter(mRoot, 'generation', AResult.Generation);
    AddCounter(mRoot, 'unitCount', Length(AResult.Units));
    AddCounter(mRoot, 'unreadable', AResult.Unreadable);
    mRoot.AddPair('total', CountsJson(AResult.Total));
    mRoot.AddPair('units', UnitsJson(AResult.Units, ALimit));
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Semantics.ResolutionCoverage.Report', cTexts);

end.
