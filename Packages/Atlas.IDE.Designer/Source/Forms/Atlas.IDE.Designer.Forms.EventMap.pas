/// <summary>Ereignis-Karte des Formulars, ohne VCL und Windows: Zuweisungen, Handler und Befunde.</summary>
/// <remarks>
/// Ereignis-Karte des Formulars (#612), ohne VCL und Windows:
/// - Zuweisungen aus dem Formulartext (TAtlasFormModel, Ereignisse On… mit
///   einem Bezeichner), Handler aus der Unit (veröffentlichte Methoden der
///   Formularklasse vor dem ersten Sichtbarkeitsabschnitt bzw. unter
///   „published“, mit Zeile und Zeilenzahl des Rumpfs).
/// - Befunde: leerer Handler (nur begin/end und Kommentare), Handler ohne
///   Zuweisung (veröffentlicht, mit Parameter Sender, in keiner Zuweisung),
///   Zuweisung auf eine Methode, die es in der Klasse nicht gibt.
/// - Gruppierung nach Komponente, Ereignis oder Handler; Filter nach Text
///   (Komponente oder Handler), Ereignis und „nur Befunde“.</remarks>
unit Atlas.IDE.Designer.Forms.EventMap;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.FormModel,
  Atlas.IDE.Designer.Forms.Contract.EventMap;

