/// <summary>Kern von „Größe der exe nach Units“ ohne VCL und Open Tools API: Antwort lesen, Argumente bauen,
/// vergleichen und Texte formen.</summary>
/// <remarks>
/// „Größe der exe nach Units“ (#559), Kern ohne VCL und Open Tools API: liest die Antwort von
/// atlas.server.exeSize, baut die Argumente, vergleicht mit dem Stand des letzten Builds und formt Größen und die
/// Liste für die Zwischenablage.</remarks>
unit Atlas.IDE.Build.ExeSize.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.ExeSize.Contract;

type
  TAtlasExeSizeReader = record
  public
    const
      /// <summary>Spalte, nach der der Dialog beim Öffnen sortiert (Unit, aufsteigend).</summary>
      cDefaultSortColumn = 0;
    /// <summary>Antwort von atlas.server.exeSize; False bei null oder unlesbarer Antwort. Es gilt der erste
    /// Eintrag.</summary>
    class function FromJson(const AValue: TJSONValue; out AReport: TAtlasExeSizeReport): Boolean; static;
    /// <summary>Liest die Antwort AText in AReport; False bei ungültigem JSON.</summary>
    class function FromText(const AText: string; out AReport: TAtlasExeSizeReport): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: Projektdatei, Konfiguration, Plattform.</summary>
    class function Arguments(const AProject, AConfig, APlatform: string): string; static;
    /// <summary>Änderungen je Unit gegenüber APrevious, die größte Zunahme zuerst; unveränderte Units fehlen.
    /// </summary>
    class function Compare(const APrevious, ACurrent: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>; static;
    /// <summary>Haben beide dieselben Größen (Summe und Zahl der Units)?</summary>
    class function Same(const ALeft, ARight: TAtlasExeSizeReport): Boolean; static;
    /// <summary>Größe lesbar: unter 1 MB in KB, sonst in MB mit einer Nachkommastelle.</summary>
    class function SizeText(ABytes: Int64): string; static;
    /// <summary>Mit Vorzeichen: „+1,2 MB“, „-40 KB“.</summary>
    class function DeltaText(ADelta: Int64): string; static;
    /// <summary>Eine Zeile je Unit (Name, Größe, Herkunft, Änderung) für die Zwischenablage.</summary>
    class function ListText(const AReport: TAtlasExeSizeReport;
      const AChanges: TArray<TAtlasExeSizeChange>): string; static;
    /// <summary>Zeilen nach Spalte AColumn (0 Unit, 1 Size nach Bytes, 2 Origin, 3 Note, 4 Change; Text ohne
    /// Groß-/Kleinschreibung), bei Gleichstand nach Unit aufsteigend und zuletzt nach Index. Sortierte Kopie.
    /// </summary>
    class function SortRows(const ARows: TArray<TAtlasExeSizeRow>; AColumn: Integer;
      ADescending: Boolean): TArray<TAtlasExeSizeRow>; static;
    /// <summary>Kern für die IDE-Seite.</summary>
    class function Logic: TAtlasExeSizeLogic; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.Json;

const
  cKilo = 1024;
  cMega = 1024 * 1024;
  cColumnNote = 3;
  cColumnChange = 4;

function UnitOf(const AEntry: TJSONObject): TAtlasExeSizeUnit;
begin
  Result := Default(TAtlasExeSizeUnit);
  Result.Name := AEntry.GetValue<string>('name', '');
  Result.Origin := AEntry.GetValue<string>('origin', 'unknown');
  Result.Code := AEntry.GetValue<Int64>('code', 0);
  Result.Data := AEntry.GetValue<Int64>('data', 0);
  Result.Bss := AEntry.GetValue<Int64>('bss', 0);
  Result.Tls := AEntry.GetValue<Int64>('tls', 0);
  Result.Total := AEntry.GetValue<Int64>('total', 0);
  Result.Small := AEntry.GetValue<Boolean>('small', False);
  Result.InitOnly := AEntry.GetValue<Boolean>('initOnly', False);
end;

function GroupOf(const AEntry: TJSONObject): TAtlasExeSizeGroup;
begin
  Result := Default(TAtlasExeSizeGroup);
  Result.Origin := AEntry.GetValue<string>('origin', 'unknown');
  Result.Units := AEntry.GetValue<Integer>('units', 0);
  Result.Total := AEntry.GetValue<Int64>('total', 0);
end;

function ReportOf(const AEntry: TJSONObject): TAtlasExeSizeReport;
var
  mItems: TJSONArray;
  mItem: TJSONValue;
begin
  Result := Default(TAtlasExeSizeReport);
  Result.Project := AEntry.GetValue<string>('project', '');
  Result.Config := AEntry.GetValue<string>('config', '');
  Result.Platform := AEntry.GetValue<string>('platform', '');
  Result.State := AEntry.GetValue<string>('state', '');
  Result.Stale := AEntry.GetValue<Boolean>('stale', False);
  Result.MapFile := AEntry.GetValue<string>('mapFile', '');
  Result.Total := AEntry.GetValue<Int64>('total', 0);
  Result.Threshold := AEntry.GetValue<Int64>('threshold', 0);
  if AEntry.TryGetValue<TJSONArray>('groups', mItems) then
  begin
    for mItem in mItems do
    begin
      if mItem is TJSONObject then
      begin
        Result.Groups := Result.Groups + [GroupOf(TJSONObject(mItem))];
      end;
    end;
  end;
  if AEntry.TryGetValue<TJSONArray>('units', mItems) then
  begin
    for mItem in mItems do
    begin
      if mItem is TJSONObject then
      begin
        Result.Units := Result.Units + [UnitOf(TJSONObject(mItem))];
      end;
    end;
  end;
end;

/// <summary>Vergleich nur nach Spalte AColumn, aufsteigend.</summary>
function CompareColumn(const ALeft, ARight: TAtlasExeSizeRow; AColumn: Integer): Integer;
begin
  case AColumn of
    1:
      Result := CompareValue(ALeft.Size, ARight.Size);
    2:
      Result := AnsiCompareText(ALeft.Origin, ARight.Origin);
    cColumnNote:
      Result := AnsiCompareText(ALeft.Note, ARight.Note);
    cColumnChange:
      Result := AnsiCompareText(ALeft.Change, ARight.Change);
  else
    Result := AnsiCompareText(ALeft.Name, ARight.Name);
  end;
end;

{ TAtlasExeSizeReader }

class function TAtlasExeSizeReader.FromJson(const AValue: TJSONValue; out AReport: TAtlasExeSizeReport): Boolean;
var
  mEntries: TJSONArray;
begin
  AReport := Default(TAtlasExeSizeReport);
  Result := (AValue is TJSONObject) and TJSONObject(AValue).TryGetValue<TJSONArray>('entries', mEntries) and
    (mEntries.Count > 0) and (mEntries.Items[0] is TJSONObject);
  if Result then
  begin
    AReport := ReportOf(TJSONObject(mEntries.Items[0]));
  end;
end;

class function TAtlasExeSizeReader.FromText(const AText: string; out AReport: TAtlasExeSizeReport): Boolean;
var
  mValue: TJSONValue;
begin
  AReport := Default(TAtlasExeSizeReport);
  mValue := TJSONObject.ParseJSONValue(AText);
  try
    Result := (mValue <> nil) and FromJson(mValue, AReport);
  finally
    mValue.Free;
  end;
end;

class function TAtlasExeSizeReader.Arguments(const AProject, AConfig, APlatform: string): string;
begin
  Result := TJsonBuild.BuildTarget(AProject, AConfig, APlatform);
end;

class function TAtlasExeSizeReader.Compare(const APrevious, ACurrent: TAtlasExeSizeReport):
  TArray<TAtlasExeSizeChange>;
var
  mBefore: TDictionary<string, TAtlasExeSizeUnit>;
  mNow: TDictionary<string, Int64>;
  mUnit: TAtlasExeSizeUnit;
  mPair: TPair<string, TAtlasExeSizeUnit>;
  mChange: TAtlasExeSizeChange;
  mWas: Int64;
  mPrevUnit: TAtlasExeSizeUnit;
begin
  Result := nil;
  mBefore := TDictionary<string, TAtlasExeSizeUnit>.Create;
  mNow := TDictionary<string, Int64>.Create;
  try
    for mUnit in APrevious.Units do
    begin
      mBefore.AddOrSetValue(LowerCase(mUnit.Name), mUnit);
    end;
    for mUnit in ACurrent.Units do
    begin
      mNow.AddOrSetValue(LowerCase(mUnit.Name), mUnit.Total);
      mWas := 0;
      if mBefore.TryGetValue(LowerCase(mUnit.Name), mPrevUnit) then
      begin
        mWas := mPrevUnit.Total;
      end;
      if mWas <> mUnit.Total then
      begin
        mChange.Name := mUnit.Name;
        mChange.Before := mWas;
        mChange.Now := mUnit.Total;
        Result := Result + [mChange];
      end;
    end;
    for mPair in mBefore do
    begin
      if not mNow.ContainsKey(mPair.Key) then
      begin
        mChange.Name := mPair.Value.Name;
        mChange.Before := mPair.Value.Total;
        mChange.Now := 0;
        Result := Result + [mChange];
      end;
    end;
  finally
    mNow.Free;
    mBefore.Free;
  end;
  TArray.Sort<TAtlasExeSizeChange>(Result, TComparer<TAtlasExeSizeChange>.Construct(
    function(const ALeft, ARight: TAtlasExeSizeChange): Integer
    begin
      // CompareValue statt Differenz: Die Differenz zweier Int64 passt nicht immer in Integer.
      Result := CompareValue(ARight.Now - ARight.Before, ALeft.Now - ALeft.Before);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.Name, ARight.Name);
      end;
    end));
