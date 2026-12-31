/// <summary>Leiste über erzeugten Dateien im Editor: nennt das Skript, kopiert den Befehl, verwirft Änderungen, öffnet
/// das Skript.</summary>
/// <remarks>
/// Erzeugte Dateien (#3855): Steht die Datei im vordersten Editor in der Liste ihres Repositorys
/// (Tools/CI/generated-files.json, dieselbe Liste wie für check_ci und die CI), steht über dem Editor „Diese Datei wird
/// erzeugt von …“. Dateien der Liste „mixed“ (README.md) sind von Hand gepflegt und bekommen keine Leiste.
/// - „Befehl kopieren“ legt den Aufruf des Skripts in die Zwischenablage.
/// - „Änderungen verwerfen“ holt im Hintergrund den Stand des Hauptbranches (Server vor lokal, Git; unter SVN den der
///   Arbeitskopie), fragt nach und schreibt ihn über IAtlasCodeEdits als einen Rückgängig-Schritt in den Puffer.
/// - „Quelle öffnen“ zeigt das Skript im Editor.
/// Abschaltbar mit vcs.generatedFiles, gesichert über TAtlasFeature.GeneratedFiles. Was in der Leiste steht und was
/// verworfen wird, entscheidet Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Notice. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Bar;

interface

uses
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.Base.Foundation.VersionControl;

type
  /// <summary>Was die Leiste von außen bekommt; leer (Default), solange das Feature nicht läuft.</summary>
  TAtlasGeneratedFilesServices = record
    /// <summary>Arbeitskopie je Ordner, Hauptbranch, Arbeit im Hintergrund und Meldungen.</summary>
    Vcs: IAtlasVcsService;
    /// <summary>Text im Puffer lesen und ersetzen.</summary>
    CodeEdits: IAtlasCodeEdits;
  end;

  /// <summary>Zeigt die Leiste über erzeugten Dateien und führt ihre Knöpfe aus.</summary>
  TAtlasIdeGeneratedFiles = class
  private class var
    FState: TObject;
    FServices: TAtlasGeneratedFilesServices;
  public
    /// <summary>Beginnt mit den Diensten AServices (aus der Shell), wenn die Leiste eingeschaltet ist.</summary>
    class procedure Install(const AServices: TAtlasGeneratedFilesServices); static;
    /// <summary>Leisten entfernen und die Dienste vergessen (Anhalten des Moduls).</summary>
    class procedure Uninstall; static;
    /// <summary>Nach dem Speichern der Optionen: vcs.generatedFiles anwenden.</summary>
    class procedure ApplySettings; static;
    /// <summary>Thema der IDE gewechselt: Farben der Leisten neu.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Clipbrd,
  Atlas.Text.PathKeys,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.BranchNames,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.Style.Palette,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Editor.NoticeBar,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Notice,
  Atlas.Vcl.Forms.Dialog,
  Atlas.ToolsApi.EditorBars.Notices,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Settings,
  Atlas.IDE.VersionControl.GeneratedFiles.Hosting.Texts;

const
  /// <summary>So lange gilt ein Hinweis, bevor Arbeitskopie und Liste neu gelesen werden.</summary>
  cRecheckMs = 5000;

type
{$SCOPEDENUMS ON}
  /// <summary>Knöpfe der Leiste in ihrer Reihenfolge.</summary>
  TBarButton = (CopyCommand, Discard, OpenSource);
{$SCOPEDENUMS OFF}

  /// <summary>Stand einer Datei im Repository.</summary>
  TStoredText = record
    Found: Boolean;
    Revision: string;
    Text: string;
  end;

  /// <summary>Leiste und Hinweis, solange die Funktion läuft.</summary>
  TGeneratedFilesState = class
  private
    FServices: TAtlasGeneratedFilesServices;
    FBars: TAtlasNoticeBars;
    /// <summary>Zuletzt geprüfte Datei, ihr Hinweis und wann geprüft.</summary>
    FFileName: string;
    FNotice: TAtlasGeneratedNotice;
    FFound: Boolean;
    FCheckedAt: UInt64;
    /// <summary>„Änderungen verwerfen“ läuft noch im Hintergrund.</summary>
    FBusy: Boolean;
    /// <summary>Hinweis zu AFileName neu bestimmen (nur Dateien, kein Aufruf von git oder svn).</summary>
    procedure LookUp(const AFileName: string);
    /// <summary>Hinweis zur Datei im vordersten Editor für die Leiste; False ohne.</summary>
    function ViewOf(const AFileName: string; out AView: TAtlasNoticeView): Boolean;
    /// <summary>Knopf AButton der Leiste zu AFileName gedrückt.</summary>
    procedure Clicked(const AFileName: string; AButton: Integer);
    /// <summary>Holt den Stand des Hauptbranches zu AFileName im Hintergrund und setzt danach zurück.</summary>
    procedure Discard(const AFileName: string);
    /// <summary>Fragt nach und lädt AStored in den Puffer von AFileName; ohne Unterschied nur eine Meldung.</summary>
    procedure Restore(const AFileName: string; const AStored: TStoredText);
  public
    /// <summary>Beginnt sofort zu beobachten.</summary>
    constructor Create(const AServices: TAtlasGeneratedFilesServices);
    /// <summary>Nimmt die Leisten weg; ein laufendes Verwerfen meldet sich nicht mehr.</summary>
    destructor Destroy; override;
    /// <summary>Farben der Leisten neu.</summary>
    procedure ApplyTheme;
  end;

