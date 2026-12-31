/// <summary>Kern des Fensters „Atlas Components“ ohne VCL und Open Tools API: Antworten lesen, Argumente bilden,
/// filtern und zählen.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618), Kern ohne VCL und Open Tools API: TAtlasComponentsReader liest die Antworten des
/// Servers (atlas.server.sbomComponents, atlas.server.sbomDetails, atlas.server.sbom), bildet die Argumente der Befehle
/// und filtert die Liste nach Gruppe, fehlenden Angaben und Suchtext.</remarks>
unit Atlas.IDE.Build.Components.Providers.View;

interface

uses
  System.JSON,
  Atlas.IDE.Build.Components.Contract;

type
  TAtlasComponentsReader = class(TInterfacedObject, IAtlasComponentsLogic)
  private
    /// <summary>Antwort von sbomComponents lesen; False bei unlesbarer Antwort oder "error".</summary>
    function ParseSet(const AAnswer: TJSONValue; out ASet: TAtlasComponentsSet): Boolean;
    /// <summary>Trifft die Zeile den Filter?</summary>
    function Matches(const ARow: TAtlasComponentRow; const AFilter: TAtlasComponentFilter): Boolean;
  public
    /// <summary>Gruppe nach dem Namen im JSON; unbekannte Namen zählen als Bibliothek (ThirdParty).</summary>
    class function OriginOf(const AName: string): TAtlasComponentOrigin; static;
    /// <inheritdoc/>
    function IsPending(const AText: string): Boolean;
    /// <inheritdoc/>
    function ParseSetText(const AText: string; out ASet: TAtlasComponentsSet): Boolean;
    /// <inheritdoc/>
    function ParseDetails(const AText: string; out AAnswer: TAtlasDetailsAnswer): Boolean;
    /// <inheritdoc/>
    function ParseSbom(const AText: string; out AFile: string; out AComponents: Integer): Boolean;
    /// <inheritdoc/>
    function ComponentsArguments(const AProject, AConfiguration, APlatform: string): string;
    /// <inheritdoc/>
    function SbomArguments(const AProject, AConfiguration, APlatform, AFormat: string): string;
    /// <inheritdoc/>
    function DetailsArguments(const ADetails: TAtlasComponentDetails; const AText: string): string;
    /// <inheritdoc/>
    function Shown(const ARows: TAtlasComponentRows; const AFilter: TAtlasComponentFilter): TArray<Integer>;
    /// <inheritdoc/>
    function CountIn(const ARows: TAtlasComponentRows; const AShown: TArray<Integer>;
      AOrigin: TAtlasComponentOrigin): Integer;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  System.Generics.Defaults,
  Atlas.Text.Json;

const
  cOriginNames: array[TAtlasComponentOrigin] of string = ('installation', 'library', 'projectGroup', 'runtimeFile');
  cMapNames: array[TAtlasComponentMapState] of string = ('notUsed', 'reconciled', 'stale', 'notFound', 'unreadable');
  cMissingVersion = 'version';
  cMissingLicense = 'license';

/// <summary>Stand des Abgleichs nach dem Namen im JSON; unbekannte Namen zählen als „nicht abgeglichen“.</summary>
function MapStateOf(const AName: string): TAtlasComponentMapState;
var
  mState: TAtlasComponentMapState;
begin
  Result := TAtlasComponentMapState.NotUsed;
  for mState := Low(TAtlasComponentMapState) to High(TAtlasComponentMapState) do
  begin
    if SameText(AName, cMapNames[mState]) then
    begin
      Exit(mState);
    end;
  end;
end;

/// <summary>Zeile aus einem Eintrag von "components".</summary>
function RowOf(const AItem: TJSONObject): TAtlasComponentRow;
var
  mMissing: string;
begin
  Result := Default(TAtlasComponentRow);
  Result.Name := TJsonRead.Text(AItem, 'name');
  Result.Version := TJsonRead.Text(AItem, 'version');
  Result.License := TJsonRead.Text(AItem, 'license');
  Result.Supplier := TJsonRead.Text(AItem, 'supplier');
  Result.Purl := TJsonRead.Text(AItem, 'purl');
  Result.Folder := TJsonRead.Text(AItem, 'folder');
  Result.FileName := TJsonRead.Text(AItem, 'file');
  Result.Origin := TAtlasComponentsReader.OriginOf(TJsonRead.Text(AItem, 'origin'));
  Result.UsedBy := Length(TJsonRead.Strings(AItem, 'usedBy'));
  for mMissing in TJsonRead.Strings(AItem, 'missing') do
  begin
    Result.MissingVersion := Result.MissingVersion or SameText(mMissing, cMissingVersion);
    Result.MissingLicense := Result.MissingLicense or SameText(mMissing, cMissingLicense);
  end;
