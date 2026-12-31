/// <summary>Kern der Suche über alle Projektoptionen ohne VCL und Open Tools API: Antwort lesen, Argumente bauen,
/// Seiten zuordnen.</summary>
/// <remarks>
/// Suche über alle Projektoptionen (#792), Kern ohne VCL und Open Tools API: TAtlasOptionSearchReader liest die Antwort
/// von atlas.server.projectOptionSearch in das Ergebnis und baut die Argumente des Befehls.</remarks>
unit Atlas.IDE.Build.ProjectOptionSearch.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.ProjectOptionSearch.Contract;

type
  TAtlasOptionSearchReader = record
  public const
    /// <summary>Mehr Treffer zeigt das Fenster nicht; wer mehr sehen will, tippt genauer.</summary>
    cLimit = 100;
  public
    /// <summary>Antwort von atlas.server.projectOptionSearch; False bei null oder unlesbarer Antwort.</summary>
    class function FromJson(const AValue: TJSONValue; out AResult: TAtlasOptionSearchResult): Boolean; static;
    /// <summary>Wie FromJson, aus dem Text der Antwort.</summary>
    class function FromText(const AText: string; out AResult: TAtlasOptionSearchResult): Boolean; static;
    /// <summary>Argumente des Befehls als JSON-Array: das Projekt und die Eingabe.</summary>
    class function Arguments(const AProject, AQuery: string): string; static;
    /// <summary>Kern für die IDE-Seite: FromText und Arguments.</summary>
    class function Logic: TAtlasOptionSearchLogic; static;
  end;

  /// <summary>Welcher Knoten im Seitenbaum der Projektoptionen gehört zu einem Treffer?</summary>
  TAtlasOptionSearchPages = record
  public const
    /// <summary>Beschriftung des Knotens gleich der der Seite.</summary>
    cExact = 100;
    /// <summary>Die Gruppe darüber heißt wie die Gruppe der Seite; unterscheidet gleich benannte Seiten.</summary>
    cGroupBonus = 20;
    /// <summary>Beschriftung beginnt wie die der Seite (die IDE hängt je nach Version Zusätze an).</summary>
    cPrefix = 60;
    /// <summary>Kürzere Beschriftungen zählen nur bei genauer Übereinstimmung.</summary>
    cMinPrefix = 4;
  public
    /// <summary>Punkte des Knotens AText mit seinen Vorfahren (der unmittelbare zuerst) für die Seite, die ALeaves
    /// und AGroups in beiden Sprachen benennen; 0 = passt nicht.</summary>
    class function Score(const ALeaves, AGroups: TArray<string>; const AText: string;
      const AAncestors: TArray<string>): Integer; static;
  end;

implementation

uses
  Atlas.Text.Json;

function CellOf(const AEntry: TJSONObject): TAtlasOptionSearchCell;
begin
  Result := Default(TAtlasOptionSearchCell);
  Result.Present := TJsonRead.Flag(AEntry, 'present');
  Result.Value := TJsonRead.Text(AEntry, 'value');
  Result.Origin := TJsonRead.Text(AEntry, 'origin');
end;

function CellsOf(const AEntry: TJSONObject): TArray<TAtlasOptionSearchCell>;
var
  mItem: TJSONObject;
begin
  Result := nil;
  for mItem in TJsonRead.Objects(AEntry, 'cells') do
  begin
    Result := Result + [CellOf(mItem)];
  end;
end;

function HitOf(const AEntry: TJSONObject): TAtlasOptionSearchHit;
begin
  Result := Default(TAtlasOptionSearchHit);
  Result.Name := TJsonRead.Text(AEntry, 'name');
  Result.Display := TJsonRead.Text(AEntry, 'display');
  Result.OtherDisplay := TJsonRead.Text(AEntry, 'otherDisplay');
  Result.Page := TJsonRead.Text(AEntry, 'page');
  Result.PageLeaves := TJsonRead.Strings(AEntry, 'pageLeaf');
  Result.PageGroups := TJsonRead.Strings(AEntry, 'pageGroup');
  Result.Kind := TJsonRead.Text(AEntry, 'kind');
  Result.Switch := TJsonRead.Text(AEntry, 'switch');
  Result.LongSwitch := TJsonRead.Text(AEntry, 'longSwitch');
  Result.Match := TJsonRead.Text(AEntry, 'match');
  Result.Known := TJsonRead.Flag(AEntry, 'known');
  Result.Differs := TJsonRead.Flag(AEntry, 'differs');
  Result.IsSet := TJsonRead.Flag(AEntry, 'set');
  Result.Cells := CellsOf(AEntry);