/// <summary>Laufender Zustand; nil, wenn die Leiste aus ist.</summary>
function Current: TGeneratedFilesState;
begin
  Result := TGeneratedFilesState(TAtlasIdeGeneratedFiles.FState);
end;

/// <summary>Inhalt der Leiste zu ANotice.</summary>
function BarView(const ANotice: TAtlasGeneratedNotice): TAtlasNoticeView;
begin
  Result := Default(TAtlasNoticeView);
  Result.Key := ANotice.FileName;
  Result.Text := TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.BarText, [ANotice.Script]);
  Result.Buttons := TArray<TAtlasNoticeButton>.Create(
    TAtlasNoticeButton.Create(TAtlasGeneratedFilesTexts.Text(TAtlasGeneratedFilesTextId.CopyCommand),
      TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.CopyCommandHint, [ANotice.Command, ANotice.Root])),
    TAtlasNoticeButton.Create(TAtlasGeneratedFilesTexts.Text(TAtlasGeneratedFilesTextId.Discard),
      TAtlasGeneratedFilesTexts.Text(TAtlasGeneratedFilesTextId.DiscardHint)),
    TAtlasNoticeButton.Create(TAtlasGeneratedFilesTexts.Text(TAtlasGeneratedFilesTextId.OpenSource),
      TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.OpenSourceHint, [ANotice.ScriptFile])));
end;

/// <summary>ARevision in Meldungen; '' (SVN) heißt letzte Revision.</summary>
function RevisionName(const ARevision: string): string;
begin
  Result := ARevision;
  if Result = '' then
  begin
    Result := TAtlasGeneratedFilesTexts.Text(TAtlasGeneratedFilesTextId.WorkingCopyBase);
  end;
end;

/// <summary>Stand von AFileName unter der ersten Revision aus ARevisions, die ihn hat; läuft im Hintergrund.</summary>
function StoredText(const AVcs: IAtlasVersionControl; const AFileName: string;
  const ARevisions: TArray<string>): TStoredText;
var
  mRevision: string;
  mBytes: TBytes;
begin
  Result := Default(TStoredText);
  for mRevision in ARevisions do
  begin
    if AVcs.FileAt(AFileName, mRevision, mBytes) = TAtlasVcsOutcome.Ok then
    begin
      Result.Found := True;
      Result.Revision := mRevision;
      Result.Text := TAtlasTextFile.Decode(mBytes).Text;
      Exit;
    end;
  end;
end;

{ TGeneratedFilesState }

constructor TGeneratedFilesState.Create(const AServices: TAtlasGeneratedFilesServices);
var
  mHooks: TAtlasNoticeHooks;
begin
  inherited Create;
  FServices := AServices;
  mHooks.Source := ViewOf;
  mHooks.Click := Clicked;
  mHooks.Colors :=
    function: TAtlasColors
    begin
      Result := TAtlasIdeStyle.BarColors(TAtlasSettings.Current.BreadcrumbsIdeColors);
    end;
  FBars := TAtlasNoticeBars.Create('ErzeugteDateien', TAtlasFeature.GeneratedFiles, mHooks);
end;

destructor TGeneratedFilesState.Destroy;
begin
  FBars.Free;
  inherited Destroy;
end;

procedure TGeneratedFilesState.LookUp(const AFileName: string);
var
  mVcs: IAtlasVersionControl;
  mRoot, mTable: string;
begin
  FFileName := AFileName;
  FCheckedAt := TThread.GetTickCount64;
  FFound := False;
  if AFileName = '' then
  begin
    Exit;
  end;
  mVcs := FServices.Vcs.ForFolder(ExtractFileDir(AFileName), 0);
  if mVcs = nil then
  begin
    Exit;
  end;
  mRoot := mVcs.WorkingCopy.Root;
  mTable := TAtlasGeneratedNotices.TableFile(mRoot);
  FFound := (mRoot <> '') and FileExists(mTable) and
    TAtlasGeneratedNotices.Find(TAtlasTextFile.LoadText(mTable), mRoot, AFileName, FNotice);
end;

