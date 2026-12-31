/// <summary>Auflösen, Vergleichen, Springen und „Als gelöst markieren“ bei Merge-Konflikten.</summary>
/// <remarks>
/// Was Knöpfe, Statusfeld und Befehle der Merge-Konflikte (#1892) auslösen: einen Block auflösen (IAtlasCodeEdits, ein
/// Rückgängig-Schritt), beide Fassungen vergleichen, zum nächsten Block springen, die Liste der Dateien zeigen. Nach
/// dem letzten Block einer Datei fragt Atlas nach (vcs.conflicts.markResolved), speichert sie und markiert sie im
/// Hintergrund als gelöst (git add bzw. svn resolve). Ob sie noch im Konflikt steht, sagt vorher ein frischer Blick in
/// die Arbeitskopie. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Conflicts.Hosting.Actions;

interface

uses
  System.SysUtils,
  Atlas.IDE.VersionControl.Conflicts.Contract,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Services,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Texts,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Files;

type
  /// <summary>Aktionen an Konfliktblöcken: auflösen, vergleichen, springen, als gelöst markieren.</summary>
  TAtlasIdeConflictActions = class
  private
    /// <summary>Dienste des Features.</summary>
    FServices: TAtlasConflictServices;
    /// <summary>Dateien mit Konflikt; gehört dem Aufrufer.</summary>
    FFiles: TAtlasIdeConflictFiles;
    /// <summary>Block ab Zeile ALine von AFileName nach AButton auflösen; danach Liste und Rückfrage.</summary>
    procedure Resolve(const AFileName, AText: string; ALine: Integer; AButton: TAtlasConflictButton);
    /// <summary>Anbieten, AFileName als gelöst zu markieren, wenn sie noch im Konflikt steht (nach dem Blick in die
    /// Arbeitskopie).</summary>
    function OfferMark(const AFileName: string): TProc;
    /// <summary>Fragt mit AQuestion, ob AFileName als gelöst markiert werden soll, und markiert sie bei Ja.</summary>
    procedure AskToMark(const AFileName: string; AQuestion: TAtlasConflictTextId);
    /// <summary>Nennt die einzelne Marke in Zeile ALine (0-basiert) von AFileName und springt dorthin.</summary>
    procedure ShowStray(const AFileName: string; ALine: Integer);
    /// <summary>Eintrag AFile der Liste: am ersten Block öffnen; ohne Block an der einzelnen Marke, sonst fragen, ob
    /// die Datei gelöst ist.</summary>
    procedure OpenEntry(const AFile: TAtlasConflictFile);
    /// <summary>Speichert AFileName und markiert sie im Hintergrund als gelöst.</summary>
    procedure Mark(const AFileName: string);
    /// <summary>Meldung AId mit dem Namen von AFileName in der Meldungsansicht.</summary>
    procedure Tell(AId: TAtlasConflictTextId; const AFileName: string);
  public
    /// <summary>AFiles gehört dem Aufrufer und lebt länger.</summary>
    constructor Create(const AServices: TAtlasConflictServices; AFiles: TAtlasIdeConflictFiles);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Knopf AButton am Block ab Zeile ALine (0-basiert) von AFileName; ohne Block dort nichts.</summary>
    procedure Press(const AFileName: string; ALine: Integer; AButton: TAtlasConflictButton);
    /// <summary>Zum nächsten Block hinter dem Cursor, reihum durch alle Dateien; ohne Blöcke die Liste.</summary>
    procedure GoToNext;
    /// <summary>Liste aller Dateien mit Konflikt: öffnen am ersten Block oder als gelöst markieren.</summary>
    procedure ShowList;
  end;

implementation

uses
  System.UITypes,
  Vcl.Dialogs,
  ToolsAPI,
  Atlas.Text.ConflictMarkers.Contract,
  Atlas.VersionControl.Repository.Contract,
  Atlas.Plugin.Lsp.Contract,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Files.Service,
  Atlas.Vcl.Forms.Choice,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Captions,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Compare,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Forms,
  Atlas.IDE.VersionControl.Conflicts.Hosting.Settings;

