/// <summary>Haltepunkte auf Methoden nach Name oder Muster, Kern ohne IDE: Anfrage, Antwort und Gruppen.</summary>
/// <remarks>
/// Haltepunkte auf Methoden nach Name oder Muster (#855), Kern ohne IDE:
/// - Anfrage an atlas.server.methodBreakpoints (Muster, Überschreibungen, Überladungen) und Antwort lesen: Treffer mit
///   Datei, Zeile des ersten ausführbaren Befehls und Grund (passt selbst, überschreibt, setzt Interface-Member um).
/// - Eine Gruppe ist ein Muster samt Schaltern, Bedingung, „nur protokollieren“ und „Mitwachsen“; ihre Haltepunkte
///   stehen in der IDE in der Haltepunktgruppe mit dem Muster als Namen. Known hält die Schlüssel aller Treffer, die
///   der Benutzer schon gesehen hat (auch abgewählte), damit „Mitwachsen“ nur wirklich neue Methoden ergänzt.
/// - TAtlasMethodGroupStore legt die Gruppen je Projekt als JSON ab (persönlich, nicht im Projekt).</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.MethodBreakpoints;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.IDE.Debugger.Debug.Contract.MethodBreakpoints;

type
  TAtlasMethodBreakpoints = class
  public const
    cCommand = cAtlasMethodBreakpointsCommand;
  public
    /// <summary>JSON-Argumente [{"pattern", "overrides", "overloads"}] für Command.</summary>
    class function Arguments(const AQuery: TAtlasMethodQuery): string; static;
    /// <summary>Antwort von Command lesen; False bei fremdem Format. AUriToPath setzt FileName.</summary>
    class function ReadAnswer(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath;
      out AAnswer: TAtlasMethodAnswer): Boolean; static;
    /// <summary>Treffer mit Quelltext, die AGroup noch nicht kennt (für „Mitwachsen“).</summary>
    class function NewHits(const AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits): TAtlasMethodHits; static;
    /// <summary>Nimmt die Schlüssel von AHits zu AGroup.Known dazu (ohne Doppelte).</summary>
    class procedure Learn(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits); static;
    /// <summary>Zahl der Treffer mit Quelltext.</summary>
    class function WithSource(const AHits: TAtlasMethodHits): Integer; static;
    /// <summary>Name der Haltepunktgruppe in der IDE: das Muster selbst.</summary>
    class function GroupName(const APattern: string): string; static;
    /// <summary>Startmuster aus dem Ausdruck unter dem Cursor (AExpression, z. B. „FKunde.Speichere“) und seiner
    /// Zeile: im Kopf einer Methode der Name samt Typ („TKunde.Speichere“), vor dem Namen ein Typ („TKunde.Create“)
    /// ebenso, sonst nur der Name („Speichere“, auch freie Routinen); ein Typ allein ergibt „TKunde.*“. '' ohne
    /// Bezeichner.</summary>
    class function StartPattern(const AExpression, ALine: string): string; static;
    /// <summary>Gehört ein Formular der IDE mit Namen AName und Klasse AClassName zur Haltepunktliste? Sucht
    /// „Breakpoint“ im Namen oder in der Klasse, ohne eigene Fenster von Atlas (Klasse „TAtlas…“ oder, bei
    /// andockbaren Fenstern wie dem Haltepunktfenster von Atlas, Name „Atlas…“) und ohne Dialoge.</summary>
    class function IsBreakpointList(const AName, AClassName: string): Boolean; static;
  end;

  /// <summary>Gruppen je Projekt (Schlüssel: Projektdatei ohne Groß-/Kleinschreibung); als JSON ablegbar.</summary>
  TAtlasMethodGroupStore = class(TInterfacedObject, IAtlasMethodGroupStore)
  private
    FProjects: TArray<string>;
    FGroups: TArray<TAtlasMethodGroups>;
    /// <summary>Index des Projekts AProject in der Ablage (ohne Groß-/Kleinschreibung); -1 ohne.</summary>
    function IndexOf(const AProject: string): Integer;
  public
    /// <inheritdoc/>
    function Groups(const AProject: string): TAtlasMethodGroups;
    /// <inheritdoc/>
    procedure Put(const AProject: string; const AGroup: TAtlasMethodGroup);
    /// <inheritdoc/>
    function Remove(const AProject, APattern: string): Boolean;
    /// <inheritdoc/>
    function Find(const AProject, APattern: string; out AGroup: TAtlasMethodGroup): Boolean;
    /// <summary>Alle Gruppen aller Projekte entfernen.</summary>
    procedure Clear;
    /// <inheritdoc/>
    function Parse(const AText: string): Boolean;
    /// <inheritdoc/>
    function ToText: string;
  end;

