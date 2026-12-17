/// <summary>Fenster „Atlas Components“ ohne VCL: Antworten lesen, Argumente bilden, filtern, zählen und die Höhe
/// aufteilen.</summary>
/// <remarks>
/// Fenster „Atlas Components“ (#3618) ohne VCL: die Antworten des Servers lesen (atlas.server.sbomComponents und
/// atlas.server.sbomDetails), Argumente der Befehle bilden, die Liste nach Gruppe, fehlenden Angaben und Suchtext
/// filtern, Zähler für Köpfe und Statuszeile und die Aufteilung der Höhe zwischen Liste und Detailbereich. Die Unit
/// liegt in der Rolle Hosting (ohne VCL): Frame, Format und Dienst nutzen sie, Hosting darf kein Root importieren.
/// </remarks>
unit Atlas.IDE.Build.Components.Hosting.View;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Build.Components.Contract,
  Atlas.IDE.Build.Components.Hosting.Texts;

type
  TAtlasComponentsView = class
  public const
    /// <summary>Höhen in logischen Pixeln: Detailbereich, kleinster Detailbereich und kleinste Liste. Der
    /// Detailbereich gibt zuerst nach.</summary>
    cDetailsHeight = 64;
    cMinDetailsHeight = 60;
    cMinListHeight = 100;
    /// <summary>Ab so vielen Komponenten zeigt die Statuszeile, wie viele die Liste zeigt.</summary>
    cVeryMany = 2000;
    cComponentsCommand = 'atlas.server.sbomComponents';
    cDetailsCommand = 'atlas.server.sbomDetails';
    cSbomCommand = 'atlas.server.sbom';
    /// <summary>Abstand der Nachfragen, solange der Server die Komponenten im Hintergrund ermittelt.</summary>
    cPollMs = 1500;
    /// <summary>Bleibt die Antwort so lange aus und kommt dann leer, war es eine Zeitüberschreitung (Watchdog des
    /// Servers nach requestTimeoutMs, Vorgabe 10 s, bzw. Grenze der Verbindung), kein Fehler beim Lesen.</summary>
    cTimeoutAfterMs = 9000;
  public
    /// <summary>Antwort "pending" von sbomComponents: Der Server ermittelt die Komponenten noch.</summary>
    class function IsPending(const AText: string): Boolean; static;
    /// <summary>Text für eine leere Antwort (Fehler oder Zeitlimit) nach AElapsedMs: Timeout ab cTimeoutAfterMs,
    /// sonst Failed.</summary>
    class function FailureText(AElapsedMs: UInt64): TAtlasComponentsTextId; static;
    /// <summary>Antwort von sbomComponents lesen; False bei unlesbarer Antwort oder "error".</summary>
    class function ParseSet(const AAnswer: TJSONValue; out ASet: TAtlasComponentsSet): Boolean; static;
    /// <summary>Liest die Antwort von atlas.server.sbomComponents in ASet; False bei ungültigem JSON.</summary>
    class function ParseSetText(const AText: string; out ASet: TAtlasComponentsSet): Boolean; static;
    /// <summary>Antwort von sbomDetails lesen; False bei unlesbarer Antwort.</summary>
    class function ParseDetails(const AText: string; out AAnswer: TAtlasDetailsAnswer): Boolean; static;
    /// <summary>Datei, Zahl der Komponenten und ob geschrieben wurde, aus der Antwort von atlas.server.sbom.</summary>
    class function ParseSbom(const AText: string; out AFile: string; out AComponents: Integer): Boolean; static;
    /// <summary>Argumente der Befehle als JSON-Text; leere Konfiguration oder Plattform bleiben weg.</summary>
    class function ComponentsArguments(const AProject, AConfiguration, APlatform: string): string; static;
    /// <summary>Argumente von atlas.server.sbomComponents für Projekt, Konfiguration und Plattform, mit AFormat auch
    /// für die gespeicherte Stückliste.</summary>
    class function SbomArguments(const AProject, AConfiguration, APlatform, AFormat: string): string; static;
    /// <summary>Argumente von atlas.server.sbomDetails: die Angaben ADetails und der zu schreibende Text
    /// AText.</summary>
    class function DetailsArguments(const ADetails: TAtlasComponentDetails; const AText: string): string; static;
    /// <summary>Gruppe nach dem Namen im JSON; unbekannte Namen zählen als Bibliothek (ThirdParty).</summary>
    class function OriginOf(const AName: string): TAtlasComponentOrigin; static;
    /// <summary>Fehlt der Komponente Version oder Lizenz?</summary>
    class function IsMissing(const ARow: TAtlasComponentRow): Boolean; static;
    /// <summary>Lassen sich die Angaben der Komponente ergänzen (sie hat einen Ordner)?</summary>
    class function CanComplete(const ARow: TAtlasComponentRow): Boolean; static;
    /// <summary>Trifft die Zeile den Filter?</summary>
    class function Matches(const ARow: TAtlasComponentRow; const AFilter: TAtlasComponentFilter): Boolean; static;
    /// <summary>Indizes der Zeilen, die der Filter zeigt, in der Reihenfolge der Gruppen (Installation,
    /// Bibliotheken, Projektgruppe, Laufzeitdateien), darin nach Name.</summary>
    class function Shown(const ARows: TAtlasComponentRows; const AFilter: TAtlasComponentFilter): TArray<Integer>;
      static;
    /// <summary>Zahl der Zeilen der Gruppe unter den gezeigten (AShown: Indizes aus Shown).</summary>
    class function CountIn(const ARows: TAtlasComponentRows; const AShown: TArray<Integer>;
      AOrigin: TAtlasComponentOrigin): Integer; static;
    /// <summary>Zahl der Komponenten, denen Version oder Lizenz fehlt.</summary>
    class function MissingCount(const ARows: TAtlasComponentRows): Integer; static;
    /// <summary>Höhe des Detailbereichs bei AAvailable Pixeln für Liste und Detailbereich (alles logische Pixel):
    /// cDetailsHeight, bei Platzmangel bis cMinDetailsHeight, wenn die Liste sonst unter cMinListHeight fiele.
    /// </summary>
    class function DetailsHeight(AAvailable: Integer): Integer; static;
    /// <summary>Datei der Stückliste neben der Exe in Kurzform: nur der Dateiname.</summary>
    class function ShortName(const APath: string): string; static;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONObject (H2443)
  System.Generics.Defaults,
  System.Math,
  System.StrUtils,
  Atlas.Text.Json;

