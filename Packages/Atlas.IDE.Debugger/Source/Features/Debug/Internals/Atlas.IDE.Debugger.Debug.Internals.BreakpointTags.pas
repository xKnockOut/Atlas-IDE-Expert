/// <summary>Etiketten der Haltepunkte ohne VCL und Open Tools API: Stichwörter je Haltepunkt, persönlich
/// abgelegt.</summary>
/// <remarks>
/// Etiketten der Haltepunkte (#863), ohne VCL und Open Tools API: frei
/// vergebbare Stichwörter („Import“, „Bug 4711“), mehrere je Haltepunkt.
/// Etiketten sind persönlich: Ablage %LOCALAPPDATA%\Atlas\breakpoint-tags.json
/// über TAtlasDataFile (atomar, unbrauchbare Datei als .defekt daneben), neben
/// den anderen persönlichen Ablagen des Debuggers. Schlüssel ist Projekt,
/// Datei und Zeile (ab 1); wandert ein Haltepunkt, ziehen seine Etiketten mit
/// (Move).
/// Etiketten ohne Groß-/Kleinschreibung verglichen, ohne Leerraum am Rand und
/// ohne Doppel; die erste Schreibweise bleibt. Ein Haltepunkt ohne Etiketten
/// fällt aus der Ablage.
/// Format 1:
///   {"format": 1,
///    "breakpoints": [{"project": "C:\\App\\App.dproj", "file": "C:\\App\\Kunde.pas",
///                     "line": 42, "tags": ["Import", "Bug 4711"]}]}
/// Nicht threadsicher: Die IDE liest und schreibt nur im Hauptthread.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakpointTags;

interface

uses
  System.SysUtils,
  Atlas.IDE.Debugger.Debug.Contract.BreakpointTags;

type
  /// <summary>Etiketten eines Haltepunkts.</summary>
  TAtlasBreakpointTagEntry = record
    Project: string;
    FileName: string;
    /// <summary>Ab 1.</summary>
    Line: Integer;
    Tags: TArray<string>;
    /// <summary>Gehört der Eintrag zu Projekt AProject, Datei AFileName und Zeile ALine (Pfade ohne
    /// Groß-/Kleinschreibung)?</summary>
    function Matches(const AProject, AFileName: string; ALine: Integer): Boolean;
  end;

  /// <summary>Etiketten aller Haltepunkte als IAtlasBreakpointTagStore für das Hosting (#3093).</summary>
  TAtlasBreakpointTagStore = class(TInterfacedObject, IAtlasBreakpointTagStore)
  public const
    cFormat = 1;
    cFileName = 'breakpoint-tags.json';
  private
    FEntries: TArray<TAtlasBreakpointTagEntry>;
    /// <summary>Trimmt und lässt leere Etiketten und Doppel (ohne Groß/klein) weg.</summary>
    class function Normalize(const ATags: TArray<string>): TArray<string>; static;
    /// <summary>Index des Eintrags zu Projekt, Datei und Zeile; -1 ohne.</summary>
    function IndexOf(const AProject, AFileName: string; ALine: Integer): Integer;
  public
    /// <summary>Liest die Ablage aus AFolder; ohne Ordner, ohne Datei oder bei unbrauchbarer Datei leer.</summary>
    class function Load(const AFolder: string): IAtlasBreakpointTagStore; static;
    /// <summary>Ersetzt die Einträge durch die aus AText; False und leer bei unbrauchbarem Text. Unbrauchbare
    /// Einträge entfallen.</summary>
    function Parse(const AText: string): Boolean;
    /// <summary>Ablage als JSON-Text mit Formatnummer.</summary>
    function ToJson: string;
    /// <inheritdoc/>
    function TagsOf(const AProject, AFileName: string; ALine: Integer): TArray<string>;
    /// <inheritdoc/>
    function AllTags(const AProject: string): TArray<string>;
    /// <inheritdoc/>
    function SetTags(const AProject, AFileName: string; ALine: Integer; const ATags: TArray<string>): Boolean;
    /// <inheritdoc/>
    function AddTag(const AProject, AFileName: string; ALine: Integer; const ATag: string): Boolean;
    /// <inheritdoc/>
    function RemoveTag(const AProject, AFileName: string; ALine: Integer; const ATag: string): Boolean;
    /// <inheritdoc/>
    function Forget(const AProject, AFileName: string; ALine: Integer): Boolean;
    /// <inheritdoc/>
    function Move(const AProject, AFileName: string; AFromLine, AToLine: Integer): Boolean;
    /// <inheritdoc/>
    function Save(const AFolder: string): Boolean;
    /// <summary>Haltepunkte mit Etiketten in der Reihenfolge der Ablage.</summary>
    property Entries: TArray<TAtlasBreakpointTagEntry> read FEntries;
  end;

