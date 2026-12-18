/// <summary>Festgehaltene Trefferlisten der Atlas-Suche.</summary>
/// <remarks>
/// Festgehaltene Trefferlisten der Atlas-Suche (#2292): Die Liste im Reiter „Atlas-Suche“ wird mitgeschrieben
/// (BeginCurrent, AddCurrent). „Festhalten“ legt sie unter einem freien Namen als eigene Meldungsgruppe ab; neue
/// Suchen ersetzen nur die aktuelle Liste. Höchstens AMax Listen, die älteste fällt weg; AMax 0 schaltet das
/// Festhalten aus. Namen vergleichen ohne Groß-/Kleinschreibung wie die Meldungsgruppen der IDE. Ohne VCL und
/// ToolsAPI; das Meldungsfenster beschreibt Atlas.IDE.Search.Find.Hosting.Keep.</remarks>
unit Atlas.IDE.Search.Find.KeptLists;

interface

uses
  Atlas.IDE.Search.Find.Contract;

type
  TAtlasSearchKeptLists = class(TInterfacedObject, IAtlasSearchKeptLists)
  private
    FCurrent: TAtlasSearchList;
    FLists: TArray<TAtlasSearchList>;
    /// <summary>Stelle der Liste AName (Groß/klein egal); -1 ohne.</summary>
    function IndexOf(const AName: string): Integer;
    /// <summary>Freier Name aus ABaseName, bei Bedarf mit Nummer „(2)“, „(3)“ ….</summary>
    function FreeName(const ABaseName: string): string;
    /// <summary>Älteste Liste entfernen; Ergebnis ihr Name.</summary>
    function DropOldest: string;
  public
    /// <inheritdoc/>
    procedure BeginCurrent(const AQuery: TAtlasSearchQuery);
    /// <inheritdoc/>
    function AddCurrent(const ALine: TAtlasSearchListLine): Integer;
    /// <inheritdoc/>
    function Current: TAtlasSearchList;
    /// <inheritdoc/>
    function Keep(const ABaseName: string; AMax: Integer; out AKept: TAtlasSearchList;
      out ADropped: TArray<string>): Boolean;
    /// <inheritdoc/>
    function Trim(AMax: Integer): TArray<string>;
    /// <inheritdoc/>
    function Lists: TArray<TAtlasSearchList>;
    /// <inheritdoc/>
    function Find(const AName: string; out AList: TAtlasSearchList): Boolean;
    /// <inheritdoc/>
    function Remove(const AName: string): Boolean;
    /// <inheritdoc/>
    function Clear: TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  System.Math;

{ TAtlasSearchKeptLists }

function TAtlasSearchKeptLists.IndexOf(const AName: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FLists) do
  begin
    if SameText(FLists[mIndex].Name, AName) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasSearchKeptLists.FreeName(const ABaseName: string): string;
var
  mNumber: Integer;
begin
  Result := ABaseName;
  mNumber := 1;
  while IndexOf(Result) >= 0 do
  begin
    Inc(mNumber);
    Result := Format('%s (%d)', [ABaseName, mNumber]);
  end;
end;

function TAtlasSearchKeptLists.DropOldest: string;
begin
  Result := FLists[0].Name;
  Delete(FLists, 0, 1);
end;

procedure TAtlasSearchKeptLists.BeginCurrent(const AQuery: TAtlasSearchQuery);
begin
  FCurrent := Default(TAtlasSearchList);
  FCurrent.Query := AQuery;
end;

function TAtlasSearchKeptLists.AddCurrent(const ALine: TAtlasSearchListLine): Integer;
begin
  Result := Length(FCurrent.Lines);
  SetLength(FCurrent.Lines, Result + 1);
  FCurrent.Lines[Result] := ALine;
end;

function TAtlasSearchKeptLists.Current: TAtlasSearchList;
begin
  Result := FCurrent;
  Result.Lines := Copy(FCurrent.Lines);
end;

function TAtlasSearchKeptLists.Keep(const ABaseName: string; AMax: Integer; out AKept: TAtlasSearchList;
  out ADropped: TArray<string>): Boolean;
begin
  AKept := Default(TAtlasSearchList);
  ADropped := nil;
  Result := (AMax > 0) and not FCurrent.Query.IsEmpty;
  if not Result then
  begin
    Exit;
  end;
  AKept := Current;
  AKept.Name := FreeName(ABaseName);
  FLists := FLists + [AKept];
  ADropped := Trim(AMax);
end;

function TAtlasSearchKeptLists.Trim(AMax: Integer): TArray<string>;
begin
  Result := nil;
  while Length(FLists) > Max(AMax, 0) do
  begin
    Result := Result + [DropOldest];
  end;
end;

function TAtlasSearchKeptLists.Lists: TArray<TAtlasSearchList>;
var
  mIndex: Integer;
begin
  Result := nil;
  SetLength(Result, Length(FLists));
  for mIndex := 0 to High(FLists) do
  begin
    Result[mIndex].Name := FLists[mIndex].Name;
    Result[mIndex].Query := FLists[mIndex].Query;
  end;
end;

function TAtlasSearchKeptLists.Find(const AName: string; out AList: TAtlasSearchList): Boolean;
var
  mIndex: Integer;
begin
  AList := Default(TAtlasSearchList);
  mIndex := IndexOf(AName);
  Result := mIndex >= 0;
  if Result then
  begin
    AList := FLists[mIndex];
    AList.Lines := Copy(FLists[mIndex].Lines);
  end;
end;

function TAtlasSearchKeptLists.Remove(const AName: string): Boolean;
var
  mIndex: Integer;
begin
  mIndex := IndexOf(AName);
  Result := mIndex >= 0;
  if Result then
  begin
    Delete(FLists, mIndex, 1);
  end;
end;

function TAtlasSearchKeptLists.Clear: TArray<string>;
begin
  Result := Trim(0);
end;

end.
