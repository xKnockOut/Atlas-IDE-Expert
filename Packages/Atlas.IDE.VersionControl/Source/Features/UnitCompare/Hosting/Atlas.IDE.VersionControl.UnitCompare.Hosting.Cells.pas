/// <summary>Texte und Farbtöne der Zeilen im Fenster „Atlas-Vergleich“ (#2055), ohne VCL: Baum, Überschriften,
/// Statuszeile, Hinweise und Leertexte.</summary>
unit Atlas.IDE.VersionControl.UnitCompare.Hosting.Cells;

interface

uses
  Atlas.VersionControl.Repository.Contract,
  Atlas.IDE.VersionControl.UnitCompare.Contract;

type
{$SCOPEDENUMS ON}
  /// <summary>Wie eine Zeile wirkt: normal, zurückgenommen (gleich, verschoben), geändert, neu oder
  /// entfallen.</summary>
  TAtlasCompareTone = (Normal, Quiet, Changed, Fresh, Gone);
  /// <summary>Was das Fenster gerade tut. Idle: noch kein Vergleich. NoUnit: keine Unit im Editor.</summary>
  TAtlasComparePhase = (Idle, Loading, Shown, NoUnit);
{$SCOPEDENUMS OFF}

  /// <summary>Was das Fenster zeigt.</summary>
  TAtlasUnitCompareView = record
    Phase: TAtlasComparePhase;
    Query: TAtlasCompareQuery;
    Reading: TAtlasCompareReading;
    Filter: TAtlasCompareFilter;
    /// <summary>Zeilen des Baums nach Filter.</summary>
    Rows: TArray<TAtlasCompareRow>;
    Totals: TAtlasCompareTotals;
    /// <summary>Die Stände werden neu gelesen; bis dahin bleibt der alte Vergleich stehen.</summary>
    Refreshing: Boolean;
    /// <summary>Kennung des Vergleichs: Bei einer anderen beginnt die Auswahl im Baum von vorn.</summary>
    function Stamp: string;
    /// <summary>Units als oberste Ebene des Baums.</summary>
    function Tree: Boolean;
    /// <summary>Statt des Baums gilt der Zeilenvergleich der einzigen Unit.</summary>
    function LinesOnly: Boolean;
    /// <summary>Ist die neue Seite die Arbeitskopie, sodass Zeilen im Editor stimmen?</summary>
    function InEditor: Boolean;
  end;

  /// <summary>Texte zu TAtlasUnitCompareView.</summary>
  TAtlasUnitCompareCells = class
  public
    /// <summary>Einträge der Auswahl „Stand“; der dritte ist der Commit bzw. der Verlauf, wenn der Vergleich von dort
    /// kommt.</summary>
    class function Bases(const AView: TAtlasUnitCompareView): TArray<string>; static;
    /// <summary>Index der gewählten Basis in Bases.</summary>
    class function BaseIndex(const AView: TAtlasUnitCompareView): Integer; static;
    /// <summary>Überschrift: Unit bzw. Branch und beide Stände; '' ohne Vergleich.</summary>
    class function Title(const AView: TAtlasUnitCompareView): string; static;
    /// <summary>Statuszeile: Zahl der Einträge je Zustand bzw. der Zeilen.</summary>
    class function Status(const AView: TAtlasUnitCompareView): string; static;
    /// <summary>Hinweis über dem Baum, warum AUnit nur nach Zeilen dasteht oder ihr Text fehlt; '' sonst.</summary>
    class function Note(const AUnit: TAtlasCompareUnit): string; static;
    /// <summary>Datei eines Vergleichs zweier Fassungen ANew und AOld: die mit Pascal-Endung, zuerst die neue; sonst
    /// die neue bzw. alte ohne den Zusatz einer Sicherung (Kasse.pas.~2~).</summary>
    class function FileNameOf(const ANew, AOld: string): string; static;
    /// <summary>Text anstelle des Baums; '', wenn es etwas zu zeigen gibt.</summary>
    class function EmptyText(const AView: TAtlasUnitCompareView): string; static;
    /// <summary>Text der Zeile ARow im Baum.</summary>
    class function RowText(const AView: TAtlasUnitCompareView; const ARow: TAtlasCompareRow): string; static;
    /// <summary>Farbton der Zeile ARow.</summary>
    class function RowTone(const AView: TAtlasUnitCompareView; const ARow: TAtlasCompareRow): TAtlasCompareTone;
      static;
    /// <summary>Schlüssel der Zeile ARow, an dem sie nach einem Neuaufbau wiederzufinden ist.</summary>
    class function RowKey(const AView: TAtlasUnitCompareView; const ARow: TAtlasCompareRow): string; static;
    /// <summary>Überschrift über dem Zeilenvergleich zu ARow; nennt, wenn der Text noch gelesen wird.</summary>
    class function LinesTitle(const AView: TAtlasUnitCompareView; const ARow: TAtlasCompareRow): string; static;
    /// <summary>Warum sich die Stände nicht lesen ließen.</summary>
    class function OutcomeText(AKind: TAtlasVcsKind; AOutcome: TAtlasVcsOutcome;
      ASource: TAtlasCompareSource): string; static;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.Names,
  Atlas.IDE.VersionControl.UnitCompare.Hosting.Texts;