implementation

uses
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json;

const
  cReasonNames: array[TAtlasMethodHitReason] of string = ('match', 'override', 'implementation');

{ TAtlasMethodBreakpoints }

class procedure TAtlasMethodBreakpoints.Learn(var AGroup: TAtlasMethodGroup; const AHits: TAtlasMethodHits);
var
  mHit: TAtlasMethodHit;
begin
  for mHit in AHits do
  begin
    if not AGroup.Knows(mHit.Key) then
    begin
      AGroup.Known := AGroup.Known + [mHit.Key];
    end;
  end;
end;

class function TAtlasMethodBreakpoints.Arguments(const AQuery: TAtlasMethodQuery): string;
var
  mRoot: TJSONArray;
  mItem: TJSONObject;
begin
  mRoot := TJSONArray.Create;
  try
    mItem := TJSONObject.Create;
    mRoot.AddElement(mItem);
    mItem.AddPair('pattern', AQuery.Pattern);
    mItem.AddPair('overrides', TJSONBool.Create(AQuery.Overrides));
    mItem.AddPair('overloads', TJSONBool.Create(AQuery.Overloads));
    Result := mRoot.ToJSON;
  finally
    mRoot.Free;
  end;
end;

function ReasonOf(const AName: string): TAtlasMethodHitReason;
var
  mReason: TAtlasMethodHitReason;
begin
  for mReason := Low(TAtlasMethodHitReason) to High(TAtlasMethodHitReason) do
  begin
    if SameText(cReasonNames[mReason], AName) then
    begin
      Exit(mReason);
    end;
  end;
  Result := TAtlasMethodHitReason.Match;
end;

function ReadHit(AItem: TJSONObject; const AUriToPath: TAtlasUriToPath): TAtlasMethodHit;
begin
  Result := Default(TAtlasMethodHit);
  Result.Uri := TJsonRead.StrictText(AItem, 'uri');
  Result.FileName := Result.Uri;
  if Assigned(AUriToPath) then
  begin
    Result.FileName := AUriToPath(Result.Uri);
  end;
  Result.UnitName := TJsonRead.StrictText(AItem, 'unit');
  Result.Container := TJsonRead.StrictText(AItem, 'container');
  Result.Name := TJsonRead.StrictText(AItem, 'name');
  Result.Signature := TJsonRead.StrictText(AItem, 'signature');
  Result.Line := TJsonRead.IntOr(AItem, 'line', -1);
  if not TJsonRead.FlagOr(AItem, 'source', Result.Line >= 0) then
  begin
    Result.Line := -1;
  end;
  Result.Reason := ReasonOf(TJsonRead.StrictText(AItem, 'reason'));
  Result.Via := TJsonRead.StrictText(AItem, 'via');
end;

class function TAtlasMethodBreakpoints.ReadAnswer(AJson: TJSONValue; const AUriToPath: TAtlasUriToPath;
  out AAnswer: TAtlasMethodAnswer): Boolean;
var
  mRoot: TJSONObject;
  mHits: TJSONValue;
  mIndex: Integer;