function TGeneratedFilesState.ViewOf(const AFileName: string; out AView: TAtlasNoticeView): Boolean;
begin
  if not TPathKeys.Same(AFileName, FFileName) or (TThread.GetTickCount64 - FCheckedAt >= cRecheckMs) then
  begin
    LookUp(AFileName);
  end;
  Result := FFound;
  if Result then
  begin
    AView := BarView(FNotice);
  end;
end;

procedure TGeneratedFilesState.Clicked(const AFileName: string; AButton: Integer);
begin
  // Die Leiste kann in einem anderen Editorfenster stehen als die zuletzt geprüfte Datei.
  LookUp(AFileName);
  if not FFound then
  begin
    Exit;
  end;
  case TBarButton(AButton) of
    TBarButton.CopyCommand:
      Clipboard.AsText := FNotice.Command;
    TBarButton.Discard:
      Discard(AFileName);
    TBarButton.OpenSource:
      if not TAtlasIdeNavigation.ShowFile(FNotice.ScriptFile) then
      begin
        FServices.Vcs.Report(TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.SourceMissing,
          [FNotice.ScriptFile]));
      end;
  end;
end;

procedure TGeneratedFilesState.Discard(const AFileName: string);
var
  mVcs: IAtlasVersionControl;
  mProject: string;
  mRevisions: TArray<string>;
  mStored: TStoredText;
  mOwner: TGeneratedFilesState;
begin
  mVcs := FServices.Vcs.ForFolder(ExtractFileDir(AFileName), 0);
  if FBusy or (mVcs = nil) then
  begin
    Exit;
  end;
  mProject := TAtlasIdeFiles.ActiveProjectFile;
  mRevisions := TAtlasVcsBranchNames.MainRevisions(mVcs.Kind = TAtlasVcsKind.Svn,
    FServices.Vcs.MainBranchOf(mProject, TAtlasIdeFiles.GroupOfProject(mProject)));
  mOwner := Self;
  FBusy := FServices.Vcs.Run(
    procedure
    begin
      mStored := StoredText(mVcs, AFileName, mRevisions);
      if not mStored.Found then
      begin
        mStored.Revision := string.Join(', ', mRevisions);
      end;
    end,
    procedure
    begin
      // Inzwischen abgeschaltet: Das Ergebnis verfällt.
      if Current = mOwner then
      begin
        mOwner.FBusy := False;
        mOwner.Restore(AFileName, mStored);
      end;
    end);
end;

procedure TGeneratedFilesState.Restore(const AFileName: string; const AStored: TStoredText);
var
  mEdit: TLspWorkspaceEdit;
  mName, mRevision, mError: string;
begin
  mName := ExtractFileName(AFileName);
  mRevision := RevisionName(AStored.Revision);
  if not AStored.Found then
  begin
    FServices.Vcs.Report(TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.NoStoredText, [mName, mRevision]));
    Exit;
  end;
  mEdit := TAtlasGeneratedNotices.Restore(AFileName, FServices.CodeEdits.CurrentText(AFileName), AStored.Text);
  if mEdit.IsEmpty then
  begin
    FServices.Vcs.Report(TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.NothingToDiscard,
      [mName, mRevision]));
    Exit;
  end;
  if TAtlasDialog.Confirmed(nil, TAtlasGeneratedFilesTexts.Fmt(TAtlasGeneratedFilesTextId.DiscardQuestion,
    [mName, mRevision])) then
  begin
    mError := FServices.CodeEdits.Apply(mEdit, TAtlasUnopenedPolicy.OpenInEditor,
      TAtlasGeneratedFilesTexts.Text(TAtlasGeneratedFilesTextId.DiscardAction)).Error;
    if mError <> '' then
    begin
      FServices.Vcs.Report(TAtlasStrings.Fmt(TAtlasTextId.EditFailed, [mError]));
    end;
  end;
end;

procedure TGeneratedFilesState.ApplyTheme;
begin
  FBars.ApplyTheme;
end;

{ TAtlasIdeGeneratedFiles }

class procedure TAtlasIdeGeneratedFiles.Install(const AServices: TAtlasGeneratedFilesServices);
begin
  FServices := AServices;
  ApplySettings;
end;

class procedure TAtlasIdeGeneratedFiles.Uninstall;
begin
  FreeAndNil(FState);
  FServices := Default(TAtlasGeneratedFilesServices);
end;

class procedure TAtlasIdeGeneratedFiles.ApplySettings;
begin
  if not TAtlasGeneratedFilesSettings.Current.VcsGeneratedFiles or (FServices.Vcs = nil) or
    (FServices.CodeEdits = nil) then
  begin
    FreeAndNil(FState);
  end
  else if FState = nil then
  begin
    FState := TGeneratedFilesState.Create(FServices);
  end;
  // Auch die Farben (editor.breadcrumbs.ideColors) können sich geändert haben.
  ThemeChanged;
end;

class procedure TAtlasIdeGeneratedFiles.ThemeChanged;
begin
  if Current <> nil then
  begin
    Current.ApplyTheme;
  end;
end;

end.