end;

{ TAtlasComponentsReader }

class function TAtlasComponentsReader.OriginOf(const AName: string): TAtlasComponentOrigin;
var
  mOrigin: TAtlasComponentOrigin;
begin
  Result := TAtlasComponentOrigin.ThirdParty;
  for mOrigin := Low(TAtlasComponentOrigin) to High(TAtlasComponentOrigin) do
  begin
    if SameText(AName, cOriginNames[mOrigin]) then
    begin
      Exit(mOrigin);
    end;
  end;
end;

function TAtlasComponentsReader.ParseSet(const AAnswer: TJSONValue; out ASet: TAtlasComponentsSet): Boolean;
var
  mObject, mItem: TJSONObject;
begin
  ASet := Default(TAtlasComponentsSet);
  mObject := TJsonRead.AsObject(AAnswer);
  Result := (mObject <> nil) and (TJsonRead.Text(mObject, 'error') = '');
  if not Result then
  begin
    Exit;
  end;
  ASet.Project := TJsonRead.Text(mObject, 'project');
  ASet.Configuration := TJsonRead.Text(mObject, 'config');
  ASet.Platform := TJsonRead.Text(mObject, 'platform');
  ASet.Root := TJsonRead.Text(mObject, 'root');
  ASet.MapState := MapStateOf(TJsonRead.Text(mObject, 'mapState'));
  ASet.MapFile := TJsonRead.Text(mObject, 'mapFile');
  ASet.MapStamp := TJsonRead.IsoTime(mObject, 'mapStamp', True);
  for mItem in TJsonRead.Objects(mObject, 'components') do
  begin
    ASet.Rows := ASet.Rows + [RowOf(mItem)];
  end;
end;

function TAtlasComponentsReader.IsPending(const AText: string): Boolean;
var
  mValue: TJSONValue;
begin
  mValue := TJsonRead.Parse(AText);
  try
    Result := (mValue is TJSONObject) and TJsonRead.Flag(TJSONObject(mValue), 'pending');
  finally
    mValue.Free;
  end;
end;

function TAtlasComponentsReader.ParseSetText(const AText: string; out ASet: TAtlasComponentsSet): Boolean;
var
  mValue: TJSONValue;
begin
  ASet := Default(TAtlasComponentsSet);
  mValue := TJsonRead.Parse(AText);
  try
    Result := (mValue <> nil) and ParseSet(mValue, ASet);
  finally
    mValue.Free;
  end;
end;

function TAtlasComponentsReader.ParseDetails(const AText: string; out AAnswer: TAtlasDetailsAnswer): Boolean;
var
  mObject: TJSONObject;
begin
  AAnswer := Default(TAtlasDetailsAnswer);
  mObject := TJsonRead.ParseObject(AText);
  try
    Result := (mObject <> nil) and (TJsonRead.Value(mObject, 'ok') <> nil);
    if not Result then
    begin
      Exit;
    end;
    AAnswer.Ok := TJsonRead.Flag(mObject, 'ok');
    AAnswer.Text := TJsonRead.Text(mObject, 'text');
    AAnswer.License := TJsonRead.Text(mObject, 'license');
    AAnswer.Field := TJsonRead.Text(mObject, 'field');
    AAnswer.Message := TJsonRead.Text(mObject, 'message');
    AAnswer.Suggestion := TJsonRead.Text(mObject, 'suggestion');
  finally
    mObject.Free;
  end;
end;

function TAtlasComponentsReader.ParseSbom(const AText: string; out AFile: string;
  out AComponents: Integer): Boolean;
var
  mObject: TJSONObject;
begin
  AFile := '';
  AComponents := 0;
  mObject := TJsonRead.ParseObject(AText);
  try
    Result := (mObject <> nil) and TJsonRead.Flag(mObject, 'written');
    if Result then
    begin
      AFile := TJsonRead.Text(mObject, 'file');
      AComponents := TJsonRead.Int(mObject, 'components');
    end;
  finally
    mObject.Free;
  end;
end;