const
  cDot = ' · ';
  cBoth = ' ↔ ';
  cArrow = ' → ';
  cComma = ', ';
  /// <summary>Trennt die Teile eines Zeilenschlüssels; kommt in Namen nicht vor.</summary>
  cKeySeparator = #9;
  /// <summary>Anfang und Ende des Zusatzes, den die IDE an Sicherungen hängt (Kasse.pas.~2~).</summary>
  cBackupStart = '.~';
  cBackupEnd = '~';

/// <summary>Kurzform für den Text AId.</summary>
function T(AId: TAtlasUnitCompareTextId): string;
begin
  Result := TAtlasUnitCompareTexts.Text(AId);
end;

/// <summary>Kurzform für den Text AId mit AArgs.</summary>
function F(AId: TAtlasUnitCompareTextId; const AArgs: array of const): string;
begin
  Result := TAtlasUnitCompareTexts.Fmt(AId, AArgs);
end;

/// <summary>AList um AText verlängert.</summary>
procedure Append(var AList: TArray<string>; const AText: string);
begin
  AList := AList + [AText];
end;

{ Einträge }

/// <summary>Name von AEntry im Baum.</summary>
function EntryName(const AEntry: TAtlasCompareEntry): string;
begin
  Result := AEntry.Name;
  if AEntry.Kind = TAtlasCompareKind.Rest then
  begin
    Result := T(TAtlasUnitCompareTextId.Rest);
  end
  else if Result = '' then
  begin
    Result := AEntry.Owner;
  end;
  if AEntry.OldName <> '' then
  begin
    Result := AEntry.OldName + cArrow + Result;
  end;
end;

/// <summary>Verschoben mit Richtung.</summary>
function MoveText(AMove: TAtlasCompareMove): string;
const
  cMoves: array[TAtlasCompareMove] of TAtlasUnitCompareTextId = (TAtlasUnitCompareTextId.StateMoved,
    TAtlasUnitCompareTextId.StateUp, TAtlasUnitCompareTextId.StateDown);
begin
  Result := T(cMoves[AMove]);
end;

/// <summary>Zustand von AEntry in Worten.</summary>
function StateText(const AEntry: TAtlasCompareEntry): string;
begin
  Result := '';
  case AEntry.State of
    TAtlasCompareState.Same:
      Result := T(TAtlasUnitCompareTextId.StateSame);
    TAtlasCompareState.Moved:
      Result := MoveText(AEntry.Move);
    TAtlasCompareState.Changed:
      begin
        Result := T(TAtlasUnitCompareTextId.StateChanged);
        if (AEntry.OldPlace <> '') and (AEntry.Place <> '') then
        begin
          Result := F(TAtlasUnitCompareTextId.StatePlace, [AEntry.OldPlace, AEntry.Place]);
        end;
        if AEntry.Move <> TAtlasCompareMove.Stayed then
        begin
          Result := Result + cComma + MoveText(AEntry.Move);
        end;
      end;
    TAtlasCompareState.Added:
      Result := T(TAtlasUnitCompareTextId.StateAdded);
    TAtlasCompareState.Removed:
      Result := T(TAtlasUnitCompareTextId.StateRemoved);
    TAtlasCompareState.Renamed:
      Result := T(TAtlasUnitCompareTextId.StateRenamed);
  end;
