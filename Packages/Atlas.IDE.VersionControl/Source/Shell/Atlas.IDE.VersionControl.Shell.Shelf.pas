/// <summary>Ablage „Beiseitegelegt“ in der IDE starten und anhalten: Ordner, Editor, Versionsverwaltung und
/// Dialoge.</summary>
/// <remarks>
/// Block beiseitelegen (#898): setzt die Dienste der Ablage (Atlas.IDE.VersionControl.Shelf.Hosting.Service) zusammen.
/// - Die Blöcke liegen unter %LOCALAPPDATA%\Atlas\Beiseite, je Projektgruppe in einem Ordner.
/// - Eingesetzt wird über IAtlasCodeEdits (#397), auch in Dateien, die gerade nicht offen sind.
/// - Die Kennung der Vergleichsbasis holt der Dienst der Versionsverwaltung im Hintergrund.
/// Abgeschaltet mit editor.shelveHunks: kein Fenster und kein Beiseitelegen; die Dateien bleiben liegen.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Shell.Shelf;

interface

uses
  System.SysUtils,
  Atlas.IDE.Base.Foundation.Modules,
  Atlas.IDE.Base.Foundation.VersionControl,
  Atlas.Plugin.Editor.Contract,
  Atlas.VersionControl.Repository.Contract;

type
  /// <summary>Startet und beendet die Ablage „Beiseitegelegt“.</summary>
  TAtlasVcsShellShelf = class
  public
    /// <summary>Soll es die Ablage in der Stufe ALevel geben (normaler Betrieb, editor.shelveHunks an)?</summary>
    class function Wanted(ALevel: TAtlasSafeLevel): Boolean; static;
    /// <summary>Läuft die Ablage?</summary>
    class function Started: Boolean; static;
    /// <summary>Meldet Fenster und Abläufe über den Dienst AVcs an; AMessage schreibt eine Zeile in die
    /// Meldungsansicht, AKind nennt das System der Datei im Editor.</summary>
    class procedure Start(const AVcs: IAtlasVcsService; const AMessage: TProc<string>;
      const AKind: TFunc<TAtlasVcsKind>); static;
    /// <summary>Gibt das Fenster frei und nimmt die Dienste zurück.</summary>
    class procedure Stop; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
    /// <summary>Zeigt die Ablage.</summary>
    class procedure ShowWindow; static;
    /// <summary>Legt den Block AHunk aus AFileName beiseite; ARevert nimmt ihn danach aus dem Editor. ABase ist die
    /// Vergleichsbasis der Marken.</summary>
    class procedure Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
      const ARevert: TFunc<Boolean>); static;
  end;

implementation

uses
  System.IOUtils,
  System.DateUtils,
  Vcl.Dialogs,
  Atlas.Text.AppData,
  Atlas.Text.PascalScan.MethodToggle,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Edits,
  Atlas.Plugin.Editor.WorkspacePlan,
  Atlas.ToolsApi.Files.Service,
  Atlas.IDE.Base.Foundation.CodeEdits,
  Atlas.IDE.VersionControl.LineChanges.Contract.Comparison,
  Atlas.IDE.VersionControl.LineChanges.Providers.Revisions,
  Atlas.IDE.VersionControl.LineChanges.Hosting.Captions,
  Atlas.IDE.VersionControl.Shelf.Contract,
  Atlas.IDE.VersionControl.Shelf.Contract.Flow,
  Atlas.IDE.VersionControl.Shelf.Providers.Store,
  Atlas.IDE.VersionControl.Shelf.Providers.Flow,
  Atlas.IDE.VersionControl.Shelf.Hosting.Service,
  Atlas.IDE.VersionControl.Shelf.Hosting.Texts,
  Atlas.IDE.VersionControl.Shelf.Hosting.View,
  Atlas.IDE.VersionControl.Shell.FeatureServices,
  Atlas.IDE.VersionControl.Shell.Ide,
  Atlas.IDE.VersionControl.Shell.Settings;

const
  /// <summary>Ordner der Ablage unter dem Datenordner von Atlas.</summary>
  cFolder = 'Beiseite'; // german-ok Ordnername

var
  /// <summary>Versionsverwaltung, solange die Ablage läuft.</summary>
  GVcs: IAtlasVcsService;
  /// <summary>Fenster; nil, solange es die Ablage nicht gibt.</summary>
  GShelf: TAtlasIdeShelf;

function UtcNow: TDateTime;
begin
  Result := TTimeZone.Local.ToUniversalTime(Now);
end;

/// <summary>Ablage der geöffneten Projektgruppe.</summary>
function NewStore: IAtlasShelfStore;
var
  mSources: TAtlasShelfStoreSources;
begin
  mSources.Root := TPath.Combine(TPath.Combine(TAppData.Local, 'Atlas'), cFolder);
  mSources.GroupKey := TAtlasVcsShellIde.GroupKey;
  mSources.UtcNow := UtcNow;
  Result := TAtlasShelfStoreProvider.Create(mSources);
end;

/// <summary>Jetziger Text von AFileName: Puffer, sonst Platte; False, wenn es die Datei nicht gibt.</summary>
function CurrentText(const AFileName: string; out AText: string): Boolean;
begin
  AText := TAtlasVcsFeatureServices.CodeEdits.CurrentText(AFileName);
  // Auch eine leere Datei nimmt einen Block auf.
  Result := (AText <> '') or (TAtlasIdeFiles.BufferOf(AFileName) <> nil) or FileExists(AFileName);
end;

function MethodAt(AFileName: string; ALine: Integer): string;
begin
  Result := TAtlasMethodToggle.MethodNameAt(TAtlasVcsFeatureServices.CodeEdits.CurrentText(AFileName), ALine);
end;