implementation

uses
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.Text.Json,
  Atlas.Text.PathKeys;

const
  cKind = 'Breakpoint tags';
  cKeyFormat = 'format';
  cKeyBreakpoints = 'breakpoints';
  cKeyProject = 'project';
  cKeyFile = 'file';
  cKeyLine = 'line';
  cKeyTags = 'tags';
  cJsonIndent = 2;

function IndexOfTag(const ATags: TArray<string>; const ATag: string): Integer;
begin
  for Result := 0 to High(ATags) do
  begin
    if SameText(ATags[Result], ATag) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function SameTags(const ALeft, ARight: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(ALeft) = Length(ARight);
  for mIndex := 0 to High(ALeft) do
  begin
    Result := Result and (ALeft[mIndex] = ARight[mIndex]);
  end;
end;

{ TAtlasBreakpointTagEntry }

function TAtlasBreakpointTagEntry.Matches(const AProject, AFileName: string; ALine: Integer): Boolean;
begin
  Result := (Line = ALine) and TPathKeys.Same(FileName, AFileName) and TPathKeys.Same(Project, AProject);
end;

{ TAtlasBreakpointTagStore }

class function TAtlasBreakpointTagStore.Normalize(const ATags: TArray<string>): TArray<string>;
var
  mTag, mTrimmed: string;
begin
  Result := nil;
  for mTag in ATags do
  begin
    mTrimmed := Trim(mTag);
    if (mTrimmed <> '') and (IndexOfTag(Result, mTrimmed) < 0) then
    begin
      Result := Result + [mTrimmed];
    end;
  end;
end;

function TAtlasBreakpointTagStore.IndexOf(const AProject, AFileName: string; ALine: Integer): Integer;
begin
  for Result := 0 to High(FEntries) do
  begin
    if FEntries[Result].Matches(AProject, AFileName, ALine) then
    begin
      Exit;
    end;
  end;
  Result := -1;
end;

function TAtlasBreakpointTagStore.TagsOf(const AProject, AFileName: string; ALine: Integer): TArray<string>;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOf(AProject, AFileName, ALine);
  if mIndex >= 0 then
  begin
    Result := Copy(FEntries[mIndex].Tags);
  end;
end;

function TAtlasBreakpointTagStore.SetTags(const AProject, AFileName: string; ALine: Integer;
  const ATags: TArray<string>): Boolean;
var
  mIndex: Integer;
  mTags: TArray<string>;
  mEntry: TAtlasBreakpointTagEntry;
begin
  mTags := Normalize(ATags);
  mIndex := IndexOf(AProject, AFileName, ALine);
  if mIndex < 0 then
  begin
    Result := (Length(mTags) > 0) and (AFileName <> '') and (ALine > 0);
    if Result then
    begin
      mEntry.Project := AProject;
      mEntry.FileName := AFileName;
      mEntry.Line := ALine;
      mEntry.Tags := mTags;
      FEntries := FEntries + [mEntry];
    end;
    Exit;
  end;
  Result := not SameTags(FEntries[mIndex].Tags, mTags);
  if Length(mTags) = 0 then
  begin
    Delete(FEntries, mIndex, 1);
  end
  else
  begin
    FEntries[mIndex].Tags := mTags;
  end;
end;

function TAtlasBreakpointTagStore.AddTag(const AProject, AFileName: string; ALine: Integer;
  const ATag: string): Boolean;
var
  mTags: TArray<string>;
begin
  mTags := TagsOf(AProject, AFileName, ALine);
  Result := (Trim(ATag) <> '') and (IndexOfTag(mTags, Trim(ATag)) < 0);
  if Result then
  begin
    Result := SetTags(AProject, AFileName, ALine, mTags + [ATag]);
  end;
end;

function TAtlasBreakpointTagStore.RemoveTag(const AProject, AFileName: string; ALine: Integer;
  const ATag: string): Boolean;
var
  mTags: TArray<string>;
  mIndex: Integer;
begin
  mTags := TagsOf(AProject, AFileName, ALine);
  mIndex := IndexOfTag(mTags, Trim(ATag));
  Result := mIndex >= 0;
  if Result then
  begin
    Delete(mTags, mIndex, 1);
    SetTags(AProject, AFileName, ALine, mTags);
  end;
end;

function TAtlasBreakpointTagStore.Forget(const AProject, AFileName: string; ALine: Integer): Boolean;
begin
  Result := SetTags(AProject, AFileName, ALine, nil);
end;

function TAtlasBreakpointTagStore.Move(const AProject, AFileName: string; AFromLine, AToLine: Integer): Boolean;
var
  mTags: TArray<string>;
begin
  mTags := TagsOf(AProject, AFileName, AFromLine);
  Result := (Length(mTags) > 0) and (AFromLine <> AToLine);
  if Result then
  begin
    Forget(AProject, AFileName, AFromLine);
    SetTags(AProject, AFileName, AToLine, TagsOf(AProject, AFileName, AToLine) + mTags);
  end;
end;

function TAtlasBreakpointTagStore.AllTags(const AProject: string): TArray<string>;
var
  mEntry: TAtlasBreakpointTagEntry;
  mTag: string;
begin
  Result := nil;
  for mEntry in FEntries do
  begin
    if TPathKeys.Same(mEntry.Project, AProject) then
    begin
      for mTag in mEntry.Tags do
      begin
        if IndexOfTag(Result, mTag) < 0 then
        begin
          Result := Result + [mTag];
        end;
      end;
    end;
  end;
  TArray.Sort<string>(Result, TComparer<string>.Construct(
    function(const ALeft, ARight: string): Integer
    begin
      Result := CompareText(ALeft, ARight);
      if Result = 0 then
      begin
        Result := CompareStr(ALeft, ARight);
      end;
    end));
end;

function EntryJson(const AEntry: TAtlasBreakpointTagEntry): TJSONObject;
var
  mList: TJSONArray;
  mTag: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair(cKeyProject, AEntry.Project);
  Result.AddPair(cKeyFile, AEntry.FileName);
  Result.AddPair(cKeyLine, TJSONNumber.Create(AEntry.Line));
  mList := TJSONArray.Create;
  for mTag in AEntry.Tags do
  begin
    mList.Add(mTag);
  end;
  Result.AddPair(cKeyTags, mList);
end;

function TAtlasBreakpointTagStore.ToJson: string;
var
  mRoot: TJSONObject;
  mList: TJSONArray;
  mEntry: TAtlasBreakpointTagEntry;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair(cKeyFormat, TJSONNumber.Create(cFormat));
    mList := TJSONArray.Create;
    for mEntry in FEntries do
    begin
      mList.AddElement(EntryJson(mEntry));
    end;
    mRoot.AddPair(cKeyBreakpoints, mList);
    Result := mRoot.Format(cJsonIndent);
  finally
    mRoot.Free;
  end;
end;

function TAtlasBreakpointTagStore.Parse(const AText: string): Boolean;
var
  mRoot, mValue, mItem: TJSONValue;
  mObject: TJSONObject;
begin
  FEntries := nil;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := mRoot is TJSONObject;
    if not Result then
    begin
      Exit;
    end;
    mValue := TJSONObject(mRoot).GetValue(cKeyBreakpoints);
    if not (mValue is TJSONArray) then
    begin
      Exit;
    end;
    for mItem in TJSONArray(mValue) do
    begin
      if mItem is TJSONObject then
      begin
        mObject := TJSONObject(mItem);
        SetTags(TJsonRead.Text(mObject, cKeyProject), TJsonRead.Text(mObject, cKeyFile),
          TJsonRead.Int(mObject, cKeyLine), TJsonRead.Strings(mObject, cKeyTags));
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

class function TAtlasBreakpointTagStore.Load(const AFolder: string): IAtlasBreakpointTagStore;
var
  mStore: TAtlasBreakpointTagStore;
begin
  mStore := TAtlasBreakpointTagStore.Create;
  Result := mStore;
  if AFolder = '' then
  begin
    Exit;
  end;
  if TAtlasDataFile.Load(TPath.Combine(AFolder, cFileName), cKind,
    function(const AText: string): Boolean
    begin
      Result := mStore.Parse(AText);
    end) <> TAtlasDataLoad.Loaded then
  begin
    mStore.FEntries := nil;
  end;
end;

function TAtlasBreakpointTagStore.Save(const AFolder: string): Boolean;
begin
  Result := False;
  if AFolder = '' then
  begin
    Exit;
  end;
  try
    TAtlasDataFile.Write(TPath.Combine(AFolder, cFileName), ToJson);
    Result := True;
  except
    on E: Exception do
      TAtlasDataFile.ReportNotWritten(cKind, E);
  end;
end;

end.
