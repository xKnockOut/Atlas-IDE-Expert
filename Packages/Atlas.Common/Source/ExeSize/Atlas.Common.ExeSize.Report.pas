/// <summary>Auswertung der exe-Größe nach Units (#559): Herkunft je Unit, Summen je Herkunft, sortiert und mit
/// Schwelle.</summary>
/// <remarks>
/// Größe der exe nach Units (#559): aus den Größen je Unit (Atlas.Common.ExeSize.Map) wird die Auswertung: Herkunft
/// je Unit, Summen je Herkunft, absteigend nach Größe sortiert, Units unter der Schwelle markiert. Herkunft und
/// „nur wegen initialization“ kommen vom Aufrufer (Stückliste bzw. Quelltext); dieser Teil kennt keine
/// Dateien.</remarks>
unit Atlas.Common.ExeSize.Report;

interface

uses
  System.SysUtils,
  Atlas.Common.ExeSize.Contract;

type
  /// <summary>Herkunft einer Unit nach ihrem Namen; Unknown, wenn sie dem Aufrufer unbekannt ist.</summary>
  TExeSizeOriginOf = reference to function(const AUnitName: string): TExeSizeOrigin;
  /// <summary>Hat die Unit einen initialization-Abschnitt?</summary>
  TExeSizeHasInitialization = reference to function(const AUnitName: string): Boolean;

  TExeSizeReports = record
  public
    /// <summary>Auswertung aus AUnits; AThreshold unter 0 nimmt die Vorgabe. AOriginOf und AInit dürfen nil sein.
    /// </summary>
    class function Build(const AUnits: TArray<TExeSizeUnit>; AThreshold: Int64; const AOriginOf: TExeSizeOriginOf;
      const AInit: TExeSizeHasInitialization): TExeSizeReport; static;
  end;

implementation

uses
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.Common.ExeSize.Map;

function Larger(const ALeft, ARight: TExeSizeUnit): Integer;
begin
  Result := Sign(ARight.Total - ALeft.Total);
  if Result = 0 then
  begin
    Result := CompareText(ALeft.Name, ARight.Name);
  end;
end;

procedure Classify(var AUnit: TExeSizeUnit; AThreshold: Int64; const AOriginOf: TExeSizeOriginOf;
  const AInit: TExeSizeHasInitialization);
begin
  if SameText(AUnit.Name, TExeSizeMap.ObjectsName) then
  begin
    AUnit.Origin := TExeSizeOrigin.Unknown;
  end
  else if Assigned(AOriginOf) then
  begin
    AUnit.Origin := AOriginOf(AUnit.Name);
  end;
  AUnit.Small := AUnit.Total < AThreshold;
  AUnit.InitOnly := AUnit.Small and Assigned(AInit) and AInit(AUnit.Name);
end;

function GroupsOf(const AUnits: TArray<TExeSizeUnit>): TArray<TExeSizeGroup>;
var
  mOrigin: TExeSizeOrigin;
  mGroup: TExeSizeGroup;
  mUnit: TExeSizeUnit;
begin
  Result := nil;
  for mOrigin := Low(TExeSizeOrigin) to High(TExeSizeOrigin) do
  begin
    mGroup := Default(TExeSizeGroup);
    mGroup.Origin := mOrigin;
    for mUnit in AUnits do
    begin
      if mUnit.Origin = mOrigin then
      begin
        Inc(mGroup.Units);
        Inc(mGroup.Total, mUnit.Total);
      end;
    end;
    if mGroup.Units > 0 then
    begin
      Result := Result + [mGroup];
    end;
  end;
end;

{ TExeSizeReports }

class function TExeSizeReports.Build(const AUnits: TArray<TExeSizeUnit>; AThreshold: Int64;
  const AOriginOf: TExeSizeOriginOf; const AInit: TExeSizeHasInitialization): TExeSizeReport;
var
  mIndex: Integer;
begin
  Result := Default(TExeSizeReport);
  Result.Threshold := AThreshold;
  if AThreshold < 0 then
  begin
    Result.Threshold := cExeSizeDefaultThreshold;
  end;
  Result.Units := Copy(AUnits, 0, Length(AUnits));
  for mIndex := 0 to High(Result.Units) do
  begin
    Classify(Result.Units[mIndex], Result.Threshold, AOriginOf, AInit);
    Inc(Result.Total, Result.Units[mIndex].Total);
  end;
  TArray.Sort<TExeSizeUnit>(Result.Units, TComparer<TExeSizeUnit>.Construct(Larger));
  Result.Groups := GroupsOf(Result.Units);
end;

end.
