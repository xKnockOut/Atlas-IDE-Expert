/// <summary>Verwendungen einer Komponente im Code, ohne IDE.</summary>
/// <remarks>
/// Verwendungen einer Komponente im Code (#750), ohne IDE:
/// - KindAt ordnet einen Fundort der Referenzsuche ein: „schreibt“ bei einer
///   Zuweisung an die Komponente oder eine Eigenschaft, „Ereignis“ bei einer
///   Zuweisung an eine On…-Eigenschaft, „übergibt“, wenn die Komponente selbst
///   ohne Eigenschaft dasteht (Argument, Sender-Vergleich, with, rechte Seite
///   einer Zuweisung), sonst „liest“ (Eigenschaft gelesen, Methode gerufen).
/// - FieldLine findet die Felddeklaration in der Formular-Klasse; von dort
///   fragt die IDE die Referenzsuche.
/// - HandlerLine findet die Implementierung eines Handlers aus der DFM.
/// - Bindings findet Eigenschaften anderer Komponenten, die in der DFM auf die
///   Komponente zeigen (PopupMenu, Menu, Images, DataSource …).
/// - InScope filtert nach Suchbereich: Unit des Formulars, Projekt,
///   Projektgruppe; ScopeOf liest ihn aus der Einstellung, CountInScope zählt.
/// - GroupCaption, HandlerOf, BindingOwner und FormOf bauen die Einträge des
///   Ergebnisfensters und den Text des Zählers.
/// - TAtlasUsageWatch entprellt den Zähler im Statusfeld nach einem
///   Auswahlwechsel.</remarks>
unit Atlas.IDE.Designer.Forms.Usages;

interface

uses
  System.Classes,
  Atlas.IDE.Designer.Forms.Contract.Usages;

type
  TAtlasDesignerUsages = class(TInterfacedObject, IAtlasDesignerUsages)
  public
    /// <inheritdoc/>
    function KindAt(const ALine: string; ACharacter: Integer): TAtlasUsageKind;
    /// <inheritdoc/>
    function FieldLine(const ALines: TArray<string>; const AClassName, AName: string;
      out ACharacter: Integer): Integer;
    /// <inheritdoc/>
    function HandlerLine(const ALines: TArray<string>; const AClassName, AMethod: string): Integer;
    /// <inheritdoc/>
    function InScope(AScope: TAtlasUsageScope; const AFileName, AFormUnit: string;
      const AProjectFiles: TArray<string>): Boolean;
    /// <inheritdoc/>
    function Sorted(const AUsages: TArray<TAtlasUsage>): TArray<TAtlasUsage>;
    /// <inheritdoc/>
    function Bindings(ARoot, ATarget: TComponent): TArray<string>;
    /// <inheritdoc/>
    function ScopeOf(const AValue, AUnitKey, AGroupKey: string): TAtlasUsageScope;
    /// <inheritdoc/>
    function CountInScope(AScope: TAtlasUsageScope; const AFiles: TArray<string>; const AFormUnit: string;
      const AProjectFiles: TArray<string>): Integer;
    /// <inheritdoc/>
    function GroupCaption(const AUsage: TAtlasUsage; const AOutside: string): string;
    /// <inheritdoc/>
    function HandlerOf(const AEvent: string): string;
    /// <inheritdoc/>
    function BindingOwner(const ABinding: string): string;
    /// <inheritdoc/>
    function FormOf(ACount: Integer): TAtlasUsageForm;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Defaults,
  System.Generics.Collections,
  System.TypInfo,
  Atlas.Text.Chars;

const
  /// <summary>Vorsilbe eines Ereignisnamens.</summary>
  cEventPrefix = 'On';
  /// <summary>Trenner zwischen Ereignis und Methode („OnClick = Klick“).</summary>
  cEventAssign = ' = ';
  cCaptionSeparator = ' · ';