end;

class function TAtlasExeSizeReader.Same(const ALeft, ARight: TAtlasExeSizeReport): Boolean;
begin
  Result := (ALeft.Total = ARight.Total) and (Length(ALeft.Units) = Length(ARight.Units));
end;

class function TAtlasExeSizeReader.SizeText(ABytes: Int64): string;
begin
  if ABytes >= cMega then
  begin
    // Die Größe sieht der Benutzer: Dezimaltrenner der Spracheinstellung des Rechners.
    Result := Format('%.1f MB', [ABytes / cMega], TFormatSettings.Create);
  end
  else
  begin
    Result := Format('%d KB', [(ABytes + cKilo - 1) div cKilo]);
  end;
end;

class function TAtlasExeSizeReader.DeltaText(ADelta: Int64): string;
begin
  if ADelta >= 0 then
  begin
    Result := '+' + SizeText(ADelta);
  end
  else
  begin
    Result := '-' + SizeText(-ADelta);
  end;
end;

class function TAtlasExeSizeReader.ListText(const AReport: TAtlasExeSizeReport;
  const AChanges: TArray<TAtlasExeSizeChange>): string;
var
  mUnit: TAtlasExeSizeUnit;
  mChange: TAtlasExeSizeChange;
  mLines: TArray<string>;
  mDelta: string;
