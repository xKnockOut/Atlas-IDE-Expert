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
    procedure ReadCommit(const AQuery: TAtlasCompareQuery; const AComparison: IAtlasVcsComparison;
      var AReading: TAtlasCompareReading);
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
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.Generics.Collections,
  System.Generics.Defaults,
  Atlas.Plugin.Editor.SourceFiles,
  Atlas.Plugin.Files.TextFile,
  Atlas.VersionControl.Repository.Contract.ChangedFiles;

/// <summary>AFileName von der Platte; False, wenn die Datei fehlt oder sich nicht lesen lässt.</summary>
function ReadDisk(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  Result := False;
  try
    if TFile.Exists(AFileName) then
    begin
      AText := TAtlasTextFile.Decode(TFile.ReadAllBytes(AFileName)).Text;
      Result := True;
    end;
  except
    on EInOutError do
      Result := False;
    on EStreamError do
      Result := False;
  end;
end;

/// <summary>AFileName im Stand AStand; AFound sagt, ob es die Datei dort gibt.</summary>
function ReadStand(const AComparison: IAtlasVcsComparison; const AFileName: string;
  const AStand: TAtlasVcsBaseStand; out AText: string; out AFound: Boolean): TAtlasVcsOutcome;
var
  mContent: TBytes;
begin
  AText := '';
  Result := AComparison.ContentAt(AFileName, AStand, mContent);
  AFound := Result = TAtlasVcsOutcome.Ok;
  if AFound then
  begin
    AText := TAtlasTextFile.Decode(mContent).Text;
  end
  else if Result = TAtlasVcsOutcome.Failed then
  begin
    // Der Stand selbst ist aufgelöst: Dann fehlt dort nur die Datei.
    Result := TAtlasVcsOutcome.Ok;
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

/// <summary>Revision vor ARevision: erster Vorgänger unter Git, die Nummer davor unter SVN.</summary>
function Previous(AKind: TAtlasVcsKind; const ARevision: string): string;
var
  mNumber: Integer;
begin
  Result := ARevision + '^1';
  if AKind = TAtlasVcsKind.Svn then
  begin
    Result := '';
    if TryStrToInt(ARevision.TrimLeft(['r']), mNumber) then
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
      ReadCommit(AQuery, mComparison, Result);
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
    AReading.Units := TArray<TAtlasCompareUnit>.Create(ReadUnit(AReading, mUnit, AQuery.NewText));
  end;
end;

procedure TAtlasUnitCompareStands.ReadCommit(const AQuery: TAtlasCompareQuery;
  const AComparison: IAtlasVcsComparison; var AReading: TAtlasCompareReading);
var
  mNew: TAtlasVcsBaseStand;
  mUnit: TAtlasCompareUnit;
  mOldFound, mNewFound: Boolean;
begin
  AReading.Outcome := AComparison.ResolveBase(TAtlasVcsBase.Make(TAtlasVcsBaseKind.Revision, AQuery.Revision), '',
    mNew);
  if AReading.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Exit;
  end;
  mUnit := Default(TAtlasCompareUnit);
  mUnit.FileName := AQuery.FileName;
  AReading.Outcome := ReadStand(AComparison, AQuery.FileName, mNew, mUnit.NewText, mNewFound);
  mOldFound := False;
  // Der erste Commit hat keinen Vorgänger: Dann ist die Unit dort neu.
  if (AReading.Outcome = TAtlasVcsOutcome.Ok) and (AComparison.ResolveBase(TAtlasVcsBase.Make(
    TAtlasVcsBaseKind.Revision, Previous(AReading.Kind, AQuery.Revision)), '', AReading.Stand) =
    TAtlasVcsOutcome.Ok) then
  begin
    AReading.OldRevision := ShortOf(AReading.Kind, AReading.Stand.Revision);
    AReading.Outcome := ReadStand(AComparison, AQuery.FileName, AReading.Stand, mUnit.OldText, mOldFound);
  end;
  if AReading.Outcome = TAtlasVcsOutcome.Ok then
  begin
    SetSides(mUnit, mOldFound, mNewFound);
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
var
  mVcs: IAtlasVersionControl;
  mComparison: IAtlasVcsComparison;
  mOldName: string;
  mOldFound, mNewFound: Boolean;
begin
  Result := AUnit;
  mOldFound := False;
  if AUnit.Kind <> TAtlasCompareUnitKind.NewUnit then
  begin
    mOldName := AUnit.OldFileName;
    if mOldName = '' then
    begin
      mOldName := AUnit.FileName;
    end;
    if not Comparison(AUnit.FileName, mVcs, mComparison) or (ReadStand(mComparison, mOldName, AReading.Stand,
      Result.OldText, mOldFound) <> TAtlasVcsOutcome.Ok) then
    begin
      Result.Progress := TAtlasCompareProgress.Unreadable;
      Exit;
    end;
  end;
  mNewFound := False;
  if AUnit.Kind <> TAtlasCompareUnitKind.RemovedUnit then
  begin
    Result.NewText := AEditorText;
    mNewFound := (AEditorText <> '') or ReadDisk(AUnit.FileName, Result.NewText);
  end;
  SetSides(Result, mOldFound, mNewFound);
end;

end.