begin
  AAnswer := Default(TAtlasMethodAnswer);
  Result := (AJson is TJSONObject) and (TJsonRead.IntOr(TJSONObject(AJson), 'format', 0) = 1);
  if not Result then
  begin
    Exit;
  end;
  mRoot := TJSONObject(AJson);
  AAnswer.Error := TJsonRead.StrictText(mRoot, 'error');
  AAnswer.Truncated := TJsonRead.FlagOr(mRoot, 'truncated', False);
  mHits := mRoot.GetValue('hits');
  if mHits is TJSONArray then
  begin
    for mIndex := 0 to TJSONArray(mHits).Count - 1 do
    begin
      if TJSONArray(mHits).Items[mIndex] is TJSONObject then
      begin
        AAnswer.Hits := AAnswer.Hits + [ReadHit(TJSONObject(TJSONArray(mHits).Items[mIndex]), AUriToPath)];
      end;
    end;
  end;
end;

class function TAtlasMethodBreakpoints.NewHits(const AGroup: TAtlasMethodGroup;
  const AHits: TAtlasMethodHits): TAtlasMethodHits;
var
  mHit: TAtlasMethodHit;
begin
  Result := nil;
  for mHit in AHits do
  begin
    if mHit.HasSource and not AGroup.Knows(mHit.Key) then
    begin
      Result := Result + [mHit];
    end;
  end;
end;

class function TAtlasMethodBreakpoints.WithSource(const AHits: TAtlasMethodHits): Integer;
var
  mHit: TAtlasMethodHit;
begin
  Result := 0;
  for mHit in AHits do
  begin
    if mHit.HasSource then
    begin
      Inc(Result);
    end;
  end;
end;

class function TAtlasMethodBreakpoints.GroupName(const APattern: string): string;
begin
  Result := Trim(APattern);
end;

/// <summary>Sieht AName wie ein Typ aus: „TKunde“, „IAuftrag“ (Präfix und dann ein Großbuchstabe)?</summary>
function LooksLikeType(const AName: string): Boolean;
begin
  Result := (Length(AName) >= 2) and CharInSet(AName[1], ['T', 'I']) and CharInSet(AName[2], ['A' .. 'Z']);
end;

/// <summary>Kopf einer Routine: „procedure TKunde.Speichere“, „class function …“, „constructor …“.</summary>
function IsRoutineHeader(const ALine: string): Boolean;
const
  cStarts: array [0 .. 6] of string = ('procedure ', 'function ', 'constructor ', 'destructor ', 'operator ',
    'class procedure ', 'class function ');
var
  mLine, mStart: string;
begin
  mLine := LowerCase(TrimLeft(ALine));
  for mStart in cStarts do
  begin
    if mLine.StartsWith(mStart) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

class function TAtlasMethodBreakpoints.StartPattern(const AExpression, ALine: string): string;
var
  mParts: TArray<string>;
  mLast, mBefore: string;
begin
  Result := '';
  mParts := AExpression.Replace('^', '').Replace('&', '').Split(['.'], TStringSplitOptions.ExcludeEmpty);
  if mParts = nil then
  begin
    Exit;
  end;
  mLast := mParts[High(mParts)];
  mBefore := '';
  if Length(mParts) > 1 then
  begin
    mBefore := mParts[High(mParts) - 1];
  end;
  if Length(mParts) = 1 then
  begin
    Result := mLast;
    if LooksLikeType(mLast) then
    begin
      Result := mLast + '.*';
    end;
  end
  else if IsRoutineHeader(ALine) then
  begin
    Result := string.Join('.', mParts);
  end
  else if LooksLikeType(mBefore) then
  begin
    Result := mBefore + '.' + mLast;
  end
  else
  begin
    Result := mLast;
  end;
end;

class function TAtlasMethodBreakpoints.IsBreakpointList(const AName, AClassName: string): Boolean;
var
  mName, mClass: string;