type
  TAtlasEventMap = class
  public
    /// <summary>Veröffentlichte Methoden der Klasse AFormClass in AUnit mit ihrem Rumpf.</summary>
    class function Handlers(const AUnit, AFormClass: string): TArray<TAtlasEventHandler>; static;
    /// <summary>Eine Zeile je Zuweisung, danach je Ereignis-Handler ohne Zuweisung.</summary>
    class function Rows(const AObjects: TArray<TAtlasFormObject>;
      const AHandlers: TArray<TAtlasEventHandler>): TArray<TAtlasEventRow>; static;
    /// <summary>AText in Komponente oder Handler; AEvent leer = alle Ereignisse.</summary>
    class function Filter(const ARows: TArray<TAtlasEventRow>; const AText, AEvent: string;
      AOnlyFindings: Boolean): TArray<TAtlasEventRow>; static;
    /// <summary>Schlüssel der Zeile ARow für die Gruppierung AGroup (Ereignis, Handler oder Komponente).</summary>
    class function GroupKey(const ARow: TAtlasEventRow; AGroup: TAtlasEventGroup): string; static;
    /// <summary>Nach dem Schlüssel von AGroup sortiert, sonst in der Reihenfolge von ARows.</summary>
    class function Sorted(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup): TArray<TAtlasEventRow>;
      static;
    /// <summary>Vorkommende Ereignisse, sortiert, ohne Doppelte.</summary>
    class function Events(const ARows: TArray<TAtlasEventRow>): TArray<string>; static;
    /// <summary>Listenaufbau nach AGroup: Zeilennummern in ARows, -1 für eine Überschrift; AHeaders in der Reihenfolge
    /// ihres ersten Auftretens (k-te -1 = AHeaders[k]). Leerer Schlüssel unter ANoGroup, beim Handler die Zahl der
    /// Zuweisungen in Klammern.</summary>
    class function Layout(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup; const ANoGroup: string;
      out AHeaders: TArray<string>): TArray<Integer>; static;
    /// <summary>Zeilen von AHandler: Deklaration ADecl, Rumpf AFirst..ALast (samt einer Leerzeile, die sonst doppelt
    /// stünde); False ohne Deklaration oder Rumpf.</summary>
    class function HandlerRange(const AUnit, AFormClass, AHandler: string; out ADecl, AFirst, ALast: Integer): Boolean;
      static;
    /// <summary>AUnit ohne Deklaration und Rumpf von AHandler; AUnit unverändert, wenn es ihn nicht gibt.</summary>
    class function RemoveHandler(const AUnit, AFormClass, AHandler: string): string; static;
    /// <summary>Text ohne Kommentare, Leerraum und Großschreibung (für „leer“).</summary>
    class function Skeleton(const AText: string): string; static;
  end;

  /// <summary>IAtlasEventMap über die Klassenmethoden von TAtlasEventMap (für das Hosting).</summary>
  TAtlasEventMapService = class(TInterfacedObject, IAtlasEventMap)
  public
    /// <inheritdoc/>
    function Handlers(const AUnit, AFormClass: string): TArray<TAtlasEventHandler>;
    /// <inheritdoc/>
    function Rows(const AObjects: TArray<TAtlasFormObject>;
      const AHandlers: TArray<TAtlasEventHandler>): TArray<TAtlasEventRow>;
    /// <inheritdoc/>
    function Filter(const ARows: TArray<TAtlasEventRow>; const AText, AEvent: string;
      AOnlyFindings: Boolean): TArray<TAtlasEventRow>;
    /// <inheritdoc/>
    function GroupKey(const ARow: TAtlasEventRow; AGroup: TAtlasEventGroup): string;
    /// <inheritdoc/>
    function Sorted(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup): TArray<TAtlasEventRow>;
    /// <inheritdoc/>
    function Events(const ARows: TArray<TAtlasEventRow>): TArray<string>;
    /// <inheritdoc/>
    function Layout(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup; const ANoGroup: string;
      out AHeaders: TArray<string>): TArray<Integer>;
    /// <inheritdoc/>
    function HandlerRange(const AUnit, AFormClass, AHandler: string; out ADecl, AFirst, ALast: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Math,
  System.Generics.Defaults,
  System.Generics.Collections,
  Atlas.IDE.Designer.Forms.FormUnit;

const
  cEmptyBody = 'beginend;';

{ TAtlasEventMap }

class function TAtlasEventMap.GroupKey(const ARow: TAtlasEventRow; AGroup: TAtlasEventGroup): string;
begin
  case AGroup of
    TAtlasEventGroup.Event:
      Result := ARow.Event;
    TAtlasEventGroup.Handler:
      Result := ARow.Handler;
  else
    Result := ARow.Component;
  end;
end;

function IsSection(const AText: string; out APublished: Boolean): Boolean;
begin
  APublished := SameText(AText, 'published');
  Result := APublished or SameText(AText, 'private') or SameText(AText, 'protected') or SameText(AText, 'public') or
    SameText(AText, 'strict private') or SameText(AText, 'strict protected');
end;

class function TAtlasEventMap.Handlers(const AUnit, AFormClass: string): TArray<TAtlasEventHandler>;
var
  mUnit: TAtlasFormUnit;
  mFirst, mLast, mIndex: Integer;
  mPublished, mIsMethod, mSection: Boolean;
  mHandler: TAtlasEventHandler;
  mName: string;
  mBodies: TDictionary<string, TAtlasFormBody>;
  mBody: TAtlasFormBody;
  mList: TList<TAtlasEventHandler>;
begin
  Result := nil;
  mUnit := TAtlasFormUnit.Create(AUnit);
  if not mUnit.FindClass(AFormClass, mFirst, mLast) then
  begin
    Exit;
  end;
  mBodies := TDictionary<string, TAtlasFormBody>.Create;
  mList := TList<TAtlasEventHandler>.Create;
  try
    // Alle Rümpfe in einem Durchlauf: Je Handler die ganze Unit zu durchsuchen war bei großen Formularen
    // (hunderte Handler) sekundenlang, und die Karte lädt bei jeder Änderung der Unit neu. Wie FindBody gilt
    // der erste Rumpf eines Namens.
    for mBody in mUnit.Bodies(AFormClass) do
    begin
      mBodies.TryAdd(mBody.Name.ToLower, mBody);
    end;
    // Ohne Abschnitt sind die Elemente der Formularklasse veröffentlicht ({$M+} über TPersistent).
    mPublished := True;
    for mIndex := mFirst + 1 to mLast - 1 do
    begin
      if IsSection(mUnit.Lines[mIndex].Trim, mSection) then
      begin
        mPublished := mSection;
        Continue;
      end;
      mName := TAtlasFormUnit.MemberName(mUnit.Lines[mIndex], mIsMethod);
      if not mPublished or not mIsMethod or (mName = '') then
      begin
        Continue;
      end;
      mHandler := Default(TAtlasEventHandler);
      mHandler.Name := mName;
      mHandler.Line := -1;
      mHandler.IsEvent := ContainsText(mUnit.Lines[mIndex], '(Sender:');
      if mBodies.TryGetValue(mName.ToLower, mBody) then
      begin
        mHandler.Line := mBody.First;
        mHandler.Lines := mBody.Last - mBody.First + 1;
        mHandler.Empty := Skeleton(string.Join(#10, Copy(mUnit.Lines, mBody.First + 1,
          mBody.Last - mBody.First))) = cEmptyBody;
      end;
      mList.Add(mHandler);
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mBodies.Free;
  end;