var
  /// <summary>Zählt jede Freigabe; was in einem Fenster oder im Hintergrund auf eine ältere Generation wartet,
  /// verfällt.</summary>
  GGeneration: Integer;

/// <summary>Markiert AFileName in ihrer Arbeitskopie als gelöst; True bei Erfolg. Im Hintergrund.</summary>
function MarkInCopy(const AServices: TAtlasConflictServices; const AFileName: string): Boolean;
var
  mConflicts: IAtlasVcsConflicts;
begin
  Result := Supports(AServices.Vcs.ForFolder(ExtractFileDir(AFileName), 0), IAtlasVcsConflicts, mConflicts) and
    (mConflicts.MarkResolved(AFileName) = TAtlasVcsOutcome.Ok);
end;

/// <summary>AEdits in AFileName als Änderung für IAtlasCodeEdits.</summary>
function EditOf(const AFileName: string; const AEdits: TArray<TLspTextEdit>): TLspWorkspaceEdit;
var
  mFile: TLspFileEdits;
begin
  mFile := Default(TLspFileEdits);
  mFile.FileName := AFileName;
  mFile.Edits := AEdits;
  Result := Default(TLspWorkspaceEdit);
  Result.Files := [mFile];
end;

{ TAtlasIdeConflictActions }

constructor TAtlasIdeConflictActions.Create(const AServices: TAtlasConflictServices; AFiles: TAtlasIdeConflictFiles);
begin
  inherited Create;
  FServices := AServices;
  FFiles := AFiles;
end;

destructor TAtlasIdeConflictActions.Destroy;
begin
  Inc(GGeneration);
  inherited Destroy;
end;

procedure TAtlasIdeConflictActions.Tell(AId: TAtlasConflictTextId; const AFileName: string);
begin
  FServices.Message(TAtlasConflictTexts.Fmt(AId, [ExtractFileName(AFileName)]));
end;

procedure TAtlasIdeConflictActions.Press(const AFileName: string; ALine: Integer; AButton: TAtlasConflictButton);
var
  mText: string;
  mBlocks: TArray<TConflictBlock>;
  mIndex, mGeneration: Integer;
  mButton: TAtlasConflictButton;
begin
  mText := FServices.CodeEdits.CurrentText(AFileName);
  mBlocks := FServices.Plan.Blocks(mText);
  mIndex := FServices.Plan.BlockStartingAt(mBlocks, ALine);
  if mIndex < 0 then
  begin
    Exit;
  end;
  mButton := AButton;
  mGeneration := GGeneration;
  if (AButton = TAtlasConflictButton.Compare) and not TAtlasConflictCompareDialog.Execute(AFileName, mBlocks[mIndex],
    FServices.Plan.Rows(mBlocks[mIndex]), mButton) then
  begin
    Exit;
  end;
  // Solange der Vergleich offen ist, können Einstellungen oder das Modul das Feature beenden.
  if mGeneration <> GGeneration then
  begin
    Exit;
  end;
  // Die Zeilen gelten für den Text von vorhin (neu geladen, Änderung durch einen Assistenten).
  if FServices.CodeEdits.CurrentText(AFileName) <> mText then
  begin
    Tell(TAtlasConflictTextId.ChangedMeanwhile, AFileName);
    Exit;
  end;
  Resolve(AFileName, mText, ALine, mButton);
end;

procedure TAtlasIdeConflictActions.Resolve(const AFileName, AText: string; ALine: Integer;
  AButton: TAtlasConflictButton);
var
  mError, mText: string;
  mBlocks: TArray<TConflictBlock>;
  mStray: Integer;
