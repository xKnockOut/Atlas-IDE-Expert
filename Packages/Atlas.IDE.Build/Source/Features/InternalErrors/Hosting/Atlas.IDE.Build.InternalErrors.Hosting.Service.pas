/// <summary>Hilfe bei internen Compilerfehlern in der IDE: Dialog mit den Schritten, Ausführen und Merken des Schritts,
/// der geholfen hat.</summary>
/// <remarks>
/// Hilfe bei internen Compilerfehlern (#566) in der IDE:
/// - Evaluate (über den Hörer auf beendete Compilerläufe): Meldet der Compiler eines Builds des Benutzers einen
///   internen Fehler (F2084, „Internal error“, „Out of memory“), öffnet Atlas den Dialog mit den Schritten, die meist
///   helfen. Endet ein Lauf nach einem gewählten Schritt ohne Fehler, merkt sich Atlas den Schritt je Projekt und
///   bietet ihn beim nächsten Mal zuerst an (Atlas.IDE.Build.InternalErrors.Hosting.FixMemory); besteht der Fehler
///   weiter, gilt der Schritt als gescheitert. Die Hintergrundprüfung und Builds von Assistenten lösen den Dialog nie
///   aus.
/// - Schritte: DCUs der Unit und ihrer abhängigen Units löschen (genau diese) und neu bauen; Projekt bereinigen und
///   vollständig neu bauen; IDE neu starten (das Projekt bleibt offen, Ungespeichertes wird vorher gespeichert).
/// - Execute (Befehl der Palette): der Dialog zum letzten internen Fehler dieser Sitzung.
/// - Die Dienste reicht die Shell als TAtlasInternalErrorServices herein und gibt den Dienst beim Abmelden frei.
///   Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.InternalErrors.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract,
  Atlas.Plugin.Dialogs.Flow,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.IDE.Build.InternalErrors.Hosting.FixMemory,
  Atlas.IDE.Build.InternalErrors.Contract;

type
  /// <summary>Hilfe bei internen Compilerfehlern: Befehl und Ende eines Compilerlaufs.</summary>
  IAtlasInternalErrorService = interface(IAtlasDialogCommand)
    ['{67E2B0F4-15CD-4A98-8B3E-2F9C46D7A013}']
    /// <summary>Ein Compilerlauf ist beendet (Ergebnis des Compilers in ASucceeded).</summary>
    procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <summary>Gibt es in dieser Sitzung einen internen Compilerfehler, zu dem der Dialog etwas zeigt?</summary>
    function HasError: Boolean;
  end;

  /// <summary>Umsetzung mit den Diensten der Shell; gilt von Create bis Close.</summary>
  TAtlasInternalErrorService = class(TAtlasDialogFlow, IAtlasInternalErrorService)
  private
    FServices: TAtlasInternalErrorServices;
    FMemory: TAtlasInternalFixMemory;
    FHasError: Boolean;
    FError: TAtlasInternalError;
    FProject: TAtlasCompileProject;
    /// <summary>Gedächtnis der Schritte je Projekt, beim ersten Zugriff geladen.</summary>
    function Memory: TAtlasInternalFixMemory;
    /// <summary>Speichert das Gedächtnis über den Dienst.</summary>
    procedure SaveMemory;
    /// <summary>Gibt AText als Meldung aus, wenn er nicht leer ist.</summary>
    procedure Say(const AText: string);
    /// <summary>Name des Schritts AStep für die Meldungen.</summary>
    function StepName(AStep: TAtlasFixStep): string;
    /// <summary>Merkt AStep als gewählten Schritt des Projekts und speichert.</summary>
    procedure Choose(AStep: TAtlasFixStep);
    /// <summary>Merkt den Schritt des Projekts als gescheitert, speichert und meldet AReason.</summary>
    procedure Fail(const AReason: string);
    /// <summary>Zeigt den Dialog mit den Schritten und führt den gewählten aus oder bereitet den Bericht vor.</summary>
    procedure OpenDialog;
    function Choice(const ASteps: TArray<TAtlasFixStep>; AHasLast: Boolean; ALast: TAtlasFixStep):
      TAtlasInternalChoice;
    /// <summary>Führt den Schritt AStep aus.</summary>
    procedure Run(AStep: TAtlasFixStep);
    /// <summary>Bestimmt die abhängigen Units über den Server und löscht danach die .dcu-Dateien.</summary>
    procedure RunDelete;
    /// <summary>Löscht die .dcu-Dateien der Unit und ihrer Abhängigen ADependents und baut neu; ohne Server (AKnown
    /// False) nur die der Unit.</summary>
    procedure DeleteDcus(const ADependents: TArray<string>; AKnown: Boolean);
    /// <summary>Merkt AStep und baut das Projekt neu, mit AClean vorher bereinigt; meldet, wenn der Build nicht
    /// startet.</summary>
    procedure Rebuild(AClean: Boolean; AStep: TAtlasFixStep);
    /// <summary>Merkt den Neustart als Schritt und startet die IDE neu; abgebrochen gilt er als gescheitert.</summary>
    procedure RunRestart;
    /// <summary>Legt den Fehlerbericht in einem Ordner an und meldet ihn.</summary>
    procedure MakeReport;
    function Counts(const AProject: TAtlasCompileProject): Boolean;
  protected
    /// <inheritdoc/>
    procedure Forget; override;
  public
    /// <summary>Dienst mit den Diensten AServices der Shell.</summary>
    constructor Create(const AServices: TAtlasInternalErrorServices);
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean);
    /// <summary>Dialog zum letzten internen Fehler zeigen (Befehl); ohne Fehler eine Meldung.</summary>
    procedure Execute;
    /// <inheritdoc/>
    function HasError: Boolean;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.InternalError,
  Atlas.IDE.Build.InternalErrors.Hosting.Dialog,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

