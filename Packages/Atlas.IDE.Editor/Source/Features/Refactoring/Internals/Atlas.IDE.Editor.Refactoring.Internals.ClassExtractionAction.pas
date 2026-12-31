/// <summary>Gemeinsamer Ablauf der Code-Aktionen, die Mitglieder herauslösen oder verschieben.</summary>
/// <remarks>
/// Für „Interface“ (#664), „Basisklasse“ (#713) und „Klasse herauslösen“ (#2151) sowie „Mitglied verschieben“ (#675).
/// Choose schickt die offenen Puffer, holt die Kandidaten (…prepare), zeigt den Dialog „Mitglieder herauslösen“ und
/// ergänzt die Argumente der Code-Aktion um die Auswahl; eine Vorauswahl (Gliederung, #2578) hakt genau diese
/// Mitglieder an. Complete holt damit das WorkspaceEdit und führt über TAtlasIdeServerEdit bis zum Sprung zum Ziel.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Refactoring.Internals.ClassExtractionAction;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Refactoring.Contract,
  Atlas.Plugin.Lsp.Session,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.IDE.Editor.Refactoring.Contract.Extraction,
  Atlas.IDE.Editor.Refactoring.Internals.ServerEdit,
  Atlas.IDE.Editor.Refactoring.Internals.Texts;

type
  /// <summary>Titel des Dialogs (und der Vorschau) zum Modell AModel.</summary>
  TAtlasClassExtractionTitle = reference to function(const AModel: IAtlasClassExtractionModel): string;

  /// <summary>Vorgaben für den Dialog „Mitglieder herauslösen“.</summary>
  TAtlasClassExtractionDialog = record
    /// <summary>Titel, sobald die Kandidaten bekannt sind.</summary>
    Title: TAtlasClassExtractionTitle;
    /// <summary>Genau diese Mitglieder anhaken (nil: Auswahl des Servers).</summary>
    Preselect: TArray<string>;
    /// <summary>Dialog mit dem Titel ATitle und der Vorauswahl APreselect.</summary>
    class function Create(const ATitle: TAtlasClassExtractionTitle;
      const APreselect: TArray<string>): TAtlasClassExtractionDialog; static;
  end;

  /// <summary>Was nach dem Dialog für die Anwendung gebraucht wird.</summary>
  TAtlasClassExtractionChoice = record
    Title: string;
    /// <summary>Eingegebener Name (Interface bzw. Oberklasse), ohne Leerzeichen am Rand.</summary>
    Name: string;
    SourceClass: string;
    /// <summary>Argumente der Code-Aktion, ergänzt um die Auswahl.</summary>
    ApplyArguments: string;
  end;

  /// <summary>Zweiter Schritt einer Aktion: Server-Befehl, Zählwert der Antwort und Texte.</summary>
  TAtlasClassExtractionStep = record
    /// <summary>Befehl des Servers, der das WorkspaceEdit liefert.</summary>
    Command: string;
    TimeoutMs: Integer;
    /// <summary>Zählwert der Antwort (Methoden, verschobene Mitglieder): Mit 0 gibt es nichts zu tun; '' = ohne.
    /// </summary>
    CountKey: string;
    /// <summary>Hinweis und Ergebnis nennen den Zählwert (%d) statt des eingegebenen Namens (%s).</summary>
    CountInTexts: Boolean;
    /// <summary>Danach in die Zeile der Antwort springen; sonst an den Anfang der Zieldatei.</summary>
    JumpToLine: Boolean;
    /// <summary>Text bei Fehlschlag (%s: Fehler des Servers).</summary>
    Failed: TAtlasRefactoringTextId;
    /// <summary>Text, wenn es nichts zu ändern gibt.</summary>
    Nothing: TAtlasRefactoringTextId;
    /// <summary>Hinweis der Vorschau: Name bzw. Zählwert, Änderungen, Dateien.</summary>
    PreviewHint: TAtlasRefactoringTextId;
    /// <summary>Knopf der Vorschau und Name des Rückgängig-Schritts.</summary>
    Apply: TAtlasRefactoringTextId;
    /// <summary>Ergebnis: Name bzw. Zählwert, Änderungen, Dateien.</summary>
    Done: TAtlasRefactoringTextId;
  end;

  TAtlasIdeClassExtraction = class
  public
    /// <summary>APrepare liefert die Kandidaten (Arguments: Argumente der Code-Aktion); der Dialog trägt den Titel
    /// ATitle und hakt mit APreselect genau diese Mitglieder an (nil: Auswahl des Servers). False, wenn der Server
    /// scheitert (Meldung APrepare.Failed über AMessage) oder der Benutzer abbricht.</summary>
    class function Choose(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const APrepare: TAtlasServerEditCommand; const ADialog: TAtlasClassExtractionDialog;
      const AMessage: TProc<string>; out AChoice: TAtlasClassExtractionChoice): Boolean; static;
    /// <summary>Holt zur Auswahl AChoice das WorkspaceEdit des Schritts AStep, zeigt die Vorschau mit den Hinweisen
    /// des Servers, übernimmt nach Bestätigung, meldet das Ergebnis über AMessage und springt zum Ziel.</summary>
    class procedure Complete(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
      const AStep: TAtlasClassExtractionStep; const AChoice: TAtlasClassExtractionChoice; APolicy: TAtlasUnopenedPolicy;
      const AMessage: TProc<string>);
      static;
  end;