begin
  // Ein Rückgängig-Schritt im Puffer (#397).
  mError := FServices.CodeEdits.Apply(EditOf(AFileName, FServices.Plan.Edits(AText, ALine, AButton)),
    TAtlasUnopenedPolicy.OpenInEditor, TAtlasConflictTexts.Text(TAtlasConflictTextId.ResolveAction)).Error;
  if mError <> '' then
  begin
    FServices.Message(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
    Exit;
  end;
  mText := FServices.CodeEdits.CurrentText(AFileName);
  mBlocks := FServices.Plan.Blocks(mText);
  FFiles.Track(AFileName, mBlocks);
  if mBlocks <> nil then
  begin
    Exit;
  end;
  mStray := FServices.Plan.StrayLine(mText);
  if mStray >= 0 then
  begin
    ShowStray(AFileName, mStray);
    Exit;
  end;
  if TAtlasIdeFiles.IsFormFile(AFileName) then
  begin
    Tell(TAtlasConflictTextId.FormReady, AFileName);
  end;
  FFiles.Refresh(OfferMark(AFileName));
end;

function TAtlasIdeConflictActions.OfferMark(const AFileName: string): TProc;
var
  mFileName: string;
  mGeneration: Integer;
begin
  mFileName := AFileName;
  mGeneration := GGeneration;
  Result :=
    procedure
    begin
      if mGeneration <> GGeneration then
      begin
        Exit;
      end;
      // Der Benutzer kann inzwischen rückgängig gemacht haben: Text und Zustand von jetzt zählen.
      case FServices.Plan.AfterResolving(TAtlasConflictsSettings.Current.VcsConflictsMarkResolved,
        FServices.CodeEdits.CurrentText(mFileName), FFiles.IsConflicted(mFileName)) of
        TAtlasConflictResolve.Ask:
          AskToMark(mFileName, TAtlasConflictTextId.AskResolved);
        TAtlasConflictResolve.Mark:
          Mark(mFileName);
        TAtlasConflictResolve.Skip:
          ;
      end;
    end;
end;

procedure TAtlasIdeConflictActions.AskToMark(const AFileName: string; AQuestion: TAtlasConflictTextId);
var
  mGeneration: Integer;
begin
  mGeneration := GGeneration;
  // Vorgabe Nein: Die Frage kommt erst nach der Abfrage der Arbeitskopie, ein gerade getipptes Enter soll nichts
  // speichern und nichts vormerken.
  if (MessageDlg(TAtlasConflictTexts.Fmt(AQuestion, [ExtractFileName(AFileName)]), TMsgDlgType.mtConfirmation,
    [TMsgDlgBtn.mbYes, TMsgDlgBtn.mbNo], 0, TMsgDlgBtn.mbNo) = mrYes) and (mGeneration = GGeneration) then
  begin
    Mark(AFileName);
  end;
end;

procedure TAtlasIdeConflictActions.Mark(const AFileName: string);
var
  mBuffer: IOTAEditBuffer;
  mServices: TAtlasConflictServices;
  mFileName, mOutdated: string;
  mGeneration: Integer;
  mClean, mMarked: Boolean;
begin
  mOutdated := FFiles.OutdatedBy(AFileName);
  if mOutdated <> '' then
  begin
    // Speichern überschriebe die zusammengeführte Fassung, und die Frage nach den Marken wäre damit erledigt.
    Tell(TAtlasConflictTextId.EditorOutdated, mOutdated);
    Exit;
  end;
  mBuffer := TAtlasIdeFiles.BufferOf(AFileName);
  if (mBuffer <> nil) and mBuffer.IsModified and not TAtlasIdeFiles.SaveFile(AFileName) then
  begin
    Tell(TAtlasConflictTextId.SaveFailed, AFileName);
    Exit;
  end;
  mServices := FServices;
  mFileName := AFileName;
  mGeneration := GGeneration;
  mClean := False;
  mMarked := False;
  FServices.Vcs.Run(
    procedure
    begin
      // Die Platte zählt: Ein nicht neu geladener Editor zeigt keine Marken, die Datei kann trotzdem welche haben.
      mClean := mServices.Scan.IsClean(mFileName);
      mMarked := mClean and MarkInCopy(mServices, mFileName);
    end,
    procedure
    begin
      if mGeneration <> GGeneration then
      begin
        Exit;
      end;
      if mMarked then
      begin
        Tell(TAtlasConflictTextId.Resolved, mFileName);
      end
      else if mClean then
      begin
        Tell(TAtlasConflictTextId.ResolveFailed, mFileName);
      end
      else
      begin
        Tell(TAtlasConflictTextId.StillMarkers, mFileName);
      end;
      FFiles.Refresh(nil);
    end);
end;

procedure TAtlasIdeConflictActions.GoToNext;
var
  mView: IOTAEditView;
  mFileName: string;
  mLine: Integer;
  mSpot: TAtlasConflictSpot;
begin
  mFileName := '';
  mLine := -1;
  mView := TAtlasEditorBuffer.TopView;
  if (mView <> nil) and (mView.Buffer <> nil) then
  begin
    mFileName := mView.Buffer.FileName;
    mLine := mView.CursorPos.Line - 1;
  end;
  if FServices.Plan.Next(FFiles.Listed, mFileName, mLine, mSpot) then
  begin
    TAtlasIdeConflictForms.GoToBlock(mSpot.FileName, mSpot.Line, FServices.Message);
    Exit;
  end;
  ShowList;
end;

procedure TAtlasIdeConflictActions.ShowList;
var
  mFiles: TArray<TAtlasConflictFile>;
  mItems: TArray<string>;
  mIndex, mGeneration: Integer;
begin
  mFiles := FFiles.Listed;
  if mFiles = nil then
  begin
    FServices.Message(TAtlasConflictTexts.Text(TAtlasConflictTextId.NoConflicts));
    Exit;
  end;
  SetLength(mItems, Length(mFiles));
  for mIndex := 0 to High(mFiles) do
  begin
    mItems[mIndex] := TAtlasConflictCaptions.Entry(mFiles[mIndex]);
  end;
  mIndex := 0;
  mGeneration := GGeneration;
  if not TAtlasChoiceDialog.Execute(TAtlasConflictTexts.Text(TAtlasConflictTextId.ListTitle),
    TAtlasConflictTexts.Text(TAtlasConflictTextId.ListPrompt), mItems, mIndex) or (mGeneration <> GGeneration) then
  begin
    Exit;
  end;
  OpenEntry(mFiles[mIndex]);
end;

procedure TAtlasIdeConflictActions.OpenEntry(const AFile: TAtlasConflictFile);
var
  mText, mOutdated: string;
  mBlocks: TArray<TConflictBlock>;
  mStray: Integer;
begin
  if AFile.Lines <> nil then
  begin
    TAtlasIdeConflictForms.GoToBlock(AFile.FileName, AFile.Lines[0], FServices.Message);
    Exit;
  end;
  mOutdated := FFiles.OutdatedBy(AFile.FileName);
  if mOutdated <> '' then
  begin
    Tell(TAtlasConflictTextId.EditorOutdated, mOutdated);
    Exit;
  end;
  mText := FServices.CodeEdits.CurrentText(AFile.FileName);
  mBlocks := FServices.Plan.Blocks(mText);
  if mBlocks <> nil then
  begin
    // Seit dem letzten Blick entstanden.
    TAtlasIdeConflictForms.GoToBlock(AFile.FileName, mBlocks[0].StartLine, FServices.Message);
    Exit;
  end;
  mStray := FServices.Plan.StrayLine(mText);
  if mStray >= 0 then
  begin
    ShowStray(AFile.FileName, mStray);
  end
  else
  begin
    AskToMark(AFile.FileName, TAtlasConflictTextId.AskUnmarked);
  end;
end;

procedure TAtlasIdeConflictActions.ShowStray(const AFileName: string; ALine: Integer);
begin
  FServices.Message(TAtlasConflictTexts.Fmt(TAtlasConflictTextId.StrayMarker, [ExtractFileName(AFileName),
    ALine + 1]));
  TAtlasIdeConflictForms.GoToBlock(AFileName, ALine, FServices.Message);
end;

end.