{ TAtlasInternalErrorService }

constructor TAtlasInternalErrorService.Create(const AServices: TAtlasInternalErrorServices);
begin
  inherited Create;
  FServices := AServices;
end;

procedure TAtlasInternalErrorService.Forget;
begin
  FServices := Default(TAtlasInternalErrorServices);
  FHasError := False;
  // Der zuletzt gemerkte Fehler und sein Projekt halten Zeichenketten fest.
  FError := Default(TAtlasInternalError);
  FProject := Default(TAtlasCompileProject);
end;

destructor TAtlasInternalErrorService.Destroy;
begin
  FMemory.Free;
  inherited;
end;

function TAtlasInternalErrorService.HasError: Boolean;
begin
  Result := FHasError;
end;

function TAtlasInternalErrorService.Memory: TAtlasInternalFixMemory;
begin
  if FMemory = nil then
  begin
    FMemory := TAtlasInternalFixMemory.Create;
    if FServices.Files <> nil then
    begin
      FMemory.Load(FServices.Files.LoadMemory);
    end;
  end;
  Result := FMemory;
end;

procedure TAtlasInternalErrorService.SaveMemory;
begin
  if FServices.Files <> nil then
  begin
    FServices.Files.SaveMemory(Memory.Text);
  end;
end;

procedure TAtlasInternalErrorService.Say(const AText: string);
begin
  if Assigned(FServices.Message) and (AText <> '') then
  begin
    FServices.Message(AText);
  end;
end;

function TAtlasInternalErrorService.StepName(AStep: TAtlasFixStep): string;
begin
  Result := '';
  case AStep of
    TAtlasFixStep.DeleteDcus:
      Result := TAtlasInternalStrings.Text(TAtlasInternalTextId.NameDelete);
    TAtlasFixStep.CleanBuild:
      Result := TAtlasInternalStrings.Text(TAtlasInternalTextId.NameClean);
    TAtlasFixStep.RestartIde:
      Result := TAtlasInternalStrings.Text(TAtlasInternalTextId.NameRestart);
  end;
end;

/// <summary>Zählt der Lauf: ein Build, Make oder eine Prüfung des Benutzers oder ein Neubau von Atlas selbst; nicht
/// die Hintergrundprüfung, nicht Bereinigen oder Binden, nicht Builds von Assistenten.</summary>
function TAtlasInternalErrorService.Counts(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.Kind <> TAtlasCompileKind.Clean) and
    (AProject.Kind <> TAtlasCompileKind.Link) and
    ((AProject.RequestedBy = '') or (AProject.RequestedBy = cAtlasInternalFixRequestedBy));