end;

/// <summary>Ist kein Eintrag gezählt?</summary>
function NothingCounted(const ACounts: TAtlasCompareCounts): Boolean;
var
  mCount: Integer;
begin
  Result := True;
  for mCount in ACounts do
  begin
    Result := Result and (mCount = 0);
  end;
end;

/// <summary>Zahlen aus ACounts in Worten; ohne AAll nur die, die nicht 0 sind.</summary>
function CountTexts(const ACounts: TAtlasCompareCounts; AAll: Boolean): TArray<string>;
const
  cOrder: array[0..4] of TAtlasCompareState = (TAtlasCompareState.Changed, TAtlasCompareState.Moved,
    TAtlasCompareState.Added, TAtlasCompareState.Removed, TAtlasCompareState.Renamed);
  cIds: array[0..4] of TAtlasUnitCompareTextId = (TAtlasUnitCompareTextId.CountChanged,
    TAtlasUnitCompareTextId.CountMoved, TAtlasUnitCompareTextId.CountAdded, TAtlasUnitCompareTextId.CountRemoved,
    TAtlasUnitCompareTextId.CountRenamed);
var
  mIndex: Integer;
begin
  Result := nil;
  for mIndex := Low(cOrder) to High(cOrder) do
  begin
    if (ACounts[cOrder[mIndex]] > 0) or (AAll and (cOrder[mIndex] <> TAtlasCompareState.Renamed)) then
    begin
      Append(Result, F(cIds[mIndex], [ACounts[cOrder[mIndex]]]));
    end;
  end;
end;

/// <summary>Neue und entfallene Zeilen aus ATotals in Worten.</summary>
function LineTexts(const ATotals: TAtlasCompareTotals): TArray<string>;
begin
  Result := nil;
  Append(Result, TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.LinesAddedOne,
    TAtlasUnitCompareTextId.LinesAdded, ATotals.LinesAdded));
  Append(Result, TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.LinesRemovedOne,
    TAtlasUnitCompareTextId.LinesRemoved, ATotals.LinesRemoved));
end;

{ Units }

/// <summary>Warum sich AUnit in AView nicht lesen ließ; ohne besonderen Grund nur, dass es so ist.</summary>
function UnreadableText(const AView: TAtlasUnitCompareView; const AUnit: TAtlasCompareUnit): string;
begin
  Result := T(TAtlasUnitCompareTextId.UnitUnreadable);
  if AUnit.Outcome in [TAtlasVcsOutcome.ToolMissing, TAtlasVcsOutcome.TimedOut, TAtlasVcsOutcome.LoginNeeded] then
  begin
    Result := Result + ': ' + TAtlasUnitCompareCells.OutcomeText(AView.Reading.Kind, AUnit.Outcome,
      AView.Query.Source);
  end;
end;

/// <summary>Was aus AUnit in AView geworden ist.</summary>
function UnitState(const AView: TAtlasUnitCompareView; const AUnit: TAtlasCompareUnit): string;
begin
  if AUnit.Progress = TAtlasCompareProgress.Unreadable then
  begin
    Exit(UnreadableText(AView, AUnit));
  end;
  if AUnit.Kind = TAtlasCompareUnitKind.NewUnit then
  begin
    Exit(T(TAtlasUnitCompareTextId.UnitNew));
  end;
  if AUnit.Kind = TAtlasCompareUnitKind.RemovedUnit then
  begin
    Exit(T(TAtlasUnitCompareTextId.UnitRemoved));
  end;
  Result := T(TAtlasUnitCompareTextId.UnitWaiting);
  case AUnit.Progress of
    TAtlasCompareProgress.Ready:
      Result := string.Join(cComma, CountTexts(AUnit.Counts, False));
    TAtlasCompareProgress.ByLines:
      Result := F(TAtlasUnitCompareTextId.UnitLines, [AUnit.LinesAdded, AUnit.LinesRemoved]);
  else
    ; // Waiting: steht schon da.
  end;
  if Result = '' then
  begin
    Result := T(TAtlasUnitCompareTextId.UnitSame);
  end;