end;

/// <summary>Erster Handler je Name (ohne Groß-/Kleinschreibung) im Wörterbuch (#3431: nicht linear je Zuweisung).
/// </summary>
function HandlerIndexes(const AHandlers: TArray<TAtlasEventHandler>): TDictionary<string, Integer>;
var
  mIndex: Integer;
  mKey: string;
begin
  Result := TDictionary<string, Integer>.Create(Length(AHandlers));
  for mIndex := 0 to High(AHandlers) do
  begin
    mKey := LowerCase(AHandlers[mIndex].Name);
    if not Result.ContainsKey(mKey) then
    begin
      Result.Add(mKey, mIndex);
    end;
  end;
end;

/// <summary>Zeile einer Zuweisung; AUsed markiert den gefundenen Handler.</summary>
function AssignedRow(const AObject: TAtlasFormObject; const AEvent: TAtlasFormValue;
  const AHandlers: TArray<TAtlasEventHandler>; AIndexes: TDictionary<string, Integer>;
  var AUsed: TArray<Boolean>): TAtlasEventRow;
var
  mHandler: Integer;
begin
  Result := Default(TAtlasEventRow);
  Result.Component := AObject.Name;
  Result.ClassName := AObject.TypeName;
  Result.Event := AEvent.Path;
  Result.Handler := AEvent.Value;
  Result.Line := -1;
  if not AIndexes.TryGetValue(LowerCase(AEvent.Value), mHandler) then
  begin
    Result.Finding := TAtlasEventFinding.Missing;
    Exit;
  end;
  AUsed[mHandler] := True;
  Result.Line := AHandlers[mHandler].Line;
  Result.Lines := AHandlers[mHandler].Lines;
  if AHandlers[mHandler].Empty then
  begin
    Result.Finding := TAtlasEventFinding.Empty;
  end;
end;

function UnassignedRow(const AHandler: TAtlasEventHandler): TAtlasEventRow;
begin
  Result := Default(TAtlasEventRow);
  Result.Handler := AHandler.Name;
  Result.Line := AHandler.Line;
  Result.Lines := AHandler.Lines;
  Result.Finding := TAtlasEventFinding.Unassigned;
end;

/// <summary>Je Zeile: wie viele Zuweisungen denselben Handler nutzen.</summary>
procedure CountUses(var ARows: TArray<TAtlasEventRow>);
var
  mIndex, mCount: Integer;
  mCounts: TDictionary<string, Integer>;
  mKey: string;
begin
  // Einmal zählen, dann nachschlagen (#3431: vorher jede Zeile gegen jede).
  mCounts := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(ARows) do
    begin
      if ARows[mIndex].Component <> '' then
      begin
        mKey := LowerCase(ARows[mIndex].Handler);
        if not mCounts.TryGetValue(mKey, mCount) then
        begin
          mCount := 0;
        end;
        mCounts.AddOrSetValue(mKey, mCount + 1);
      end;
    end;
    for mIndex := 0 to High(ARows) do
    begin
      if mCounts.TryGetValue(LowerCase(ARows[mIndex].Handler), mCount) then
      begin
        Inc(ARows[mIndex].UseCount, mCount);
      end;
    end;
  finally
    mCounts.Free;
  end;
