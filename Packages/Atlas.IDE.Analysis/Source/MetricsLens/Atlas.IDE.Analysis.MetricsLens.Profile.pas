/// <summary>Abschnitte „Kopf“ und „Metriken“ des Reiters „Atlas“ ohne VCL und OTA aus der Antwort von
/// atlas.server.metrics.</summary>
/// <remarks>
/// Abschnitte „Kopf“ und „Metriken“ des Reiters „Atlas“ (#2654), ohne VCL und OTA:
/// - Head: Unit-Name als Titel, darunter Zeilen, Klassen, Methoden und größte zyklomatische Komplexität aus der
///   Antwort von atlas.server.metrics.
/// - Metrics: die längsten und die komplexesten Methoden (je cTopCount, ohne Doppelte), daneben Länge und
///   Komplexität; über einem Grenzwert mit Warnzeichen. Doppelklick springt an den Kopf der Methode.
/// Ohne Antwort ein Block mit Hinweis.</remarks>
unit Atlas.IDE.Analysis.MetricsLens.Profile;

interface

uses
  Atlas.Plugin.Metrics.Values,
  Atlas.IDE.Base.Foundation.UnitProfile;

type
  TAtlasMetricsProfile = record
  public const
    cHeadId = 'head';
    cMetricsId = 'metrics';
    cHeadOrder = 0;
    cMetricsOrder = 20;
    /// <summary>Höchstens so viele längste bzw. komplexeste Methoden.</summary>
    cTopCount = 5;
  public
    /// <summary>Block „Kopf“: Unit-Name als Titel mit Zeilen, Klassen, Methoden und größter Komplexität; ohne Antwort
    /// ein Hinweis.</summary>
    class function Head(const AMetrics: TAtlasFileMetrics; AAnswered: Boolean;
      const AFileName: string): TAtlasUnitProfileBlock; static;
    /// <summary>Block „Metriken“: längste und komplexeste Methoden mit Warnzeichen über Grenzwerten; ohne Antwort ein
    /// Hinweis.</summary>
    class function Metrics(const AMetrics: TAtlasFileMetrics; AAnswered: Boolean): TAtlasUnitProfileBlock; static;
    /// <summary>Indizes der Methoden: erst die cTopCount längsten, dann die komplexesten, die noch fehlen.</summary>
    class function TopMethods(const AMetrics: TAtlasFileMetrics): TArray<Integer>; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Plugin.Localization.Language;

type
{$SCOPEDENUMS ON}
  TProfileText = (NoServer, HeadSummary, MetricsTitle, MetricDetail, NoMethods);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TAtlasLanguage, TProfileText] of string = (
    ('Keine Antwort des Atlas-Servers.',
     '%d Zeilen · %d Klassen · %d Methoden · max. CC %d',
     'Metriken',
     '%d Z. · CC %d',
     'Keine Methoden.'),
    ('No answer from the Atlas server.',
     '%d lines · %d classes · %d methods · max. CC %d',
     'Metrics',
     '%d l. · CC %d',
     'No methods.'));

function Text(AId: TProfileText): string;
begin
  Result := cTexts[TAtlasTextLanguage.Current, AId];
end;

function Over(const AMetrics: TAtlasFileMetrics; const AMethod: TAtlasMethodMetrics; AMetric: TAtlasMetric): Boolean;
begin
  Result := (AMetrics.Limits[AMetric] > 0) and (AMethod.Values[AMetric] > AMetrics.Limits[AMetric]);
end;

function Sorted(const AMetrics: TAtlasFileMetrics; AMetric: TAtlasMetric): TArray<Integer>;
var
  mIndex: Integer;
  mMethods: TArray<TAtlasMethodMetrics>;
begin
  mMethods := AMetrics.Methods;
  Result := nil;
  SetLength(Result, Length(mMethods));
  for mIndex := 0 to High(mMethods) do
  begin
    Result[mIndex] := mIndex;
  end;
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := mMethods[ARight].Values[AMetric] - mMethods[ALeft].Values[AMetric];
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
end;

{ TAtlasMetricsProfile }