/// <summary>Leerzeichen ab APos (1-basiert) überspringen.</summary>
function SkipBlanks(const ALine: string; APos: Integer): Integer;
begin
  Result := APos;
  while (Result <= Length(ALine)) and ((ALine[Result] = ' ') or (ALine[Result] = #9)) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Hinter einer Klammer ab APos (1-basiert, auf „(“ oder „[“): Position nach der passenden schließenden.
/// </summary>
function SkipBracket(const ALine: string; APos: Integer): Integer;
var
  mDepth: Integer;
begin
  mDepth := 0;
  Result := APos;
  while Result <= Length(ALine) do
  begin
    if CharInSet(ALine[Result], ['(', '[']) then
    begin
      Inc(mDepth);
    end
    else if CharInSet(ALine[Result], [')', ']']) then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit(Result + 1);
      end;
    end;
    Inc(Result);
  end;
end;

/// <summary>Ende (1-basiert, hinter dem letzten Zeichen) des Bezeichners ab APos.</summary>
function IdentEnd(const ALine: string; APos: Integer): Integer;
begin
  Result := APos;
  while (Result <= Length(ALine)) and TTextChars.IsIdentChar(ALine[Result]) do
  begin
    Inc(Result);
  end;
end;

/// <summary>Folgt der Kette „.Eigenschaft“, „[Index]“ und „(Argumente)“ hinter dem Namen. AMembers zählt die
/// Eigenschaften, ALast ist die letzte; Ergebnis: Position dahinter.</summary>
function FollowChain(const ALine: string; APos: Integer; out AMembers: Integer; out ALast: string): Integer;
var
  mNext, mStop: Integer;
begin
  AMembers := 0;
  ALast := '';
  Result := APos;
  while True do
  begin
    mNext := SkipBlanks(ALine, Result);
    if mNext > Length(ALine) then
    begin
      Exit;
    end;
    if CharInSet(ALine[mNext], ['(', '[']) then
    begin
      Result := SkipBracket(ALine, mNext);
      Continue;
    end;
    if ALine[mNext] <> '.' then
    begin
      Exit;
    end;
    mNext := SkipBlanks(ALine, mNext + 1);
    mStop := IdentEnd(ALine, mNext);
    if mStop = mNext then
    begin
      Exit;
    end;
    ALast := Copy(ALine, mNext, mStop - mNext);
    Inc(AMembers);
    Result := mStop;
  end;
end;

/// <summary>„OnClick“, „OnChange“: Name eines Ereignisses.</summary>
function IsEventName(const AName: string): Boolean;
begin
  Result := (Length(AName) > Length(cEventPrefix)) and StartsText(cEventPrefix, AName) and
    CharInSet(AName[Length(cEventPrefix) + 1], ['A'..'Z']);
end;

{ TAtlasDesignerUsages }

function TAtlasDesignerUsages.KindAt(const ALine: string; ACharacter: Integer): TAtlasUsageKind;
var
  mPos, mMembers: Integer;
  mLast: string;
begin
  mPos := FollowChain(ALine, IdentEnd(ALine, ACharacter + 1), mMembers, mLast);
  mPos := SkipBlanks(ALine, mPos);
  if Copy(ALine, mPos, 2) = ':=' then
  begin
    if (mMembers > 0) and IsEventName(mLast) then
    begin
      Exit(TAtlasUsageKind.Event);
    end;
    Exit(TAtlasUsageKind.Writes);
  end;
  if mMembers = 0 then
  begin
    Result := TAtlasUsageKind.Passes;
  end
  else
  begin
    Result := TAtlasUsageKind.Reads;
  end;
end;

/// <summary>Beginnt in ALine die Klasse AClassName („TfrmX = class“)?</summary>
function StartsClass(const ALine, AClassName: string): Boolean;
var
  mText, mRest: string;
begin
  mText := Trim(ALine);
  if not StartsText(AClassName, mText) then
  begin
    Exit(False);
  end;
  mRest := LowerCase(StringReplace(Copy(mText, Length(AClassName) + 1, MaxInt), ' ', '', [rfReplaceAll]));
  // Vorwärtsdeklaration „TfrmX = class;“ hat keinen Rumpf.
  Result := StartsText('=class', mRest) and not StartsText('=class;', mRest) and not StartsText('=classof', mRest);
end;

/// <summary>Beginn (1-basiert) von AName in der Liste vor dem Doppelpunkt („a, b: TEdit“); 0 ohne.</summary>
function NameInFieldList(const ALine, AName: string): Integer;
var
  mColon, mPos, mStop: Integer;
begin
  Result := 0;
  mColon := Pos(':', ALine);
  if (mColon = 0) or (Copy(ALine, mColon, 2) = ':=') then
  begin
    Exit;
  end;
  mPos := SkipBlanks(ALine, 1);
  while mPos < mColon do
  begin
    mStop := IdentEnd(ALine, mPos);
    if mStop = mPos then
    begin
      Exit;
    end;
    if SameText(Copy(ALine, mPos, mStop - mPos), AName) then
    begin
      Exit(mPos);
    end;
    mPos := SkipBlanks(ALine, mStop);
    if (mPos < mColon) and (ALine[mPos] = ',') then
    begin
      mPos := SkipBlanks(ALine, mPos + 1);
    end
    else
    begin
      Exit;
    end;
  end;
end;

function TAtlasDesignerUsages.FieldLine(const ALines: TArray<string>; const AClassName, AName: string;
  out ACharacter: Integer): Integer;
var
  mLine, mPos: Integer;
  mInClass: Boolean;
begin
  ACharacter := -1;
  mInClass := False;
  for mLine := 0 to High(ALines) do
  begin
    if not mInClass then
    begin
      mInClass := StartsClass(ALines[mLine], AClassName);
      Continue;
    end;
    if SameText(Trim(ALines[mLine]), 'end;') then
    begin
      Break;
    end;
    mPos := NameInFieldList(ALines[mLine], AName);
    if mPos > 0 then
    begin
      ACharacter := mPos - 1;
      Exit(mLine);
    end;
  end;
  Result := -1;
end;

function TAtlasDesignerUsages.HandlerLine(const ALines: TArray<string>; const AClassName,
  AMethod: string): Integer;
var
  mLine: Integer;
  mText, mHead: string;
begin
  mHead := LowerCase(AClassName + '.' + AMethod);
  for mLine := 0 to High(ALines) do
  begin
    mText := LowerCase(Trim(ALines[mLine]));
    if StartsText('procedure ', mText) or StartsText('function ', mText) then
    begin
      mText := Trim(Copy(mText, Pos(' ', mText) + 1, MaxInt));
      if StartsText(mHead, mText) and ((Length(mText) = Length(mHead)) or
        not TTextChars.IsIdentChar(mText[Length(mHead) + 1])) then
      begin
        Exit(mLine);
      end;
    end;
  end;
  Result := -1;
end;

function TAtlasDesignerUsages.InScope(AScope: TAtlasUsageScope; const AFileName, AFormUnit: string;
  const AProjectFiles: TArray<string>): Boolean;
var
  mFile: string;
begin
  if SameText(AFileName, AFormUnit) or (AScope = TAtlasUsageScope.ProjectGroup) then
  begin
    Exit(True);
  end;
  if AScope = TAtlasUsageScope.UnitOnly then
  begin
    Exit(False);
  end;
  for mFile in AProjectFiles do
  begin
    if SameText(mFile, AFileName) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TAtlasDesignerUsages.Sorted(const AUsages: TArray<TAtlasUsage>): TArray<TAtlasUsage>;
begin
  Result := Copy(AUsages);
  TArray.Sort<TAtlasUsage>(Result, TComparer<TAtlasUsage>.Construct(
    function(const ALeft, ARight: TAtlasUsage): Integer
    begin
      Result := CompareText(ALeft.Component, ARight.Component);
      if Result = 0 then
      begin
        Result := CompareText(ALeft.FileName, ARight.FileName);
      end;
      if Result = 0 then
      begin
        Result := ALeft.Line - ARight.Line;
      end;
      if Result = 0 then
      begin
        Result := ALeft.Character - ARight.Character;
      end;
    end));
end;

/// <summary>Veröffentlichte Objekt-Eigenschaften von AObject, die auf ATarget zeigen, als „APrefix.Name“.
/// Nur Eigenschaften, die direkt ein Feld lesen (PopupMenu, Images, DataSource …): Lesemethoden können im
/// Designer Nebenwirkungen haben oder auf freigegebene Objekte zeigen (Zugriffsverletzung in der IDE). Der Wert
/// wird nur als Zeiger verglichen, nie angefasst.</summary>
procedure CollectBindings(AObject: TObject; ATarget: TComponent; const APrefix: string;
  var AResult: TArray<string>);
var
  mList: PPropList;
  mCount, i: Integer;
  mGetter: NativeUInt;
  mValue: Pointer;
begin
  mCount := GetPropList(AObject, mList);
  try
    for i := 0 to mCount - 1 do
    begin
      if mList[i].PropType^.Kind <> tkClass then
      begin
        Continue;
      end;
      mGetter := NativeUInt(mList[i].GetProc);
{$IFDEF FPC}
      // FPC kennzeichnet ein Feld über PropProcs, GetProc ist dann der Abstand im Objekt.
      if (mList[i]^.PropProcs and 3) <> ptField then
      begin
        Continue;
      end;
      mValue := PPointer(PByte(AObject) + mGetter)^;
{$ELSE}
      if (mGetter and PROPSLOT_MASK) <> PROPSLOT_FIELD then
      begin
        Continue;
      end;
      mValue := PPointer(PByte(AObject) + (mGetter and not PROPSLOT_MASK))^;
{$ENDIF}
      if mValue = Pointer(ATarget) then
      begin
        AResult := AResult + [APrefix + '.' + string(mList[i].Name)];
      end;
    end;
  finally
    FreeMem(mList);
  end;
end;

function TAtlasDesignerUsages.Bindings(ARoot, ATarget: TComponent): TArray<string>;
var
  i: Integer;
begin
  Result := nil;
  if (ARoot = nil) or (ATarget = nil) then
  begin
    Exit;
  end;
  if ARoot <> ATarget then
  begin
    CollectBindings(ARoot, ATarget, ARoot.Name, Result);
  end;
  for i := 0 to ARoot.ComponentCount - 1 do
  begin
    if ARoot.Components[i] <> ATarget then
    begin
      CollectBindings(ARoot.Components[i], ATarget, ARoot.Components[i].Name, Result);
    end;
  end;
end;

function TAtlasDesignerUsages.ScopeOf(const AValue, AUnitKey, AGroupKey: string): TAtlasUsageScope;
begin
  if SameText(AValue, AUnitKey) then
  begin
    Result := TAtlasUsageScope.UnitOnly;
  end
  else if SameText(AValue, AGroupKey) then
  begin
    Result := TAtlasUsageScope.ProjectGroup;
  end
  else
  begin
    Result := TAtlasUsageScope.Project;
  end;
end;

function TAtlasDesignerUsages.CountInScope(AScope: TAtlasUsageScope; const AFiles: TArray<string>;
  const AFormUnit: string; const AProjectFiles: TArray<string>): Integer;
var
  mFile: string;
begin
  Result := 0;
  for mFile in AFiles do
  begin
    if InScope(AScope, mFile, AFormUnit, AProjectFiles) then
    begin
      Inc(Result);
    end;
  end;
end;

function TAtlasDesignerUsages.GroupCaption(const AUsage: TAtlasUsage; const AOutside: string): string;
var
  mMethod: string;
begin
  mMethod := AUsage.Method;
  if mMethod = '' then
  begin
    mMethod := AOutside;
  end;
  Result := AUsage.Component + cCaptionSeparator + ExtractFileName(AUsage.FileName) + cCaptionSeparator + mMethod;
end;

function TAtlasDesignerUsages.HandlerOf(const AEvent: string): string;
begin
  Result := Copy(AEvent, Pos(cEventAssign, AEvent) + Length(cEventAssign), MaxInt);
end;

function TAtlasDesignerUsages.BindingOwner(const ABinding: string): string;
begin
  Result := Copy(ABinding, 1, Pos('.', ABinding) - 1);
end;

function TAtlasDesignerUsages.FormOf(ACount: Integer): TAtlasUsageForm;
begin
  if ACount = 1 then
  begin
    Result := TAtlasUsageForm.One;
  end
  else if ACount > 1 then
  begin
    Result := TAtlasUsageForm.Many;
  end
  else
  begin
    Result := TAtlasUsageForm.None;
  end;
end;

end.
