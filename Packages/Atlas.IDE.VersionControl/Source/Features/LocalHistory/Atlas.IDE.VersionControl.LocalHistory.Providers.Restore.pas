/// <summary>Ablauf einer Rücknahme auf einen Stand des lokalen Verlaufs (#4005), ohne VCL und ohne IDE.</summary>
/// <remarks>
/// Eine Rücknahme läuft in diesen Schritten:
/// 1. Im Hintergrund planen (IAtlasLocalHistoryPlan.Restore).
/// 2. Im Designer offene Formulare melden: Dort ändert Atlas keinen Text.
/// 3. Vorschau mit den Dateien, die bleiben, wie sie sind.
/// 4. Marke „vor Rücknahme“ setzen und ihr Ergebnis abwarten; scheitert sie, entscheidet der Benutzer.
///    Fehlt in ihr eine der Dateien (gesperrt, kein Text), bleibt alles, wie es ist (#4346).
/// 5. Prüfen, ob sich eine der Dateien seit dem Planen geändert hat; dann bleibt alles, wie es ist.
/// 6. Anwenden, ohne dass daraus eine Marke „vor Atlas-Umbau“ entsteht. Bricht das mittendrin ab, nennt das Ergebnis,
///    wie viele Dateien schon auf dem Stand sind und wie sie zurückgehen.
/// Dazwischen kann der Benutzer den Ordner wechseln oder das Modul entladen: Jeder Schritt prüft das vorher.
/// Rückfragen und Worte kommen vom Fenster (IAtlasLocalHistoryRestoreDisplay). Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Providers.Restore;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store;

type
  /// <summary>IAtlasLocalHistoryRestoreFlow über den Diensten der Shell; lebt, bis die letzte Antwort da ist.</summary>
  TAtlasLocalHistoryRestoreFlow = class(TInterfacedObject, IAtlasLocalHistoryRestoreFlow)
  private type
    /// <summary>Eine laufende Rücknahme.</summary>
    TRun = record
      /// <summary>Fenster, das sie begann.</summary>
      Display: IAtlasLocalHistoryRestoreDisplay;
      /// <summary>Ordner, in dem sie begann.</summary>
      Root: string;
      /// <summary>Der Stand, wie ihn Meldungen nennen.</summary>
      Stand: string;
      /// <summary>Die geplanten Änderungen.</summary>
      Restore: TAtlasLocalHistoryRestore;
      /// <summary>Die Marke „vor Rücknahme“ ist gesetzt.</summary>
      Marked: Boolean;
    end;
  private
    FServices: TAtlasLocalHistoryRestoreServices;
    /// <summary>Gilt die Rücknahme ARun noch?</summary>
    function Stays(const ARun: TRun): Boolean;
    /// <summary>Ergebnis AEnding zu ARun, noch ohne Einzelheiten.</summary>
    function OutcomeOf(const ARun: TRun; AEnding: TAtlasLocalHistoryRestoreEnd): TAtlasLocalHistoryRestoreOutcome;
    /// <summary>Beendet ARun mit AEnding, dem Grund AError und den Dateien AFiles.</summary>
    procedure Finish(const ARun: TRun; AEnding: TAtlasLocalHistoryRestoreEnd; const AError: string;
      const AFiles: TArray<string>);
    /// <summary>Der Plan ist da (AError: warum nicht): Vorschau, danach die Marke.</summary>
    procedure Planned(const ARun: TRun; const AError: string);
    /// <summary>Gibt es etwas anzuwenden? Sonst endet ARun hier.</summary>
    function Possible(const ARun: TRun): Boolean;
    /// <summary>Setzt die Marke „vor Rücknahme“ und wendet nach ihrem Ergebnis an.</summary>
    procedure MarkAndApply(const ARun: TRun);
    /// <summary>Die Marke ist versucht: wendet an oder endet, je nach ihrem Ergebnis AMark.</summary>
    procedure Marked(const ARun: TRun; const AMark: TAtlasLocalHistoryOutcome);
    /// <summary>Betroffene Dateien, die in AMissed stehen.</summary>
    function NotKept(const ARun: TRun; const AMissed: TArray<string>): TArray<string>;
    /// <summary>Dateien, die jetzt einen anderen Text haben als beim Planen.</summary>
    function Changed(const ARun: TRun): TArray<string>;
    /// <summary>Wendet an, wenn sich seit dem Planen nichts geändert hat, und meldet das Ergebnis.</summary>
    procedure Apply(const ARun: TRun);
    /// <summary>Reicht die Änderungen an den Editor; auch nach einer Ausnahme stehen Fehler und Zahl der geänderten
    /// Dateien im Ergebnis.</summary>
    function Applied(const ARun: TRun): TAtlasWorkspaceEditResult;
    /// <summary>Betroffene Dateien, die ACondition erfüllen.</summary>
    function FilesWhere(const ARun: TRun; const ACondition: TPredicate<TAtlasLocalHistoryBase>): TArray<string>;
    /// <summary>Wie sich die Rücknahme ARun zurücknehmen lässt, wenn sie ACount Dateien geändert hat.</summary>
    function UndoWay(const ARun: TRun; ACount: Integer): TAtlasLocalHistoryUndoWay;
  public
    /// <summary>Ablauf mit den Diensten AServices.</summary>
    constructor Create(const AServices: TAtlasLocalHistoryRestoreServices);
    /// <inheritdoc/>
    procedure Start(const ARequest: TAtlasLocalHistoryRestoreRequest; const ARoot, AStand: string;
      const ADisplay: IAtlasLocalHistoryRestoreDisplay);
  end;