implementation

uses
  Atlas.IDE.Editor.Refactoring.Internals.ClassExtraction,
  System.JSON,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.Plugin.Lsp.Client,
  Atlas.Plugin.Lsp.ServerEdits,
  Atlas.Text.Json;

/// <summary>Modell aus der Antwort auf APrepare (gezählte Referenz: gleich einem Interface zuweisen); False mit
/// Meldung, wenn der Server scheitert.</summary>
function FetchModel(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const APrepare: TAtlasServerEditCommand; const AMessage: TProc<string>;
  out AModel: TAtlasClassExtractionModel): Boolean;
var
  mAnswer: TJSONValue;
begin
  Result := False;
  AModel := nil;
  TAtlasIdeServerEdit.SyncOpenBuffers(AServices);
  try
    mAnswer := ASession.RunCommand(APrepare.Command, APrepare.Arguments, APrepare.TimeoutMs);
    try
      AModel := TAtlasClassExtractionModel.Create(TJsonRead.AsObject(mAnswer));
    finally
      mAnswer.Free;
    end;
    Result := True;
  except
    on E: ELspClientError do
    begin
      AMessage(TAtlasRefactoringStrings.Fmt(APrepare.Failed, [E.Message]));
    end;
  end;
end;

/// <summary>AText mit dem Namen bzw. Zählwert ACount (AStep.CountInTexts), den Änderungen AEdits und den Dateien
/// AFiles.</summary>
function StepText(const AStep: TAtlasClassExtractionStep; AText: TAtlasRefactoringTextId; const AName: string;
  ACount, AEdits, AFiles: Integer): string;
begin
  if AStep.CountInTexts then
  begin
    Result := TAtlasRefactoringStrings.Fmt(AText, [ACount, AEdits, AFiles]);
  end
  else
  begin
    Result := TAtlasRefactoringStrings.Fmt(AText, [AName, AEdits, AFiles]);
  end;
end;

{ TAtlasClassExtractionDialog }

class function TAtlasClassExtractionDialog.Create(const ATitle: TAtlasClassExtractionTitle;
  const APreselect: TArray<string>): TAtlasClassExtractionDialog;
begin
  Result.Title := ATitle;
  Result.Preselect := APreselect;
end;

{ TAtlasIdeClassExtraction }

class function TAtlasIdeClassExtraction.Choose(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const APrepare: TAtlasServerEditCommand; const ADialog: TAtlasClassExtractionDialog;
  const AMessage: TProc<string>; out AChoice: TAtlasClassExtractionChoice): Boolean;