end;

class function TAtlasEventMap.Rows(const AObjects: TArray<TAtlasFormObject>;
  const AHandlers: TArray<TAtlasEventHandler>): TArray<TAtlasEventRow>;
var
  mObject: TAtlasFormObject;
  mEvent: TAtlasFormValue;
  mHandler: Integer;
  mUsed: TArray<Boolean>;
  mIndexes: TDictionary<string, Integer>;
  mList: TList<TAtlasEventRow>;
begin
  SetLength(mUsed, Length(AHandlers));
  mIndexes := HandlerIndexes(AHandlers);
  mList := TList<TAtlasEventRow>.Create;
  try
    for mObject in AObjects do
    begin
      for mEvent in mObject.Events do
      begin
        mList.Add(AssignedRow(mObject, mEvent, AHandlers, mIndexes, mUsed));
      end;
    end;
    for mHandler := 0 to High(AHandlers) do
    begin
      if not mUsed[mHandler] and AHandlers[mHandler].IsEvent then
      begin
        mList.Add(UnassignedRow(AHandlers[mHandler]));
      end;
    end;
    Result := mList.ToArray;
  finally
    mList.Free;
    mIndexes.Free;
  end;
  CountUses(Result);
end;

/// <summary>Text in Komponente oder Handler, Ereignis gleich, nur Befunde.</summary>
function Matches(const ARow: TAtlasEventRow; const AText, AEvent: string; AOnlyFindings: Boolean): Boolean;
begin
  Result := (AText = '') or ContainsText(ARow.Component, AText) or ContainsText(ARow.Handler, AText);
  Result := Result and ((AEvent = '') or SameText(ARow.Event, AEvent));
  Result := Result and (not AOnlyFindings or (ARow.Finding <> TAtlasEventFinding.None));
end;

class function TAtlasEventMap.Filter(const ARows: TArray<TAtlasEventRow>; const AText, AEvent: string;
  AOnlyFindings: Boolean): TArray<TAtlasEventRow>;
var
  mRow: TAtlasEventRow;
  mCount: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ARows));
  mCount := 0;
  for mRow in ARows do
  begin
    if Matches(mRow, AText, AEvent, AOnlyFindings) then
    begin
      Result[mCount] := mRow;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

class function TAtlasEventMap.Sorted(const ARows: TArray<TAtlasEventRow>;
  AGroup: TAtlasEventGroup): TArray<TAtlasEventRow>;
var
  mIndex: Integer;
  mKeys: TArray<string>;
  mOrder: TArray<Integer>;
begin
  // Schlüssel einmal bilden; bei Gleichstand entscheidet die Lage, so bleibt die Reihenfolge im Formular
  // (#3431: vorher Sortieren durch Einfügen, quadratisch).
  SetLength(mKeys, Length(ARows));
  SetLength(mOrder, Length(ARows));
  for mIndex := 0 to High(ARows) do
  begin
    mKeys[mIndex] := GroupKey(ARows[mIndex], AGroup);
    mOrder[mIndex] := mIndex;
  end;
  TArray.Sort<Integer>(mOrder, TComparer<Integer>.Construct(
    function(const ALeft, ARight: Integer): Integer
    begin
      Result := CompareText(mKeys[ALeft], mKeys[ARight]);
      if Result = 0 then
      begin
        Result := CompareValue(ALeft, ARight);
      end;
    end));
  Result := nil;
  SetLength(Result, Length(ARows));
  for mIndex := 0 to High(mOrder) do
  begin
    Result[mIndex] := ARows[mOrder[mIndex]];
  end;
end;

class function TAtlasEventMap.Layout(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup;
  const ANoGroup: string; out AHeaders: TArray<string>): TArray<Integer>;
var
  mIndex, mGroup, mCount: Integer;
  mHeader: string;
  mGroups: TDictionary<string, Integer>;
  mMembers: TObjectList<TList<Integer>>;
  mHeaders: TList<string>;