implementation

uses
  Atlas.Text.Names,
  Atlas.Text.PathKeys,
  Atlas.IDE.VersionControl.LocalHistory.Contract;

{ TAtlasLocalHistoryRestoreFlow }

constructor TAtlasLocalHistoryRestoreFlow.Create(const AServices: TAtlasLocalHistoryRestoreServices);
begin
  inherited Create;
  FServices := AServices;
end;

function TAtlasLocalHistoryRestoreFlow.OutcomeOf(const ARun: TRun;
  AEnding: TAtlasLocalHistoryRestoreEnd): TAtlasLocalHistoryRestoreOutcome;
begin
  Result := Default(TAtlasLocalHistoryRestoreOutcome);
  Result.Ending := AEnding;
  Result.Stand := ARun.Stand;
  Result.Restore := ARun.Restore;
end;

procedure TAtlasLocalHistoryRestoreFlow.Finish(const ARun: TRun; AEnding: TAtlasLocalHistoryRestoreEnd;
  const AError: string; const AFiles: TArray<string>);
var
  mOutcome: TAtlasLocalHistoryRestoreOutcome;
begin
  mOutcome := OutcomeOf(ARun, AEnding);
  mOutcome.Error := AError;
  mOutcome.Files := AFiles;
  ARun.Display.Ended(mOutcome);
end;

procedure TAtlasLocalHistoryRestoreFlow.Start(const ARequest: TAtlasLocalHistoryRestoreRequest; const ARoot,
  AStand: string; const ADisplay: IAtlasLocalHistoryRestoreDisplay);
var
  mKeep: IInterface;
  mPlan: IAtlasLocalHistoryPlan;
  mRequest: TAtlasLocalHistoryRestoreRequest;
  mRun: TRun;
  mError: string;
begin
  mRequest := ARequest;
  mRun := Default(TRun);
  mRun.Display := ADisplay;
  mRun.Root := ARoot;
  mRun.Stand := AStand;
  mPlan := FServices.Plan;
  mKeep := Self;
  mError := '';
  if not FServices.Access.Run(
    procedure(AHistory: IAtlasLocalHistory)
    begin
      try
        mRun.Restore := mPlan.Restore(AHistory, mRequest);
      except
        on E: Exception do
        begin
          mError := E.Message;
        end;
      end;
    end,
    procedure
    begin
      if (mKeep <> nil) and mRun.Display.IsOpen then
      begin
        Planned(mRun, mError);
      end;
    end) then
  begin
    Finish(mRun, TAtlasLocalHistoryRestoreEnd.NotStarted, '', nil);
  end;
end;