begin
  mLines := nil;
  for mUnit in AReport.Units do
  begin
    mDelta := '';
    for mChange in AChanges do
    begin
      if SameText(mChange.Name, mUnit.Name) then
      begin
        mDelta := DeltaText(mChange.Now - mChange.Before);
      end;
    end;
    mLines := mLines + [mUnit.Name + #9 + IntToStr(mUnit.Total) + #9 + mUnit.Origin + #9 + mDelta];
  end;
  Result := string.Join(sLineBreak, mLines);
end;

class function TAtlasExeSizeReader.SortRows(const ARows: TArray<TAtlasExeSizeRow>; AColumn: Integer;
  ADescending: Boolean): TArray<TAtlasExeSizeRow>;
begin
  Result := Copy(ARows);
  // TArray.Sort ist nicht stabil: bei Gleichstand nach Unit, dann eindeutig nach Index.
  TArray.Sort<TAtlasExeSizeRow>(Result, TComparer<TAtlasExeSizeRow>.Construct(
    function(const ALeft, ARight: TAtlasExeSizeRow): Integer
    begin
      Result := CompareColumn(ALeft, ARight, AColumn);
      if ADescending then
      begin
        Result := -Result;
      end;
      if Result = 0 then
      begin
        Result := AnsiCompareText(ALeft.Name, ARight.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareStr(ALeft.Name, ARight.Name);
      end;
      if Result = 0 then
      begin
        Result := CompareValue(ALeft.Index, ARight.Index);
      end;
    end));
end;

class function TAtlasExeSizeReader.Logic: TAtlasExeSizeLogic;
begin
  Result := Default(TAtlasExeSizeLogic);
  Result.Read :=
    function(const AText: string; out AReport: TAtlasExeSizeReport): Boolean
    begin
      Result := FromText(AText, AReport);
    end;
  Result.Arguments :=
    function(const AProject, AConfig, APlatform: string): string
    begin
      Result := Arguments(AProject, AConfig, APlatform);
    end;
  Result.Compare :=
    function(const APrevious, ACurrent: TAtlasExeSizeReport): TArray<TAtlasExeSizeChange>
    begin
      Result := Compare(APrevious, ACurrent);
    end;
  Result.Same :=
    function(const ALeft, ARight: TAtlasExeSizeReport): Boolean
    begin
      Result := Same(ALeft, ARight);
    end;
  Result.ListText :=
    function(const AReport: TAtlasExeSizeReport; const AChanges: TArray<TAtlasExeSizeChange>): string
    begin
      Result := ListText(AReport, AChanges);
    end;
  Result.SizeText :=
    function(ABytes: Int64): string
    begin
      Result := SizeText(ABytes);
    end;
  Result.DeltaText :=
    function(ABytes: Int64): string
    begin
      Result := DeltaText(ABytes);
    end;
  Result.SortRows :=
    function(const ARows: TArray<TAtlasExeSizeRow>; AColumn: Integer; ADescending: Boolean):
      TArray<TAtlasExeSizeRow>
    begin
      Result := SortRows(ARows, AColumn, ADescending);
    end;
end;

end.