/// <summary>Argumentliste mit einem Objekt als JSON-Text.</summary>
function ArgumentsOf(AObject: TJSONObject): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(AObject);
    Result := mArguments.ToJSON([]);
  finally
    mArguments.Free;
  end;
end;

/// <summary>Projekt, Konfiguration und Plattform, wie beide Befehle sie nehmen.</summary>
function TargetObject(const AProject, AConfiguration, APlatform: string): TJSONObject;
begin
  Result := TJSONObject.Create;
  TJsonBuild.AddText(Result, 'project', AProject);
  if AConfiguration <> '' then
  begin
    TJsonBuild.AddText(Result, 'config', AConfiguration);
  end;
  if APlatform <> '' then
  begin
    TJsonBuild.AddText(Result, 'platform', APlatform);
  end;
end;

function TAtlasComponentsReader.ComponentsArguments(const AProject, AConfiguration, APlatform: string): string;
begin
  Result := ArgumentsOf(TargetObject(AProject, AConfiguration, APlatform));
end;

function TAtlasComponentsReader.SbomArguments(const AProject, AConfiguration, APlatform,
  AFormat: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TargetObject(AProject, AConfiguration, APlatform);
  if AFormat <> '' then
  begin
    TJsonBuild.AddText(mObject, 'format', AFormat);
  end;
  TJsonBuild.AddFlag(mObject, 'write', True);
  // Im Hintergrund des Servers ("pending", das Fenster fragt nach): sonst scheitert ein großes Projekt am Zeitlimit.
  TJsonBuild.AddFlag(mObject, 'background', True);
  Result := ArgumentsOf(mObject);
end;

function TAtlasComponentsReader.DetailsArguments(const ADetails: TAtlasComponentDetails;
  const AText: string): string;
var
  mObject: TJSONObject;
begin
  mObject := TJSONObject.Create;
  TJsonBuild.AddText(mObject, 'text', AText);
  TJsonBuild.AddText(mObject, 'match', ADetails.Folder);
  TJsonBuild.AddText(mObject, 'name', ADetails.Name);
  TJsonBuild.AddText(mObject, 'version', ADetails.Version);
  TJsonBuild.AddText(mObject, 'license', ADetails.License);
  TJsonBuild.AddText(mObject, 'supplier', ADetails.Supplier);
  TJsonBuild.AddText(mObject, 'purl', ADetails.Purl);
  Result := ArgumentsOf(mObject);
end;

function TAtlasComponentsReader.Matches(const ARow: TAtlasComponentRow;
  const AFilter: TAtlasComponentFilter): Boolean;
var
  mSearch: string;
begin
  Result := False;
  if AFilter.HasOrigin and (ARow.Origin <> AFilter.Origin) then
  begin
    Exit;
  end;
  if AFilter.OnlyMissing and not ARow.IsMissing then
  begin
    Exit;
  end;
  mSearch := Trim(AFilter.Search);
  Result := (mSearch = '') or ContainsText(ARow.Name, mSearch) or ContainsText(ARow.Version, mSearch) or
    ContainsText(ARow.License, mSearch) or ContainsText(ARow.Supplier, mSearch);
end;

function TAtlasComponentsReader.Shown(const ARows: TAtlasComponentRows;
  const AFilter: TAtlasComponentFilter): TArray<Integer>;
var
  mIndex: Integer;
  mRows: TAtlasComponentRows;
begin
  Result := nil;
  mRows := ARows;
  for mIndex := 0 to High(mRows) do
  begin
    if Matches(mRows[mIndex], AFilter) then
    begin
      Result := Result + [mIndex];
    end;
  end;
  // Gruppe, dann Name; Gleichstand entscheidet der Index (die Sortierung ist nicht stabil).
  TArray.Sort<Integer>(Result, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := Ord(mRows[ALeft].Origin) - Ord(mRows[ARight].Origin);
      if Result = 0 then
      begin
        Result := CompareText(mRows[ALeft].Name, mRows[ARight].Name);
      end;
      if Result = 0 then
      begin
        Result := ALeft - ARight;
      end;
    end));
end;

function TAtlasComponentsReader.CountIn(const ARows: TAtlasComponentRows; const AShown: TArray<Integer>;
  AOrigin: TAtlasComponentOrigin): Integer;
var
  mIndex: Integer;
begin
  Result := 0;
  for mIndex in AShown do
  begin
    if ARows[mIndex].Origin = AOrigin then
    begin
      Inc(Result);
    end;
  end;
end;

end.
