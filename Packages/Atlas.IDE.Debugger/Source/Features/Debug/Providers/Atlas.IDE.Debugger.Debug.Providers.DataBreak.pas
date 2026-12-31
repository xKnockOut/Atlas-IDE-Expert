/// <summary>Logik von „Anhalten bei Datenzugriff“ (#870) für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.DataBreak;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.DataBreak,
  System.JSON;

type
  /// <summary>Setzt IAtlasDataBreakLogic um.</summary>
  TAtlasDataBreakLogic = class(TInterfacedObject, IAtlasDataBreakLogic)
  public
    /// <inheritdoc/>
    function ClassesOf(const AText: string; out ASkipped: TArray<string>): TArray<TAtlasDataClass>;
    /// <inheritdoc/>
    function Arguments(const AProjectUri: string; const AClasses: TArray<TAtlasDataClass>): string;
    /// <inheritdoc/>
    function ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasDataAnswer): Boolean;
    /// <inheritdoc/>
    function CountOf(const ASites: TArray<TAtlasDataSite>; AKind: TAtlasDataKind): Integer;
    /// <inheritdoc/>
    function Locations(const ASites: TArray<TAtlasDataSite>; AKinds: TAtlasDataKinds): TArray<TAtlasDataLocation>;
    /// <inheritdoc/>
    function LocationAt(const ALocations: TArray<TAtlasDataLocation>; const AFileName: string; ALine: Integer): Integer;
    /// <inheritdoc/>
    function Place(AValue: TAtlasDataSite): string;
    /// <inheritdoc/>
    function Detail(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues; const ANotEvaluated: string): string;
    /// <inheritdoc/>
    function LogLine(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues; const ANotEvaluated: string): string;
    /// <inheritdoc/>
    function Judge(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
      const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
      const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict;
    /// <inheritdoc/>
    function NewWatch: IAtlasDataWatch;
  end;

implementation

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Internals.DataBreak,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakWatch,
  Atlas.IDE.Debugger.Framework.SettingLists.DataBreakClasses;

{ TAtlasDataBreakLogic }

function TAtlasDataBreakLogic.ClassesOf(const AText: string; out ASkipped: TArray<string>): TArray<TAtlasDataClass>;
begin
  Result := TAtlasDataBreak.Classes(TAtlasDataBreakSettings.Entries(AText), ASkipped);
end;

function TAtlasDataBreakLogic.Arguments(const AProjectUri: string; const AClasses: TArray<TAtlasDataClass>): string;
begin
  Result := TAtlasDataBreak.Arguments(AProjectUri, AClasses);
end;

function TAtlasDataBreakLogic.ReadAnswer(AJson: TJSONValue; out AAnswer: TAtlasDataAnswer): Boolean;
begin
  Result := TAtlasDataBreak.ReadAnswer(AJson, AAnswer);
end;

function TAtlasDataBreakLogic.CountOf(const ASites: TArray<TAtlasDataSite>; AKind: TAtlasDataKind): Integer;
begin
  Result := TAtlasDataBreak.CountOf(ASites, AKind);
end;

function TAtlasDataBreakLogic.Locations(const ASites: TArray<TAtlasDataSite>;
  AKinds: TAtlasDataKinds): TArray<TAtlasDataLocation>;
begin
  Result := TAtlasDataBreak.Locations(ASites, AKinds);
end;

function TAtlasDataBreakLogic.LocationAt(const ALocations: TArray<TAtlasDataLocation>; const AFileName: string;
  ALine: Integer): Integer;
begin
  Result := TAtlasDataBreak.LocationAt(ALocations, AFileName, ALine);
end;

function TAtlasDataBreakLogic.Place(AValue: TAtlasDataSite): string;
begin
  Result := TAtlasDataBreak.Place(AValue);
end;

function TAtlasDataBreakLogic.Detail(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues;
  const ANotEvaluated: string): string;
begin
  Result := TAtlasDataBreak.Detail(ASite, AValues, ANotEvaluated);
end;

function TAtlasDataBreakLogic.LogLine(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues;
  const ANotEvaluated: string): string;
begin
  Result := TAtlasDataBreak.LogLine(ASite, AValues, ANotEvaluated);
end;

function TAtlasDataBreakLogic.Judge(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
  const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
  const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict;
begin
  Result := TAtlasDataBreakWatch.Judge(AChoice, ASites, AClasses, ALocation, AEvaluate);
end;

function TAtlasDataBreakLogic.NewWatch: IAtlasDataWatch;
begin
  Result := TAtlasDataWatcher.Create;
end;

end.
