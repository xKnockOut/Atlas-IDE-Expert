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
/// - Die Dienste reicht die Shell als TAtlasInternalErrorServices herein und nimmt sie beim Abmelden zurück (Regel 3).
///   Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.InternalErrors.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Build.Contract,
  Atlas.Plugin.Build.Contract.InternalError,
  Atlas.IDE.Build.InternalErrors.Hosting.FixMemory,
  Atlas.IDE.Build.InternalErrors.Contract;

type
  TAtlasIdeInternalErrors = class
  private class var
    FServices: TAtlasInternalErrorServices;
    FInstalled: Boolean;
    FBusy: Boolean;
    FMemory: TAtlasInternalFixMemory;
    FHasError: Boolean;
    FError: TAtlasInternalError;
    FProject: TAtlasCompileProject;
    /// <summary>Gedächtnis der Schritte je Projekt, beim ersten Zugriff geladen.</summary>
    class function Memory: TAtlasInternalFixMemory; static;
    /// <summary>Speichert das Gedächtnis über den Dienst.</summary>
    class procedure SaveMemory; static;
    /// <summary>Gibt AText als Meldung aus, wenn er nicht leer ist.</summary>
    class procedure Say(const AText: string); static;
    /// <summary>Name des Schritts AStep für die Meldungen.</summary>
    class function StepName(AStep: TAtlasFixStep): string; static;
    /// <summary>Merkt AStep als gewählten Schritt des Projekts und speichert.</summary>
    class procedure Choose(AStep: TAtlasFixStep); static;
    /// <summary>Merkt den Schritt des Projekts als gescheitert, speichert und meldet AReason.</summary>
    class procedure Fail(const AReason: string); static;
    /// <summary>Zeigt den Dialog mit den Schritten und führt den gewählten aus oder bereitet den Bericht vor.</summary>
    class procedure OpenDialog; static;
    class function Choice(const ASteps: TArray<TAtlasFixStep>; AHasLast: Boolean; ALast: TAtlasFixStep):
      TAtlasInternalChoice; static;
    /// <summary>Führt den Schritt AStep aus.</summary>
    class procedure Run(AStep: TAtlasFixStep); static;
    /// <summary>Bestimmt die abhängigen Units über den Server und löscht danach die .dcu-Dateien.</summary>
    class procedure RunDelete; static;
    /// <summary>Löscht die .dcu-Dateien der Unit und ihrer Abhängigen ADependents und baut neu; ohne Server (AKnown
    /// False) nur die der Unit.</summary>
    class procedure DeleteDcus(const ADependents: TArray<string>; AKnown: Boolean); static;
    /// <summary>Merkt AStep und baut das Projekt neu, mit AClean vorher bereinigt; meldet, wenn der Build nicht
    /// startet.</summary>
    class procedure Rebuild(AClean: Boolean; AStep: TAtlasFixStep); static;
    /// <summary>Merkt den Neustart als Schritt und startet die IDE neu; abgebrochen gilt er als gescheitert.</summary>
    class procedure RunRestart; static;
    /// <summary>Legt den Fehlerbericht in einem Ordner an und meldet ihn.</summary>
    class procedure MakeReport; static;
    class function Counts(const AProject: TAtlasCompileProject): Boolean; static;
  public
    /// <summary>Übernimmt die Dienste AServices.</summary>
    class procedure Install(const AServices: TAtlasInternalErrorServices); static;
    /// <summary>Vergisst Dienste, Fehler und Gedächtnis.</summary>
    class procedure Uninstall; static;
    /// <summary>Sind die Dienste übernommen?</summary>
    class function Installed: Boolean; static;
    /// <summary>Ein Compilerlauf ist beendet (Ergebnis des Compilers in ASucceeded).</summary>
    class procedure Evaluate(const AMessages: TArray<TAtlasCompilerMessage>; const AProject: TAtlasCompileProject;
      ASucceeded: Boolean); static;
    /// <summary>Dialog zum letzten internen Fehler zeigen (Befehl); ohne Fehler eine Meldung.</summary>
    class procedure Execute; static;
    /// <summary>Gibt es in dieser Sitzung einen internen Compilerfehler, zu dem der Dialog etwas zeigt?</summary>
    class function HasError: Boolean; static;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Build.InternalError,
  Atlas.IDE.Build.InternalErrors.Hosting.Dialog,
  Atlas.IDE.Build.InternalErrors.Hosting.Texts;

{ TAtlasIdeInternalErrors }

class procedure TAtlasIdeInternalErrors.Install(const AServices: TAtlasInternalErrorServices);
begin
  FServices := AServices;
  FInstalled := True;
  FHasError := False;
  FreeAndNil(FMemory);
end;