begin
  mName := UpperCase(AName);
  mClass := UpperCase(AClassName);
  Result := ((Pos('BREAKPOINT', mName) > 0) or (Pos('BREAKPOINT', mClass) > 0)) and
    not mClass.StartsWith('TATLAS') and not mName.StartsWith('ATLAS') and (Pos('DIALOG', mClass) = 0) and
    (Pos('PROPERT', mClass) = 0);
end;

{ TAtlasMethodGroupStore }

function TAtlasMethodGroupStore.IndexOf(const AProject: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FProjects) do
  begin
    if SameText(FProjects[mIndex], AProject) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

function TAtlasMethodGroupStore.Groups(const AProject: string): TAtlasMethodGroups;
var
  mIndex: Integer;
begin
  Result := nil;
  mIndex := IndexOf(AProject);
  if mIndex >= 0 then
  begin
    Result := FGroups[mIndex];
  end;
end;

procedure TAtlasMethodGroupStore.Put(const AProject: string; const AGroup: TAtlasMethodGroup);
var
  mIndex, mGroup: Integer;
begin
  mIndex := IndexOf(AProject);
  if mIndex < 0 then
  begin
    FProjects := FProjects + [AProject];
    SetLength(FGroups, Length(FGroups) + 1);
    mIndex := High(FProjects);
  end;
  for mGroup := 0 to High(FGroups[mIndex]) do
  begin
    if SameText(FGroups[mIndex][mGroup].Pattern, AGroup.Pattern) then
    begin
      FGroups[mIndex][mGroup] := AGroup;
      Exit;
    end;
  end;
  SetLength(FGroups[mIndex], Length(FGroups[mIndex]) + 1);
  FGroups[mIndex][High(FGroups[mIndex])] := AGroup;
end;

function TAtlasMethodGroupStore.Remove(const AProject, APattern: string): Boolean;
var
  mIndex, mGroup: Integer;
begin
  Result := False;
  mIndex := IndexOf(AProject);
  if mIndex < 0 then
  begin
    Exit;
  end;
  for mGroup := 0 to High(FGroups[mIndex]) do
  begin
    if SameText(FGroups[mIndex][mGroup].Pattern, APattern) then
    begin
      Delete(FGroups[mIndex], mGroup, 1);
      Exit(True);
    end;
  end;
end;

function TAtlasMethodGroupStore.Find(const AProject, APattern: string; out AGroup: TAtlasMethodGroup): Boolean;
var
  mGroup: TAtlasMethodGroup;
begin
  AGroup := Default(TAtlasMethodGroup);
  for mGroup in Groups(AProject) do
  begin
    if SameText(mGroup.Pattern, APattern) then
    begin
      AGroup := mGroup;
      Exit(True);
    end;
  end;
  Result := False;
end;

procedure TAtlasMethodGroupStore.Clear;
begin
  FProjects := nil;
  FGroups := nil;
end;

function GroupToJson(const AGroup: TAtlasMethodGroup): TJSONObject;
var
  mKnown: TJSONArray;
  mKey: string;
begin
  Result := TJSONObject.Create;
  Result.AddPair('pattern', AGroup.Pattern);
  Result.AddPair('overrides', TJSONBool.Create(AGroup.Overrides));
  Result.AddPair('overloads', TJSONBool.Create(AGroup.Overloads));
  Result.AddPair('grow', TJSONBool.Create(AGroup.Grow));
  Result.AddPair('condition', AGroup.Condition);
  Result.AddPair('logOnly', TJSONBool.Create(AGroup.LogOnly));
  mKnown := TJSONArray.Create;
  Result.AddPair('known', mKnown);
  for mKey in AGroup.Known do
  begin
    mKnown.Add(mKey);
  end;
end;

function GroupFromJson(AObject: TJSONObject; out AGroup: TAtlasMethodGroup): Boolean;
var
  mKnown: TJSONValue;
  mIndex: Integer;
