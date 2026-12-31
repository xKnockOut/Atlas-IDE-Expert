/// <summary>Folgefehler erkennen: spätere Fehler, die wahrscheinlich nur aus dem ersten Fehler einer Datei
/// folgen.</summary>
/// <remarks>
/// Folgefehler erkennen (#560), ohne VCL und Open Tools API. Nach einem Syntaxfehler meldet der Compiler oft viele
/// weitere Fehler, die nur Folgen des ersten sind. Je Datei ist der erste Fehler eine Ursache; ein späterer Fehler ist
/// ein wahrscheinlicher Folgefehler der jüngsten Ursache, wenn
/// - er in derselben Routine steht wie sie (Anfang der Routine aus TAtlasRoutineStart), oder
/// - die Ursache einen Syntaxfehler meldet, der den Aufbau der Unit stört (fehlendes end; ergibt E2029 an der nächsten
///   Routine), und der Fehler eine typische Folgenummer hat (E2029, E2066, E2033).
/// Jeder andere Fehler ist eine neue, unabhängige Ursache; zwei Fehler in verschiedenen Routinen bleiben also beide
/// Ursachen. F2063 („Verwendete Unit kann nicht kompiliert werden“) folgt dem ersten Fehler der genannten Unit, über
/// mehrere Stufen. Warnungen und Hinweise bleiben außen vor.
/// </remarks>
unit Atlas.IDE.Build.Framework.BuildReport.Internals.FollowUps;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.BuildReport.Contract;

type
  TAtlasFollowUps = class
  public
    /// <summary>Setzt FollowUp bei den Fehlern in AItems, die wahrscheinlich nur Folgen eines früheren Fehlers sind;
    /// die Reihenfolge von AItems bleibt. ARoutineStart darf nil sein: Dann zählt nur die Nummer.</summary>
    class procedure Mark(var AItems: TArray<TAtlasReportItem>; const ARoutineStart: TAtlasRoutineStart); static;
    /// <summary>Hat ACode typischerweise die Folge eines Syntaxfehlers (E2029, E2066, E2033)?</summary>
    class function IsTypicalFollowUp(const ACode: string): Boolean; static;
    /// <summary>Stört ein Fehler mit ACode den Aufbau der Unit, sodass spätere Fehler Folgen sein können?</summary>
    class function BreaksStructure(const ACode: string): Boolean; static;
    /// <summary>Unit, die F2063 nennt: Name zwischen den ersten Hochkommas ohne Ordner und Endung, klein; '' ohne.
    /// </summary>
    class function UnitOfNotice(const AText: string): string; static;
  end;

implementation

uses
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.Contract;

type
  /// <summary>Ein Fehler des Builds, zum Ordnen nach Datei, Zeile und Spalte.</summary>
  TErrorRef = record
    Index: Integer;
    FileKey: string;
  end;

const
  cNotCompiled = 'F2063';

function IsError(const AItem: TAtlasReportItem): Boolean;
begin
  Result := ((AItem.Message.Severity = TAtlasCompilerSeverity.Error) or
    (AItem.Message.Severity = TAtlasCompilerSeverity.Fatal)) and (AItem.Message.FileName <> '');
end;

function CauseOf(const AItem: TAtlasReportItem): TAtlasFollowUp;
begin
  Result := Default(TAtlasFollowUp);
  Result.IsFollowUp := True;
  Result.CauseFile := AItem.Message.FileName;
  Result.CauseLine := AItem.Message.Line;
  Result.CauseCode := AItem.Message.Code;
end;

/// <summary>Der Fehler AError steht in derselben Routine wie die Ursache ACause.</summary>
function SameRoutine(const ACause, AError: TAtlasReportItem; const ARoutineStart: TAtlasRoutineStart): Boolean;
var
  mStart: Integer;
begin
  Result := False;
  if not Assigned(ARoutineStart) or (ACause.Message.Line <= 0) or (AError.Message.Line <= 0) then
  begin
    Exit;
  end;
  mStart := ARoutineStart(ACause.Message.FileName, ACause.Message.Line);
  Result := (mStart > 0) and (mStart = ARoutineStart(AError.Message.FileName, AError.Message.Line));
