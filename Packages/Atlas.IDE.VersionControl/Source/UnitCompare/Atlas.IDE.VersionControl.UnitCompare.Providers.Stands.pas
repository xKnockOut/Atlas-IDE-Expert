/// <summary>Liest die Stände für „Atlas-Vergleich“ (#2055) aus Git oder SVN.</summary>
/// <remarks>
/// Eine Unit gegen den letzten Commit, ein Commit gegen seinen Vorgänger oder der ganze Branch gegen seinen
/// Abzweigpunkt; dafür löst IAtlasVcsComparison die Stände auf, und IAtlasVcsChangedFiles nennt die geänderten Dateien.
/// Beim Branch stehen zuerst nur die Units fest, die Texte liest ReadUnit eine nach der anderen. Eine Unit, die es im
/// alten Stand nicht gibt, ist neu; eine, die es im neuen nicht gibt, entfernt. Startet Prozesse, nur im
/// Hintergrund.</remarks>
unit Atlas.IDE.VersionControl.UnitCompare.Providers.Stands;

interface

uses
  System.SysUtils,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.UnitCompare.Contract;

type
  /// <summary>Versionsverwaltung der Arbeitskopie zu einem Ordner; nil ohne. Nur im Hintergrund.</summary>
  TAtlasCompareOpen = TFunc<string, IAtlasVersionControl>;

  /// <summary>Stände über die Versionsverwaltung.</summary>
  TAtlasUnitCompareStands = class(TInterfacedObject, IAtlasUnitCompareStands)
  private
    FOpen: TAtlasCompareOpen;
    /// <summary>Vergleich der Arbeitskopie zu AFileName; False ohne.</summary>
    function Comparison(const AFileName: string; out AVcs: IAtlasVersionControl;
      out AComparison: IAtlasVcsComparison): Boolean;
    /// <summary>AQuery.FileName gegen den letzten Commit.</summary>
    procedure ReadLastCommit(const AQuery: TAtlasCompareQuery; var AReading: TAtlasCompareReading);
    /// <summary>AQuery.FileName im Commit AQuery.Revision gegen den Stand davor.</summary>
    procedure ReadCommit(const AQuery: TAtlasCompareQuery; const AVcs: IAtlasVersionControl;
      const AComparison: IAtlasVcsComparison; var AReading: TAtlasCompareReading);
    /// <summary>AQuery.RepositoryPath in der Revision AQuery.Revision gegen die davor (SVN): die Zeile kam mit einem
    /// Merge, geändert hat sie ein Pfad außerhalb der Arbeitskopie.</summary>
    class procedure ReadMerged(const AQuery: TAtlasCompareQuery; const AVcs: IAtlasVersionControl;
      var AReading: TAtlasCompareReading); static;
    /// <summary>Alte Seite von AUnit aus dem Stand AStand; fehlt sie dort, unter dem Namen vor der Umbenennung bis zum
    /// Stand ANew ('' = Arbeitskopie).</summary>
    class function ReadOld(const AVcs: IAtlasVersionControl; const AComparison: IAtlasVcsComparison;
      const AStand: TAtlasVcsBaseStand; const ANew: string; var AUnit: TAtlasCompareUnit;
      out AFound: Boolean): TAtlasVcsOutcome; static;
    /// <summary>AUnit mit beiden Texten. Mit AKnown stimmt AUnit.Kind, und eine fehlende Seite ist ein Fehler; sonst
    /// ergibt sich die Art daraus.</summary>
    function ReadSides(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
      const AEditorText: string; AKnown: Boolean): TAtlasCompareUnit;
    /// <summary>Geänderte Units seit dem Abzweigpunkt.</summary>
    procedure ReadBranch(const AQuery: TAtlasCompareQuery; const AVcs: IAtlasVersionControl;
      const AComparison: IAtlasVcsComparison; var AReading: TAtlasCompareReading);
    { IAtlasUnitCompareStands }
    /// <inheritdoc/>
    function Read(const AQuery: TAtlasCompareQuery): TAtlasCompareReading;
    /// <inheritdoc/>
    function ReadUnit(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
      const AEditorText: string): TAtlasCompareUnit;
  public
    /// <summary>AOpen öffnet die Versionsverwaltung zu einem Ordner.</summary>
    constructor Create(const AOpen: TAtlasCompareOpen);
    /// <summary>Öffner über AForFolder (Ordner, Zeitlimit je Aufruf von git bzw. svn in ms). Das Zeitlimit nennt
    /// AAtLeast zum Mindestwert AMinimumMs bei jedem Öffnen neu: Eine geänderte Einstellung gilt ohne
    /// Neustart.</summary>
    class function Opener(const AForFolder: TFunc<string, Cardinal, IAtlasVersionControl>;
      const AAtLeast: TFunc<Cardinal, Cardinal>; AMinimumMs: Cardinal): TAtlasCompareOpen; static;
  end;