begin
  // Ein Durchlauf mit Wörterbuch (#3431: vorher je Überschrift über alle Zeilen).
  AHeaders := nil;
  Result := nil;
  mGroups := TDictionary<string, Integer>.Create;
  mMembers := TObjectList<TList<Integer>>.Create(True);
  mHeaders := TList<string>.Create;
  try
    for mIndex := 0 to High(ARows) do
    begin
      mHeader := GroupKey(ARows[mIndex], AGroup);
      if mHeader = '' then
      begin
        mHeader := ANoGroup;
      end
      else if (AGroup = TAtlasEventGroup.Handler) and (ARows[mIndex].UseCount > 1) then
      begin
        mHeader := mHeader + ' (' + IntToStr(ARows[mIndex].UseCount) + ')';
      end;
      if not mGroups.TryGetValue(LowerCase(mHeader), mGroup) then
      begin
        mGroup := mMembers.Count;
        mGroups.Add(LowerCase(mHeader), mGroup);
        mMembers.Add(TList<Integer>.Create);
        mHeaders.Add(mHeader);
      end;
      mMembers[mGroup].Add(mIndex);
    end;
    AHeaders := mHeaders.ToArray;
    SetLength(Result, Length(ARows) + mMembers.Count);
    mCount := 0;
    for mGroup := 0 to mMembers.Count - 1 do
    begin
      Result[mCount] := -1;
      Inc(mCount);
      for mIndex in mMembers[mGroup] do
      begin
        Result[mCount] := mIndex;
        Inc(mCount);
      end;
    end;
  finally
    mHeaders.Free;
    mMembers.Free;
    mGroups.Free;
  end;
end;

class function TAtlasEventMap.Events(const ARows: TArray<TAtlasEventRow>): TArray<string>;
var
  mRow: TAtlasEventRow;
  mIndex, mPlace: Integer;
  mKnown: Boolean;
  mEvent: string;
begin
  Result := nil;
  for mRow in ARows do
  begin
    mKnown := mRow.Event = '';
    for mEvent in Result do
    begin
      mKnown := mKnown or SameText(mEvent, mRow.Event);
    end;
    if not mKnown then
    begin
      Result := Result + [mRow.Event];
    end;
  end;
  for mIndex := 1 to High(Result) do
  begin
    mEvent := Result[mIndex];
    mPlace := mIndex;
    while (mPlace > 0) and (CompareText(Result[mPlace - 1], mEvent) > 0) do
    begin
      Result[mPlace] := Result[mPlace - 1];
      Dec(mPlace);
    end;
    Result[mPlace] := mEvent;
  end;
end;

class function TAtlasEventMap.HandlerRange(const AUnit, AFormClass, AHandler: string; out ADecl, AFirst,
  ALast: Integer): Boolean;
var
  mUnit: TAtlasFormUnit;
  mClassFirst, mClassLast, mIndex: Integer;
  mIsMethod: Boolean;
begin
  ADecl := -1;
  mUnit := TAtlasFormUnit.Create(AUnit);
  Result := mUnit.FindBody(AFormClass, AHandler, AFirst, ALast) and
    mUnit.FindClass(AFormClass, mClassFirst, mClassLast);
  if not Result then
  begin
    Exit;
  end;
  // Leerzeile danach mitnehmen, wenn davor schon eine steht: keine doppelte Leerzeile.
  if (AFirst > 0) and (ALast + 1 < Length(mUnit.Lines)) and (mUnit.Lines[ALast + 1].Trim = '') and
    (mUnit.Lines[AFirst - 1].Trim = '') then
  begin
    Inc(ALast);
  end;
  for mIndex := mClassFirst + 1 to mClassLast - 1 do
  begin
    if SameText(TAtlasFormUnit.MemberName(mUnit.Lines[mIndex], mIsMethod), AHandler) and mIsMethod then
    begin
      ADecl := mIndex;
      Break;
    end;
  end;
  Result := ADecl >= 0;