end;

function Explains(const ACause, AError: TAtlasReportItem; const ARoutineStart: TAtlasRoutineStart): Boolean;
begin
  Result := SameRoutine(ACause, AError, ARoutineStart) or
    (TAtlasFollowUps.BreaksStructure(ACause.Message.Code) and TAtlasFollowUps.IsTypicalFollowUp(AError.Message.Code));
end;

/// <summary>Name der Datei ohne Ordner und ohne Quelltext-Endung, klein; trennt an \ und /, gleich auf welchem System.
/// Die Endung fällt nur bei Quelltextdateien weg, damit der Unit-Name „Data.Main“ ganz bleibt.</summary>
function UnitKey(const AFileName: string): string;
var
  mIndex: Integer;
  mExtension: string;
begin
  Result := AFileName;
  for mIndex := Length(AFileName) downto 1 do
  begin
    if (AFileName[mIndex] = '\') or (AFileName[mIndex] = '/') then
    begin
      Result := Copy(AFileName, mIndex + 1, MaxInt);
      Break;
    end;
  end;
  Result := AnsiLowerCase(Result);
  mExtension := ExtractFileExt(Result);
  if (mExtension = '.pas') or (mExtension = '.dpr') or (mExtension = '.dpk') or (mExtension = '.inc') then
  begin
    Result := Copy(Result, 1, Length(Result) - Length(mExtension));
  end;
end;

/// <summary>Die Fehler nach Datei, Zeile und Spalte.</summary>
function SortedErrors(const AItems: TArray<TAtlasReportItem>): TArray<TErrorRef>;
var
  mIndex: Integer;
  mRef: TErrorRef;
  mItems: TArray<TAtlasReportItem>;
  mCompare: TComparison<TErrorRef>;
begin
  Result := nil;
  mItems := AItems;
  for mIndex := 0 to High(AItems) do
  begin
    if IsError(AItems[mIndex]) then
    begin
      mRef.Index := mIndex;
      mRef.FileKey := TPathKeys.KeyOf(AItems[mIndex].Message.FileName);
      Result := Result + [mRef];
    end;
  end;
  mCompare :=
    function(const ALeft, ARight: TErrorRef): Integer
    begin
      Result := CompareStr(ALeft.FileKey, ARight.FileKey);
      if Result = 0 then
      begin
        Result := mItems[ALeft.Index].Message.Line - mItems[ARight.Index].Message.Line;
      end;
      if Result = 0 then
      begin
        Result := mItems[ALeft.Index].Message.Column - mItems[ARight.Index].Message.Column;
      end;
      if Result = 0 then
      begin
        Result := ALeft.Index - ARight.Index;
      end;
    end;
  TArray.Sort<TErrorRef>(Result, TComparer<TErrorRef>.Construct(mCompare));
end;

/// <summary>Erster Durchgang: je Datei die Ursachen und ihre Folgefehler (Nummer und Routine).</summary>
procedure MarkWithinFiles(var AItems: TArray<TAtlasReportItem>; const ARefs: TArray<TErrorRef>;
  const ARoutineStart: TAtlasRoutineStart);
var
  mRef: TErrorRef;
  mCauses: TList<Integer>;
  mFileKey: string;
  mPosition: Integer;
  mFound: Boolean;
begin
  mCauses := nil;
  try
    mCauses := TList<Integer>.Create;
    mFileKey := #0;
    for mRef in ARefs do
    begin
      if mRef.FileKey <> mFileKey then
      begin
        mFileKey := mRef.FileKey;
        mCauses.Clear;
      end;
      mFound := False;
      for mPosition := mCauses.Count - 1 downto 0 do
      begin
        if Explains(AItems[mCauses[mPosition]], AItems[mRef.Index], ARoutineStart) then
        begin
          AItems[mRef.Index].FollowUp := CauseOf(AItems[mCauses[mPosition]]);
          mFound := True;
          Break;
        end;
      end;
      if not mFound then
      begin
        mCauses.Add(mRef.Index);
      end;
    end;
  finally
    mCauses.Free;
  end;
end;

/// <summary>Erster Fehler der Unit mit dem Namen AKey; -1 ohne.</summary>
function FirstErrorOf(const AItems: TArray<TAtlasReportItem>; const ARefs: TArray<TErrorRef>;
  const AKey: string): Integer;
var
  mRef: TErrorRef;
begin
  Result := -1;
  for mRef in ARefs do
  begin
    if UnitKey(AItems[mRef.Index].Message.FileName) = AKey then
    begin
      Result := mRef.Index;
      Exit;
    end;
  end;
end;

function IsPendingNotice(const AItem: TAtlasReportItem): Boolean;
begin
  Result := SameText(AItem.Message.Code, cNotCompiled) and not AItem.FollowUp.IsFollowUp;
end;

/// <summary>Die Ursache zu einem offenen F2063 (erster Fehler der genannten Unit); -1 ohne oder wenn die Kette
/// noch offen ist.</summary>
function NoticeTarget(const AItems: TArray<TAtlasReportItem>; const ARefs: TArray<TErrorRef>;
  const ARef: TErrorRef): Integer;
var
  mKey: string;
begin
  Result := -1;
  if not IsPendingNotice(AItems[ARef.Index]) then
  begin
    Exit;
  end;
  mKey := TAtlasFollowUps.UnitOfNotice(AItems[ARef.Index].Message.Text);
  if mKey = '' then
  begin
    Exit;
  end;
  Result := FirstErrorOf(AItems, ARefs, mKey);
  // Ein anderer, noch offener F2063 der Kette: erst im nächsten Durchlauf.
  if (Result = ARef.Index) or ((Result >= 0) and IsPendingNotice(AItems[Result])) then
  begin
    Result := -1;
  end;
end;

/// <summary>Zweiter Durchgang: F2063 folgt dem ersten Fehler der genannten Unit, bei Ketten dessen Ursache. Läuft, bis
/// sich nichts mehr ändert; eine Schleife der Units bleibt unverändert.</summary>
procedure MarkNotCompiled(var AItems: TArray<TAtlasReportItem>; const ARefs: TArray<TErrorRef>);
var
  mChanged: Boolean;
  mRef: TErrorRef;
  mTarget: Integer;
begin
  repeat
    mChanged := False;
    for mRef in ARefs do
    begin
      mTarget := NoticeTarget(AItems, ARefs, mRef);
      if mTarget < 0 then
      begin
        Continue;
      end;
      if AItems[mTarget].FollowUp.IsFollowUp then
      begin
        AItems[mRef.Index].FollowUp := AItems[mTarget].FollowUp;
      end
      else
      begin
        AItems[mRef.Index].FollowUp := CauseOf(AItems[mTarget]);
      end;
      mChanged := True;
    end;
  until not mChanged;
end;

{ TAtlasFollowUps }

class function TAtlasFollowUps.IsTypicalFollowUp(const ACode: string): Boolean;
begin
  Result := SameText(ACode, 'E2029') or SameText(ACode, 'E2066') or SameText(ACode, 'E2033');
end;

class function TAtlasFollowUps.BreaksStructure(const ACode: string): Boolean;
begin
  Result := SameText(ACode, 'E2029') or SameText(ACode, 'E2066');
end;

class function TAtlasFollowUps.UnitOfNotice(const AText: string): string;
var
  mFirst, mSecond: Integer;
begin
  Result := '';
  mFirst := Pos('''', AText);
  if mFirst = 0 then
  begin
    Exit;
  end;
  mSecond := Pos('''', Copy(AText, mFirst + 1, MaxInt));
  if mSecond = 0 then
  begin
    Exit;
  end;
  Result := UnitKey(Copy(AText, mFirst + 1, mSecond - 1));
end;

class procedure TAtlasFollowUps.Mark(var AItems: TArray<TAtlasReportItem>; const ARoutineStart: TAtlasRoutineStart);
var
  mIndex: Integer;
  mRefs: TArray<TErrorRef>;
begin
  for mIndex := 0 to High(AItems) do
  begin
    AItems[mIndex].FollowUp := Default(TAtlasFollowUp);
  end;
  mRefs := SortedErrors(AItems);
  MarkWithinFiles(AItems, mRefs, ARoutineStart);
  MarkNotCompiled(AItems, mRefs);
end;

end.