implementation

uses
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Plugin.Files.TextFile,
  Atlas.VersionControl.Repository.Contract.ChangedFiles;

/// <summary>AFileName von der Platte; AFound sagt, ob es die Datei gibt. False, wenn sie sich nicht lesen
/// lässt.</summary>
function ReadDisk(const AFileName: string; out AText: string; out AFound: Boolean): Boolean;
var
  mBytes: TBytes;
begin
  AText := '';
  AFound := TFile.Exists(AFileName);
  // Auch dann lesen, wenn ein anderes Programm die Datei zum Schreiben offen hält.
  Result := not AFound or TAtlasTextFile.TryReadAllBytes(AFileName, mBytes);
  if AFound and Result then
  begin
    AText := TAtlasTextFile.Decode(mBytes).Text;
  end;
end;

/// <summary>AFileName im Stand AStand; AFound sagt, ob es die Datei dort gibt.</summary>
function ReadStand(const AComparison: IAtlasVcsComparison; const AFileName: string;
  const AStand: TAtlasVcsBaseStand; out AText: string; out AFound: Boolean): TAtlasVcsOutcome;
var
  mContent: TBytes;
begin
  AText := '';
  Result := AComparison.ContentAt(AFileName, AStand, mContent, AFound);
  if AFound then
  begin
    AText := TAtlasTextFile.Decode(mContent).Text;
  end;
end;

/// <summary>Früherer Name von AFileName vor der Umbenennung zwischen AOld und ANew ('' = Arbeitskopie); ''
/// ohne.</summary>
function OldNameOf(const AVcs: IAtlasVersionControl; const AFileName, AOld, ANew: string): string;
var
  mFiles: IAtlasVcsChangedFiles;
begin
  Result := '';
  if Supports(AVcs, IAtlasVcsChangedFiles, mFiles) then
  begin
    mFiles.RenamedFrom(AFileName, AOld, ANew, Result);
  end;
end;

/// <summary>AUnit, deren alte und neue Seite es gibt oder nicht; ohne beide unlesbar.</summary>
procedure SetSides(var AUnit: TAtlasCompareUnit; AOld, ANew: Boolean);
begin
  AUnit.Kind := TAtlasCompareUnitKind.Both;
  if not AOld and not ANew then
  begin
    AUnit.Progress := TAtlasCompareProgress.Unreadable;
  end
  else if not AOld then
  begin
    AUnit.Kind := TAtlasCompareUnitKind.NewUnit;
  end
  else if not ANew then
  begin
    AUnit.Kind := TAtlasCompareUnitKind.RemovedUnit;
  end;
end;

/// <summary>Kurze Revision zu ARevision.</summary>
function ShortOf(AKind: TAtlasVcsKind; const ARevision: string): string;
var
  mHead: TAtlasVcsHead;
begin
  mHead := TAtlasVcsHead.Empty;
  mHead.Revision := ARevision;
  Result := mHead.ShortRevision(AKind);
end;

