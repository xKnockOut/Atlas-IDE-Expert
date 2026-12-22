/// <summary>Ereignisse der IDE für den lokalen Verlauf: Speichern, Tests, Umbauten und Builds.</summary>
/// <remarks>
/// #4005: Erfüllt die Verträge von Base und reicht die Ereignisse an den Aufzeichner weiter. Alles läuft im Hauptthread
/// und reicht nur Namen und Texte ein; ob eine Änderung ein Umbau ist, entscheidet der Hintergrund, denn dafür vergleicht
/// er Texte. Projekte eines Compilerlaufs meldet die IDE einzeln: Die Marke entsteht, wenn sie das Ende der Gruppe nennt,
/// sonst beim nächsten Takt, in dem der Compiler ruht.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Adapters.Events;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Undo.Contract,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.Tests,
  Atlas.IDE.VersionControl.LocalHistory.Marks,
  Atlas.IDE.VersionControl.LocalHistory.Recorder;

type
  /// <summary>Hört auf die IDE und meldet dem Aufzeichner, was geschah.</summary>
  TAtlasLocalHistoryEvents = class(TInterfacedObject, IAtlasFollowsSaves, IAtlasTestsListener,
    IAtlasCodeEditsListener)
  private
    FRecorder: IAtlasLocalHistoryRecorder;
    FRenamePrefix: string;
    FUtcNow: TFunc<TDateTime>;
    FBuilds: TAtlasLocalHistoryBuilds;
    /// <summary>Setzt die Marke zum beendeten Compilerlauf; ABusy: Der Compiler läuft noch.</summary>
    procedure MarkBuild(ABusy: Boolean);
  public
    /// <summary>ARenamePrefix: Anfang der Aktionsnamen beim Umbenennen. AUtcNow: Uhrzeit.</summary>
    constructor Create(const ARecorder: IAtlasLocalHistoryRecorder; const ARenamePrefix: string;
      const AUtcNow: TFunc<TDateTime>);
    { IAtlasFollowsSaves }
    procedure FileSaved(const AFileName: string);
    { IAtlasTestsListener }
    procedure TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
    { IAtlasCodeEditsListener }
    procedure BeforeCodeEdits(const AAction: string; const AFiles: TArray<TAtlasFileChange>);
    /// <summary>Der Compiler ist mit AProject fertig; was nicht der Benutzer anstieß, zählt nicht.</summary>
    procedure ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
    /// <summary>Takt: setzt die Marke zu einem Lauf, dessen Ende niemand gemeldet hat. ABusy: Der Compiler läuft noch.
    /// </summary>
    procedure Tick(ABusy: Boolean);
  end;

implementation

uses
  Atlas.Plugin.LocalHistory.Contract;

{ TAtlasLocalHistoryEvents }

constructor TAtlasLocalHistoryEvents.Create(const ARecorder: IAtlasLocalHistoryRecorder; const ARenamePrefix: string;
  const AUtcNow: TFunc<TDateTime>);
begin
  inherited Create;
  FRecorder := ARecorder;
  FRenamePrefix := ARenamePrefix;
  FUtcNow := AUtcNow;
  FBuilds := TAtlasLocalHistoryBuilds.New;
end;

procedure TAtlasLocalHistoryEvents.FileSaved(const AFileName: string);
begin
  FRecorder.Saved(AFileName);
end;

procedure TAtlasLocalHistoryEvents.TestsFinished(const ATestProject: string; APassed, AFailed: Integer);
var
  mMark: TAtlasLocalHistoryMark;
begin
  if TAtlasLocalHistoryMarks.TryTests(APassed, AFailed, mMark) then
  begin
    FRecorder.Mark(mMark, nil);
  end;
end;

procedure TAtlasLocalHistoryEvents.BeforeCodeEdits(const AAction: string; const AFiles: TArray<TAtlasFileChange>);
var
  mAction, mPrefix: string;
  mFiles: TArray<TAtlasFileChange>;
begin
  if (AFiles = nil) or not FRecorder.EditsAreMarked then
  begin
    Exit;
  end;
  mAction := AAction;
  mPrefix := FRenamePrefix;
  mFiles := AFiles;
  FRecorder.Mark(TAtlasLocalHistoryMarks.BeforeEdit(AAction, AFiles),
    function: Boolean
    begin
      Result := TAtlasLocalHistoryMarks.IsRebuild(mAction, mPrefix, mFiles);
    end);
end;

procedure TAtlasLocalHistoryEvents.MarkBuild(ABusy: Boolean);
var
  mMark: TAtlasLocalHistoryMark;
begin
  if FBuilds.TryTake(ABusy, mMark) then
  begin
    FRecorder.Mark(mMark, nil);
  end;
end;

procedure TAtlasLocalHistoryEvents.ProjectFinished(const AProject: TAtlasCompileProject; ASucceeded: Boolean);
begin
  if TAtlasLocalHistoryBuilds.IsOfUser(AProject) then
  begin
    FBuilds.Add(AProject, ASucceeded, FUtcNow());
    MarkBuild(True);
  end;
end;

procedure TAtlasLocalHistoryEvents.Tick(ABusy: Boolean);
begin
  MarkBuild(ABusy);
end;

end.
