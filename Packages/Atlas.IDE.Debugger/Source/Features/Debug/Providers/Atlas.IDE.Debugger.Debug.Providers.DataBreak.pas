/// <summary>Logik des Anhaltens bei Datenänderung für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Anhaltens bei Datenänderung für das Hosting (#3093): füllt TAtlasDataBreakLogic aus
/// Atlas.IDE.Debugger.Debug.Contract.DataBreak mit der Root
/// (Atlas.IDE.Debugger.Debug.Internals.DataBreak, Atlas.IDE.Debugger.Debug.Internals.DataBreakWatch) und legt sie in
/// Atlas.IDE.Debugger.Debug.Hosting.Logic ab.</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.DataBreak;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.DataBreak;

/// <summary>Logik aus Root.</summary>
function DataBreakLogic: TAtlasDataBreakLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseDataBreakLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseDataBreakLogic;

implementation

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic,
  Atlas.IDE.Debugger.Debug.Internals.DataBreak,
  Atlas.IDE.Debugger.Debug.Internals.DataBreakWatch,
  Atlas.Plugin.Settings.DataBreakClasses;

function DataBreakLogic: TAtlasDataBreakLogic;
begin
  Result.ClassesOf :=
    function(const AText: string; out ASkipped: TArray<string>): TArray<TAtlasDataClass>
    begin
      Result := TAtlasDataBreak.Classes(TAtlasDataBreakSettings.Entries(AText), ASkipped);
    end;
  Result.Arguments :=
    function(const AProjectUri: string; const AClasses: TArray<TAtlasDataClass>): string
    begin
      Result := TAtlasDataBreak.Arguments(AProjectUri, AClasses);
    end;
  Result.ReadAnswer :=
    function(AJson: TJSONValue; out AAnswer: TAtlasDataAnswer): Boolean
    begin
      Result := TAtlasDataBreak.ReadAnswer(AJson, AAnswer);
    end;
  Result.CountOf :=
    function(const ASites: TArray<TAtlasDataSite>; AKind: TAtlasDataKind): Integer
    begin
      Result := TAtlasDataBreak.CountOf(ASites, AKind);
    end;
  Result.Locations :=
    function(const ASites: TArray<TAtlasDataSite>; AKinds: TAtlasDataKinds): TArray<TAtlasDataLocation>
    begin
      Result := TAtlasDataBreak.Locations(ASites, AKinds);
    end;
  Result.LocationAt :=
    function(const ALocations: TArray<TAtlasDataLocation>; const AFileName: string; ALine: Integer): Integer
    begin
      Result := TAtlasDataBreak.LocationAt(ALocations, AFileName, ALine);
    end;
  Result.Place :=
    function(AValue: TAtlasDataSite): string
    begin
      Result := TAtlasDataBreak.Place(AValue);
    end;
  Result.Detail :=
    function(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues; const ANotEvaluated: string): string
    begin
      Result := TAtlasDataBreak.Detail(ASite, AValues, ANotEvaluated);
    end;
  Result.LogLine :=
    function(const ASite: TAtlasDataSite; const AValues: TAtlasDataValues; const ANotEvaluated: string): string
    begin
      Result := TAtlasDataBreak.LogLine(ASite, AValues, ANotEvaluated);
    end;
  Result.Judge :=
    function(const AChoice: TAtlasDataChoice; const ASites: TArray<TAtlasDataSite>;
      const AClasses: TArray<TAtlasDataClass>; const ALocation: TAtlasDataLocation;
        const AEvaluate: TAtlasDataEvaluate): TAtlasDataVerdict
    begin
      Result := TAtlasDataBreakWatch.Judge(AChoice, ASites, AClasses, ALocation, AEvaluate);
    end;
  Result.NewWatch :=
    function: IAtlasDataWatch
    begin
      Result := TAtlasDataWatcher.Create;
    end;
end;

procedure UseDataBreakLogic;
begin
  TAtlasDebugDataBreakSlot.Use(DataBreakLogic);
end;

procedure ReleaseDataBreakLogic;
begin
  TAtlasDebugDataBreakSlot.Release;
end;

end.