/// <summary>Nummer der SVN-Revision ARevision ("r42" oder "42"); 0, wenn sie keine ist.</summary>
function SvnNumber(const ARevision: string): Integer;
begin
  Result := StrToIntDef(ARevision.TrimLeft(['r']), 0);
end;

/// <summary>Vollständiger Name der Unit in dem Commit, nach dem AQuery fragt (Git): vor einer Umbenennung ein
/// anderer als heute.</summary>
function NameInCommit(const AVcs: IAtlasVersionControl; const AQuery: TAtlasCompareQuery): string;
begin
  Result := AQuery.FileName;
  if AQuery.RepositoryPath <> '' then
  begin
    Result := IncludeTrailingPathDelimiter(AVcs.WorkingCopy.Root) + AQuery.RepositoryPath.Replace('/', PathDelim);
  end;
end;

/// <summary>Revision vor ARevision: erster Vorgänger unter Git, die Nummer davor unter SVN.</summary>
function Previous(AKind: TAtlasVcsKind; const ARevision: string): string;
var
  mNumber: Integer;
begin
  Result := ARevision + '^1';
  if AKind = TAtlasVcsKind.Svn then
  begin
    Result := '';
    mNumber := SvnNumber(ARevision);
    if mNumber > 0 then
    begin
      Result := IntToStr(mNumber - 1);
    end;
  end;
end;

/// <summary>Units aus AChanges, nach Namen sortiert.</summary>
function UnitsOf(const AChanges: TArray<TAtlasVcsChange>): TArray<TAtlasCompareUnit>;
var
  mUnits: TList<TAtlasCompareUnit>;
  mUnit: TAtlasCompareUnit;
  mChange: TAtlasVcsChange;
begin
  mUnits := TList<TAtlasCompareUnit>.Create;
  try
    for mChange in AChanges do
    begin
      if TAtlasSourceFiles.IsPascal(mChange.Path) then
      begin
        mUnit := Default(TAtlasCompareUnit);
        mUnit.FileName := mChange.Path;
        case mChange.Kind of
          TAtlasVcsChangeKind.Added, TAtlasVcsChangeKind.Untracked, TAtlasVcsChangeKind.Copied:
            mUnit.Kind := TAtlasCompareUnitKind.NewUnit;
          TAtlasVcsChangeKind.Deleted, TAtlasVcsChangeKind.Missing:
            mUnit.Kind := TAtlasCompareUnitKind.RemovedUnit;
          TAtlasVcsChangeKind.Renamed:
            mUnit.OldFileName := mChange.OldPath;
        else
          mUnit.Kind := TAtlasCompareUnitKind.Both;
        end;
        mUnits.Add(mUnit);
      end;
    end;
    mUnits.Sort(TComparer<TAtlasCompareUnit>.Construct(
      function(const ALeft, ARight: TAtlasCompareUnit): Integer
      begin
        Result := CompareText(ExtractFileName(ALeft.FileName), ExtractFileName(ARight.FileName));
        if Result = 0 then
        begin
          Result := CompareStr(ALeft.FileName, ARight.FileName);
        end;
      end));
    Result := mUnits.ToArray;
  finally
    mUnits.Free;
  end;
end;

{ TAtlasUnitCompareStands }

constructor TAtlasUnitCompareStands.Create(const AOpen: TAtlasCompareOpen);
begin
  inherited Create;
  FOpen := AOpen;
end;

class function TAtlasUnitCompareStands.Opener(const AForFolder: TFunc<string, Cardinal, IAtlasVersionControl>;
  const AAtLeast: TFunc<Cardinal, Cardinal>; AMinimumMs: Cardinal): TAtlasCompareOpen;
var
  mForFolder: TFunc<string, Cardinal, IAtlasVersionControl>;
  mAtLeast: TFunc<Cardinal, Cardinal>;