/// <summary>Holt die Kennung des Stands zu AFileName und der Vergleichsbasis ABase im Hintergrund.</summary>
procedure LoadRevision(AFileName, ABase: string; ADone: TProc<string>);
var
  mVcs: IAtlasVersionControl;
  mBase: TAtlasVcsBase;
  mRevisions: IAtlasLineRevisions;
  mMainBranch, mRevision: string;
begin
  mRevisions := TAtlasLineRevisions.Create;
  mVcs := GVcs.ForFolder(ExtractFileDir(AFileName), 0);
  mBase := TAtlasVcsBase.FromText(ABase);
  mMainBranch := TAtlasVcsShellIde.MainBranch(GVcs);
  mRevision := '';
  if mVcs = nil then
  begin
    Exit;
  end;
  GVcs.Run(
    procedure
    begin
      mRevision := mRevisions.RevisionOf(mVcs, mBase, mMainBranch);
    end,
    procedure
    begin
      ADone(mRevision);
    end);
end;

/// <summary>Nennt eine Vergleichsbasis in Worten, passend zum System AKind der Datei im Editor.</summary>
function BaseTextBy(const AKind: TFunc<TAtlasVcsKind>): TFunc<string, string>;
var
  mKind: TFunc<TAtlasVcsKind>;
begin
  mKind := AKind;
  Result :=
    function(ABase: string): string
    begin
      Result := TAtlasLineChangesCaptions.BaseText(TAtlasVcsBase.FromText(ABase), mKind(), '');
    end;
end;

function ApplyEdit(const AFileName: string; const AEdit: TAtlasLineEdit): string;
begin
  Result := TAtlasVcsFeatureServices.CodeEdits.Apply(TAtlasLineEdits.InFile(AFileName, AEdit),
    TAtlasUnopenedPolicy.OpenInEditor, TAtlasShelfTexts.Text(TAtlasShelfTextId.EditAction)).Error;
end;

function ShowPlace(AFileName: string; ALine: Integer): Boolean;
begin
  Result := TAtlasVcsShellIde.ShowPlace(AFileName, ALine);
end;

/// <summary>Vergleicht den jetzigen Quelltext von AFileName mit dem beiseitegelegten Block.</summary>
procedure CompareText(AFileName, AOldText, ANewText: string);
begin
  TAtlasVcsShellIde.CompareText(TAtlasShelfTexts.Fmt(TAtlasShelfTextId.ConflictTitle, [ExtractFileName(AFileName)]),
    AOldText, ANewText);
end;

function Ask(var AName: string): Boolean;
begin
  Result := InputQuery(TAtlasShelfTexts.Text(TAtlasShelfTextId.RenameTitle),
    TAtlasShelfTexts.Text(TAtlasShelfTextId.RenameLabel), AName);
end;

/// <summary>Nachricht des Ablaufs als Zeile über AMessage.</summary>
function TellBy(const AMessage: TProc<string>): TProc<TAtlasShelfNotice>;
begin
  Result :=
    procedure(ANotice: TAtlasShelfNotice)
    begin
      AMessage(TAtlasShelfView.NoticeText(ANotice));
    end;
end;

/// <summary>Abläufe des Beiseitelegens in der Ablage AStore; Nachrichten gehen an AMessage.</summary>
function NewFlow(const AStore: IAtlasShelfStore; const AMessage: TProc<string>): IAtlasShelfFlow;
var
  mServices: TAtlasShelfServices;
begin
  mServices := Default(TAtlasShelfServices);
  mServices.Store := AStore;
  mServices.CurrentText := CurrentText;
  mServices.MethodAt := MethodAt;
  mServices.LoadRevision := LoadRevision;
  mServices.ApplyEdit := ApplyEdit;
  mServices.ShowPlace := ShowPlace;
  mServices.Compare := CompareText;
  mServices.Ask := Ask;
  mServices.Tell := TellBy(AMessage);
  Result := TAtlasShelfFlow.Create(mServices);
end;

{ TAtlasVcsShellShelf }

class function TAtlasVcsShellShelf.Wanted(ALevel: TAtlasSafeLevel): Boolean;
begin
  Result := (ALevel = TAtlasSafeLevel.Normal) and TAtlasVersionControlShellSettings.Current.ShelveHunks;
end;

class function TAtlasVcsShellShelf.Started: Boolean;
begin
  Result := GShelf <> nil;
end;

class procedure TAtlasVcsShellShelf.Start(const AVcs: IAtlasVcsService; const AMessage: TProc<string>;
  const AKind: TFunc<TAtlasVcsKind>);
var
  mServices: TAtlasShelfWindowServices;
begin
  GVcs := AVcs;
  mServices := Default(TAtlasShelfWindowServices);
  mServices.Store := NewStore();
  mServices.Flow := NewFlow(mServices.Store, AMessage);
  mServices.Group := TAtlasVcsShellIde.GroupKey;
  mServices.BaseText := BaseTextBy(AKind);
  GShelf := TAtlasIdeShelf.Create(mServices);
end;

class procedure TAtlasVcsShellShelf.Stop;
begin
  FreeAndNil(GShelf);
  GVcs := nil;
end;

class procedure TAtlasVcsShellShelf.ThemeChanged;
begin
  if GShelf <> nil then
  begin
    GShelf.ApplyTheme;
  end;
end;

class procedure TAtlasVcsShellShelf.ShowWindow;
begin
  if GShelf <> nil then
  begin
    GShelf.Show;
  end;
end;

class procedure TAtlasVcsShellShelf.Take(const AFileName, ABase: string; const AHunk: TAtlasShelvedHunk;
  const ARevert: TFunc<Boolean>);
begin
  if GShelf <> nil then
  begin
    GShelf.Take(AFileName, ABase, AHunk, ARevert);
  end;
end;

end.