const
  cOriginNames: array[TAtlasComponentOrigin] of string = ('installation', 'library', 'projectGroup', 'runtimeFile');
  cMapNames: array[TAtlasComponentMapState] of string = ('notUsed', 'reconciled', 'stale', 'notFound', 'unreadable');
  cMissingVersion = 'version';
  cMissingLicense = 'license';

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
  Result.Origin := TAtlasComponentsView.OriginOf(TJsonRead.Text(AItem, 'origin'));
  Result.UsedBy := Length(TJsonRead.Strings(AItem, 'usedBy'));
  for mMissing in TJsonRead.Strings(AItem, 'missing') do
  begin
    Result.MissingVersion := Result.MissingVersion or SameText(mMissing, cMissingVersion);
    Result.MissingLicense := Result.MissingLicense or SameText(mMissing, cMissingLicense);
  end;
end;

class function TAtlasComponentsView.OriginOf(const AName: string): TAtlasComponentOrigin;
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

class function TAtlasComponentsView.ParseSet(const AAnswer: TJSONValue; out ASet: TAtlasComponentsSet): Boolean;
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

class function TAtlasComponentsView.IsPending(const AText: string): Boolean;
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

class function TAtlasComponentsView.FailureText(AElapsedMs: UInt64): TAtlasComponentsTextId;
begin
  Result := TAtlasComponentsTextId.Failed;
  if AElapsedMs >= cTimeoutAfterMs then
  begin
    Result := TAtlasComponentsTextId.Timeout;
  end;
end;

class function TAtlasComponentsView.ParseSetText(const AText: string; out ASet: TAtlasComponentsSet): Boolean;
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

class function TAtlasComponentsView.ParseDetails(const AText: string; out AAnswer: TAtlasDetailsAnswer): Boolean;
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

class function TAtlasComponentsView.ParseSbom(const AText: string; out AFile: string;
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

class function TAtlasComponentsView.ComponentsArguments(const AProject, AConfiguration, APlatform: string): string;
begin
  Result := ArgumentsOf(TargetObject(AProject, AConfiguration, APlatform));
end;

class function TAtlasComponentsView.SbomArguments(const AProject, AConfiguration, APlatform,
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

class function TAtlasComponentsView.DetailsArguments(const ADetails: TAtlasComponentDetails;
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

class function TAtlasComponentsView.IsMissing(const ARow: TAtlasComponentRow): Boolean;
begin
  Result := ARow.MissingVersion or ARow.MissingLicense;
end;

class function TAtlasComponentsView.CanComplete(const ARow: TAtlasComponentRow): Boolean;
begin
  Result := (ARow.Origin = TAtlasComponentOrigin.ThirdParty) and (Trim(ARow.Folder) <> '');
end;

class function TAtlasComponentsView.Matches(const ARow: TAtlasComponentRow;
  const AFilter: TAtlasComponentFilter): Boolean;
var
  mSearch: string;
begin
  Result := False;
  if AFilter.HasOrigin and (ARow.Origin <> AFilter.Origin) then
  begin
    Exit;
  end;
  if AFilter.OnlyMissing and not IsMissing(ARow) then
  begin
    Exit;
  end;
  mSearch := Trim(AFilter.Search);
  Result := (mSearch = '') or ContainsText(ARow.Name, mSearch) or ContainsText(ARow.Version, mSearch) or
    ContainsText(ARow.License, mSearch) or ContainsText(ARow.Supplier, mSearch);
end;

class function TAtlasComponentsView.Shown(const ARows: TAtlasComponentRows;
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

class function TAtlasComponentsView.CountIn(const ARows: TAtlasComponentRows; const AShown: TArray<Integer>;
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

class function TAtlasComponentsView.MissingCount(const ARows: TAtlasComponentRows): Integer;
var
  mRow: TAtlasComponentRow;
begin
  Result := 0;
  for mRow in ARows do
  begin
    if IsMissing(mRow) then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasComponentsView.DetailsHeight(AAvailable: Integer): Integer;
begin
  Result := cDetailsHeight;
  if AAvailable - Result < cMinListHeight then
  begin
    Result := Max(cMinDetailsHeight, AAvailable - cMinListHeight);
  end;
end;

class function TAtlasComponentsView.ShortName(const APath: string): string;
begin
  Result := ExtractFileName(StringReplace(APath, '/', PathDelim, [rfReplaceAll]));
end;

end.