begin
  mForFolder := AForFolder;
  mAtLeast := AAtLeast;
  Result :=
    function(AFolder: string): IAtlasVersionControl
    begin
      Result := mForFolder(AFolder, mAtLeast(AMinimumMs));
    end;
end;

function TAtlasUnitCompareStands.Comparison(const AFileName: string; out AVcs: IAtlasVersionControl;
  out AComparison: IAtlasVcsComparison): Boolean;
begin
  AComparison := nil;
  AVcs := FOpen(ExtractFileDir(AFileName));
  Result := (AVcs <> nil) and Supports(AVcs, IAtlasVcsComparison, AComparison);
end;

function TAtlasUnitCompareStands.Read(const AQuery: TAtlasCompareQuery): TAtlasCompareReading;
var
  mVcs: IAtlasVersionControl;
  mComparison: IAtlasVcsComparison;
  mHead: TAtlasVcsHead;
begin
  Result := Default(TAtlasCompareReading);
  if AQuery.Source = TAtlasCompareSource.Texts then
  begin
    Result.Outcome := TAtlasVcsOutcome.Ok;
    SetLength(Result.Units, 1);
    Result.Units[0].FileName := AQuery.FileName;
    Result.Units[0].OldText := AQuery.OldText;
    Result.Units[0].NewText := AQuery.NewText;
    Exit;
  end;
  Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
  if not Comparison(AQuery.FileName, mVcs, mComparison) then
  begin
    Exit;
  end;
  Result.Kind := mVcs.Kind;
  if mVcs.Head(mHead) = TAtlasVcsOutcome.Ok then
  begin
    Result.Branch := mHead.Branch;
  end;
  case AQuery.Source of
    TAtlasCompareSource.BranchPoint:
      ReadBranch(AQuery, mVcs, mComparison, Result);
    TAtlasCompareSource.Commit:
      ReadCommit(AQuery, mVcs, mComparison, Result);
  else
    Result.Outcome := mComparison.ResolveBase(TAtlasVcsBase.Make(TAtlasVcsBaseKind.WorkingCopy, ''), '',
      Result.Stand);
    ReadLastCommit(AQuery, Result);
  end;
end;

procedure TAtlasUnitCompareStands.ReadLastCommit(const AQuery: TAtlasCompareQuery;
  var AReading: TAtlasCompareReading);
var
  mUnit: TAtlasCompareUnit;
begin
  if AReading.Outcome = TAtlasVcsOutcome.Ok then
  begin
    mUnit := Default(TAtlasCompareUnit);
    mUnit.FileName := AQuery.FileName;
    mUnit := ReadSides(AReading, mUnit, AQuery.NewText, False);
    AReading.Outcome := mUnit.Outcome;
    if mUnit.Outcome = TAtlasVcsOutcome.Ok then
    begin
      AReading.Units := TArray<TAtlasCompareUnit>.Create(mUnit);
    end;
  end;
end;

class function TAtlasUnitCompareStands.ReadOld(const AVcs: IAtlasVersionControl;
  const AComparison: IAtlasVcsComparison; const AStand: TAtlasVcsBaseStand; const ANew: string;
  var AUnit: TAtlasCompareUnit; out AFound: Boolean): TAtlasVcsOutcome;
var
  mName: string;
begin
  mName := AUnit.OldFileName;
  if mName = '' then
  begin
    mName := AUnit.FileName;
  end;
  Result := ReadStand(AComparison, mName, AStand, AUnit.OldText, AFound);
  if (Result <> TAtlasVcsOutcome.Ok) or AFound or (AUnit.OldFileName <> '') then
  begin
    Exit;
  end;
  mName := OldNameOf(AVcs, AUnit.FileName, AStand.Revision, ANew);
  if mName <> '' then
  begin
    AUnit.OldFileName := mName;
    Result := ReadStand(AComparison, mName, AStand, AUnit.OldText, AFound);
  end;
end;