begin
  AGroup := Default(TAtlasMethodGroup);
  AGroup.Pattern := TJsonRead.StrictText(AObject, 'pattern');
  Result := AGroup.Pattern <> '';
  if not Result then
  begin
    Exit;
  end;
  AGroup.Overrides := TJsonRead.FlagOr(AObject, 'overrides', True);
  AGroup.Overloads := TJsonRead.FlagOr(AObject, 'overloads', True);
  AGroup.Grow := TJsonRead.FlagOr(AObject, 'grow', False);
  AGroup.Condition := TJsonRead.StrictText(AObject, 'condition');
  AGroup.LogOnly := TJsonRead.FlagOr(AObject, 'logOnly', False);
  mKnown := AObject.GetValue('known');
  if mKnown is TJSONArray then
  begin
    for mIndex := 0 to TJSONArray(mKnown).Count - 1 do
    begin
      if TJSONArray(mKnown).Items[mIndex] is TJSONString then
      begin
        AGroup.Known := AGroup.Known + [TJSONString(TJSONArray(mKnown).Items[mIndex]).Value];
      end;
    end;
  end;
end;

function TAtlasMethodGroupStore.Parse(const AText: string): Boolean;
var
  mRoot, mProjects, mGroups: TJSONValue;
  mProject: TJSONObject;
  mIndex, mGroupIndex: Integer;
  mGroup: TAtlasMethodGroup;
  mName: string;
begin
  Clear;
  mRoot := TJSONObject.ParseJSONValue(AText);
  try
    Result := (mRoot is TJSONObject) and (TJsonRead.IntOr(TJSONObject(mRoot), 'format', 0) = 1);
    if not Result then
    begin
      Exit;
    end;
    mProjects := TJSONObject(mRoot).GetValue('projects');
    if not (mProjects is TJSONArray) then
    begin
      Exit;
    end;
    for mIndex := 0 to TJSONArray(mProjects).Count - 1 do
    begin
      if not (TJSONArray(mProjects).Items[mIndex] is TJSONObject) then
      begin
        Continue;
      end;
      mProject := TJSONObject(TJSONArray(mProjects).Items[mIndex]);
      mName := TJsonRead.StrictText(mProject, 'project');
      mGroups := mProject.GetValue('groups');
      if (mName = '') or not (mGroups is TJSONArray) then
      begin
        Continue;
      end;
      for mGroupIndex := 0 to TJSONArray(mGroups).Count - 1 do
      begin
        if (TJSONArray(mGroups).Items[mGroupIndex] is TJSONObject) and
          GroupFromJson(TJSONObject(TJSONArray(mGroups).Items[mGroupIndex]), mGroup) then
        begin
          Put(mName, mGroup);
        end;
      end;
    end;
  finally
    mRoot.Free;
  end;
end;

function TAtlasMethodGroupStore.ToText: string;
var
  mRoot, mProject: TJSONObject;
  mProjects, mGroups: TJSONArray;
  mIndex: Integer;
  mGroup: TAtlasMethodGroup;
begin
  mRoot := TJSONObject.Create;
  try
    mRoot.AddPair('format', TJSONNumber.Create(1));
    mProjects := TJSONArray.Create;
    mRoot.AddPair('projects', mProjects);
    for mIndex := 0 to High(FProjects) do
    begin
      if FGroups[mIndex] = nil then
      begin
        Continue;
      end;
      mProject := TJSONObject.Create;
      mProjects.AddElement(mProject);
      mProject.AddPair('project', FProjects[mIndex]);
      mGroups := TJSONArray.Create;
      mProject.AddPair('groups', mGroups);
      for mGroup in FGroups[mIndex] do
      begin
        mGroups.AddElement(GroupToJson(mGroup));
      end;
    end;
    // Lesbar mit Umlauten im Muster.
    Result := mRoot.ToJSON([]);
  finally
    mRoot.Free;
  end;
end;

end.