end;

function ColumnsOf(const AObject: TJSONObject): TArray<string>;
var
  mColumn: TJSONObject;
begin
  Result := nil;
  for mColumn in TJsonRead.Objects(AObject, 'columns') do
  begin
    Result := Result + [TJsonRead.Text(mColumn, 'caption')];
  end;
end;

/// <summary>Beschriftung ohne Tastenkürzel (&amp;), ohne Auslassungspunkte am Ende und ohne Leerraum.</summary>
function PlainCaption(const AText: string): string;
begin
  Result := Trim(Trim(AText.Replace('&', '')).TrimRight(['.', '…']));
end;

function InList(const AList: TArray<string>; const AText: string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    Result := Result or ((mItem <> '') and SameText(PlainCaption(mItem), AText));
  end;
end;

function StartsList(const AList: TArray<string>; const AText: string): Boolean;
var
  mItem: string;
  mPlain: string;
begin
  Result := False;
  for mItem in AList do
  begin
    mPlain := PlainCaption(mItem);
    Result := Result or ((Length(mPlain) >= TAtlasOptionSearchPages.cMinPrefix) and
      (Length(AText) >= TAtlasOptionSearchPages.cMinPrefix) and
      (AText.StartsWith(mPlain, True) or mPlain.StartsWith(AText, True)));
  end;
end;

{ TAtlasOptionSearchReader }

class function TAtlasOptionSearchReader.FromJson(const AValue: TJSONValue;
  out AResult: TAtlasOptionSearchResult): Boolean;
var
  mObject, mHit: TJSONObject;
begin
  AResult := Default(TAtlasOptionSearchResult);
  mObject := TJsonRead.AsObject(AValue);
  Result := (mObject <> nil) and (TJsonRead.Items(mObject, 'hits') <> nil) and
    (TJsonRead.Items(mObject, 'columns') <> nil);
  if not Result then
  begin
    Exit;
  end;
  AResult.Columns := ColumnsOf(mObject);
  AResult.Bds := TJsonRead.Text(mObject, 'bds');
  for mHit in TJsonRead.Objects(mObject, 'hits') do
  begin
    AResult.Hits := AResult.Hits + [HitOf(mHit)];
  end;
  AResult.Total := TJsonRead.IntOr(mObject, 'total', Length(AResult.Hits));
end;

class function TAtlasOptionSearchReader.FromText(const AText: string; out AResult: TAtlasOptionSearchResult): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJsonRead.Parse(AText);
  try
    Result := FromJson(mValue, AResult);
  finally
    mValue.Free;
  end;
end;

class function TAtlasOptionSearchReader.Arguments(const AProject, AQuery: string): string;
begin
  Result := '[{"projects":[' + TJsonText.Quote(AProject) + '],"query":' + TJsonText.Quote(AQuery) + ',"limit":' +
    IntToStr(cLimit) + '}]';
end;

class function TAtlasOptionSearchReader.Logic: TAtlasOptionSearchLogic;
begin
  Result := Default(TAtlasOptionSearchLogic);
  Result.Read :=
    function(const AText: string; out AResult: TAtlasOptionSearchResult): Boolean
    begin
      Result := FromText(AText, AResult);
    end;
  Result.Arguments :=
    function(const AProject, AQuery: string): string
    begin
      Result := Arguments(AProject, AQuery);
    end;
end;

{ TAtlasOptionSearchPages }

class function TAtlasOptionSearchPages.Score(const ALeaves, AGroups: TArray<string>; const AText: string;
  const AAncestors: TArray<string>): Integer;
var
  mText: string;
begin
  Result := 0;
  mText := PlainCaption(AText);
  if mText = '' then
  begin
    Exit;
  end;
  if InList(ALeaves, mText) then
  begin
    Result := cExact;
  end
  else if StartsList(ALeaves, mText) then
  begin
    Result := cPrefix;
  end;
  if (Result > 0) and (Length(AAncestors) > 0) and InList(AGroups, PlainCaption(AAncestors[0])) then
  begin
    Inc(Result, cGroupBonus);
  end;
end;

end.
