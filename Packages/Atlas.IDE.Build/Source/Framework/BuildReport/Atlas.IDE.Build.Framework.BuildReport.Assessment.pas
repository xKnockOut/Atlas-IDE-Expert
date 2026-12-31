/// <summary>Langsame Builds erkennen: Dauer gegen den Median vergleichbarer Builds.</summary>
/// <remarks>
/// Build-Dauer im Blick behalten (#570), ohne VCL und Open Tools API: Ein Build gilt als langsam, wenn er mehr als
/// build.slowBuildPercent Prozent des Medians der letzten 20 vergleichbaren Builds dauert. Vergleichbar sind
/// erfolgreiche Builds desselben Projekts, derselben Konfiguration und Plattform und derselben Art (Make oder Build,
/// nie ein Make gegen einen Build); mit weniger als cMinSamples Vergleichswerten gibt es kein Urteil. Dazu die Höhen
/// der
/// Balken des Verlaufsdiagramms.
/// </remarks>
unit Atlas.IDE.Build.Framework.BuildReport.Assessment;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.BuildReport.Contract;

type
  TAtlasSlowBuild = class
  public const
    /// <summary>Vergleichsbuilds, die in den Median eingehen.</summary>
    cWindow = 20;
    /// <summary>Weniger Vergleichsbuilds: kein Urteil.</summary>
    cMinSamples = 5;
    cDefaultPercent = 200;
    cMaxPercent = 1000;
  public
    /// <summary>Median (bei gerader Zahl der Mittelwert der beiden mittleren Werte); 0 ohne Werte.</summary>
    class function Median(const ADurations: TArray<Int64>): Int64; static;
    /// <summary>Gleiche Art von Build: Projekt, Konfiguration, Plattform und Kind stimmen überein.</summary>
    class function Comparable(const ALeft, ARight: TAtlasBuildRecord): Boolean; static;
    /// <summary>Dauern der Vergleichsbuilds zu ANew aus ABuilds (der jüngste zuerst), höchstens cWindow; nur
    /// erfolgreiche mit bekannter Dauer.</summary>
    class function Durations(const ABuilds: TArray<TAtlasBuildRecord>; const ANew: TAtlasBuildRecord):
      TArray<Int64>; static;
    /// <summary>Urteil über ANew; APercent = 0 schaltet aus. Nur erfolgreiche Builds mit Dauer werden beurteilt.
    /// </summary>
    class function Assess(const ABuilds: TArray<TAtlasBuildRecord>; const ANew: TAtlasBuildRecord;
      APercent: Integer): TAtlasSlowBuildVerdict; static;
    /// <summary>Höhen der Balken (0 bis AHeight) für ADurations, in der Reihenfolge der Eingabe; der längste füllt
    /// die Höhe, jeder bekannte Wert mindestens 1.</summary>
    class function BarHeights(const ADurations: TArray<Int64>; AHeight: Integer): TArray<Integer>; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.PathKeys;

{ TAtlasSlowBuild }

class function TAtlasSlowBuild.Median(const ADurations: TArray<Int64>): Int64;
var
  mSorted: TArray<Int64>;
  mMiddle: Integer;
begin
  Result := 0;
  if Length(ADurations) = 0 then
  begin
    Exit;
  end;
  mSorted := Copy(ADurations);
  TArray.Sort<Int64>(mSorted);
  mMiddle := Length(mSorted) div 2;
  if Odd(Length(mSorted)) then
  begin
    Result := mSorted[mMiddle];
  end
  else
  begin
    Result := (mSorted[mMiddle - 1] + mSorted[mMiddle]) div 2;
  end;
end;

class function TAtlasSlowBuild.Comparable(const ALeft, ARight: TAtlasBuildRecord): Boolean;
begin
  Result := TPathKeys.Same(ALeft.Project, ARight.Project) and SameText(ALeft.Configuration, ARight.Configuration) and
    SameText(ALeft.Platform, ARight.Platform) and (ALeft.Kind = ARight.Kind);
end;

class function TAtlasSlowBuild.Durations(const ABuilds: TArray<TAtlasBuildRecord>;
  const ANew: TAtlasBuildRecord): TArray<Int64>;
var
  mBuild: TAtlasBuildRecord;
begin
  Result := nil;
  for mBuild in ABuilds do
  begin
    if Length(Result) >= cWindow then
    begin
      Break;
    end;
    if mBuild.Succeeded and (mBuild.DurationMs > 0) and Comparable(mBuild, ANew) then
    begin
      Result := Result + [mBuild.DurationMs];
    end;
  end;
end;

class function TAtlasSlowBuild.Assess(const ABuilds: TArray<TAtlasBuildRecord>; const ANew: TAtlasBuildRecord;
  APercent: Integer): TAtlasSlowBuildVerdict;
var
  mDurations: TArray<Int64>;
begin
  Result := Default(TAtlasSlowBuildVerdict);
  if (APercent <= 0) or not ANew.Succeeded or (ANew.DurationMs <= 0) then
  begin
    Exit;
  end;
  mDurations := Durations(ABuilds, ANew);
  Result.Samples := Length(mDurations);
  if Result.Samples < cMinSamples then
  begin
    Exit;
  end;
  Result.MedianMs := Median(mDurations);
  Result.Percent := Integer((ANew.DurationMs * 100) div Result.MedianMs);
  Result.Slow := ANew.DurationMs * 100 > Result.MedianMs * APercent;
end;

class function TAtlasSlowBuild.BarHeights(const ADurations: TArray<Int64>; AHeight: Integer): TArray<Integer>;
var
  mLongest, mValue: Int64;
  mIndex: Integer;
begin
  mLongest := 0;
  for mValue in ADurations do
  begin
    if mValue > mLongest then
    begin
      mLongest := mValue;
    end;
  end;
  SetLength(Result, Length(ADurations));
  for mIndex := 0 to High(ADurations) do
  begin
    Result[mIndex] := 0;
    if (mLongest > 0) and (ADurations[mIndex] > 0) then
    begin
      Result[mIndex] := Integer(ADurations[mIndex] * AHeight div mLongest);
      if Result[mIndex] < 1 then
      begin
        Result[mIndex] := 1;
      end;
    end;
  end;
end;

end.