end;

/// <summary>Zeile von AUnit im Baum zu AView: Name, Zustand und der frühere Name.</summary>
function UnitText(const AView: TAtlasUnitCompareView; const AUnit: TAtlasCompareUnit): string;
begin
  Result := ExtractFileName(AUnit.FileName) + cDot + UnitState(AView, AUnit);
  if (AUnit.OldFileName <> '') and not SameText(ExtractFileName(AUnit.OldFileName),
    ExtractFileName(AUnit.FileName)) then
  begin
    Result := Result + cComma + F(TAtlasUnitCompareTextId.UnitRenamed, [ExtractFileName(AUnit.OldFileName)]);
  end;
end;

{ TAtlasUnitCompareView }

function TAtlasUnitCompareView.Stamp: string;
begin
  Result := IntToStr(Ord(Query.Source)) + cKeySeparator + Query.Revision + Query.OldLabel + cKeySeparator +
    Query.NewLabel;
  // Beim Branch gilt derselbe Vergleich, egal welche Unit im Editor steht.
  if Query.Source <> TAtlasCompareSource.BranchPoint then
  begin
    Result := Result + cKeySeparator + Query.FileName;
  end;
end;

function TAtlasUnitCompareView.Tree: Boolean;
begin
  // Eine neue oder entfernte Unit hat keine Einträge: Ihre Zeile sagt, was sie ist.
  Result := (Query.Source = TAtlasCompareSource.BranchPoint) or
    ((Length(Reading.Units) = 1) and (Reading.Units[0].Kind <> TAtlasCompareUnitKind.Both));
end;

function TAtlasUnitCompareView.LinesOnly: Boolean;
begin
  Result := (Phase = TAtlasComparePhase.Shown) and not Tree and (Length(Reading.Units) = 1) and
    (Reading.Units[0].Progress = TAtlasCompareProgress.ByLines);
end;

function TAtlasUnitCompareView.InEditor: Boolean;
begin
  Result := Query.Source in [TAtlasCompareSource.LastCommit, TAtlasCompareSource.BranchPoint];
end;

{ TAtlasUnitCompareCells }

class function TAtlasUnitCompareCells.Bases(const AView: TAtlasUnitCompareView): TArray<string>;
begin
  Result := nil;
  if AView.Reading.Kind = TAtlasVcsKind.Svn then
  begin
    Append(Result, T(TAtlasUnitCompareTextId.BaseSvn));
  end
  else
  begin
    Append(Result, T(TAtlasUnitCompareTextId.BaseHead));
  end;
  if (AView.Query.MainBranch = '') or (AView.Reading.Kind = TAtlasVcsKind.Svn) then
  begin
    Append(Result, T(TAtlasUnitCompareTextId.BaseBranchPlain));
  end
  else
  begin
    Append(Result, F(TAtlasUnitCompareTextId.BaseBranch, [AView.Query.MainBranch]));
  end;
  if AView.Query.Source = TAtlasCompareSource.Commit then
  begin
    Append(Result, F(TAtlasUnitCompareTextId.BaseCommit, [AView.Query.NewLabel]));
  end
  else if AView.Query.Source = TAtlasCompareSource.Texts then
  begin
    Append(Result, F(TAtlasUnitCompareTextId.BaseTexts, [AView.Query.OldLabel]));
  end;
end;

class function TAtlasUnitCompareCells.BaseIndex(const AView: TAtlasUnitCompareView): Integer;
const
  cIndexes: array[TAtlasCompareSource] of Integer = (0, 1, 2, 2);
begin
  Result := cIndexes[AView.Query.Source];
end;

class function TAtlasUnitCompareCells.Title(const AView: TAtlasUnitCompareView): string;
var
  mParts: TArray<string>;
  mOld, mNew: string;