function TAtlasLocalHistoryRestoreFlow.Stays(const ARun: TRun): Boolean;
begin
  Result := ARun.Display.IsOpen and (FServices.Access.Availability = TAtlasLocalHistoryAvailability.Ready) and
    (FServices.Access.Root = ARun.Root);
end;

function TAtlasLocalHistoryRestoreFlow.FilesWhere(const ARun: TRun;
  const ACondition: TPredicate<TAtlasLocalHistoryBase>): TArray<string>;
var
  mBase: TAtlasLocalHistoryBase;
begin
  Result := nil;
  for mBase in ARun.Restore.Bases do
  begin
    if ACondition(mBase) then
    begin
      Result := Result + [TTextNames.RelativeTo(ARun.Root, mBase.FileName)];
    end;
  end;
end;

function TAtlasLocalHistoryRestoreFlow.Possible(const ARun: TRun): Boolean;
var
  mForms: TArray<string>;
begin
  Result := False;
  mForms := FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := FServices.InDesigner(ABase.FileName);
    end);
  if ARun.Restore.Entry.Id = 0 then
  begin
    Finish(ARun, TAtlasLocalHistoryRestoreEnd.EntryGone, '', nil);
  end
  else if ARun.Restore.Bases = nil then
  begin
    Finish(ARun, TAtlasLocalHistoryRestoreEnd.NothingToDo, '', nil);
  end
  else if mForms <> nil then
  begin
    Finish(ARun, TAtlasLocalHistoryRestoreEnd.FormsOpen, '', mForms);
  end
  else
  begin
    Result := True;
  end;
end;

procedure TAtlasLocalHistoryRestoreFlow.Planned(const ARun: TRun; const AError: string);
var
  mConfirmed: Boolean;
begin
  if AError <> '' then
  begin
    Finish(ARun, TAtlasLocalHistoryRestoreEnd.PlanFailed, AError, nil);
    Exit;
  end;
  if not Possible(ARun) then
  begin
    Exit;
  end;
  mConfirmed := ARun.Display.Confirm(ARun.Restore, ARun.Stand);
  // Nach einem Wechsel des Ordners hat das Fenster schon neu begonnen.
  if Stays(ARun) then
  begin
    if mConfirmed then
    begin
      MarkAndApply(ARun);
    end
    else
    begin
      Finish(ARun, TAtlasLocalHistoryRestoreEnd.Cancelled, '', nil);
    end;
  end;
end;

procedure TAtlasLocalHistoryRestoreFlow.MarkAndApply(const ARun: TRun);
var
  mKeep: IInterface;
  mRun: TRun;
  mMark: TAtlasLocalHistoryMark;
begin
  mKeep := Self;
  mRun := ARun;
  mMark := Default(TAtlasLocalHistoryMark);
  mMark.Kind := TAtlasLocalHistoryKind.BeforeRestore;
  mMark.Text := ARun.Display.MarkText(ARun.Restore.Entry.TimeUtc);
  if not FServices.Access.SetMark(mMark,
    procedure(AOutcome: TAtlasLocalHistoryOutcome)
    begin
      if (mKeep <> nil) and mRun.Display.IsOpen then
      begin
        Marked(mRun, AOutcome);
      end;
    end) then
  begin
    Finish(mRun, TAtlasLocalHistoryRestoreEnd.NotStarted, '', nil);
  end;
end;

procedure TAtlasLocalHistoryRestoreFlow.Marked(const ARun: TRun; const AMark: TAtlasLocalHistoryOutcome);
var
  mRun: TRun;
  mGoOn: Boolean;
  mNotKept: TArray<string>;
begin
  mRun := ARun;
  mRun.Marked := AMark.Error = '';
  mNotKept := NotKept(mRun, AMark.Missed);
  mGoOn := mRun.Marked or mRun.Display.GoOnWithoutMark(AMark.Error);
  if not Stays(mRun) then
  begin
    Exit;
  end;
  if not mGoOn then
  begin
    Finish(mRun, TAtlasLocalHistoryRestoreEnd.MarkFailed, AMark.Error, nil);
  end
  else if mRun.Marked and (mNotKept <> nil) then
  begin
    Finish(mRun, TAtlasLocalHistoryRestoreEnd.NotKept, '', mNotKept);
  end
  else
  begin
    Apply(mRun);
  end;