class function TAtlasMetricsProfile.Head(const AMetrics: TAtlasFileMetrics; AAnswered: Boolean;
  const AFileName: string): TAtlasUnitProfileBlock;
var
  mItem: TAtlasStructureItem;
  mMethod: TAtlasMethodMetrics;
  mLines, mClasses, mMaxCc: Integer;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := ChangeFileExt(ExtractFileName(AFileName), '');
  if not AAnswered then
  begin
    Result.Summary := Text(TProfileText.NoServer);
    Exit;
  end;
  mLines := 0;
  mClasses := 0;
  for mItem in AMetrics.Structures do
  begin
    if mItem.Kind = TAtlasStructureMetric.ClassSize then
    begin
      Inc(mClasses);
    end
    else if mItem.Kind = TAtlasStructureMetric.UnitLength then
    begin
      mLines := mItem.Value;
      if mItem.Name <> '' then
      begin
        Result.Title := mItem.Name;
      end;
    end;
  end;
  mMaxCc := 0;
  for mMethod in AMetrics.Methods do
  begin
    if mMethod.Values[TAtlasMetric.Cyclomatic] > mMaxCc then
    begin
      mMaxCc := mMethod.Values[TAtlasMetric.Cyclomatic];
    end;
  end;
  Result.Summary := Format(Text(TProfileText.HeadSummary), [mLines, mClasses, Length(AMetrics.Methods), mMaxCc]);
end;

class function TAtlasMetricsProfile.TopMethods(const AMetrics: TAtlasFileMetrics): TArray<Integer>;
var
  mList: TList<Integer>;
  mKnown: THashSet<Integer>;
  mOrder: TArray<Integer>;
  mIndex: Integer;
begin
  mList := TList<Integer>.Create;
  mKnown := THashSet<Integer>.Create;
  try
    mOrder := Sorted(AMetrics, TAtlasMetric.MethodLength);
    for mIndex := 0 to High(mOrder) do
    begin
      if mIndex < cTopCount then
      begin
        mList.Add(mOrder[mIndex]);
        mKnown.Add(mOrder[mIndex]);
      end;
    end;
    mOrder := Sorted(AMetrics, TAtlasMetric.Cyclomatic);
    for mIndex := 0 to High(mOrder) do
    begin
      if (mIndex < cTopCount) and mKnown.Add(mOrder[mIndex]) then
      begin
        mList.Add(mOrder[mIndex]);
      end;
    end;
    Result := mList.ToArray;
  finally
    mKnown.Free;
    mList.Free;
  end;
end;

class function TAtlasMetricsProfile.Metrics(const AMetrics: TAtlasFileMetrics;
  AAnswered: Boolean): TAtlasUnitProfileBlock;
var
  mTop: TArray<Integer>;
  mIndex: Integer;
  mMethod: TAtlasMethodMetrics;
  mMark: TAtlasUnitProfileMark;
begin
  Result := Default(TAtlasUnitProfileBlock);
  Result.Title := Text(TProfileText.MetricsTitle);
  if not AAnswered then
  begin
    Result.Summary := Text(TProfileText.NoServer);
    Exit;
  end;
  mTop := TopMethods(AMetrics);
  if mTop = nil then
  begin
    Result.Summary := Text(TProfileText.NoMethods);
    Exit;
  end;
  SetLength(Result.Items, Length(mTop));
  for mIndex := 0 to High(mTop) do
  begin
    mMethod := AMetrics.Methods[mTop[mIndex]];
    mMark := TAtlasUnitProfileMark.None;
    if Over(AMetrics, mMethod, TAtlasMetric.MethodLength) or Over(AMetrics, mMethod, TAtlasMetric.Cyclomatic) then
    begin
      mMark := TAtlasUnitProfileMark.Warning;
    end;
    Result.Items[mIndex] := TAtlasUnitProfileItem.Create(mMethod.Name, Format(Text(TProfileText.MetricDetail),
      [mMethod.Values[TAtlasMetric.MethodLength], mMethod.Values[TAtlasMetric.Cyclomatic]]), mMark, '',
      mMethod.Line, 0);
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Analysis.MetricsLens.Profile', cTexts[TAtlasLanguage.German],
    cTexts[TAtlasLanguage.English]);

end.