begin
  if (AView.Phase <> TAtlasComparePhase.Shown) or (AView.Reading.Outcome <> TAtlasVcsOutcome.Ok) then
  begin
    Exit(ExtractFileName(AView.Query.FileName));
  end;
  mOld := AView.Query.OldLabel;
  mNew := T(TAtlasUnitCompareTextId.WorkingCopy);
  mParts := TArray<string>.Create(ExtractFileName(AView.Query.FileName));
  case AView.Query.Source of
    TAtlasCompareSource.LastCommit:
      begin
        mOld := 'HEAD';
        if AView.Reading.Kind = TAtlasVcsKind.Svn then
        begin
          mOld := 'BASE';
        end;
      end;
    TAtlasCompareSource.BranchPoint:
      begin
        mOld := F(TAtlasUnitCompareTextId.BranchPoint, [AView.Reading.OldRevision]);
        mParts[0] := AView.Reading.Branch;
      end;
    TAtlasCompareSource.Commit:
      begin
        mOld := F(TAtlasUnitCompareTextId.BeforeCommit, [AView.Query.NewLabel]);
        mNew := AView.Query.NewLabel;
      end;
    TAtlasCompareSource.Texts:
      mNew := AView.Query.NewLabel;
  end;
  Append(mParts, Trim(mOld) + cBoth + mNew);
  if AView.Query.Source = TAtlasCompareSource.BranchPoint then
  begin
    Append(mParts, TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.UnitOne, TAtlasUnitCompareTextId.UnitMany,
      Length(AView.Reading.Units)));
  end;
  if mParts[0] = '' then
  begin
    mParts := Copy(mParts, 1, Length(mParts));
  end;
  Result := string.Join(cDot, mParts);
end;

class function TAtlasUnitCompareCells.Status(const AView: TAtlasUnitCompareView): string;
var
  mParts: TArray<string>;
begin
  Result := '';
  if AView.Refreshing then
  begin
    Exit(T(TAtlasUnitCompareTextId.Loading));
  end;
  if (AView.Phase <> TAtlasComparePhase.Shown) or (AView.Reading.Units = nil) then
  begin
    Exit;
  end;
  if AView.LinesOnly then
  begin
    Exit(string.Join(cDot, LineTexts(AView.Totals)));
  end;
  mParts := nil;
  if AView.Totals.LinesAdded + AView.Totals.LinesRemoved > 0 then
  begin
    // Units, die der Server nicht zerlegt hat, stehen nur mit ihren Zeilen da.
    mParts := LineTexts(AView.Totals);
  end;
  if (mParts = nil) or not NothingCounted(AView.Totals.States) then
  begin
    mParts := CountTexts(AView.Totals.States, True) + mParts;
  end;
  if AView.Totals.NewUnits > 0 then
  begin
    Append(mParts, TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.CountNewUnitOne,
      TAtlasUnitCompareTextId.CountNewUnits, AView.Totals.NewUnits));
  end;
  if AView.Totals.RemovedUnits > 0 then
  begin
    Append(mParts, TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.CountRemovedUnitOne,
      TAtlasUnitCompareTextId.CountRemovedUnits, AView.Totals.RemovedUnits));
  end;
  if AView.Totals.Waiting > 0 then
  begin
    Append(mParts, TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.CountWaitingOne,
      TAtlasUnitCompareTextId.CountWaiting, AView.Totals.Waiting));
  end;
  Result := string.Join(cDot, mParts);
end;

class function TAtlasUnitCompareCells.Note(const AUnit: TAtlasCompareUnit): string;
begin
  Result := '';
  case AUnit.Texts of
    TAtlasCompareTexts.Outdated:
      Exit(T(TAtlasUnitCompareTextId.TextsOutdated));
    TAtlasCompareTexts.Lost:
      Exit(T(TAtlasUnitCompareTextId.TextsLost));
  else
    ; // Present und Released: der Grund für den Zeilenvergleich.
  end;
  if AUnit.Progress <> TAtlasCompareProgress.ByLines then
  begin
    Exit;
  end;
  case AUnit.Reason of
    TAtlasCompareReason.OldBroken:
      Result := F(TAtlasUnitCompareTextId.OldBroken, [AUnit.BrokenLine]);
    TAtlasCompareReason.NewBroken:
      Result := F(TAtlasUnitCompareTextId.NewBroken, [AUnit.BrokenLine]);
    TAtlasCompareReason.NoServer:
      Result := T(TAtlasUnitCompareTextId.NoServer);
    TAtlasCompareReason.NoAnswer:
      Result := T(TAtlasUnitCompareTextId.NoAnswer);
    TAtlasCompareReason.NotPascal:
      Result := T(TAtlasUnitCompareTextId.NotPascal);
  else
    ; // None: neue oder entfernte Unit.
  end;