class procedure TAtlasIdeInternalErrors.Uninstall;
begin
  FInstalled := False;
  FServices := Default(TAtlasInternalErrorServices);
  FHasError := False;
  // Der zuletzt gemerkte Fehler und sein Projekt halten Zeichenketten fest.
  FError := Default(TAtlasInternalError);
  FProject := Default(TAtlasCompileProject);
  FreeAndNil(FMemory);
end;

class function TAtlasIdeInternalErrors.Installed: Boolean;
begin
  Result := FInstalled;
end;

class function TAtlasIdeInternalErrors.HasError: Boolean;
begin
  Result := FInstalled and FHasError;
end;

class function TAtlasIdeInternalErrors.Memory: TAtlasInternalFixMemory;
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

class procedure TAtlasIdeInternalErrors.SaveMemory;
begin
  if FServices.Files <> nil then
  begin
    FServices.Files.SaveMemory(Memory.Text);
  end;
end;

class procedure TAtlasIdeInternalErrors.Say(const AText: string);
begin
  if Assigned(FServices.Message) and (AText <> '') then
  begin
    FServices.Message(AText);
  end;
end;

class function TAtlasIdeInternalErrors.StepName(AStep: TAtlasFixStep): string;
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
class function TAtlasIdeInternalErrors.Counts(const AProject: TAtlasCompileProject): Boolean;
begin
  Result := not AProject.Background and (AProject.Kind <> TAtlasCompileKind.Clean) and
    (AProject.Kind <> TAtlasCompileKind.Link) and
    ((AProject.RequestedBy = '') or (AProject.RequestedBy = cAtlasInternalFixRequestedBy));
end;

class procedure TAtlasIdeInternalErrors.Evaluate(const AMessages: TArray<TAtlasCompilerMessage>;
  const AProject: TAtlasCompileProject; ASucceeded: Boolean);
var
  mError: TAtlasInternalError;
  mStep: TAtlasFixStep;
  mOwn: Boolean;
begin
  if not FInstalled or FBusy or not Assigned(FServices.Enabled) or not FServices.Enabled() or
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

class procedure TAtlasIdeInternalErrors.OpenDialog;
var
  mSteps: TArray<TAtlasFixStep>;
  mLast: TAtlasFixStep;
  mHasLast: Boolean;
  mChoice: TAtlasInternalChoice;
begin
  if not FInstalled or FBusy or not FHasError then
  begin
    Exit;
  end;
  mHasLast := Memory.Last(FProject.FileName, mLast);
  mSteps := TAtlasInternalErrors.Steps(mHasLast, mLast);
  FBusy := True;
  try
    mChoice := Choice(mSteps, mHasLast, mLast);
  finally
    FBusy := False;
  end;
  // Erst nach dem Schließen: Der Dialog soll weg sein, wenn ein Build startet oder die IDE sich schließt.
  if not FInstalled then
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
class function TAtlasIdeInternalErrors.Choice(const ASteps: TArray<TAtlasFixStep>; AHasLast: Boolean;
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

class procedure TAtlasIdeInternalErrors.Execute;
begin
  if not FInstalled or FBusy then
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

class procedure TAtlasIdeInternalErrors.Choose(AStep: TAtlasFixStep);
begin
  Memory.Choose(FProject.FileName, AStep);
  SaveMemory;
end;

class procedure TAtlasIdeInternalErrors.Fail(const AReason: string);
begin
  Memory.Failed(FProject.FileName);
  SaveMemory;
  if AReason <> '' then
  begin
    Say(AReason);
  end;
end;

class procedure TAtlasIdeInternalErrors.Run(AStep: TAtlasFixStep);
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

class procedure TAtlasIdeInternalErrors.RunDelete;
begin
  if (FError.FileName = '') or not Assigned(FServices.Dependents) then
  begin
    DeleteDcus(nil, False);
    Exit;
  end;
  // Die abhängigen Units kennt der Server; ohne ihn bleibt nur die Unit selbst.
  if not FServices.Dependents(FError.FileName,
    procedure(AKnown: Boolean; const ANames: TArray<string>)
    begin
      DeleteDcus(ANames, AKnown);
    end) then
  begin
    DeleteDcus(nil, False);
  end;
end;

class procedure TAtlasIdeInternalErrors.DeleteDcus(const ADependents: TArray<string>; AKnown: Boolean);
var
  mUnits, mFiles: TArray<string>;
  mFile: string;
  mNames: TArray<string>;
  mDeleted: Integer;
begin
  if not FInstalled or not Assigned(FServices.ListDcus) or not Assigned(FServices.DeleteFile) then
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

class procedure TAtlasIdeInternalErrors.Rebuild(AClean: Boolean; AStep: TAtlasFixStep);
var
  mReason: string;
begin
  if not FInstalled or not Assigned(FServices.Rebuild) then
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

class procedure TAtlasIdeInternalErrors.RunRestart;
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

class procedure TAtlasIdeInternalErrors.MakeReport;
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
