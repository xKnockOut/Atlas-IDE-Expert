/// <summary>Bericht zum Vergleich Index gegen dcc (#2996) als Markdown und JSON für --index-verify.</summary>
/// <remarks>
/// Bericht zum Vergleich Index gegen dcc (#2996) für --index-verify.
///
/// Markdown: Kopfzeile mit Units und Symbolen, je Art der Abweichung Zahl und ein Beispiel, darunter die Abweichungen
/// als Tabelle (Unit, Symbol, Zeile, Art, dcc, Index).
///
/// JSON (Format 1):
///   {"format": 1, "units": 12, "compared": 3456, "deviationCount": 3,
///    "counts": {"missingInIndex": 1, "onlyInIndex": 0, "kindDiffers": 0, "visibilityDiffers": 0,
///               "paramCountDiffers": 1, "paramTypesDiffer": 0, "hintDiffers": 1},
///    "notInIndex": ["Foo"], "unreadable": ["Bar.xml: ..."],
///    "deviations": [{"unit": "System", "symbol": "TObject", "kind": "hintDiffers", "line": 12,
///                    "compiler": "-", "index": "deprecated"}]}</remarks>
unit Atlas.Common.Index.Verification.Report;

interface

uses
  Atlas.Common.Index.Verification;

type
  TIndexVerificationReport = class
  public const
    cFormat = 1;
    /// <summary>Höchstzahl der Zeilen in der Tabelle, wenn der Aufrufer nichts vorgibt.</summary>
    cDefaultLimit = 100;
  public
    /// <summary>Markdown; ALimit = Höchstzahl der Abweichungen in der Tabelle (0 = cDefaultLimit, kleiner als 0
    /// = alle).</summary>
    class function Markdown(const ARun: TIndexVerificationRun; ALimit: Integer = 0): string; static;
    /// <summary>Daten wie im Kopf der Unit; enthält immer alle Abweichungen.</summary>
    class function Json(const ARun: TIndexVerificationRun): string; static;
    /// <summary>Art in Worten, in der Sprache des Prozesses ("fehlt im Index").</summary>
    class function KindText(AKind: TIndexDeviationKind): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Localization.Texts,
  Atlas.Text.Json;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TIndexVerificationText = (Heading, Matching, ExampleFor, ColumnUnit, ColumnSymbol, ColumnLine, ColumnKind,
    ColumnCompiler, ColumnIndex, More, NotInIndex, Unreadable, None, KindMissing, KindOnly, KindKind,
    KindVisibility, KindParamCount, KindParamTypes, KindHint);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TIndexVerificationText] of TAtlasText = (
    (De: 'Vergleich Index gegen dcc: %d Units, %d Symbole, %d Abweichungen';
     En: 'Index against dcc: %d units, %d symbols, %d deviations'),
    (De: 'übereinstimmend: %d Symbole'; En: 'matching: %d symbols'),
    (De: '%s: %d, z. B. %s (dcc: %s, Index: %s)'; En: '%s: %d, e.g. %s (dcc: %s, index: %s)'),
    (De: 'Unit'; En: 'Unit'),
    (De: 'Symbol'; En: 'Symbol'),
    (De: 'Zeile'; En: 'Line'),
    (De: 'Art'; En: 'Kind'),
    (De: 'dcc'; En: 'dcc'),
    (De: 'Index'; En: 'Index'),
    (De: '… %d weitere (alle in der JSON-Ausgabe)'; En: '… %d more (all in the JSON output)'),
    (De: 'Units aus der XML-Ausgabe, die der Index nicht kennt: %s';
     En: 'Units from the XML output the index does not know: %s'),
    (De: 'Nicht lesbar: %s'; En: 'Not readable: %s'),
    (De: 'Keine Abweichungen.'; En: 'No deviations.'),
    (De: 'fehlt im Index'; En: 'missing in the index'),
    (De: 'nur im Index'; En: 'only in the index'),
    (De: 'andere Art'; En: 'different kind'),
    (De: 'andere Sichtbarkeit'; En: 'different visibility'),
    (De: 'andere Parameterzahl'; En: 'different parameter count'),
    (De: 'andere Parametertypen'; En: 'different parameter types'),
    (De: 'anderer Hinweis'; En: 'different hint'));

  cKindTexts: array[TIndexDeviationKind] of TIndexVerificationText = (TIndexVerificationText.KindMissing,
    TIndexVerificationText.KindOnly, TIndexVerificationText.KindKind, TIndexVerificationText.KindVisibility,
    TIndexVerificationText.KindParamCount, TIndexVerificationText.KindParamTypes, TIndexVerificationText.KindHint);

