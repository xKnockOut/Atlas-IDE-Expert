/// <summary>Stern eines Issues in JSON: Antwort des Trackers und eigene Zwischenspeicher (#2435).</summary>
unit Atlas.IDE.Tracker.Issues.Internals.StarJson;

interface

uses
  System.JSON,
  Atlas.IDE.Tracker.Issues.Contract;

type
  /// <summary>true = beobachtet, false = nicht beobachtet, alles andere = unbekannt.</summary>
  TAtlasStarJson = class
  public
    /// <summary>Stern aus dem Feld AName von AObject.</summary>
    class function Read(AObject: TJSONObject; const AName: string): TAtlasTrackerStar; static;
    /// <summary>AStar als Feld AName an AObject; unbekannt fehlt.</summary>
    class procedure Add(AObject: TJSONObject; const AName: string; AStar: TAtlasTrackerStar); static;
  end;

implementation

{ TAtlasStarJson }

class function TAtlasStarJson.Read(AObject: TJSONObject; const AName: string): TAtlasTrackerStar;
var
  mValue: TJSONValue;
begin
  Result := TAtlasTrackerStar.Unknown;
  mValue := AObject.Values[AName];
  if mValue is TJSONBool then
  begin
    Result := TAtlasTrackerStar.Off;
    if TJSONBool(mValue).AsBoolean then
    begin
      Result := TAtlasTrackerStar.Starred;
    end;
  end;
end;

class procedure TAtlasStarJson.Add(AObject: TJSONObject; const AName: string; AStar: TAtlasTrackerStar);
begin
  if AStar <> TAtlasTrackerStar.Unknown then
  begin
    AObject.AddPair(AName, TJSONBool.Create(AStar = TAtlasTrackerStar.Starred));
  end;
end;

end.