end;

/// <summary>AFileName ohne den Zusatz einer Sicherung: Kasse.pas.~2~ wird Kasse.pas.</summary>
function WithoutBackup(const AFileName: string): string;
var
  mStart: Integer;
begin
  Result := AFileName;
  mStart := AFileName.LastIndexOf(cBackupStart);
  if (mStart > 0) and AFileName.EndsWith(cBackupEnd) then
  begin
    Result := AFileName.Substring(0, mStart);
  end;
end;

class function TAtlasUnitCompareCells.FileNameOf(const ANew, AOld: string): string;
begin
  Result := ANew;
  if TTextNames.IsPascalFile(ANew) then
  begin
    Exit;
  end;
  if (ANew = '') or TTextNames.IsPascalFile(AOld) then
  begin
    Result := AOld;
  end;
  Result := WithoutBackup(Result);
end;

/// <summary>Zeilen von AText ohne ihre Enden: Git liefert LF, Editor und Platte haben CRLF.</summary>
function Unended(const AText: string): string;
begin
  Result := AText.Replace(#13#10, #10).Replace(#13, #10);
end;

/// <summary>AText ohne Leerzeichen, Tabulatoren und Umbrüche.</summary>
function Unspaced(const AText: string): string;
begin
  Result := Unended(AText).Replace(#10, '').Replace(#9, '').Replace(' ', '');
end;

/// <summary>Leertext der einzigen Unit AUnit, wenn der Baum keine Zeile hat.</summary>
function UnitEmptyText(const AUnit: TAtlasCompareUnit): string;
var
  mMoved: Integer;
begin
  Result := T(TAtlasUnitCompareTextId.EmptySame);
  if AUnit.Progress = TAtlasCompareProgress.Waiting then
  begin
    Exit(T(TAtlasUnitCompareTextId.Comparing));
  end;
  if AUnit.Progress = TAtlasCompareProgress.Unreadable then
  begin
    Exit(T(TAtlasUnitCompareTextId.ReadFailed));
  end;
  mMoved := AUnit.Counts[TAtlasCompareState.Moved];
  if mMoved > 0 then
  begin
    Result := TAtlasUnitCompareTexts.Counted(TAtlasUnitCompareTextId.EmptyMovedOne,
      TAtlasUnitCompareTextId.EmptyMoved, mMoved);
  end
  else if Unspaced(AUnit.OldText) <> Unspaced(AUnit.NewText) then
  begin
    // Etwa ein doppeltes „public“: Es steht in keinem Eintrag.
    Result := T(TAtlasUnitCompareTextId.EmptyParts);
  end
  else if Unended(AUnit.OldText) <> Unended(AUnit.NewText) then
  begin
    Result := T(TAtlasUnitCompareTextId.EmptySpace);
  end;
end;

class function TAtlasUnitCompareCells.EmptyText(const AView: TAtlasUnitCompareView): string;
begin
  Result := '';
  case AView.Phase of
    TAtlasComparePhase.Idle:
      Exit(T(TAtlasUnitCompareTextId.NothingYet));
    TAtlasComparePhase.Loading:
      Exit(T(TAtlasUnitCompareTextId.Loading));
    TAtlasComparePhase.NoUnit:
      Exit(T(TAtlasUnitCompareTextId.NoUnit));
  else
    ; // Shown: unten.
  end;
  if AView.Reading.Stand.Shallow then
  begin
    Result := T(TAtlasUnitCompareTextId.ShallowClone);
  end
  else if AView.Reading.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Result := OutcomeText(AView.Reading.Kind, AView.Reading.Outcome, AView.Query.Source);
  end
  else if AView.Reading.Units = nil then
  begin
    Result := T(TAtlasUnitCompareTextId.EmptyBranch);
  end
  else if AView.LinesOnly then
  begin
    if AView.Totals.LinesAdded + AView.Totals.LinesRemoved = 0 then
    begin
      Result := T(TAtlasUnitCompareTextId.EmptySame);
    end;
  end
  else if AView.Rows = nil then
  begin
    Result := UnitEmptyText(AView.Reading.Units[0]);
  end;
end;

class function TAtlasUnitCompareCells.OutcomeText(AKind: TAtlasVcsKind; AOutcome: TAtlasVcsOutcome;
  ASource: TAtlasCompareSource): string;
begin
  case AOutcome of
    TAtlasVcsOutcome.NoWorkingCopy, TAtlasVcsOutcome.Disabled:
      Result := T(TAtlasUnitCompareTextId.NoVcs);
    TAtlasVcsOutcome.ToolMissing:
      Result := F(TAtlasUnitCompareTextId.ToolMissing, [AtlasVcsKindName(AKind)]);
    TAtlasVcsOutcome.TimedOut:
      Result := F(TAtlasUnitCompareTextId.TimedOut, [AtlasVcsKindName(AKind)]);
    TAtlasVcsOutcome.LoginNeeded:
      Result := F(TAtlasUnitCompareTextId.LoginNeeded, [AtlasVcsKindName(AKind)]);
  else
    Result := T(TAtlasUnitCompareTextId.ReadFailed);
    if ASource = TAtlasCompareSource.BranchPoint then
    begin
      Result := T(TAtlasUnitCompareTextId.NoBranchPoint);
    end;
  end;
end;

/// <summary>Name der Überschrift ARow (uses oder Klasse).</summary>
function HeadingText(const ARow: TAtlasCompareRow): string;
begin
  Result := ARow.Heading;
  if ARow.Kind = TAtlasCompareRowKind.UsesRow then
  begin
    Result := T(TAtlasUnitCompareTextId.UsesPlain);
    if ARow.Heading <> '' then
    begin
      Result := F(TAtlasUnitCompareTextId.UsesIn, [ARow.Heading]);
    end;
  end;
end;

class function TAtlasUnitCompareCells.RowText(const AView: TAtlasUnitCompareView;
  const ARow: TAtlasCompareRow): string;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := AView.Reading.Units[ARow.UnitIndex];
  if ARow.Kind = TAtlasCompareRowKind.UnitRow then
  begin
    Exit(UnitText(AView, mUnit));
  end;
  Result := HeadingText(ARow);
  if ARow.Entry < 0 then
  begin
    Exit;
  end;
  if ARow.Kind = TAtlasCompareRowKind.EntryRow then
  begin
    Result := EntryName(mUnit.Entries[ARow.Entry]) + cDot + StateText(mUnit.Entries[ARow.Entry]);
  end
  else if mUnit.Entries[ARow.Entry].State <> TAtlasCompareState.Same then
  begin
    Result := EntryName(mUnit.Entries[ARow.Entry]) + cDot + StateText(mUnit.Entries[ARow.Entry]);
  end;
end;

class function TAtlasUnitCompareCells.RowTone(const AView: TAtlasUnitCompareView;
  const ARow: TAtlasCompareRow): TAtlasCompareTone;
const
  cTones: array[TAtlasCompareState] of TAtlasCompareTone = (TAtlasCompareTone.Quiet, TAtlasCompareTone.Quiet,
    TAtlasCompareTone.Changed, TAtlasCompareTone.Fresh, TAtlasCompareTone.Gone, TAtlasCompareTone.Changed);
  cUnitTones: array[TAtlasCompareUnitKind] of TAtlasCompareTone = (TAtlasCompareTone.Normal,
    TAtlasCompareTone.Fresh, TAtlasCompareTone.Gone);
var
  mUnit: TAtlasCompareUnit;
begin
  Result := TAtlasCompareTone.Normal;
  mUnit := AView.Reading.Units[ARow.UnitIndex];
  if ARow.Kind = TAtlasCompareRowKind.UnitRow then
  begin
    Result := cUnitTones[mUnit.Kind];
    if (mUnit.Kind = TAtlasCompareUnitKind.Both) and (mUnit.Progress = TAtlasCompareProgress.ByLines) and
      (mUnit.LinesAdded + mUnit.LinesRemoved > 0) then
    begin
      // Nur nach Zeilen verglichen: Darunter steht keine Zeile, zu der F7 und F8 springen könnten.
      Result := TAtlasCompareTone.Changed;
    end;
  end
  else if ARow.Entry >= 0 then
  begin
    Result := cTones[mUnit.Entries[ARow.Entry].State];
    // Eine gleiche Klasse ist nur die Überschrift ihrer Mitglieder.
    if (ARow.Kind = TAtlasCompareRowKind.OwnerRow) and (Result = TAtlasCompareTone.Quiet) then
    begin
      Result := TAtlasCompareTone.Normal;
    end;
  end;
end;

class function TAtlasUnitCompareCells.RowKey(const AView: TAtlasUnitCompareView;
  const ARow: TAtlasCompareRow): string;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := AView.Reading.Units[ARow.UnitIndex];
  Result := mUnit.FileName + cKeySeparator + IntToStr(Ord(ARow.Kind)) + cKeySeparator + ARow.Heading;
  if ARow.Kind = TAtlasCompareRowKind.EntryRow then
  begin
    Result := Result + mUnit.Entries[ARow.Entry].Place + cKeySeparator + mUnit.Entries[ARow.Entry].Owner +
      cKeySeparator + mUnit.Entries[ARow.Entry].Name;
  end;
  Result := Result.ToLower;
end;

/// <summary>Zeile, die für AEntry steht: bei Routinen der Rumpf; 0 ohne.</summary>
function LineOf(const AEntry: TAtlasCompareEntry; const ASpans: TArray<TAtlasCompareSpan>): Integer;
begin
  Result := 0;
  if ASpans = nil then
  begin
    Exit;
  end;
  Result := ASpans[0].First;
  if AEntry.Kind = TAtlasCompareKind.Routine then
  begin
    Result := ASpans[High(ASpans)].First;
  end;
end;

/// <summary>Überschrift zu ARow in AUnit, solange der Vergleich gilt.</summary>
function RowTitle(const AUnit: TAtlasCompareUnit; const ARow: TAtlasCompareRow): string;
var
  mEntry: TAtlasCompareEntry;
  mOld, mNew: Integer;
begin
  if (ARow.Kind = TAtlasCompareRowKind.UnitRow) or (AUnit.Texts = TAtlasCompareTexts.Outdated) then
  begin
    Exit(ExtractFileName(AUnit.FileName));
  end;
  if (ARow.Entry < 0) or (Length(ARow.Shown) <> 1) or (ARow.Shown[0] <> ARow.Entry) then
  begin
    Exit(HeadingText(ARow));
  end;
  mEntry := AUnit.Entries[ARow.Entry];
  Result := EntryName(mEntry);
  if (ARow.Kind = TAtlasCompareRowKind.EntryRow) and (mEntry.Owner <> '') then
  begin
    Result := mEntry.Owner + '.' + Result;
  end;
  mOld := LineOf(mEntry, mEntry.OldSpans);
  mNew := LineOf(mEntry, mEntry.NewSpans);
  if (mOld > 0) and (mNew > 0) then
  begin
    Result := F(TAtlasUnitCompareTextId.EntryLines, [Result, mOld, mNew]);
  end
  else
  begin
    Result := F(TAtlasUnitCompareTextId.EntryLine, [Result, mOld + mNew]);
  end;
end;

class function TAtlasUnitCompareCells.LinesTitle(const AView: TAtlasUnitCompareView;
  const ARow: TAtlasCompareRow): string;
var
  mUnit: TAtlasCompareUnit;
begin
  mUnit := AView.Reading.Units[ARow.UnitIndex];
  Result := RowTitle(mUnit, ARow);
  if mUnit.Texts = TAtlasCompareTexts.Released then
  begin
    Result := F(TAtlasUnitCompareTextId.TextsReading, [Result]);
  end;
end;

end.
