/// <summary>Beschriftung der Code Lens mit Code-Metriken ohne VCL und OTA: Text, Grenzwerte, Zeilenprüfung.</summary>
/// <remarks>
/// Beschriftung der Code Lens mit Code-Metriken (#66) im Modul Analyse (#1756), ohne VCL und OTA. Die Werte liest Base
/// (Atlas.Plugin.Metrics.Values); hier entsteht der Text je Methode bzw. Aufbau, die Prüfung auf Grenzwerte und
/// die Prüfung, ob die Zeile noch zur Methode passt. Stehen mehrere Kennzahlen des Aufbaus in einer Zeile (Member und
/// Vererbungstiefe, #980), zeigt die Lens beide.</remarks>
unit Atlas.IDE.Analysis.MetricsLens.Internals.Caption;

interface

uses
  Atlas.Plugin.Metrics.Values;

type
  /// <summary>Formate der Beschriftung je Kennzahl mit %d, z. B. „%d Zeilen“, „Tiefe %d“.</summary>
  TAtlasMetricFormats = array[TAtlasMetric] of string;

  /// <summary>Formate der Beschriftung je Kennzahl des Aufbaus mit %d, z. B. „%d Member“.</summary>
  TAtlasStructureFormats = array[TAtlasStructureMetric] of string;

  TAtlasMetricsLens = class
  public
    /// <summary>Beschriftung, Teile mit „ · “ getrennt; ein Wert über dem Grenzwert bekommt ALimitFormat
    /// (mit %s für den Teil und %d für den Grenzwert), z. B. „zyklomatisch 17 (> 15)“.</summary>
    class function Caption(const AMethod: TAtlasMethodMetrics; const ALimits: TAtlasMetricValues;
      const AFormats: TAtlasMetricFormats; const ALimitFormat: string): string; static;
    /// <summary>Mindestens eine Kennzahl über ihrem Grenzwert.</summary>
    class function Exceeds(const AMethod: TAtlasMethodMetrics; const ALimits: TAtlasMetricValues): Boolean; static;
    /// <summary>Beschriftung einer Kennzahl des Aufbaus, über dem Grenzwert mit ALimitFormat, z. B.
    /// „87 Member (> 40)“ (#939).</summary>
    class function StructureCaption(const AItem: TAtlasStructureItem; const AFormats: TAtlasStructureFormats;
      const ALimitFormat: string): string; overload; static;
    /// <summary>Beschriftungen aller AItems mit „ · “ getrennt; Untergrenzen (AtLeast) mit AAtLeastFormat, z. B.
    /// „Vererbungstiefe mindestens %d“ (#980).</summary>
    class function StructureCaption(const AItems: TArray<TAtlasStructureItem>; const AFormats: TAtlasStructureFormats;
      const AAtLeastFormat, ALimitFormat: string): string; overload; static;
    /// <summary>True, wenn ALine den letzten Teil von AName als Bezeichner enthält (die Lens steht noch an
    /// ihrer Methode, auch wenn der Text seit dem Abruf verschoben ist).</summary>
    class function LineMatches(const ALine, AName: string): Boolean; static;
    /// <summary>Formate in der Sprache der IDE (TAtlasMetricsLensStrings).</summary>
    class function Formats: TAtlasMetricFormats; static;
    /// <summary>Formate der Kennzahlen des Aufbaus (Member, Zeilen, uses, Vererbungstiefe) in der Sprache der
    /// Oberfläche.</summary>
    class function StructureFormats: TAtlasStructureFormats; static;
    /// <summary>Lens in Zeile ALine (0-basiert): die Methode, deren Kopf dort steht, sonst die Kennzahlen des
    /// Aufbaus (#939; Member und Vererbungstiefe über der Klasse, Zeilen über dem Unit-Namen, Units im uses über
    /// uses). AName ist der Anker (Name der Methode, Klasse, Unit bzw. „uses“), AOver: ein Wert über dem
    /// Grenzwert. False ohne Lens in der Zeile.</summary>
    class function LensAt(const AMetrics: TAtlasFileMetrics; ALine: Integer; out AName, AText: string;
      out AOver: Boolean): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Chars,
  Atlas.Text.Names,
  Atlas.IDE.Analysis.MetricsLens.Internals.Texts;

{ TAtlasMetricsLens }

class function TAtlasMetricsLens.Caption(const AMethod: TAtlasMethodMetrics; const ALimits: TAtlasMetricValues;
  const AFormats: TAtlasMetricFormats; const ALimitFormat: string): string;
var
  mMetric: TAtlasMetric;
  mPart: string;
begin
  Result := '';
  for mMetric := Low(TAtlasMetric) to High(TAtlasMetric) do
  begin
    mPart := Format(AFormats[mMetric], [AMethod.Values[mMetric]]);
    if AMethod.Values[mMetric] > ALimits[mMetric] then
    begin
      mPart := Format(ALimitFormat, [mPart, ALimits[mMetric]]);
    end;
    if Result <> '' then
    begin
      Result := Result + ' · ';
    end;
    Result := Result + mPart;
  end;
end;

class function TAtlasMetricsLens.Exceeds(const AMethod: TAtlasMethodMetrics;
  const ALimits: TAtlasMetricValues): Boolean;
var
  mMetric: TAtlasMetric;
begin
  for mMetric := Low(TAtlasMetric) to High(TAtlasMetric) do
  begin
    if AMethod.Values[mMetric] > ALimits[mMetric] then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasMetricsLens.StructureCaption(const AItem: TAtlasStructureItem;
  const AFormats: TAtlasStructureFormats; const ALimitFormat: string): string;