end;

procedure TAtlasInternalErrorService.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mError: TAtlasInternalError;
  mStep: TAtlasFixStep;
  mOwn: Boolean;
begin
  if not Ready or not Assigned(FServices.Enabled) or not FServices.Enabled() or
    not Counts(AProject) then
  begin
    Exit;
  end;
  mOwn := AProject.RequestedBy = cAtlasInternalFixRequestedBy;
  if TAtlasInternalErrors.Find(AMessages, mError) then
  begin
    FError := mError;
    FProject := AProject;
    FHasError := True;
    if Memory.Pending(AProject.FileName, mStep) then
    begin
      Memory.Failed(AProject.FileName);
      SaveMemory;
    end;
    if mOwn then
    begin
      // Nach einem Schritt von Atlas gleich wieder der Dialog? Besser eine Meldung; der Befehl öffnet ihn.
      Say(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgStillBroken));
    end
    else
    begin
      OpenDialog;
    end;
    Exit;
  end;
  if not ASucceeded then
  begin
    Exit;
  end;
  if Memory.Helped(AProject.FileName, mStep) then
  begin
    SaveMemory;
    Say(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgHelped, [StepName(mStep)]));
  end;
  if TPathKeys.Same(FProject.FileName, AProject.FileName) then
  begin
    FHasError := False;
  end;
end;

procedure TAtlasInternalErrorService.OpenDialog;
var
  mKeep: IInterface;
  mSteps: TArray<TAtlasFixStep>;
  mLast: TAtlasFixStep;
  mHasLast: Boolean;
  mChoice: TAtlasInternalChoice;
begin
  if not Ready or not FHasError then
  begin
    Exit;
  end;
  // Meldet sich das Modul ab, solange der Dialog offen ist, lebt das Objekt bis zum Ende dieser Methode.
  mKeep := Self;
  mHasLast := Memory.Last(FProject.FileName, mLast);
  mSteps := TAtlasInternalErrors.Steps(mHasLast, mLast);
  Busy := True;
  try
    mChoice := Choice(mSteps, mHasLast, mLast);
  finally
    Busy := False;
  end;
  // Erst nach dem Schließen: Der Dialog soll weg sein, wenn ein Build startet oder die IDE sich schließt.
  if Closed then
  begin
    Exit;
  end;
  if mChoice.HasStep then
  begin
    Run(mChoice.Step);
  end
  else if mChoice.Report then
  begin
    MakeReport;
  end;
end;

/// <summary>Die Wahl des Benutzers: im eingebauten modalen Dialog oder über den Ersatz der Dienste.</summary>
function TAtlasInternalErrorService.Choice(const ASteps: TArray<TAtlasFixStep>; AHasLast: Boolean;
  ALast: TAtlasFixStep): TAtlasInternalChoice;
var
  mDialog: TAtlasInternalDialog;
begin
  Result := Default(TAtlasInternalChoice);
  if Assigned(FServices.Choose) then
  begin
    Result := FServices.Choose(FError, ASteps);
    Exit;
  end;
  mDialog := TAtlasInternalDialog.CreateDialog(nil, FError, ASteps, AHasLast, ALast);
  try
    mDialog.ShowModal;
    Result.HasStep := mDialog.HasChoice;
    if Result.HasStep then
    begin
      Result.Step := mDialog.Chosen;
    end;
    Result.Report := mDialog.ReportWanted;
  finally
    mDialog.Free;
  end;
end;

procedure TAtlasInternalErrorService.Execute;
begin
  if not Ready then
  begin
    Exit;
  end;
  if not FHasError then
  begin
    Say(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgNoError));
    Exit;
  end;
  OpenDialog;
end;

procedure TAtlasInternalErrorService.Choose(AStep: TAtlasFixStep);
begin
  Memory.Choose(FProject.FileName, AStep);
  SaveMemory;
end;

procedure TAtlasInternalErrorService.Fail(const AReason: string);
begin
  Memory.Failed(FProject.FileName);
  SaveMemory;
  if AReason <> '' then
  begin
    Say(AReason);
  end;
end;