/// <summary>Stand AStand vor dem Commit ARevision. AFound = False beim ersten Commit, der keinen Vorgänger hat; Failed,
/// wenn der Vorgänger nur im flachen Klon fehlt.</summary>
function PreviousStand(const AComparison: IAtlasVcsComparison; AKind: TAtlasVcsKind; const ARevision: string;
  out AStand: TAtlasVcsBaseStand; out AFound: Boolean): TAtlasVcsOutcome;
begin
  Result := AComparison.ResolveBase(TAtlasVcsBase.Make(TAtlasVcsBaseKind.Revision, Previous(AKind, ARevision)), '',
    AStand);
  AFound := Result = TAtlasVcsOutcome.Ok;
  // Zeitlimit und Ähnliches sagen nichts über den Vorgänger und bleiben stehen.
  if (Result = TAtlasVcsOutcome.Failed) and not AStand.Shallow then
  begin
    Result := TAtlasVcsOutcome.Ok;
  end;
end;

procedure TAtlasUnitCompareStands.ReadCommit(const AQuery: TAtlasCompareQuery; const AVcs: IAtlasVersionControl;
  const AComparison: IAtlasVcsComparison; var AReading: TAtlasCompareReading);
var
  mNew: TAtlasVcsBaseStand;
  mUnit: TAtlasCompareUnit;
  mHasPrevious, mOldFound, mNewFound: Boolean;
begin
  if (AReading.Kind = TAtlasVcsKind.Svn) and (AQuery.RepositoryPath <> '') then
  begin
    ReadMerged(AQuery, AVcs, AReading);
    Exit;
  end;
  AReading.Outcome := AComparison.ResolveBase(TAtlasVcsBase.Make(TAtlasVcsBaseKind.Revision, AQuery.Revision), '',
    mNew);
  if AReading.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := NameInCommit(AVcs, AQuery);
  AReading.Outcome := ReadStand(AComparison, mUnit.FileName, mNew, mUnit.NewText, mNewFound);
  mOldFound := False;
  mHasPrevious := False;
  if AReading.Outcome = TAtlasVcsOutcome.Ok then
  begin
    AReading.Outcome := PreviousStand(AComparison, AReading.Kind, AQuery.Revision, AReading.Stand, mHasPrevious);
  end;
  // Der erste Commit hat keinen Vorgänger: Dann ist die Unit dort neu.
  if mHasPrevious then
  begin
    AReading.OldRevision := ShortOf(AReading.Kind, AReading.Stand.Revision);
    AReading.Outcome := ReadOld(AVcs, AComparison, AReading.Stand, mNew.Revision, mUnit, mOldFound);
  end;
  if AReading.Outcome = TAtlasVcsOutcome.Ok then
  begin
    SetSides(mUnit, mOldFound, mNewFound);
    // Zeile und Sprung nennen die heutige Datei.
    mUnit.FileName := AQuery.FileName;
    AReading.Units := TArray<TAtlasCompareUnit>.Create(mUnit);
  end;
end;

class procedure TAtlasUnitCompareStands.ReadMerged(const AQuery: TAtlasCompareQuery;
  const AVcs: IAtlasVersionControl; var AReading: TAtlasCompareReading);
var
  mHistory: IAtlasVcsHistory;
  mFile: TAtlasVcsLogFile;
  mUnit: TAtlasCompareUnit;
  mRevision: string;
  mContent: TBytes;