begin
  Result := Format(AFormats[AItem.Kind], [AItem.Value]);
  if AItem.Value > AItem.Limit then
  begin
    Result := Format(ALimitFormat, [Result, AItem.Limit]);
  end;
end;

class function TAtlasMetricsLens.StructureCaption(const AItems: TArray<TAtlasStructureItem>;
  const AFormats: TAtlasStructureFormats; const AAtLeastFormat, ALimitFormat: string): string;
var
  mItem: TAtlasStructureItem;
  mFormats: TAtlasStructureFormats;
begin
  Result := '';
  for mItem in AItems do
  begin
    mFormats := AFormats;
    if mItem.AtLeast then
    begin
      mFormats[mItem.Kind] := AAtLeastFormat;
    end;
    if Result <> '' then
    begin
      Result := Result + ' · ';
    end;
    Result := Result + StructureCaption(mItem, mFormats, ALimitFormat);
  end;
end;

/// <summary>Steht ANeedle ab AStart in AText als ganzer Bezeichner?</summary>
function WholeIdentAt(const AText, ANeedle: string; AStart: Integer): Boolean;
begin
  Result := ((AStart = 1) or not TTextChars.IsIdentChar(AText[AStart - 1])) and
    ((AStart + Length(ANeedle) > Length(AText)) or not TTextChars.IsIdentChar(AText[AStart + Length(ANeedle)]));
end;

class function TAtlasMetricsLens.LineMatches(const ALine, AName: string): Boolean;
var
  mName, mLine: string;
  mStart: Integer;
begin
  Result := False;
  mName := UpperCase(TTextNames.LastPart(AName));
  if mName = '' then
  begin
    Exit;
  end;
  mLine := UpperCase(ALine);
  mStart := Pos(mName, mLine);
  while mStart > 0 do
  begin
    if WholeIdentAt(mLine, mName, mStart) then
    begin
      Exit(True);
    end;
    mStart := Pos(mName, mLine, mStart + 1);
  end;
end;

class function TAtlasMetricsLens.Formats: TAtlasMetricFormats;
begin
  Result[TAtlasMetric.MethodLength] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensLines);
  Result[TAtlasMetric.Nesting] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensDepth);
  Result[TAtlasMetric.Cyclomatic] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensCyclomatic);
  Result[TAtlasMetric.Cognitive] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensCognitive);
  Result[TAtlasMetric.Parameters] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensParameters);
  Result[TAtlasMetric.Operands] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensOperands);
  Result[TAtlasMetric.Locals] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensLocals);
  Result[TAtlasMetric.Exits] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensExits);
end;

class function TAtlasMetricsLens.StructureFormats: TAtlasStructureFormats;
begin
  Result[TAtlasStructureMetric.ClassSize] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensMembers);
  Result[TAtlasStructureMetric.UnitLength] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensLines);
  Result[TAtlasStructureMetric.UsesCount] := TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensUses);
  Result[TAtlasStructureMetric.InheritanceDepth] :=
    TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensInheritance);
end;

/// <summary>Lens der Methode, deren Kopf in Zeile ALine steht; False ohne.</summary>
function MethodLens(const AMetrics: TAtlasFileMetrics; ALine: Integer; out AName, AText: string;
  out AOver: Boolean): Boolean;
var
  mIndex: Integer;
  mMethod: TAtlasMethodMetrics;
begin
  mIndex := AMetrics.IndexAt(ALine);
  Result := mIndex >= 0;
  AOver := False;
  if not Result then
  begin
    Exit;
  end;
  mMethod := AMetrics.Methods[mIndex];
  AName := mMethod.Name;
  AText := TAtlasMetricsLens.Caption(mMethod, AMetrics.Limits, TAtlasMetricsLens.Formats,
    TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensLimit));
  AOver := TAtlasMetricsLens.Exceeds(mMethod, AMetrics.Limits);
end;

/// <summary>Lens des Aufbaus in Zeile ALine (#939, #980); False ohne.</summary>
function StructureLens(const AMetrics: TAtlasFileMetrics; ALine: Integer; out AName, AText: string;
  out AOver: Boolean): Boolean;
var
  mStructures: TArray<TAtlasStructureItem>;
  mStructure: TAtlasStructureItem;
begin
  mStructures := AMetrics.StructuresAt(ALine);
  Result := mStructures <> nil;
  AOver := False;
  if not Result then
  begin
    Exit;
  end;
  AName := mStructures[0].Name;
  if mStructures[0].Kind = TAtlasStructureMetric.UsesCount then
  begin
    AName := 'uses';
  end;
  AText := TAtlasMetricsLens.StructureCaption(mStructures, TAtlasMetricsLens.StructureFormats,
    TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensInheritanceAtLeast),
    TAtlasMetricsLensStrings.Text(TAtlasMetricsLensTextId.MetricsLensLimit));
  for mStructure in mStructures do
  begin
    AOver := AOver or (mStructure.Value > mStructure.Limit);
  end;
end;

class function TAtlasMetricsLens.LensAt(const AMetrics: TAtlasFileMetrics; ALine: Integer; out AName,
  AText: string; out AOver: Boolean): Boolean;
begin
  Result := MethodLens(AMetrics, ALine, AName, AText, AOver) or StructureLens(AMetrics, ALine, AName, AText, AOver);
end;

end.