procedure TAtlasInternalErrorService.Run(AStep: TAtlasFixStep);
begin
  case AStep of
    TAtlasFixStep.DeleteDcus:
      RunDelete;
    TAtlasFixStep.CleanBuild:
      Rebuild(True, AStep);
    TAtlasFixStep.RestartIde:
      RunRestart;
  end;
end;

procedure TAtlasInternalErrorService.RunDelete;
var
  mSelf: IAtlasDialogFlow;
begin
  if (FError.FileName = '') or not Assigned(FServices.Dependents) then
  begin
    DeleteDcus(nil, False);
    Exit;
  end;
  // Die abhängigen Units kennt der Server; ohne ihn bleibt nur die Unit selbst.
  mSelf := Self;
  if not FServices.Dependents(FError.FileName,
    procedure(AKnown: Boolean; const ANames: TArray<string>)
    begin
      if not mSelf.Closed then
      begin
        DeleteDcus(ANames, AKnown);
      end;
    end) then
  begin
    DeleteDcus(nil, False);
  end;
end;

procedure TAtlasInternalErrorService.DeleteDcus(const ADependents: TArray<string>; AKnown: Boolean);
var
  mUnits, mFiles: TArray<string>;
  mFile: string;
  mNames: TArray<string>;
  mDeleted: Integer;
begin
  if not Assigned(FServices.ListDcus) or not Assigned(FServices.DeleteFile) then
  begin
    Exit;
  end;
  if not AKnown then
  begin
    Say(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgNoServer));
  end;
  mUnits := TAtlasInternalErrors.UnitNames(FError.UnitName, ADependents);
  mFiles := TAtlasInternalErrors.DcuFiles(mUnits, FServices.ListDcus(FProject, FError.FileName));
  mDeleted := 0;
  mNames := nil;
  for mFile in mFiles do
  begin
    if FServices.DeleteFile(mFile) then
    begin
      Inc(mDeleted);
      mNames := mNames + [TAtlasInternalErrors.UnitOf(mFile)];
    end;
  end;
  if mDeleted = 0 then
  begin
    Say(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgNoDcu));
    Exit;
  end;
  Say(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgDeleted, [mDeleted, string.Join(', ', mNames)]));
  Rebuild(False, TAtlasFixStep.DeleteDcus);
end;

procedure TAtlasInternalErrorService.Rebuild(AClean: Boolean; AStep: TAtlasFixStep);
var
  mReason: string;
begin
  if not Assigned(FServices.Rebuild) then
  begin
    Exit;
  end;
  // Erst merken, dann bauen: Das Ende des Laufs entscheidet, ob der Schritt geholfen hat.
  Choose(AStep);
  mReason := '';
  if not FServices.Rebuild(FProject, AClean, mReason) then
  begin
    Fail(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgRebuildNotStarted, [mReason]));
  end;
end;

procedure TAtlasInternalErrorService.RunRestart;
begin
  if not Assigned(FServices.Restart) then
  begin
    Exit;
  end;
  // Der Neustart beendet diesen Prozess: erst festhalten, dass der Schritt gewählt ist.
  Choose(TAtlasFixStep.RestartIde);
  if not FServices.Restart(FProject.FileName) then
  begin
    Fail(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgRestartCancelled));
  end;
end;

procedure TAtlasInternalErrorService.MakeReport;
var
  mCompiler, mFolder: string;
begin
  if FServices.Files = nil then
  begin
    Exit;
  end;
  mCompiler := '';
  if Assigned(FServices.CompilerVersion) then
  begin
    mCompiler := FServices.CompilerVersion();
  end;
  mFolder := FServices.Files.MakeReport(
    TAtlasInternalErrors.ReportFolder(FError.UnitName, Now),
    TAtlasInternalErrors.Report(FError, mCompiler, FProject.FileName, FProject.Configuration, FProject.Platform),
    FProject.FileName);
  if mFolder = '' then
  begin
    Say(TAtlasInternalStrings.Text(TAtlasInternalTextId.MsgReportFailed));
  end
  else
  begin
    Say(TAtlasInternalStrings.Fmt(TAtlasInternalTextId.MsgReportDone, [mFolder]));
  end;
end;

end.