var
  mObject: TAtlasClassExtractionModel;
  mModel: IAtlasClassExtractionModel;
  mDialogs: IAtlasRefactoringDialogs;
begin
  AChoice := Default(TAtlasClassExtractionChoice);
  mDialogs := AServices.Dialogs;
  Result := (mDialogs <> nil) and FetchModel(AServices, ASession, APrepare, AMessage, mObject);
  if not Result then
  begin
    Exit;
  end;
  mModel := mObject;
  mObject.Preselect(ADialog.Preselect);
  AChoice.Title := ADialog.Title(mModel);
  AChoice.SourceClass := mModel.Source.SourceClass;
  Result := mDialogs.ExtractMembers(mModel, AChoice.Title) and
    TAtlasServerEdits.Appended(APrepare.Arguments, mObject.RequestJson, AChoice.ApplyArguments);
  AChoice.Name := Trim(mModel.Name);
end;

class procedure TAtlasIdeClassExtraction.Complete(const AServices: TAtlasRefactoringServices; ASession: TLspSession;
  const AStep: TAtlasClassExtractionStep; const AChoice: TAtlasClassExtractionChoice; APolicy: TAtlasUnopenedPolicy;
  const AMessage: TProc<string>);
var
  mStep: TAtlasClassExtractionStep;
  mReply: TAtlasServerEditReply;
  mTargetFile, mHint, mApply: string;
  mCount, mTargetLine: Integer;
  mOutcome: TAtlasWorkspaceEditResult;
begin
  mStep := AStep;
  mTargetFile := '';
  mTargetLine := 0;
  mCount := 0;
  if not TAtlasIdeServerEdit.Fetch(AServices, ASession, TAtlasServerEditCommand.Create(mStep.Command,
    AChoice.ApplyArguments, mStep.TimeoutMs, mStep.Failed),
    procedure(const AReply: TJSONObject)
    begin
      mTargetFile := TJsonRead.Text(AReply, 'file');
      if mTargetFile <> '' then
      begin
        mTargetFile := TLspSession.UriToPath(mTargetFile);
      end;
      if mStep.CountKey <> '' then
      begin
        mCount := TJsonRead.Int(AReply, mStep.CountKey);
      end;
      if mStep.JumpToLine then
      begin
        mTargetLine := TJsonRead.Int(AReply, 'line');
      end;
    end, AMessage, mReply) then
  begin
    Exit;
  end;
  if mReply.Edit.IsEmpty or ((mStep.CountKey <> '') and (mCount = 0)) then
  begin
    AMessage(TAtlasRefactoringStrings.Text(mStep.Nothing));
    Exit;
  end;
  // Vorschau wie beim Umbenennen (#400); Hinweise des Servers (Sichtbarkeit, Weiterleitungen, uses) im Hinweis.
  mHint := StepText(mStep, mStep.PreviewHint, AChoice.Name, mCount, mReply.Edit.EditCount,
    Length(mReply.Edit.Files)) + TAtlasIdeServerEdit.WarningLines(mReply, TAtlasRefactoringTextId.ExtractIntfWarning);
  mApply := TAtlasRefactoringStrings.Text(mStep.Apply);
  if TAtlasIdeServerEdit.Confirm(AServices, AChoice.Title, mHint, mApply, mReply.Edit) and
    TAtlasIdeServerEdit.Apply(AServices, mReply.Edit, APolicy, mApply, AMessage, mOutcome) then
  begin
    AMessage(StepText(mStep, mStep.Done, AChoice.Name, mCount, mOutcome.Edits, mOutcome.Files));
    TAtlasIdeServerEdit.ReportAfter(mReply, mOutcome, TAtlasRefactoringTextId.ExtractIntfWarning, AMessage);
    TAtlasIdeServerEdit.GoToTarget(AServices, mTargetFile, mTargetLine);
  end;
end;

end.