end;

function TAtlasLocalHistoryRestoreFlow.NotKept(const ARun: TRun; const AMissed: TArray<string>): TArray<string>;
begin
  Result := FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    var
      mName: string;
    begin
      Result := False;
      for mName in AMissed do
      begin
        Result := Result or TPathKeys.Same(mName, ABase.FileName);
      end;
    end);
end;

function TAtlasLocalHistoryRestoreFlow.Changed(const ARun: TRun): TArray<string>;
begin
  Result := FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := FServices.CurrentText(ABase.FileName) <> ABase.Text;
    end);
end;

function TAtlasLocalHistoryRestoreFlow.Applied(const ARun: TRun): TAtlasWorkspaceEditResult;
var
  mRun: TRun;
  mPolicy: TAtlasUnopenedPolicy;
  mResult: TAtlasWorkspaceEditResult;
begin
  mRun := ARun;
  mPolicy := FServices.Plan.Policy(ARun.Restore, FServices.Unopened(), FServices.Journal());
  mResult := Default(TAtlasWorkspaceEditResult);
  FServices.Access.WithoutEditMark(
    procedure
    begin
      try
        mResult := FServices.Apply(mRun.Restore.Edit, mPolicy, mRun.Display.ActionText(mRun.Stand));
      except
        on E: Exception do
        begin
          // Ohne Ergebnis blieben die Befehle gesperrt; wie weit es kam, zeigen die Texte.
          mResult.Error := E.Message;
          mResult.Files := Length(Changed(mRun));
        end;
      end;
    end);
  Result := mResult;
end;

procedure TAtlasLocalHistoryRestoreFlow.Apply(const ARun: TRun);
var
  mChanged: TArray<string>;
  mResult: TAtlasWorkspaceEditResult;
  mOutcome: TAtlasLocalHistoryRestoreOutcome;
begin
  mChanged := Changed(ARun);
  if mChanged <> nil then
  begin
    Finish(ARun, TAtlasLocalHistoryRestoreEnd.ChangedMeanwhile, '', mChanged);
    Exit;
  end;
  mResult := Applied(ARun);
  mOutcome := OutcomeOf(ARun, TAtlasLocalHistoryRestoreEnd.Restored);
  mOutcome.Files := FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := True;
    end);
  mOutcome.Count := Length(mOutcome.Files);
  if mResult.Error <> '' then
  begin
    mOutcome.Ending := TAtlasLocalHistoryRestoreEnd.ApplyFailed;
    mOutcome.Count := mResult.Files;
    mOutcome.Error := mResult.Error;
  end;
  if mOutcome.Count > 0 then
  begin
    mOutcome.Undo := UndoWay(ARun, mOutcome.Count);
  end;
  ARun.Display.Ended(mOutcome);
end;

function TAtlasLocalHistoryRestoreFlow.UndoWay(const ARun: TRun; ACount: Integer): TAtlasLocalHistoryUndoWay;
var
  mInEditor: Boolean;
begin
  Result := TAtlasLocalHistoryUndoWay.None;
  mInEditor := (ARun.Restore.Edit.Operations = nil) and (FilesWhere(ARun,
    function(ABase: TAtlasLocalHistoryBase): Boolean
    begin
      Result := not FServices.InEditor(ABase.FileName);
    end) = nil);
  if FServices.Journal() and ((ACount > 1) or (ARun.Restore.Edit.Operations <> nil)) then
  begin
    // Eine einzelne Änderung nimmt das Protokoll nicht auf.
    Result := TAtlasLocalHistoryUndoWay.Journal;
  end
  else if mInEditor then
  begin
    Result := TAtlasLocalHistoryUndoWay.Editor;
  end
  else if ARun.Marked and (ARun.Restore.Edit.Operations = nil) then
  begin
    // Eine wieder angelegte Datei löscht auch die Marke nicht.
    Result := TAtlasLocalHistoryUndoWay.History;
  end;
end;

end.