end;

class function TAtlasEventMap.RemoveHandler(const AUnit, AFormClass, AHandler: string): string;
var
  mUnit: TAtlasFormUnit;
  mDecl, mFirst, mLast: Integer;
begin
  Result := AUnit;
  if not HandlerRange(AUnit, AFormClass, AHandler, mDecl, mFirst, mLast) then
  begin
    Exit;
  end;
  mUnit := TAtlasFormUnit.Create(AUnit);
  // Erst hinten (Rumpf), dann vorn (Deklaration).
  Delete(mUnit.Lines, mFirst, mLast - mFirst + 1);
  Delete(mUnit.Lines, mDecl, 1);
  Result := mUnit.Text;
end;

class function TAtlasEventMap.Skeleton(const AText: string): string;
var
  mIndex: Integer;
  mBuilder: TStringBuilder;
begin
  mBuilder := TStringBuilder.Create;
  try
    mIndex := 1;
    while mIndex <= Length(AText) do
    begin
      if AText[mIndex] = '{' then
      begin
        mIndex := PosEx('}', AText, mIndex + 1);
        if mIndex = 0 then
        begin
          Break;
        end;
      end
      else if Copy(AText, mIndex, 2) = '(*' then
      begin
        mIndex := PosEx('*)', AText, mIndex + 2);
        if mIndex = 0 then
        begin
          Break;
        end;
        Inc(mIndex);
      end
      else if Copy(AText, mIndex, 2) = '//' then
      begin
        mIndex := PosEx(#10, AText, mIndex + 2);
        if mIndex = 0 then
        begin
          Break;
        end;
      end
      else if AText[mIndex] > ' ' then
      begin
        mBuilder.Append(AText[mIndex]);
      end;
      Inc(mIndex);
    end;
    Result := LowerCase(mBuilder.ToString);
  finally
    mBuilder.Free;
  end;
end;

{ TAtlasEventMapService }

function TAtlasEventMapService.Handlers(const AUnit, AFormClass: string): TArray<TAtlasEventHandler>;
begin
  Result := TAtlasEventMap.Handlers(AUnit, AFormClass);
end;

function TAtlasEventMapService.Rows(const AObjects: TArray<TAtlasFormObject>;
    const AHandlers: TArray<TAtlasEventHandler>): TArray<TAtlasEventRow>;
begin
  Result := TAtlasEventMap.Rows(AObjects, AHandlers);
end;

function TAtlasEventMapService.Filter(const ARows: TArray<TAtlasEventRow>; const AText, AEvent: string;
    AOnlyFindings: Boolean): TArray<TAtlasEventRow>;
begin
  Result := TAtlasEventMap.Filter(ARows, AText, AEvent, AOnlyFindings);
end;

function TAtlasEventMapService.GroupKey(const ARow: TAtlasEventRow; AGroup: TAtlasEventGroup): string;
begin
  Result := TAtlasEventMap.GroupKey(ARow, AGroup);
end;

function TAtlasEventMapService.Sorted(const ARows: TArray<TAtlasEventRow>;
    AGroup: TAtlasEventGroup): TArray<TAtlasEventRow>;
begin
  Result := TAtlasEventMap.Sorted(ARows, AGroup);
end;

function TAtlasEventMapService.Events(const ARows: TArray<TAtlasEventRow>): TArray<string>;
begin
  Result := TAtlasEventMap.Events(ARows);
end;

function TAtlasEventMapService.Layout(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup;
  const ANoGroup: string; out AHeaders: TArray<string>): TArray<Integer>;
begin
  Result := TAtlasEventMap.Layout(ARows, AGroup, ANoGroup, AHeaders);
end;

function TAtlasEventMapService.HandlerRange(const AUnit, AFormClass, AHandler: string; out ADecl, AFirst,
    ALast: Integer): Boolean;
begin
  Result := TAtlasEventMap.HandlerRange(AUnit, AFormClass, AHandler, ADecl, AFirst, ALast);
end;

end.