begin
  AReading.Outcome := TAtlasVcsOutcome.Failed;
  if not Supports(AVcs, IAtlasVcsHistory, mHistory) then
  begin
    Exit;
  end;
  mFile := Default(TAtlasVcsLogFile);
  mFile.RepositoryPath := AQuery.RepositoryPath;
  mRevision := IntToStr(SvnNumber(AQuery.Revision));
  AReading.Outcome := mHistory.ContentOf(mRevision, mFile, False, mContent);
  if AReading.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := AQuery.FileName;
  mUnit.NewText := TAtlasTextFile.Decode(mContent).Text;
  AReading.OldRevision := ShortOf(AReading.Kind, Previous(AReading.Kind, AQuery.Revision));
  // Der Server hat eben geantwortet: Scheitert die Revision davor, gab es die Datei dort noch nicht.
  AReading.Outcome := mHistory.ContentOf(mRevision, mFile, True, mContent);
  SetSides(mUnit, AReading.Outcome = TAtlasVcsOutcome.Ok, True);
  if AReading.Outcome = TAtlasVcsOutcome.Ok then
  begin
    mUnit.OldText := TAtlasTextFile.Decode(mContent).Text;
  end;
  if AReading.Outcome in [TAtlasVcsOutcome.Ok, TAtlasVcsOutcome.Failed] then
  begin
    AReading.Outcome := TAtlasVcsOutcome.Ok;
    AReading.Units := TArray<TAtlasCompareUnit>.Create(mUnit);
  end;
end;

procedure TAtlasUnitCompareStands.ReadBranch(const AQuery: TAtlasCompareQuery; const AVcs: IAtlasVersionControl;
  const AComparison: IAtlasVcsComparison; var AReading: TAtlasCompareReading);
var
  mFiles: IAtlasVcsChangedFiles;
  mChanges: TArray<TAtlasVcsChange>;
begin
  AReading.Outcome := AComparison.ResolveBase(TAtlasVcsBase.Make(TAtlasVcsBaseKind.BranchPoint, ''),
    AQuery.MainBranch, AReading.Stand);
  if AReading.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  // Auf dem Trunk von SVN gibt es keinen Abzweigpunkt.
  if (AReading.Stand.Revision = '') or not Supports(AVcs, IAtlasVcsChangedFiles, mFiles) then
  begin
    AReading.Outcome := TAtlasVcsOutcome.Failed;
    Exit;
  end;
  AReading.OldRevision := ShortOf(AReading.Kind, AReading.Stand.Revision);
  AReading.Outcome := mFiles.ChangesSince(AReading.Stand.Revision, mChanges);
  AReading.Units := UnitsOf(mChanges);
end;

function TAtlasUnitCompareStands.ReadUnit(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
  const AEditorText: string): TAtlasCompareUnit;
begin
  Result := ReadSides(AReading, AUnit, AEditorText, True);
end;

function TAtlasUnitCompareStands.ReadSides(const AReading: TAtlasCompareReading; const AUnit: TAtlasCompareUnit;
  const AEditorText: string; AKnown: Boolean): TAtlasCompareUnit;
var
  mVcs: IAtlasVersionControl;
  mComparison: IAtlasVcsComparison;
  mOldFound, mNewFound: Boolean;
begin
  Result := AUnit;
  Result.Outcome := TAtlasVcsOutcome.Ok;
  mOldFound := False;
  if AUnit.Kind <> TAtlasCompareUnitKind.NewUnit then
  begin
    Result.Outcome := TAtlasVcsOutcome.NoWorkingCopy;
    if Comparison(AUnit.FileName, mVcs, mComparison) then
    begin
      Result.Outcome := ReadOld(mVcs, mComparison, AReading.Stand, '', Result, mOldFound);
    end;
  end;
  mNewFound := False;
  if (Result.Outcome = TAtlasVcsOutcome.Ok) and (AUnit.Kind <> TAtlasCompareUnitKind.RemovedUnit) then
  begin
    Result.NewText := AEditorText;
    mNewFound := AEditorText <> '';
    if not mNewFound and not ReadDisk(AUnit.FileName, Result.NewText, mNewFound) then
    begin
      Result.Outcome := TAtlasVcsOutcome.Failed;
    end;
  end;
  SetSides(Result, mOldFound, mNewFound);
  if (Result.Outcome <> TAtlasVcsOutcome.Ok) or (AKnown and (Result.Kind <> AUnit.Kind)) then
  begin
    Result.Kind := AUnit.Kind;
    Result.Progress := TAtlasCompareProgress.Unreadable;
  end;
end;

end.