function Cell(const AText: string): string;
begin
  Result := StringReplace(StringReplace(AText, '|', '\|', [rfReplaceAll]), #10, ' ', [rfReplaceAll]);
  if Result = '' then
  begin
    Result := '-';
  end;
end;

function Limited(ACount, ALimit: Integer): Integer;
begin
  Result := ALimit;
  if ALimit = 0 then
  begin
    Result := TIndexVerificationReport.cDefaultLimit;
  end;
  if (Result < 0) or (Result > ACount) then
  begin
    Result := ACount;
  end;
end;

function AllDeviations(const ARun: TIndexVerificationRun): TArray<TIndexDeviation>;
var
  mResult: TIndexVerificationResult;
  mDeviation: TIndexDeviation;
  mIndex: Integer;
begin
  SetLength(Result, ARun.DeviationCount);
  mIndex := 0;
  for mResult in ARun.Results do
  begin
    for mDeviation in mResult.Deviations do
    begin
      Result[mIndex] := mDeviation;
      Inc(mIndex);
    end;
  end;
end;

function SummaryLines(const ARun: TIndexVerificationRun): TArray<string>;
var
  mKind: TIndexDeviationKind;
  mExample: TIndexDeviation;
  mLines: TArray<string>;
begin
  SetLength(mLines, 0);
  for mKind := Low(TIndexDeviationKind) to High(TIndexDeviationKind) do
  begin
    if ARun.FirstOf(mKind, mExample) then
    begin
      mLines := mLines + [Format('- ' + cTexts[TIndexVerificationText.ExampleFor].Text,
        [TIndexVerificationReport.KindText(mKind), ARun.CountOf(mKind), mExample.UnitName + '.' + mExample.Symbol,
        Cell(mExample.Compiler), Cell(mExample.Index)])];
    end;
  end;
  Result := mLines;
end;

function TableLines(const AItems: TArray<TIndexDeviation>; ALimit: Integer): TArray<string>;
var
  mIndex, mShown: Integer;
  mItem: TIndexDeviation;
begin
  mShown := Limited(Length(AItems), ALimit);
  SetLength(Result, mShown + 2);
  Result[0] := Format('| %s | %s | %s | %s | %s | %s |', [cTexts[TIndexVerificationText.ColumnUnit].Text,
    cTexts[TIndexVerificationText.ColumnSymbol].Text, cTexts[TIndexVerificationText.ColumnLine].Text,
    cTexts[TIndexVerificationText.ColumnKind].Text, cTexts[TIndexVerificationText.ColumnCompiler].Text,
    cTexts[TIndexVerificationText.ColumnIndex].Text]);
  Result[1] := '|---|---|---|---|---|---|';
  for mIndex := 0 to mShown - 1 do
  begin
    mItem := AItems[mIndex];
    Result[mIndex + 2] := Format('| %s | %s | %d | %s | %s | %s |', [Cell(mItem.UnitName), Cell(mItem.Symbol),
      mItem.Line, TIndexVerificationReport.KindText(mItem.Kind), Cell(mItem.Compiler), Cell(mItem.Index)]);
  end;
end;

class function TIndexVerificationReport.KindText(AKind: TIndexDeviationKind): string;
begin
  Result := cTexts[cKindTexts[AKind]].Text;
end;

class function TIndexVerificationReport.Markdown(const ARun: TIndexVerificationRun; ALimit: Integer): string;
var
  mLines: TArray<string>;
  mItems: TArray<TIndexDeviation>;
  mShown: Integer;
begin
  mItems := AllDeviations(ARun);
  mLines := ['# ' + cTexts[TIndexVerificationText.Heading].Fmt([ARun.UnitCount, ARun.ComparedCount,
    Length(mItems)]), ''];
  mLines := mLines + ['- ' + cTexts[TIndexVerificationText.Matching].Fmt([ARun.ComparedCount - Length(mItems)])];
  mLines := mLines + SummaryLines(ARun) + [''];
  if Length(ARun.NotInIndex) > 0 then
  begin
    mLines := mLines + [cTexts[TIndexVerificationText.NotInIndex].Fmt([string.Join(', ', ARun.NotInIndex)]), ''];
  end;
  if Length(ARun.Unreadable) > 0 then
  begin
    mLines := mLines + [cTexts[TIndexVerificationText.Unreadable].Fmt([string.Join('; ', ARun.Unreadable)]), ''];
  end;
  if Length(mItems) = 0 then
  begin
    mLines := mLines + [cTexts[TIndexVerificationText.None].Text];
  end
  else
  begin
    mLines := mLines + TableLines(mItems, ALimit);
    mShown := Limited(Length(mItems), ALimit);
    if mShown < Length(mItems) then
    begin
      mLines := mLines + ['', cTexts[TIndexVerificationText.More].Fmt([Length(mItems) - mShown])];
    end;
  end;
  Result := string.Join(#10, mLines) + #10;
end;

function CountsJson(const ARun: TIndexVerificationRun): TJSONObject;
var
  mKind: TIndexDeviationKind;
begin
  Result := TJSONObject.Create;
  for mKind := Low(TIndexDeviationKind) to High(TIndexDeviationKind) do
  begin
    Result.AddPair(TIndexVerification.KindName(mKind), TJSONNumber.Create(ARun.CountOf(mKind)));
  end;
end;

function DeviationsJson(const AItems: TArray<TIndexDeviation>): TJSONArray;
var
  mItem: TIndexDeviation;
  mObject: TJSONObject;
begin
  Result := TJSONArray.Create;
  for mItem in AItems do
  begin
    mObject := TJSONObject.Create;
    mObject.AddPair('unit', mItem.UnitName);
    mObject.AddPair('symbol', mItem.Symbol);
    mObject.AddPair('kind', TIndexVerification.KindName(mItem.Kind));
    mObject.AddPair('line', TJSONNumber.Create(mItem.Line));
    mObject.AddPair('compiler', mItem.Compiler);
    mObject.AddPair('index', mItem.Index);
    Result.AddElement(mObject);
  end;
end;

class function TIndexVerificationReport.Json(const ARun: TIndexVerificationRun): string;
var
  mRoot: TJSONObject;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(cFormat));
    mRoot.AddPair('units', TJSONNumber.Create(ARun.UnitCount));
    mRoot.AddPair('compared', TJSONNumber.Create(ARun.ComparedCount));
    mRoot.AddPair('deviationCount', TJSONNumber.Create(ARun.DeviationCount));
    mRoot.AddPair('counts', CountsJson(ARun));
    mRoot.AddPair('notInIndex', TJsonBuild.Strings(ARun.NotInIndex));
    mRoot.AddPair('unreadable', TJsonBuild.Strings(ARun.Unreadable));
    mRoot.AddPair('deviations', DeviationsJson(AllDeviations(ARun)));
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

initialization
  TAtlasTextTables.Add('Atlas.Common.Index.Verification.Report', cTexts);

end.
